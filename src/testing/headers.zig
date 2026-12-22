//! Every function the installed upstream headers declare resolves at link: a
//! header whose implementation is not compiled would build for a consumer and
//! fail at their link.
const std = @import("std");
const h = @import("upstream_h");

test "every function the installed headers declare is linked" {
    @setEvalBranchQuota(1_000_000);
    var linked: usize = 0;
    inline for (comptime std.meta.declarations(h)) |declaration| {
        const name = if (@TypeOf(declaration) == [:0]const u8) declaration else declaration.name;
        if (comptime isUpstream(name) and @typeInfo(@TypeOf(@field(h, name))) == .@"fn") {
            const function: *const anyopaque = @ptrCast(&@field(h, name));
            std.mem.doNotOptimizeAway(function);
            linked += 1;
        }
    }
    try std.testing.expect(linked > 600);
}

/// translate-c also gives the C library's own declarations, and FreeType's
/// macros, which are capitals where its functions are `FT_Init_FreeType`.
fn isUpstream(comptime name: []const u8) bool {
    if (std.mem.startsWith(u8, name, "hb_")) return true;
    return std.mem.startsWith(u8, name, "FT_") and std.mem.findAny(u8, name, "abcdefghijklmnopqrstuvwxyz") != null;
}
