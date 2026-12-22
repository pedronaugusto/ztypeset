//! The suite's entry: the package's own tests and the suites under
//! `src/testing/`.

test {
    _ = @import("ztypeset.zig");
    _ = @import("memory.zig");
    _ = @import("script.zig");
    _ = @import("source.zig");
    _ = @import("text.zig");
    _ = @import("types.zig");
    _ = @import("testing/abi.zig");
    _ = @import("testing/faults.zig");
    _ = @import("testing/fuzz.zig");
    _ = @import("testing/headers.zig");
    _ = @import("testing/integration.zig");
    _ = @import("testing/layout.zig");
    _ = @import("testing/reflect.zig");
}
