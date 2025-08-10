const std = @import("std");
const builtin = @import("builtin");

const Configuration = @import("configuration.zig");
const CoverageTool = @import("coverage-tool.zig");
const Debugger = @import("debugger.zig");
const Reporter = @import("reporter.zig");
pub const TestResult = @import("test-result.zig");

pub const ExecutionContext = struct {
    allocator: std.mem.Allocator,
    config: *const Configuration,
    reporter: *Reporter,
    coverageTool: ?*CoverageTool,
    debugger: ?*Debugger,
};

/// Execute a single test and report state as the process exit code
///
///    0 -> success
///    1 -> failure
///  255 -> skipped
pub fn runSingleTest(t: std.builtin.TestFn) !void {
    @disableInstrumentation();
    std.testing.allocator_instance = .{};
    defer _ = std.testing.allocator_instance.detectLeaks();

    t.func() catch |err| switch (err) {
        error.SkipZigTest => {
            std.process.exit(255);
        },
        else => {
            if (@errorReturnTrace()) |trace| {
                std.debug.dumpStackTrace(trace.*);
            }
            std.process.exit(1);
        },
    };
}

pub fn execute(context: ExecutionContext, tests: [][]const u8) !void {
    @disableInstrumentation();
    var someFailed = false;

    try context.reporter.executionStarted(tests);
    for (tests) |t| {
        var ctx: ExecutionContext = context;
        var arena = std.heap.ArenaAllocator.init(context.allocator);
        defer arena.deinit();
        ctx.allocator = arena.allocator();

        var cmd = std.ArrayList([]const u8).init(ctx.allocator);
        try cmd.appendSlice(&[_][]const u8{
            context.config.executablePath,
            try std.fmt.allocPrint(ctx.allocator, "--run={s}", .{t}),
        });

        if (context.coverageTool) |coverage| {
            try coverage.apply(ctx, &cmd);
        }

        if (context.debugger) |dbg| {
            try dbg.apply(ctx, &cmd);
        }

        var child = std.process.Child.init(cmd.items, ctx.allocator);
        child.stderr_behavior = .Pipe;
        child.stdout_behavior = .Pipe;
        if (std.meta.fieldIndex(@TypeOf(child), "create_no_window") != null) {
            child.create_no_window = true;
        }

        const startTime = std.time.nanoTimestamp();
        try ctx.reporter.beforeTestStarted(t);
        try child.spawn();

        const Streams = enum { stdout, stderr };
        var poller = std.io.poll(ctx.allocator, Streams, .{ .stdout = child.stdout.?, .stderr = child.stderr.? });
        defer poller.deinit();

        while (try poller.poll()) {
            inline for (@typeInfo(Streams).@"enum".fields) |stream| {
                const slice = if (builtin.zig_version.minor >= 15)
                    try poller.toOwnedSlice(@enumFromInt(stream.value))
                else
                    try poller.fifo(@enumFromInt(stream.value)).toOwnedSlice();
                defer ctx.allocator.free(slice);
                if (slice.len > 0) {
                    try ctx.reporter.log(t, slice);
                }
            }
        }

        const term = try child.wait();
        const result = TestResult{
            .durationNs = std.time.nanoTimestamp() - startTime,
            .state = switch (term) {
                .Exited => |exitCode| switch (exitCode) {
                    0 => .passed,
                    255 => .skipped,
                    else => .failed,
                },
                else => .failed,
            },
        };

        try ctx.reporter.afterTestCompleted(t, result);

        if (result.state == .failed) {
            someFailed = true;
            if (context.config.fail_first) {
                return error.zigTestFailed;
            }
        }
    }

    try context.reporter.executionEnded();

    if (someFailed) {
        return error.zigTestFailed;
    }
}
