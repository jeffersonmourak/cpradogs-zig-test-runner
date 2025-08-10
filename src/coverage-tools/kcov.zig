const std = @import("std");

const Configuration = @import("../configuration.zig");
const CoverageTool = @import("../coverage-tool.zig");
const ExecutionContext = @import("../executor.zig").ExecutionContext;
const reporters = @import("../reporters.zig");

const Kcov = @This();

const vtable = CoverageTool.VTable{
    .deinit = deinit,
    .apply = apply,
};

allocator: std.mem.Allocator,
interface: CoverageTool,
executablePath: []const u8,

pub fn init(allocator: std.mem.Allocator, config: Configuration) !*Kcov {
    var kcov = try allocator.create(Kcov);
    kcov.allocator = allocator;
    kcov.interface = .{ .vtable = &vtable };
    kcov.executablePath = if (config.getEnvironment("KCOV_PATH")) |path| p: {
        defer config.allocator.free(path);
        break :p try allocator.dupe(u8, path);
    } else try allocator.dupe(u8, "kcov");
    return kcov;
}

fn deinit(self: *CoverageTool) void {
    var kcov: *Kcov = @fieldParentPtr("interface", self);
    kcov.allocator.free(kcov.executablePath);
    kcov.allocator.destroy(kcov);
}

fn apply(self: *CoverageTool, context: ExecutionContext, cmd: *std.ArrayList([]const u8)) !void {
    const kcov: *Kcov = @fieldParentPtr("interface", self);

    try cmd.insertSlice(0, &[_][]const u8{
        kcov.executablePath,
        try std.fmt.allocPrint(context.allocator, "--include-pattern={s}", .{
            try std.fs.path.resolve(context.allocator, &[_][]const u8{ context.config.executablePath, "..", "..", "..", ".." }),
        }),
        ".zig-cache/coverage",
    });
}

test "should prefix command line with kcov cmd" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();
    const allocator = arena.allocator();

    const config = Configuration{
        .allocator = allocator,
        .executablePath = "/fake-project/.zig-cache/o/hash/test",
        .fail_first = false,
        .filter = null,
        .run = null,
    };

    const kcov = try init(allocator, config);

    const context = ExecutionContext{
        .allocator = allocator,
        .config = &config,
        .reporter = try reporters.createReporter(allocator, .dummy),
        .coverageTool = &kcov.interface,
        .debugger = null,
    };

    var cmd = std.ArrayList([]const u8).init(allocator);
    try cmd.append("some command");

    try apply(&kcov.interface, context, &cmd);

    try std.testing.expectEqualStrings("kcov", cmd.items[0]);
    try std.testing.expectEqualStrings("some command", cmd.items[cmd.items.len - 1]);
}
