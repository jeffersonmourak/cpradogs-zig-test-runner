const std = @import("std");

const Configuration = @import("../configuration.zig");
const Debugger = @import("../debugger.zig");
const ExecutionContext = @import("../executor.zig").ExecutionContext;
const reporters = @import("../reporters.zig");

const Gdb = @This();

const vtable = Debugger.VTable{
    .deinit = deinit,
    .apply = apply,
};

allocator: std.mem.Allocator,
debugger: Debugger,
executablePath: []const u8,

pub fn init(allocator: std.mem.Allocator, config: Configuration) !*Gdb {
    var gdb = try allocator.create(Gdb);
    gdb.allocator = allocator;
    gdb.debugger = .{ .vtable = &vtable };
    gdb.executablePath = if (config.getEnvironment("GDB_PATH")) |path| p: {
        defer config.allocator.free(path);
        break :p try allocator.dupe(u8, path);
    } else try allocator.dupe(u8, "gdb");
    return gdb;
}

fn deinit(self: *Debugger) void {
    var gdb: *Gdb = @fieldParentPtr("debugger", self);
    gdb.allocator.free(gdb.executablePath);
    gdb.allocator.destroy(gdb);
}

fn apply(self: *Debugger, _: ExecutionContext, cmd: *std.ArrayList([]const u8)) !void {
    const gdb: *Gdb = @fieldParentPtr("debugger", self);

    try cmd.insertSlice(0, &[_][]const u8{
        gdb.executablePath,
        "--args",
    });
}

test "should prefix command line with gdb cmd" {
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

    const gdb = try init(allocator, config);

    const context = ExecutionContext{
        .allocator = allocator,
        .config = &config,
        .reporter = try reporters.createReporter(allocator, .dummy),
        .coverageTool = null,
        .debugger = &gdb.debugger,
    };

    var cmd = std.ArrayList([]const u8).init(allocator);
    try cmd.append("some command");

    try apply(&gdb.debugger, context, &cmd);

    try std.testing.expectEqualStrings("gdb", cmd.items[0]);
    try std.testing.expectEqualStrings("some command", cmd.items[cmd.items.len - 1]);
}
