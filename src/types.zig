//! The plain-data types. What crosses the C ABI is an alias of its declaration
//! in `c.zig`, which the ABI tests hold to the header.

const c = @import("c.zig");

/// One positioned glyph. Advances and offsets are in pixels at the face's
/// current size, y-up.
///
/// `cluster` is a CODE-UNIT offset into the text that was shaped, in that
/// text's own encoding, not a codepoint index. Several glyphs may share a
/// cluster (one character decomposing) and several characters may share one
/// (a ligature).
///
/// `flags` is a bit mask; read it through `glyphHas`.
pub const Glyph = c.Glyph;

/// One bit of `Glyph.flags`: what shaping learned about the text around a
/// glyph. See `ffi/ztypeset.h` for each flag's full meaning -- and for why ztypeset
/// always produces all three rather than only the one HarfBuzz gives away.
pub const GlyphFlag = c.GlyphFlag;

/// Bytes per pixel in `format`: 1 for `.a8` and `.sdf`, 3 for both LCD
/// formats. The library's own answer rather than a switch here, so a build
/// that names a format this wrapper does not still gets it right.
pub fn bitmapChannels(format: BitmapFormat) u32 {
    return c.ztypesetBitmapFormatChannels(format);
}

/// Whether `glyph` carries `flag`.
///
/// A named predicate rather than an open-coded `& @intFromEnum(...)` at every
/// call site: the mask is the kind of expression that is wrong exactly once
/// and then copied, and a line-breaker that reads the wrong bit produces
/// correct-looking text with the wrong breaks in it.
pub fn glyphHas(glyph: Glyph, flag: GlyphFlag) bool {
    const bit: u32 = @intCast(@backingInt(flag));
    return glyph.flags & bit != 0;
}

/// One OpenType feature setting. `start`/`end` are code-unit offsets into the
/// run; use `0` and `feature_global` for the whole run.
pub const Feature = c.Feature;

/// Which encoding a piece of text is in. Zig callers never pass this: it is
/// read off the element type of the slice they hand over. It is here because
/// a `Paragraph` reports the one it was built with.
pub const Encoding = c.Encoding;

/// Text in the code units of its encoding.
pub const Text = union(Encoding) {
    utf8: []const u8,
    utf16: []const u16,
    utf32: []const u32,
};

pub const feature_global: u32 = 0xFFFF_FFFF;

/// Ink bounds plus the pen movement. `x_advance` is the sum of the glyph
/// advances, which is not the same as the ink width.
pub const Extents = c.Extents;

/// Face-wide metrics at the current pixel size. `descender` is NEGATIVE, which
/// is FreeType's convention and is kept rather than flipped.
pub const FaceMetrics = c.FaceMetrics;

/// A rasterised glyph. `pixels` borrows the face's glyph slot and is valid
/// only until the next render or shape on that face.
///
/// `format` says how to read those pixels and is set even when there are
/// none, so it never has to be inferred from the `RenderMode` that was asked
/// for.
pub const GlyphBitmap = c.GlyphBitmap;

/// How to read a `GlyphBitmap`'s bytes. Deliberately not `RenderMode`: what
/// was requested and what came back are two facts, and one day they may
/// differ.
pub const BitmapFormat = c.BitmapFormat;

/// One OpenType metric, named by its own four-character tag.
///
/// These are HarfBuzz's `hb_ot_metrics_tag_t` values unchanged, so a reader
/// who knows that enum already knows this one, and `ffi/ztypeset_abi.c` asserts
/// each against its `HB_OT_METRICS_TAG_` counterpart. See `Face.metric` for
/// what a metric is worth and where it differs from `FaceMetrics`.
pub const Metric = c.Metric;

/// Callbacks for `Face.decomposeOutline`: one per outline command, points in
/// 26.6 fixed point, plus a `user` pointer passed back unmodified.
pub const OutlineFuncs = c.OutlineFuncs;

/// Which boundaries a `Paragraph` finds.
pub const Segmentation = packed struct(u3) {
    /// Where a line may or must break (UAX #14).
    lines: bool = false,
    /// What a caret moves by (UAX #29).
    graphemes: bool = false,
    /// What a double click selects (UAX #29).
    words: bool = false,

    pub const all: Segmentation = .{ .lines = true, .graphemes = true, .words = true };
    pub const none: Segmentation = .{};
};

/// What there is after a code unit: no boundary, one, or for a line one that
/// must be taken.
pub const Break = enum(u8) { none, allowed, mandatory };

pub const Charmap = c.Charmap;

/// A 2x2 linear map, y up: x' = xx*x + xy*y, y' = yx*x + yy*y. See
/// `Face.setTransform`. The three builders below are free functions rather
/// than methods because this IS the C struct -- one home, not a Zig copy of
/// it that could drift.
pub const Matrix = c.Matrix;

pub const matrix_identity: Matrix = .{ .xx = 1, .xy = 0, .yx = 0, .yy = 1 };

/// A rotation by `radians`, counter-clockwise with y up.
pub fn rotation(radians: f32) Matrix {
    const cos = @cos(radians);
    const sin = @sin(radians);
    return .{ .xx = cos, .xy = -sin, .yx = sin, .yy = cos };
}

/// A scale, which is also how a mirror is written: a negative factor.
pub fn scaling(x: f32, y: f32) Matrix {
    return .{ .xx = x, .xy = 0, .yx = 0, .yy = y };
}

/// A horizontal shear by `tangent` -- the same shape synthetic oblique
/// applies, written out here because a caller composing a transform of their
/// own needs it in the same form as the rest.
pub fn shear(tangent: f32) Matrix {
    return .{ .xx = 1, .xy = tangent, .yx = 0, .yy = 1 };
}
/// How the two ends of an open path are finished, how two segments meet at a
/// corner, and which of the shapes a pen traced round a glyph is kept. See
/// `Face.setStroke`.
pub const LineCap = c.LineCap;
pub const LineJoin = c.LineJoin;
pub const StrokeStyle = c.StrokeStyle;

/// A pen traced round every glyph a face draws. `radius` is HALF the pen's
/// width, in PIXELS at the face's current size -- unlike synthetic bold's
/// fraction of the em, and `ffi/ztypeset.h` has why. A zero radius is no stroke,
/// and `stroke_none` is the value a face is created with.
pub const Stroke = c.Stroke;

pub const stroke_none: Stroke = .{
    .radius = 0,
    .miter_limit = 0,
    .cap = .butt,
    .join = .round,
    .style = .band,
};

/// The pen a game UI draws outlined text with: a round join and cap, which
/// cannot spike at any angle, and the glyph GROWN by the radius so it can be
/// drawn in the outline's colour with the unstroked glyph over it. `radius`
/// is in pixels. Use `.band` instead for a hollow letter in one pass.
pub fn outline(radius: f32) Stroke {
    return .{
        .radius = radius,
        .miter_limit = 0,
        .cap = .round,
        .join = .round,
        .style = .grown,
    };
}

/// A maximal span of one embedding level. The level is odd for right to left.
pub const VisualRun = struct {
    offset: u32,
    length: u32,
    level: u8,
};

/// A maximal span of one script, in logical order. `script` is an ISO 15924
/// tag, ready to hand to `ShapeParams.script`.
pub const ScriptRun = struct {
    offset: u32,
    length: u32,
    script: u32,
};

/// A span ready to shape: one direction and one script. `Shaper.shapeRun`
/// takes it.
pub const ShapingRun = struct {
    offset: u32,
    length: u32,
    script: u32,
    level: u8,
};

/// One variable axis, in design units -- the numbers the font's `fvar` table
/// itself names, not the normalised -1..1 the OpenType internals work in.
pub const VariationAxis = c.VariationAxis;

/// One axis set to one value, for `Font.setVariations`.
pub const Variation = c.Variation;

pub const Direction = c.Direction;
pub const ClusterLevel = c.ClusterLevel;

/// A paragraph's base direction. `.auto` takes it from the text's first strong
/// character.
pub const BaseDirection = enum { auto, ltr, rtl };

pub const RenderMode = c.RenderMode;
pub const Hinting = c.Hinting;

/// Packs four characters into an OpenType tag, big-endian as the specs write
/// them: `tag("liga")`, `tag("Arab")`.
///
/// Neither `comptime` nor sentinel-terminated: script tags are routinely
/// carried at runtime, and a `*const [4:0]u8` would accept only a string
/// literal -- `tag(&some_runtime_array)` would not compile, which is exactly
/// the case this is meant to serve.
pub fn tag(name: *const [4]u8) u32 {
    return (@as(u32, name[0]) << 24) | (@as(u32, name[1]) << 16) |
        (@as(u32, name[2]) << 8) | @as(u32, name[3]);
}

test "tag packs big-endian, from a literal or a runtime array" {
    const std = @import("std");
    try std.testing.expectEqual(@as(u32, 0x6C696761), tag("liga"));
    try std.testing.expectEqual(@as(u32, 0x41726162), tag("Arab"));

    var runtime: [4]u8 = .{ 'A', 'r', 'a', 'b' };
    try std.testing.expectEqual(@as(u32, 0x41726162), tag(&runtime));
}
