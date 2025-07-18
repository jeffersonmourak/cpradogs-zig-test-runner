const std = @import("std");

const Configuration = @This();

allocator: std.mem.Allocator,
filter: ?[]const u8,
fail_first: bool,
executablePath: []const u8,
run: ?[]const u8,

pub fn init(allocator: std.mem.Allocator) !Configuration {
    @disableInstrumentation();

    var args = std.process.args();
    defer args.deinit();

    // first argument is the process path
    var buffer: [std.fs.max_path_bytes]u8 = undefined;
    const exe = if (args.next()) |arg| try std.fs.realpath(arg, &buffer) else unreachable;

    var config: Configuration = .{
        .allocator = allocator,
        .filter = null,
        .fail_first = false,
        .executablePath = try allocator.dupe(u8, exe),
        .run = null,
    };

    config.filter = config.getEnvironment("TEST_FILTER");
    config.fail_first = config.getBoolean("TEST_FAIL_FIRST");

    while (args.next()) |arg| {
        if (std.mem.startsWith(u8, arg, "--run=")) {
            config.run = try allocator.dupe(u8, arg["--run=".len..]);
        }
    }

    return config;
}

pub fn deinit(self: Configuration) void {
    @disableInstrumentation();
    self.allocator.free(self.executablePath);
    if (self.run) |run| self.allocator.free(run);
    if (self.filter) |filter| {
        self.allocator.free(filter);
    }
}

pub fn getEnvironment(self: Configuration, name: []const u8) ?[]const u8 {
    @disableInstrumentation();
    const value = std.process.getEnvVarOwned(self.allocator, name) catch |e| {
        if (e == std.process.GetEnvVarOwnedError.EnvironmentVariableNotFound) {
            return null;
        }

        std.log.warn("failed to get environment variable {s}: {}", .{ name, e });
        return null;
    };
    return value;
}

pub fn getBoolean(self: Configuration, name: []const u8) bool {
    @disableInstrumentation();
    const value = self.getEnvironment(name) orelse return false;
    defer self.allocator.free(value);
    return std.ascii.eqlIgnoreCase(value, "true") or std.mem.eql(u8, value, "1");
}
