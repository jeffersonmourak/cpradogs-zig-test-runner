const std = @import("std");
const builtin = @import("builtin");

pub const Configuration = @import("configuration.zig");
pub const coverageTools = @import("coverage-tools.zig");
pub const executor = @import("executor.zig");
pub const reporters = @import("reporters.zig");

pub const TestRunnerOptions = struct {
    reporterType: reporters.ReporterType,
    coverageType: coverageTools.CoverageType,
};

pub fn execute(options: TestRunnerOptions) !void {
    @disableInstrumentation();
    var gpa = std.heap.GeneralPurposeAllocator(.{}).init;
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const config = try Configuration.init(allocator);
    defer config.deinit();

    if (config.run) |testName| {
        for (builtin.test_functions) |t| {
            if (std.mem.eql(u8, t.name, testName)) {
                try executor.runSingleTest(t);
                return;
            }
        }

        std.debug.panic("not found: \"{s}\"", .{testName});
    } else {
        const reporter = try reporters.createReporter(allocator, options.reporterType);
        defer reporter.deinit();

        const coverageTool = try coverageTools.createCoverageTool(allocator, config, options.coverageType);
        defer if (coverageTool) |ct| ct.deinit();

        var tests = try allocator.alloc([]const u8, builtin.test_functions.len);
        defer allocator.free(tests);
        var testsCount: usize = 0;
        for (builtin.test_functions) |t| {
            if (config.filter) |filter| {
                if (std.mem.indexOf(u8, t.name, filter) == null) {
                    continue;
                }
            }
            tests[testsCount] = t.name;
            testsCount += 1;
        }

        const context = executor.ExecutionContext{
            .allocator = allocator,
            .config = &config,
            .reporter = reporter,
            .coverageTool = coverageTool,
        };

        try executor.execute(context, tests[0..testsCount]);
    }
}

test {
    std.testing.refAllDeclsRecursive(@This());
}
