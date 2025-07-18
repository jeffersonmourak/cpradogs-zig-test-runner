const std = @import("std");

durationNs: i128,

state: enum {
    skipped,
    passed,
    failed,
},
