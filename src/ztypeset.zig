//! ztypeset -- text shaping and glyph rasterisation for Zig.
//!
//! Four vendored upstreams behind one package: FreeType rasterises, HarfBuzz
//! shapes, SheenBidi orders, libunibreak segments. ztypeset owns no atlas, no layout, no line breaking
//! and no rich text -- a host owns those, and keeping them out is what makes
//! this reusable.

const std = @import("std");

pub const c = @import("c.zig");

const error_mod = @import("error.zig");
const types_mod = @import("types.zig");
const memory_mod = @import("memory.zig");
const face_mod = @import("face.zig");
const shaper_mod = @import("shaper.zig");
const bidi_mod = @import("bidi.zig");

/// The vendored upstreams, pinned. One home; see src/pins.zig.
pub const pins = @import("pins.zig");

//=============================================================================
// Public surface
//=============================================================================

pub const Error = error_mod.Error;
pub const resultName = error_mod.name;
pub const lastErrorDetail = error_mod.lastDetail;

/// Populates the process-global caches the upstreams never free before exit,
/// so a tracking allocator installed afterwards sees a balanced heap.
///
/// `setAllocator` calls this before it installs anything, so a host never has
/// to know to. Two caches are out of its reach because both need a real face:
/// shape one throwaway run before installing if you audit and use either. See
/// `ffi/ztypeset.h` and UPSTREAM.md for what they are.
pub fn warmup() void {
    c.ztypesetWarmup();
}

pub const setAllocator = memory_mod.setAllocator;
pub const resetAllocator = memory_mod.resetAllocator;

/// FreeType's own character-map encodings, as four-character tags; see
/// `Font.selectCharmapEncoding`.
pub const charmap_none = c.charmap_none;
pub const charmap_ms_symbol = c.charmap_ms_symbol;
pub const charmap_unicode = c.charmap_unicode;
pub const charmap_sjis = c.charmap_sjis;
pub const charmap_prc = c.charmap_prc;
pub const charmap_big5 = c.charmap_big5;
pub const charmap_wansung = c.charmap_wansung;
pub const charmap_johab = c.charmap_johab;
pub const charmap_adobe_standard = c.charmap_adobe_standard;
pub const charmap_adobe_expert = c.charmap_adobe_expert;
pub const charmap_adobe_custom = c.charmap_adobe_custom;
pub const charmap_adobe_latin_1 = c.charmap_adobe_latin_1;
pub const charmap_old_latin_2 = c.charmap_old_latin_2;
pub const charmap_apple_roman = c.charmap_apple_roman;

/// FreeType's and HarfBuzz's own reference synthetic styles, as fractions of
/// the em; see `Face.setSyntheticBold`.
pub const synthetic_bold_default = c.synthetic_bold_default;
pub const synthetic_oblique_default = c.synthetic_oblique_default;

pub const Charmap = types_mod.Charmap;
pub const Matrix = types_mod.Matrix;
pub const matrix_identity = types_mod.matrix_identity;
pub const rotation = types_mod.rotation;
pub const scaling = types_mod.scaling;
pub const shear = types_mod.shear;
pub const LineCap = types_mod.LineCap;
pub const LineJoin = types_mod.LineJoin;
pub const StrokeStyle = types_mod.StrokeStyle;
pub const Stroke = types_mod.Stroke;
pub const stroke_none = types_mod.stroke_none;
pub const outline = types_mod.outline;
pub const Glyph = types_mod.Glyph;
pub const GlyphFlag = types_mod.GlyphFlag;
pub const glyphHas = types_mod.glyphHas;
pub const bitmapChannels = types_mod.bitmapChannels;
pub const Segmentation = types_mod.Segmentation;
pub const segmentation = types_mod.segmentation;
pub const segmentationHas = types_mod.segmentationHas;
pub const Feature = types_mod.Feature;
pub const feature_global = types_mod.feature_global;
pub const Extents = types_mod.Extents;
pub const FaceMetrics = types_mod.FaceMetrics;
pub const GlyphBitmap = types_mod.GlyphBitmap;
pub const BitmapFormat = types_mod.BitmapFormat;
pub const OutlineFuncs = types_mod.OutlineFuncs;
pub const Metric = types_mod.Metric;
pub const VariationAxis = types_mod.VariationAxis;
pub const Variation = types_mod.Variation;
pub const VisualRun = types_mod.VisualRun;
pub const ScriptRun = types_mod.ScriptRun;
pub const Direction = types_mod.Direction;
pub const ClusterLevel = types_mod.ClusterLevel;
pub const BaseDirection = types_mod.BaseDirection;
pub const Encoding = types_mod.Encoding;
pub const RenderMode = types_mod.RenderMode;
pub const Hinting = types_mod.Hinting;
pub const tag = types_mod.tag;

pub const Library = face_mod.Library;
pub const Font = face_mod.Font;
pub const Face = face_mod.Face;
pub const bitmapRows = face_mod.bitmapRows;

pub const Shaper = shaper_mod.Shaper;
pub const ShapeParams = shaper_mod.Params;

pub const Paragraph = bidi_mod.Paragraph;
pub const Line = bidi_mod.Line;
pub const Break = types_mod.Break;
pub const ShapingRun = types_mod.ShapingRun;
pub const runDirection = bidi_mod.runDirection;

//=============================================================================
// Versions
//=============================================================================

pub const Version = struct {
    major: u8,
    minor: u8,
    patch: u8,

    fn unpack(packed_value: u32) Version {
        return .{
            .major = @truncate(packed_value >> 16),
            .minor = @truncate(packed_value >> 8),
            .patch = @truncate(packed_value),
        };
    }

    pub fn format(self: Version, writer: *std.Io.Writer) std.Io.Writer.Error!void {
        try writer.print("{d}.{d}.{d}", .{ self.major, self.minor, self.patch });
    }
};

/// Version of these bindings.
pub fn version() Version {
    return Version.unpack(c.ztypesetVersion());
}

/// Versions of the vendored upstreams, as compiled in -- not as UPSTREAM.md
/// claims.
pub fn freetypeVersion() Version {
    return Version.unpack(c.ztypesetFreetypeVersion());
}

pub fn harfbuzzVersion() Version {
    return Version.unpack(c.ztypesetHarfbuzzVersion());
}

pub fn sheenbidiVersion() Version {
    return Version.unpack(c.ztypesetSheenbidiVersion());
}

/// Version of the vendored libunibreak, which supplies UAX #14 and #29.
pub fn unibreakVersion() Version {
    return Version.unpack(c.ztypesetUnibreakVersion());
}
