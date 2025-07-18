const std = @import("std");

pub const Reporter = @import("reporter.zig");
pub const Dummy = @import("reporters/dummy.zig");
pub const Pretty = @import("reporters/pretty.zig");

pub const ReporterType = enum {
    dummy,
    pretty,
};

pub fn createReporter(allocator: std.mem.Allocator, reporterType: ReporterType) !*Reporter {
    @disableInstrumentation();
    return switch (reporterType) {
        .dummy => {
            var dummy = try Dummy.init(allocator);
            return &dummy.reporter;
        },
        .pretty => {
            var pretty = try Pretty.init(allocator);
            return &pretty.reporter;
        },
    };
}
