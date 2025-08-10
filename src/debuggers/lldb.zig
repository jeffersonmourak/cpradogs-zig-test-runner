const std = @import("std");

const Configuration = @import("../configuration.zig");
const Debugger = @import("../debugger.zig");
const ExecutionContext = @import("../executor.zig").ExecutionContext;
const reporters = @import("../reporters.zig");

const Lldb = @This();

const vtable = Debugger.VTable{
    .deinit = deinit,
    .apply = apply,
};

allocator: std.mem.Allocator,
debugger: Debugger,
executablePath: []const u8,

pub fn init(allocator: std.mem.Allocator, config: Configuration) !*Lldb {
    var lldb = try allocator.create(Lldb);
    lldb.allocator = allocator;
    lldb.debugger = .{ .vtable = &vtable };
    lldb.executablePath = if (config.getEnvironment("GDB_PATH")) |path| p: {
        defer config.allocator.free(path);
        break :p try allocator.dupe(u8, path);
    } else try allocator.dupe(u8, "lldb");
    return lldb;
}

fn deinit(self: *Debugger) void {
    var lldb: *Lldb = @fieldParentPtr("debugger", self);
    lldb.allocator.free(lldb.executablePath);
    lldb.allocator.destroy(lldb);
}

fn apply(self: *Debugger, _: ExecutionContext, cmd: *std.ArrayList([]const u8)) !void {
    const lldb: *Lldb = @fieldParentPtr("debugger", self);

    try cmd.insertSlice(0, &[_][]const u8{
        lldb.executablePath,
        "--",
    });
}

test "should prefix command line with lldb cmd" {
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

    const lldb = try init(allocator, config);

    const context = ExecutionContext{
        .allocator = allocator,
        .config = &config,
        .reporter = try reporters.createReporter(allocator, .dummy),
        .coverageTool = null,
        .debugger = &lldb.debugger,
    };

    var cmd = std.ArrayList([]const u8).init(allocator);
    try cmd.append("some command");

    try apply(&lldb.debugger, context, &cmd);

    try std.testing.expectEqualStrings("lldb", cmd.items[0]);
    try std.testing.expectEqualStrings("some command", cmd.items[cmd.items.len - 1]);
}
