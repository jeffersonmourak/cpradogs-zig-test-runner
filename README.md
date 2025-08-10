# Another test runner for zig

Zig's builtin test runner could be a little sparse. This test runner provides a pretty reporter that shows each executed
test.

It also provides convenient features like running tests with code coverage or with a debugger.

## Usage

Add this project as a dependency:

``` shell
zig fetch --save https://git.sr.ht/~cpradog/zig-test-runner
```

And use the runner API to register your tests:

``` zig
    const Runner = @import("test_runner");
    const mod_tests = try Runner.addTest(b, .{
        .name = "my-tests",
        .root_module = mod,
        // See https://ziglang.org/documentation/master/std/#std.Build.TestOptions for other fields

        // Optionally, enable code coverage
        .coverage = .kcov,
        .debugger = .seer
    });
```

## Online documentation

Main version: [zig-test-runner](https://test-runner.zig.cpradog.com).

## Issue tracker

Browse tickets at [https://todo.sr.ht/~cpradog/zig-test-runner](https://todo.sr.ht/~cpradog/zig-test-runner).

To raise a ticket, visit the page above, or simply send a plain email to: [~cpradog/zig-test-runner-devel@lists.sr.ht](mailto:~cpradog/zig-test-runner-devel@lists.sr.ht)
(no account required).

## Contributing

Send patches to: [~cpradog/zig-test-runner-devel@lists.sr.ht](mailto:~cpradog/zig-test-runner-devel@lists.sr.ht)

### Git setup

Set up your system once by following the steps Installation and Configuration of [git-send-email.io](https://git-send-email.io/)

Then, run once in this repository:

```shell
git config sendemail.to "~cpradog/zig-test-runner-devel@lists.sr.ht"
```

Then, to send a patch, make your commit, then run:

``` shell
git send-email --base=HEAD~1 --annotate -1 -v1
```

It should then appear on [the mailing list](https://lists.sr.ht/~cpradog/zig-test-runner-devel/patches).
