const std = @import("std");

const Configuration = @import("configuration.zig");
pub const Kcov = @import("coverage-tools/kcov.zig");
pub const CoverageTool = @import("coverage-tool.zig");

pub const CoverageType = enum {
    none,
    kcov,
};

pub fn createCoverageTool(allocator: std.mem.Allocator, config: Configuration, coverageType: CoverageType) !?*CoverageTool {
    switch (coverageType) {
        .none => return null,
        .kcov => {
            const kcov = try Kcov.init(allocator, config);
            return &kcov.interface;
        },
    }
}
