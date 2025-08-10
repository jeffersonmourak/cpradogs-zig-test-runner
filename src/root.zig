//! # Another test runner for zig
//!
//! Zig's builtin test runner could be a little sparse. This test runner provides a pretty reporter that shows each
//! executed test.
//!
//! It also provides convenient features like running tests with code coverage.
//!
//! ## Usage
//!
//! Add this project as a dependency:
//!
//! ``` shell
//! zig fetch --save https://git.sr.ht/~cpradog/zig-test-runner
//! ```
//!
//! And use the runner API to register your tests:
//!
//! ``` zig
//!     const Runner = @import("test_runner");
//!     const mod_tests = try Runner.addTest(b, .{
//!         .name = "my-tests",
//!         .root_module = mod,
//!         // See https://ziglang.org/documentation/master/std/#std.Build.TestOptions for other fields
//!
//!         // Optionally, enable code coverage
//!         .coverage = .kcov,
//!         .debugger = .seer
//!     });
//! ```
//!
//! ## Online documentation
//!
//! Main version: [zig-test-runner](https://test-runner.zig.cpradog.com).
//!
//! ## Issue tracker
//!
//! Browse tickets at [https://todo.sr.ht/~cpradog/zig-test-runner](https://todo.sr.ht/~cpradog/zig-test-runner).
//!
//! To raise a ticket, visit the page above, or simply send a plain email to:
//! [~cpradog/zig-test-runner-devel@lists.sr.ht](mailto:~cpradog/zig-test-runner-devel@lists.sr.ht)
//! (no account required).
//!
//! ## Contributing
//!
//! Send patches to: [~cpradog/zig-test-runner-devel@lists.sr.ht](mailto:~cpradog/zig-test-runner-devel@lists.sr.ht)
//!
//! ### Git setup
//!
//! Set up your system once by following the steps Installation and Configuration of
//! [git-send-email.io](https://git-send-email.io/)
//!
//! Then, run once in this repository:
//!
//! ```shell
//! git config sendemail.to "~cpradog/zig-test-runner-devel@lists.sr.ht"
//! ```
//!
//! Then, to send a patch, make your commit, then run:
//!
//! ``` shell
//! git send-email --base=HEAD~1 --annotate -1 -v1
//! ```
//!
//! It should then appear on [the mailing list](https://lists.sr.ht/~cpradog/zig-test-runner-devel/patches).
const std = @import("std");
const builtin = @import("builtin");

pub const Configuration = @import("configuration.zig");
pub const coverageTools = @import("coverage-tools.zig");
pub const debuggers = @import("debuggers.zig");
pub const executor = @import("executor.zig");
pub const reporters = @import("reporters.zig");

pub const TestRunnerOptions = struct {
    reporterType: reporters.ReporterType,
    coverageType: coverageTools.CoverageType,
    debuggerType: debuggers.DebuggerType,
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

        const debugger = try debuggers.createDebugger(allocator, config, options.debuggerType);
        defer if (debugger) |dbg| dbg.deinit();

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
            .debugger = debugger,
        };

        try executor.execute(context, tests[0..testsCount]);
    }
}

test {
    std.testing.refAllDeclsRecursive(@This());
}
