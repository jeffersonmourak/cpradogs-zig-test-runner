# Pretty test runner for zig

## Usage

Add this project as a dependency and then, in your build.zig:

``` zig
    const Runner = @import("test_runner");
    const mod_tests = try Runner.addTest(b, .{
        .name = "my-tests",
        .root_module = mod,
        // Optionally, enable code coverage report with kcov
        .coverage = .kcov,
    });
```
