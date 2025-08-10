const std = @import("std");
const Configuration = @import("configuration.zig");

pub const Debugger = @import("debugger.zig");
pub const Seer = @import("debuggers/seer.zig");
pub const Gdb = @import("debuggers/gdb.zig");
pub const Lldb = @import("debuggers/lldb.zig");

pub const DebuggerType = enum {
    none,
    seer,
    gdb,
    lldb,
};

pub fn createDebugger(allocator: std.mem.Allocator, config: Configuration, debuggerType: DebuggerType) !?*Debugger {
    @disableInstrumentation();
    switch (debuggerType) {
        .none => return null,
        .seer => {
            const seer = try Seer.init(allocator, config);
            return &seer.debugger;
        },
        .gdb => {
            const gdb = try Gdb.init(allocator, config);
            return &gdb.debugger;
        },
        .lldb => {
            const lldb = try Lldb.init(allocator, config);
            return &lldb.debugger;
        },
    }
}
