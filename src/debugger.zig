const std = @import("std");

const ExecutionContext = @import("executor.zig").ExecutionContext;

const Debugger = @This();

pub const VTable = struct {
    deinit: *const fn (self: *Debugger) void,
    apply: *const fn (self: *Debugger, context: ExecutionContext, cmd: *std.ArrayList([]const u8)) anyerror!void,
};

vtable: *const VTable,

pub inline fn deinit(self: *Debugger) void {
    self.vtable.deinit(self);
}

pub inline fn apply(self: *Debugger, context: ExecutionContext, cmd: *std.ArrayList([]const u8)) !void {
    try self.vtable.apply(self, context, cmd);
}
