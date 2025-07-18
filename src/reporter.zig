//! A Reporter generates the output to the user.
const std = @import("std");

const TestResult = @import("test-result.zig");

const Reporter = @This();

pub const VTable = struct {
    deinit: *const fn (self: *Reporter) void,
    executionStarted: *const fn (self: *Reporter, tests: [][]const u8) anyerror!void,
    executionEnded: *const fn (self: *Reporter) anyerror!void,
    beforeTestStarted: *const fn (self: *Reporter, t: []const u8) anyerror!void,
    afterTestCompleted: *const fn (self: *Reporter, t: []const u8, result: TestResult) anyerror!void,
    log: *const fn (self: *Reporter, t: []const u8, bytes: []const u8) anyerror!void,
};

vtable: *const VTable,

pub inline fn deinit(self: *Reporter) void {
    self.vtable.deinit(self);
}

/// The execution of the specified tests is about to start
pub inline fn executionStarted(self: *Reporter, tests: [][]const u8) !void {
    try self.vtable.executionStarted(self, tests);
}

/// All tests have been executed
pub inline fn executionEnded(self: *Reporter) !void {
    try self.vtable.executionEnded(self);
}

pub inline fn beforeTestStarted(self: *Reporter, t: []const u8) !void {
    try self.vtable.beforeTestStarted(self, t);
}

pub inline fn afterTestCompleted(self: *Reporter, t: []const u8, result: TestResult) !void {
    try self.vtable.afterTestCompleted(self, t, result);
}

pub inline fn log(self: *Reporter, t: []const u8, bytes: []const u8) !void {
    try self.vtable.log(self, t, bytes);
}
