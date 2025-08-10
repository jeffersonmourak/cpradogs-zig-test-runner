const std = @import("std");

pub const ReporterType = @import("src/reporters.zig").ReporterType;
pub const CoverageType = @import("src/coverage-tools.zig").CoverageType;
pub const DebuggerType = @import("src/debuggers.zig").DebuggerType;

pub const CreateOptions = struct {
    name: []const u8 = "test",
    root_module: *std.Build.Module,
    max_rss: usize = 0,
    filters: []const []const u8 = &.{},
    use_llvm: ?bool = null,
    use_lld: ?bool = null,
    zig_lib_dir: ?std.Build.LazyPath = null,
    test_runner: ?*std.Build.Module = null,
    reporter: ReporterType = .pretty,
    coverage: CoverageType = .none,
    debugger: DebuggerType = .none,
};

pub fn addTest(b: *std.Build, options: CreateOptions) !*std.Build.Step.Compile {
    const source = try std.fmt.allocPrint(
        b.allocator,
        \\const std = @import("std");
        \\const runner = @import("test-runner");
        \\
        \\pub fn main() !void {{
        \\    @disableInstrumentation();
        \\    try runner.execute(.{{
        \\        .reporterType = .{[reporter]s},
        \\        .coverageType = .{[coverage]s},
        \\        .debuggerType = .{[debugger]s},
        \\    }});
        \\}}
        \\
    ,
        .{
            .reporter = @tagName(options.reporter),
            .coverage = @tagName(options.coverage),
            .debugger = @tagName(options.debugger),
        },
    );
    const generated = b.addWriteFiles();
    const main = generated.add("test_runner.zig", source);

    const runner_module = options.test_runner orelse find_module: {
        const dependency = b.dependencyFromBuildZig(@This(), .{});
        break :find_module dependency.module("test-runner");
    };

    const test_module = b.addTest(.{
        .name = options.name,
        .root_module = options.root_module,
        .max_rss = options.max_rss,
        .filters = options.filters,
        // NOTE: self-hosted compiler doesn't support code coverage yet
        .use_llvm = options.coverage != .none or options.debugger != .none or options.use_llvm orelse false,
        .use_lld = options.use_lld,
        .zig_lib_dir = options.zig_lib_dir,
        .test_runner = .{
            .mode = .simple,
            .path = main,
        },
    });

    test_module.root_module.addImport(
        "test-runner",
        runner_module,
    );

    return test_module;
}

pub fn build(b: *std.Build) !void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const docs = b.option(bool, "docs", "Generate documentation") orelse false;
    const coverage = b.option(CoverageType, "coverage", "Generate tests coverage report") orelse .none;
    const debugger = b.option(DebuggerType, "debugger", "Run tests inside a debugger") orelse .none;

    const mod = b.addModule("test-runner", .{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
    });

    b.step("test", "Run tests").dependOn(
        &b.addRunArtifact(try addTest(b, .{
            .root_module = mod,
            .test_runner = mod,
            .coverage = coverage,
            .debugger = debugger,
        })).step,
    );

    if (docs) {
        const lib = b.addLibrary(.{
            .name = "test-runner",
            .root_module = mod,
        });
        _ = lib.getEmittedDocs();
        b.default_step.dependOn(&lib.step);
    }
}
