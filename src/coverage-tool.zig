const std = @import("std");

const ExecutionContext = @import("executor.zig").ExecutionContext;

const CoverageTool = @This();

pub const VTable = struct {
    deinit: *const fn (self: *CoverageTool) void,
    apply: *const fn (self: *CoverageTool, context: ExecutionContext, cmd: *std.ArrayList([]const u8)) anyerror!void,
};

vtable: *const VTable,

pub inline fn deinit(self: *CoverageTool) void {
    self.vtable.deinit(self);
}

pub inline fn apply(self: *CoverageTool, context: ExecutionContext, cmd: *std.ArrayList([]const u8)) !void {
    try self.vtable.apply(self, context, cmd);
}
