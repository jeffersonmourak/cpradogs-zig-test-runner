const std = @import("std");

const Reporter = @import("../reporter.zig");
const TestResult = @import("../test-result.zig");

const DummyReporter = @This();

const vtable = Reporter.VTable{
    .deinit = deinit,
    .executionStarted = executionStarted,
    .executionEnded = executionEnded,
    .beforeTestStarted = beforeTestStarted,
    .afterTestCompleted = afterTestCompleted,
    .log = log,
};

allocator: std.mem.Allocator,
reporter: Reporter,

pub fn init(allocator: std.mem.Allocator) !*DummyReporter {
    var dummy = try allocator.create(DummyReporter);
    dummy.allocator = allocator;
    dummy.reporter = .{ .vtable = &vtable };
    return dummy;
}

fn deinit(reporter: *Reporter) void {
    var dummy: *DummyReporter = @fieldParentPtr("reporter", reporter);
    dummy.allocator.destroy(dummy);
}

fn executionStarted(_: *Reporter, _: [][]const u8) !void {}

fn executionEnded(_: *Reporter) !void {}

fn beforeTestStarted(_: *Reporter, _: []const u8) !void {}

fn afterTestCompleted(_: *Reporter, _: []const u8, _: TestResult) !void {}

fn log(_: *Reporter, _: []const u8, _: []const u8) !void {}
