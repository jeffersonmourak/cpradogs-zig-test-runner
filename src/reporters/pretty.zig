const std = @import("std");
const builtin = @import("builtin");

const Reporter = @import("../reporter.zig");
const TestResult = @import("../test-result.zig");

const PrettyReporter = @This();

const vtable = Reporter.VTable{
    .deinit = deinit,
    .executionStarted = executionStarted,
    .executionEnded = executionEnded,
    .beforeTestStarted = beforeTestStarted,
    .afterTestCompleted = afterTestCompleted,
    .log = log,
};

allocator: std.mem.Allocator,
writer_buffer: [10]u8,
stdout: std.fs.File,
stdout_writer: std.fs.File.Writer,
writer: if (builtin.zig_version.minor >= 15) *std.Io.Writer else std.io.AnyWriter,
max_module_len: usize,
skipped: usize,
passed: usize,
failed: usize,
dirty: bool,
reporter: Reporter,

pub fn init(allocator: std.mem.Allocator) !*PrettyReporter {
    @disableInstrumentation();
    var pretty = try allocator.create(PrettyReporter);
    pretty.allocator = allocator;
    pretty.stdout = if (builtin.zig_version.minor >= 15) std.fs.File.stdout() else std.io.getStdOut();
    pretty.stdout_writer = if (builtin.zig_version.minor >= 15) pretty.stdout.writer(&pretty.writer_buffer) else pretty.stdout.writer();
    pretty.writer = if (builtin.zig_version.minor >= 15) &pretty.stdout_writer.interface else pretty.stdout_writer.any();
    pretty.max_module_len = 5;
    pretty.skipped = 0;
    pretty.passed = 0;
    pretty.failed = 0;
    pretty.dirty = false;
    pretty.reporter = .{ .vtable = &vtable };
    return pretty;
}

fn deinit(reporter: *Reporter) void {
    @disableInstrumentation();
    var pretty: *PrettyReporter = @fieldParentPtr("reporter", reporter);
    if (builtin.zig_version.minor >= 15) {
        pretty.writer.flush() catch unreachable;
    }
    pretty.allocator.destroy(pretty);
}

fn executionStarted(reporter: *Reporter, tests: [][]const u8) !void {
    @disableInstrumentation();
    var pretty: *PrettyReporter = @fieldParentPtr("reporter", reporter);
    for (tests) |t| {
        pretty.max_module_len = @max(pretty.max_module_len, module(t).len);
    }
}

fn executionEnded(reporter: *Reporter) !void {
    @disableInstrumentation();
    var pretty: *PrettyReporter = @fieldParentPtr("reporter", reporter);
    try pretty.writer.print(
        "\n\x1b[0;32m{d} passed \x1b[0m- \x1b[0;31m{d} failed \x1b[0m- \x1b[0;33m{d} skipped\x1b[0m\n",
        .{
            pretty.passed,
            pretty.failed,
            pretty.skipped,
        },
    );
}

fn beforeTestStarted(reporter: *Reporter, t: []const u8) !void {
    @disableInstrumentation();
    if (!isNameless(t)) {
        var pretty: *PrettyReporter = @fieldParentPtr("reporter", reporter);
        try pretty.printTest(t, 38, 40, "RUNNING");
        try pretty.writer.writeAll("...");
        if (builtin.zig_version.minor >= 15) {
            try pretty.writer.flush();
        }
        pretty.dirty = false;
    }
}

fn afterTestCompleted(reporter: *Reporter, t: []const u8, result: TestResult) !void {
    @disableInstrumentation();
    if (!isNameless(t)) {
        const pretty: *PrettyReporter = @fieldParentPtr("reporter", reporter);
        var fg: u8 = 0;
        var bg: u8 = 0;
        var name: []const u8 = "";

        switch (result.state) {
            .skipped => {
                pretty.skipped += 1;
                fg = 30;
                bg = 43;
                name = "SKIPPED";
            },
            .passed => {
                pretty.passed += 1;
                fg = 30;
                bg = 42;
                name = "PASS";
            },
            .failed => {
                pretty.failed += 1;
                fg = 30;
                bg = 41;
                name = "FAILED";
            },
        }
        try pretty.printTest(t, fg, bg, name);
        try pretty.writer.print("\x1b[0;3;32m({f})\x1b[0m\n", .{duration(result)});
        pretty.dirty = false;
    }
}

fn log(reporter: *Reporter, _: []const u8, bytes: []const u8) !void {
    @disableInstrumentation();
    const pretty: *PrettyReporter = @fieldParentPtr("reporter", reporter);
    if (!pretty.dirty) {
        try pretty.writer.writeAll("\r\x1b[K");
    }
    try pretty.writer.writeAll(bytes);
    pretty.dirty = true;
}

fn printTest(self: *PrettyReporter, t: []const u8, stateFg: u8, stateBg: u8, stateName: []const u8) !void {
    @disableInstrumentation();

    try self.writer.print("\r\x1b[K\x1b[0;{[stateFg]d};{[stateBg]d}m{[stateName]s: ^10}\x1b[0;37m {[module]s: <[max_module_len]} \x1b[0;38m{[title]s}\x1b[0m ", .{
        .stateFg = stateFg,
        .stateBg = stateBg,
        .stateName = stateName,
        .title = title(t),
        .module = module(t),
        .max_module_len = self.max_module_len,
    });
}

fn formatDuration(ns: i128, writer: *std.Io.Writer) std.Io.Writer.Error!void {
    @disableInstrumentation();
    const us = @divTrunc(ns, 1_000);
    if (us <= 0) {
        try writer.print("{d}ns", .{ns});
    } else {
        const ms = @divTrunc(us, 1_000);
        if (ms <= 0) {
            try writer.print("{d}µs", .{us});
        } else {
            const s = @divTrunc(ms, 1_000);
            if (s <= 0) {
                try writer.print("{d}ms", .{ms});
            } else {
                const m = @divTrunc(s, 60);
                if (m <= 0.0) {
                    try writer.print(
                        "{d:.2}s",
                        .{@as(f32, @floatFromInt(ms)) / 1_000.0},
                    );
                } else {
                    try writer.print(
                        "{d:.2}m",
                        .{@as(f32, @floatFromInt(s)) / 60},
                    );
                }
            }
        }
    }
}

fn formatDurationLegacy(ns: i128, comptime _: []const u8, _: std.fmt.FormatOptions, writer: anytype) !void {
    @disableInstrumentation();
    const us = @divTrunc(ns, 1_000);
    if (us <= 0) {
        try writer.print("{d}ns", .{ns});
    } else {
        const ms = @divTrunc(us, 1_000);
        if (ms <= 0) {
            try writer.print("{d}µs", .{us});
        } else {
            const s = @divTrunc(ms, 1_000);
            if (s <= 0) {
                try writer.print("{d}ms", .{ms});
            } else {
                const m = @divTrunc(s, 60);
                if (m <= 0.0) {
                    try writer.print(
                        "{d:.2}s",
                        .{@as(f32, @floatFromInt(ms)) / 1_000.0},
                    );
                } else {
                    try writer.print(
                        "{d:.2}m",
                        .{@as(f32, @floatFromInt(s)) / 60},
                    );
                }
            }
        }
    }
}

fn duration(result: TestResult) if (builtin.zig_version.minor >= 15) std.fmt.Formatter(i128, formatDuration) else std.fmt.Formatter(formatDurationLegacy) {
    @disableInstrumentation();
    return .{ .data = result.durationNs };
}

test "duration should format test result duration" {
    for ([_]struct { []const u8, i128 }{
        .{ "1ns", 1 },
        .{ "1µs", 1_000 },
        .{ "1ms", 1_000_000 },
        .{ "1.00s", 1_000_000_000 },
        .{ "1.20s", 1_200_000_000 },
        .{ "1.10m", 66_000_000_000 },
    }) |t| {
        const expected: []const u8, const ns: i128 = t;
        const result = try std.fmt.allocPrint(std.testing.allocator, "{f}", .{duration(TestResult{ .state = .passed, .durationNs = ns })});
        defer std.testing.allocator.free(result);

        try std.testing.expectEqualStrings(expected, result);
    }
}

fn module(t: []const u8) []const u8 {
    var len: usize = 0;
    var iter = std.mem.splitSequence(u8, t, ".");

    while (iter.next()) |part| {
        if (std.mem.eql(u8, part, "test") or std.mem.startsWith(u8, part, "test_")) {
            break;
        }
        // includes the delimiter
        len += part.len + iter.delimiter.len;
    }

    return t[0 .. len - iter.delimiter.len];
}

test "module should return the module name of the test" {
    try std.testing.expectEqualStrings("root", module("root.test_0"));
    try std.testing.expectEqualStrings("my.module", module("my.module.test.some test"));
    try std.testing.expectEqualStrings("my.tests.module", module("my.tests.module.test.some test"));
    try std.testing.expectEqualStrings("my.module", module("my.module.test.test 0"));
}

fn title(t: []const u8) []const u8 {
    const mod = module(t);
    return t[mod.len + ".test.".len ..];
}

test "title returns test title" {
    try std.testing.expectEqualStrings("0", title("root.test_0"));
    try std.testing.expectEqualStrings("some test", title("my.module.test.some test"));
    try std.testing.expectEqualStrings("some test", title("my.tests.module.test.some test"));
    try std.testing.expectEqualStrings("test 0", title("my.module.test.test 0"));
}

fn isNameless(t: []const u8) bool {
    const testTitle = title(t);
    _ = std.fmt.parseInt(usize, testTitle, 0) catch return false;
    return true;
}

test "isNameless detects unnamed tests" {
    try std.testing.expectEqual(true, isNameless("root.test_0"));
    try std.testing.expectEqual(false, isNameless("my.module.test.test 0"));
}
