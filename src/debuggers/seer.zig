const std = @import("std");

const Configuration = @import("../configuration.zig");
const Debugger = @import("../debugger.zig");
const ExecutionContext = @import("../executor.zig").ExecutionContext;
const reporters = @import("../reporters.zig");

const Seer = @This();

const vtable = Debugger.VTable{
    .deinit = deinit,
    .apply = apply,
};

allocator: std.mem.Allocator,
debugger: Debugger,
executablePath: []const u8,

pub fn init(allocator: std.mem.Allocator, config: Configuration) !*Seer {
    var seer = try allocator.create(Seer);
    seer.allocator = allocator;
    seer.debugger = .{ .vtable = &vtable };
    seer.executablePath = if (config.getEnvironment("SEER_PATH")) |path| p: {
        defer config.allocator.free(path);
        break :p try allocator.dupe(u8, path);
    } else try allocator.dupe(u8, "seergdb");
    return seer;
}

fn deinit(self: *Debugger) void {
    var seer: *Seer = @fieldParentPtr("debugger", self);
    seer.allocator.free(seer.executablePath);
    seer.allocator.destroy(seer);
}

fn apply(self: *Debugger, _: ExecutionContext, cmd: *std.ArrayList([]const u8)) !void {
    const seer: *Seer = @fieldParentPtr("debugger", self);

    try cmd.insertSlice(0, &[_][]const u8{
        seer.executablePath,
        "--run",
        "--",
    });
}

test "should prefix command line with seer cmd" {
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

    const seer = try init(allocator, config);

    const context = ExecutionContext{
        .allocator = allocator,
        .config = &config,
        .reporter = try reporters.createReporter(allocator, .dummy),
        .coverageTool = null,
        .debugger = &seer.debugger,
    };

    var cmd = std.ArrayList([]const u8).init(allocator);
    try cmd.append("some command");

    try apply(&seer.debugger, context, &cmd);

    try std.testing.expectEqualStrings("seergdb", cmd.items[0]);
    try std.testing.expectEqualStrings("some command", cmd.items[cmd.items.len - 1]);
}
