//! Production source layers, lowest first. Every production source has one
//! place; test code is in no layer.
const gantry = @import("gantry");

pub const layers: []const gantry.rules.Layer = &.{
    .{ .name = "externs", .patterns = &.{"src/c.zig"} },
    .{ .name = "vocabulary", .patterns = &.{ "src/error.zig", "src/pins.zig", "src/span.zig", "src/types.zig" } },
    .{ .name = "text", .patterns = &.{ "src/script.zig", "src/source.zig", "src/text.zig" } },
    .{ .name = "allocator bridge", .patterns = &.{"src/memory.zig"} },
    .{ .name = "fonts and paragraphs", .patterns = &.{ "src/face.zig", "src/paragraph.zig" } },
    .{ .name = "shaping", .patterns = &.{"src/shaper.zig"} },
    .{ .name = "package", .patterns = &.{"src/ztypeset.zig"} },
};

pub const entries: []const []const u8 = &.{"src/ztypeset.zig"};

pub const modules: []const gantry.NamedModule = &.{};

pub const references: []const gantry.rules.ReferenceRule = &.{
    .{ .name = "named dependencies", .unresolved_only = true, .except_targets = &.{
        "aegis",
        "builtin",
        "fonts",
        "shakedown",
        "std",
        "upstream_h",
        "xenoglyph",
        "ztypeset_h",
    } },
    .{ .name = "source siblings", .suffix = ".zig", .relative = true, .except_targets = &.{"src/**"} },
};

pub const required = [_][]const u8{
    "src/c.zig",
    "src/ztypeset.zig",
    "src/tests.zig",
};

/// The C boundary is declared in one file, which the ABI check reads, and the
/// translated headers are read only by the checks.
pub const owned: []const gantry.rules.TokenRule = &.{
    .{ .name = "the translated headers", .kind = .string, .tokens = &.{ "ztypeset_h", "upstream_h" }, .owners = &.{ "src/testing/abi.zig", "src/testing/headers.zig", "build.zig", "ci/layers.zig" } },
};
