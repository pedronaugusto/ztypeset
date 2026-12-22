//! Hand-written declarations mirroring `ffi/ztypeset.h`.
//!
//! Written by hand rather than produced by `@cImport` so the package stays
//! translate-c-free and every type is exactly the shape the rest of the
//! wrapper wants -- a `@cImport` of these headers would also leak translate-c
//! types into ztypeset's public API and make every target depend on translate-c
//! behaving.
//!
//! The cost of hand-writing is drift: nothing in either compiler checks that
//! this file still agrees with the header. Three things close that gap, and it
//! takes all three -- naming only the middle one, as this comment used to,
//! describes a check over struct layouts as though it covered the surface:
//!
//!   * `src/abi_check.zig` pairs every public declaration here with the one a
//!     `@cImport` of ztypeset.h produces, by naming convention, and sweeps in
//!     both directions -- so a declaration on either side alone fails.
//!   * `ztypesetAbiLayout` reports the size, alignment and field offsets the C
//!     compiler chose, each checked against what this file computes, and each
//!     expectation derived from the field's own name rather than from a list.
//!   * `ztypesetAbiProbe` writes a distinct marker into every field of every
//!     shared struct. It is the only one of the three that can see two
//!     same-typed fields transposed, which changes no size, no alignment and
//!     no offset.
//!
//! All three run as tests in `src/ztypeset.zig`, and a field that moves on either
//! side fails loudly instead of corrupting memory quietly.

//=============================================================================
// Results
//=============================================================================

/// Non-exhaustive on purpose. ztypeset ships a `-Dshared=true` mode and the
/// header warns about header/library skew, so a newer library really can
/// return a code this build has never heard of. A closed enum would make that
/// `panic: invalid enum value` in a safe build and undefined behaviour in a
/// fast one; the `_` turns it into an error the caller can handle.
pub const Result = enum(c_int) {
    ok = 0,
    out_of_memory = 1,
    invalid_argument = 2,
    invalid_text = 3,
    bad_font = 4,
    unsupported = 5,
    glyph_not_found = 6,
    render_failed = 7,
    shape_failed = 8,
    bidi_failed = 9,
    buffer_too_small = 10,
    _,
};

/// Which encoding a caller's text is in, and therefore what every offset and
/// length beside it counts. See the "Text" section of `ffi/ztypeset.h`.
/// One segmentation pass of `ztypesetParagraphCreate`'s `segmentation` mask.
/// Singular for the same reason as `GlyphFlag`: the parameter holds any OR of
/// these, not one of them.
pub const Segmentation = enum(c_int) {
    none = 0x0,
    lines = 0x1,
    graphemes = 0x2,
    words = 0x4,
    /// The OR of every pass above.
    all = 0x7,
};

pub const Encoding = enum(c_int) {
    utf8 = 0,
    utf16 = 1,
    utf32 = 2,
};

//=============================================================================
// Plain data
//=============================================================================

pub const Allocator = extern struct {
    allocate: ?*const fn (
        user: ?*anyopaque,
        size: usize,
        alignment: usize,
    ) callconv(.c) ?*anyopaque,
    reallocate: ?*const fn (
        user: ?*anyopaque,
        block: ?*anyopaque,
        old_size: usize,
        new_size: usize,
        alignment: usize,
    ) callconv(.c) ?*anyopaque,
    deallocate: ?*const fn (
        user: ?*anyopaque,
        block: ?*anyopaque,
        size: usize,
        alignment: usize,
    ) callconv(.c) void,
    user: ?*anyopaque,
};

pub const Direction = enum(c_int) {
    auto = 0,
    ltr = 1,
    rtl = 2,
    ttb = 3,
    btt = 4,
};

/// The values a break entry holds. Byte-sized, because they live in an array
/// of one byte per text byte; `types.Break` is the enum a caller reads them
/// through. Declared here so the ABI cross-check pairs each with its macro.
/// FreeType's own FT_Encoding values, as four-character tags; see
/// `ffi/ztypeset.h`. The one home for each is the header -- these are compared
/// against it, name by name, by `src/abi_check.zig`.
pub const charmap_none: u32 = 0x00000000;
pub const charmap_ms_symbol: u32 = 0x73796D62;
pub const charmap_unicode: u32 = 0x756E6963;
pub const charmap_sjis: u32 = 0x736A6973;
pub const charmap_prc: u32 = 0x67622020;
pub const charmap_big5: u32 = 0x62696735;
pub const charmap_wansung: u32 = 0x77616E73;
pub const charmap_johab: u32 = 0x6A6F6861;
pub const charmap_adobe_standard: u32 = 0x41444F42;
pub const charmap_adobe_expert: u32 = 0x41444245;
pub const charmap_adobe_custom: u32 = 0x41444243;
pub const charmap_adobe_latin_1: u32 = 0x6C617431;
pub const charmap_old_latin_2: u32 = 0x6C617432;
pub const charmap_apple_roman: u32 = 0x61726D6E;
pub const charmap_index_none: u32 = 0xFFFFFFFF;

/// FreeType's and HarfBuzz's own reference synthetic styles; see
/// `ffi/ztypeset.h`. Fractions of the em, not pixels.
pub const synthetic_bold_default: f32 = 0.041656494;
pub const synthetic_oblique_default: f32 = 0.212554932;

pub const break_none: u8 = 0;
pub const break_allowed: u8 = 1;
pub const break_mandatory: u8 = 2;

pub const ClusterLevel = enum(c_int) {
    monotone_graphemes = 0,
    monotone_characters = 1,
    characters = 2,
    graphemes = 3,
};

pub const BaseDirection = enum(c_int) {
    auto = 0,
    ltr = 1,
    rtl = 2,
};

pub const RenderMode = enum(c_int) {
    a8 = 0,
    sdf = 1,
    lcd = 2,
    lcd_v = 3,
};

/// How the bytes of a `GlyphBitmap` are to be read. Separate from
/// `RenderMode`: one is what was asked for, the other is what came back.
pub const BitmapFormat = enum(c_int) {
    a8 = 0,
    sdf = 1,
    lcd = 2,
    lcd_v = 3,
};

/// One bit of `Glyph.flags`. Singular for the same reason as `ZtypesetGlyphFlag`
/// in the header: the field holds any OR of these, not one of them.
pub const GlyphFlag = enum(c_int) {
    unsafe_to_break = 0x1,
    unsafe_to_concat = 0x2,
    safe_to_insert_tatweel = 0x4,
    /// The OR of every flag above, for masking away bits a newer library may
    /// set that this build has no name for.
    defined = 0x7,
};

pub const Hinting = enum(c_int) {
    normal = 0,
    light = 1,
    none = 2,
};

/// One OpenType metric, named by its own four-character tag.
///
/// The values are HarfBuzz's `hb_ot_metrics_tag_t` values unchanged, which is
/// what lets `ztypesetFaceMetric` pass one straight through; `ffi/ztypeset_abi.c`
/// asserts each against its `HB_OT_METRICS_TAG_` counterpart, so the two
/// cannot drift apart.
pub const Metric = enum(c_int) {
    horizontal_ascender = 0x68617363, // 'hasc'
    horizontal_descender = 0x68647363, // 'hdsc'
    horizontal_line_gap = 0x686C6770, // 'hlgp'
    horizontal_clipping_ascent = 0x68636C61, // 'hcla'
    horizontal_clipping_descent = 0x68636C64, // 'hcld'
    vertical_ascender = 0x76617363, // 'vasc'
    vertical_descender = 0x76647363, // 'vdsc'
    vertical_line_gap = 0x766C6770, // 'vlgp'
    horizontal_caret_rise = 0x68637273, // 'hcrs'
    horizontal_caret_run = 0x6863726E, // 'hcrn'
    horizontal_caret_offset = 0x68636F66, // 'hcof'
    vertical_caret_rise = 0x76637273, // 'vcrs'
    vertical_caret_run = 0x7663726E, // 'vcrn'
    vertical_caret_offset = 0x76636F66, // 'vcof'
    x_height = 0x78686774, // 'xhgt'
    cap_height = 0x63706874, // 'cpht'
    subscript_em_x_size = 0x73627873, // 'sbxs'
    subscript_em_y_size = 0x73627973, // 'sbys'
    subscript_em_x_offset = 0x7362786F, // 'sbxo'
    subscript_em_y_offset = 0x7362796F, // 'sbyo'
    superscript_em_x_size = 0x73707873, // 'spxs'
    superscript_em_y_size = 0x73707973, // 'spys'
    superscript_em_x_offset = 0x7370786F, // 'spxo'
    superscript_em_y_offset = 0x7370796F, // 'spyo'
    strikeout_size = 0x73747273, // 'strs'
    strikeout_offset = 0x7374726F, // 'stro'
    underline_size = 0x756E6473, // 'unds'
    underline_offset = 0x756E646F, // 'undo'
};

pub const Feature = extern struct {
    tag: u32,
    value: u32,
    start: u32,
    end: u32,
};

pub const ShapeParams = extern struct {
    direction: Direction,
    script: u32,
    language: ?[*:0]const u8,
    features: ?[*]const Feature,
    feature_count: usize,
    cluster_level: ClusterLevel,
    use_freetype_metrics: c_int,
};

pub const Glyph = extern struct {
    glyph_id: u32,
    cluster: u32,
    flags: u32,
    x_advance: f32,
    y_advance: f32,
    x_offset: f32,
    y_offset: f32,
};

pub const FaceMetrics = extern struct {
    ascender: f32,
    descender: f32,
    line_height: f32,
    max_advance: f32,
    underline_position: f32,
    underline_thickness: f32,
    units_per_em: u32,
    num_glyphs: u32,
    pixel_size: f32,
    vert_ascender: f32,
    vert_descender: f32,
    vert_line_height: f32,
    vert_max_advance: f32,
    has_vertical_metrics: u32,
};

pub const Extents = extern struct {
    x_min: f32,
    y_min: f32,
    x_max: f32,
    y_max: f32,
    x_advance: f32,
    y_advance: f32,
};

pub const Charmap = extern struct {
    platform_id: u16,
    // glint-ignore: P008 -- the header's layout; both are only reported, and no call takes either
    encoding_id: u16,
    encoding: u32,
};

pub const Matrix = extern struct {
    xx: f32,
    xy: f32,
    yx: f32,
    yy: f32,
};

pub const LineCap = enum(c_int) {
    butt = 0,
    round = 1,
    square = 2,
};

pub const LineJoin = enum(c_int) {
    round = 0,
    bevel = 1,
    miter = 2,
    miter_fixed = 3,
};

pub const StrokeStyle = enum(c_int) {
    band = 0,
    grown = 1,
    shrunk = 2,
};

pub const Stroke = extern struct {
    radius: f32,
    miter_limit: f32,
    cap: LineCap,
    join: LineJoin,
    style: StrokeStyle,
};

pub const VisualRun = extern struct {
    offset: u32,
    length: u32,
    level: u8,
};

pub const ScriptRun = extern struct {
    offset: u32,
    length: u32,
    script: u32,
};

pub const ShapingRun = extern struct {
    offset: u32,
    length: u32,
    script: u32,
    level: u8,
};

pub const VariationAxis = extern struct {
    tag: u32,
    min_value: f32,
    default_value: f32,
    max_value: f32,
};

pub const Variation = extern struct {
    tag: u32,
    value: f32,
};

pub const GlyphBitmap = extern struct {
    pixels: ?[*]const u8,
    format: BitmapFormat,
    width: u32,
    height: u32,
    pitch: i32,
    left: i32,
    top: i32,
    x_advance: f32,
};

/// Mirrors `ZtypesetOutlineFuncs`: one callback per outline command, called
/// synchronously from `ztypesetFaceDecomposeOutline`, plus an opaque `user`
/// pointer passed back unmodified -- the same shape as `Allocator`.
pub const OutlineFuncs = extern struct {
    move_to: ?*const fn (user: ?*anyopaque, x: i32, y: i32) callconv(.c) Result,
    line_to: ?*const fn (user: ?*anyopaque, x: i32, y: i32) callconv(.c) Result,
    conic_to: ?*const fn (
        user: ?*anyopaque,
        control_x: i32,
        control_y: i32,
        x: i32,
        y: i32,
    ) callconv(.c) Result,
    cubic_to: ?*const fn (
        user: ?*anyopaque,
        control1_x: i32,
        control1_y: i32,
        control2_x: i32,
        control2_y: i32,
        x: i32,
        y: i32,
    ) callconv(.c) Result,
    close: ?*const fn (user: ?*anyopaque) callconv(.c) Result,
    user: ?*anyopaque,
};

pub const AbiLayout = extern struct {
    layout_size: u32,

    allocator_size: u32,
    allocator_align: u32,
    allocator_offset_allocate: u32,
    allocator_offset_reallocate: u32,
    allocator_offset_deallocate: u32,
    allocator_offset_user: u32,

    glyph_size: u32,
    glyph_align: u32,
    glyph_offset_glyph_id: u32,
    glyph_offset_cluster: u32,
    glyph_offset_x_advance: u32,
    glyph_offset_y_advance: u32,
    glyph_offset_x_offset: u32,
    glyph_offset_y_offset: u32,
    glyph_offset_flags: u32,

    feature_size: u32,
    feature_align: u32,
    shape_params_size: u32,
    shape_params_align: u32,
    shape_params_offset_language: u32,
    shape_params_offset_features: u32,
    shape_params_offset_feature_count: u32,

    face_metrics_size: u32,
    face_metrics_align: u32,
    extents_size: u32,
    extents_align: u32,

    charmap_size: u32,
    charmap_align: u32,
    matrix_size: u32,
    matrix_align: u32,
    stroke_size: u32,
    stroke_align: u32,
    visual_run_size: u32,
    visual_run_align: u32,
    script_run_size: u32,
    script_run_align: u32,

    glyph_bitmap_size: u32,
    glyph_bitmap_align: u32,
    glyph_bitmap_offset_pixels: u32,
    glyph_bitmap_offset_format: u32,
    glyph_bitmap_offset_pitch: u32,
    glyph_bitmap_offset_x_advance: u32,

    result_count: u32,

    result_size: u32,
    result_last: u32,
    direction_size: u32,
    direction_last: u32,
    cluster_level_size: u32,
    cluster_level_last: u32,
    base_direction_size: u32,
    base_direction_last: u32,
    render_mode_size: u32,
    render_mode_last: u32,
    hinting_size: u32,
    hinting_last: u32,
    bitmap_format_size: u32,
    bitmap_format_last: u32,
    line_cap_size: u32,
    line_cap_last: u32,
    line_join_size: u32,
    line_join_last: u32,
    stroke_style_size: u32,
    stroke_style_last: u32,
    encoding_size: u32,
    encoding_last: u32,
    segmentation_size: u32,
    segmentation_last: u32,
    glyph_flag_size: u32,
    glyph_flag_last: u32,
    metric_size: u32,
    metric_count: u32,
};

pub const AbiProbe = extern struct {
    allocator: Allocator,
    feature: Feature,
    shape_params: ShapeParams,
    glyph: Glyph,
    face_metrics: FaceMetrics,
    extents: Extents,
    visual_run: VisualRun,
    script_run: ScriptRun,
    shaping_run: ShapingRun,
    glyph_bitmap: GlyphBitmap,
    charmap: Charmap,
    variation_axis: VariationAxis,
    variation: Variation,
    matrix: Matrix,
    stroke: Stroke,
    outline_funcs: OutlineFuncs,
};

//=============================================================================
// Opaque handles
//=============================================================================

pub const Library = opaque {};
pub const Font = opaque {};
pub const Face = opaque {};
pub const Shaper = opaque {};
pub const Paragraph = opaque {};
pub const Line = opaque {};

//=============================================================================
// Entry points
//=============================================================================

pub extern fn ztypesetVersion() u32;
pub extern fn ztypesetFreetypeVersion() u32;
pub extern fn ztypesetHarfbuzzVersion() u32;
pub extern fn ztypesetSheenbidiVersion() u32;
pub extern fn ztypesetUnibreakVersion() u32;
pub extern fn ztypesetResultName(result: Result) [*:0]const u8;
pub extern fn ztypesetLastErrorDetail() [*:0]const u8;
pub extern fn ztypesetSetAllocator(alloc: ?*const Allocator) Result;
pub extern fn ztypesetWarmup() void;
pub extern fn ztypesetAbiLayout(out: *AbiLayout) void;
pub extern fn ztypesetAbiProbe(out: *AbiProbe) void;

pub extern fn ztypesetLibraryCreate(out: **Library) Result;
pub extern fn ztypesetLibraryDestroy(library: ?*Library) void;
pub extern fn ztypesetLibrarySetSdfSpread(library: *Library, spread: u32) Result;
pub extern fn ztypesetLibraryCountFaces(library: *Library, data: [*]const u8, size: usize, out: *u32) Result;

pub extern fn ztypesetFontCreateFromMemory(
    library: *Library,
    data: [*]const u8,
    size: usize,
    face_index: u32,
    out: **Font,
) Result;
pub extern fn ztypesetFontDestroy(font: ?*Font) void;
pub extern fn ztypesetFontFamilyName(font: *const Font) [*:0]const u8;
pub extern fn ztypesetFontStyleName(font: *const Font) [*:0]const u8;
pub extern fn ztypesetFontGlyphIndex(font: *const Font, codepoint: u32) u32;
pub extern fn ztypesetFontVariantGlyphIndex(
    font: *const Font,
    codepoint: u32,
    variation_selector: u32,
) u32;
pub extern fn ztypesetFontCharmapCount(font: *const Font) u32;
pub extern fn ztypesetFontCharmap(font: *const Font, index: u32, out: *Charmap) Result;
pub extern fn ztypesetFontActiveCharmap(font: *const Font) u32;
pub extern fn ztypesetFontSelectCharmap(font: *Font, index: u32) Result;
pub extern fn ztypesetFontSelectCharmapEncoding(font: *Font, encoding: u32) Result;
pub extern fn ztypesetFontGlyphCount(font: *const Font) u32;
pub extern fn ztypesetFontUnitsPerEm(font: *const Font) u32;
pub extern fn ztypesetFontCoveredPrefix(
    font: *const Font,
    text: ?*const anyopaque,
    length: usize,
    encoding: Encoding,
    out: *usize,
) Result;
pub extern fn ztypesetFontAxisCount(font: *const Font) u32;
pub extern fn ztypesetFontAxis(font: *const Font, index: u32, out: *VariationAxis) Result;
pub extern fn ztypesetFontSetVariations(
    font: *Font,
    values: ?[*]const Variation,
    count: usize,
) Result;
pub extern fn ztypesetFontVariation(font: *const Font, index: u32, out: *f32) Result;
pub extern fn ztypesetFontNamedInstanceCount(font: *const Font) u32;
pub extern fn ztypesetFontNamedInstanceCoords(
    font: *const Font,
    index: u32,
    values: ?[*]f32,
    count: *usize,
) Result;
pub extern fn ztypesetFontNamedInstanceName(
    font: *const Font,
    index: u32,
    buffer: ?[*]u8,
    size: *usize,
) Result;
pub extern fn ztypesetFontSetNamedInstance(font: *Font, index: u32) Result;

pub extern fn ztypesetFaceCreate(
    font: *Font,
    width: f32,
    height: f32,
    out: **Face,
) Result;
pub extern fn ztypesetFaceDestroy(face: ?*Face) void;
pub extern fn ztypesetFaceFont(face: *const Face) ?*Font;
pub extern fn ztypesetFaceSetPixelSize(face: *Face, width: f32, height: f32) Result;
pub extern fn ztypesetFaceMetrics(face: *const Face, out: *FaceMetrics) Result;
pub extern fn ztypesetFaceMetric(
    face: *const Face,
    metric: Metric,
    out: *f32,
) Result;
pub extern fn ztypesetFaceMetricWithFallback(
    face: *const Face,
    metric: Metric,
    out: *f32,
) Result;
pub extern fn ztypesetBitmapFormatChannels(format: BitmapFormat) u32;
pub extern fn ztypesetFaceSetTransform(face: *Face, matrix: ?*const Matrix) Result;
pub extern fn ztypesetFaceTransform(face: *const Face, out: *Matrix) Result;
pub extern fn ztypesetFaceSetStroke(face: *Face, stroke: ?*const Stroke) Result;
pub extern fn ztypesetFaceStroke(face: *const Face, out: *Stroke) Result;
pub extern fn ztypesetFaceSetSyntheticBold(face: *Face, strength: f32) Result;
pub extern fn ztypesetFaceSetSyntheticOblique(face: *Face, slant: f32) Result;
pub extern fn ztypesetFaceRenderGlyph(
    face: *Face,
    glyph_id: u32,
    mode: RenderMode,
    hinting: Hinting,
    offset_x: i32,
    offset_y: i32,
    out: *GlyphBitmap,
) Result;
pub extern fn ztypesetFaceGlyphExtents(
    face: *Face,
    glyph_id: u32,
    hinting: Hinting,
    out: *Extents,
) Result;
pub extern fn ztypesetFaceDecomposeOutline(
    face: *Face,
    glyph_id: u32,
    hinting: Hinting,
    funcs: *const OutlineFuncs,
) Result;

pub extern fn ztypesetShaperCreate(out: **Shaper) Result;
pub extern fn ztypesetShaperDestroy(shaper: ?*Shaper) void;
pub extern fn ztypesetShaperShape(
    shaper: *Shaper,
    face: *Face,
    text: ?*const anyopaque,
    length: usize,
    encoding: Encoding,
    run_offset: usize,
    run_length: usize,
    params: *const ShapeParams,
) Result;
pub extern fn ztypesetShaperShapeRun(
    shaper: *Shaper,
    face: *Face,
    paragraph: *const Paragraph,
    run: *const ShapingRun,
    params: *const ShapeParams,
) Result;
pub extern fn ztypesetShaperGlyphCount(shaper: *const Shaper) usize;
pub extern fn ztypesetShaperGlyphs(shaper: *const Shaper) ?[*]const Glyph;
pub extern fn ztypesetShaperDirection(shaper: *const Shaper) Direction;
pub extern fn ztypesetShaperExtents(shaper: *const Shaper, face: *Face, out: *Extents) Result;

pub extern fn ztypesetParagraphCreate(
    text: ?*const anyopaque,
    length: usize,
    encoding: Encoding,
    base: BaseDirection,
    segmentation: u32,
    out: **Paragraph,
) Result;
pub extern fn ztypesetParagraphDestroy(paragraph: ?*Paragraph) void;
pub extern fn ztypesetParagraphLength(paragraph: *const Paragraph) usize;
pub extern fn ztypesetParagraphEncoding(paragraph: *const Paragraph) Encoding;
pub extern fn ztypesetParagraphBaseLevel(paragraph: *const Paragraph) u8;
pub extern fn ztypesetParagraphLevels(paragraph: *const Paragraph) ?[*]const u8;
pub extern fn ztypesetParagraphSegmentation(paragraph: *const Paragraph) u32;
pub extern fn ztypesetParagraphLineBreaks(paragraph: *const Paragraph) ?[*]const u8;
pub extern fn ztypesetParagraphGraphemeBreaks(paragraph: *const Paragraph) ?[*]const u8;
pub extern fn ztypesetParagraphWordBreaks(paragraph: *const Paragraph) ?[*]const u8;
pub extern fn ztypesetParagraphNextGrapheme(paragraph: *const Paragraph, offset: usize) usize;
pub extern fn ztypesetParagraphPreviousGrapheme(paragraph: *const Paragraph, offset: usize) usize;
pub extern fn ztypesetParagraphVisualRunCount(paragraph: *const Paragraph) usize;
pub extern fn ztypesetParagraphVisualRuns(paragraph: *const Paragraph) ?[*]const VisualRun;
pub extern fn ztypesetParagraphScriptRunCount(paragraph: *const Paragraph) usize;
pub extern fn ztypesetParagraphScriptRuns(paragraph: *const Paragraph) ?[*]const ScriptRun;
pub extern fn ztypesetParagraphShapingRunCount(paragraph: *const Paragraph) usize;
pub extern fn ztypesetParagraphShapingRuns(paragraph: *const Paragraph) ?[*]const ShapingRun;

pub extern fn ztypesetLineCreate(
    paragraph: *const Paragraph,
    offset: usize,
    length: usize,
    out: **Line,
) Result;
pub extern fn ztypesetLineDestroy(line: ?*Line) void;
pub extern fn ztypesetLineOffset(line: *const Line) usize;
pub extern fn ztypesetLineLength(line: *const Line) usize;
pub extern fn ztypesetLineVisualRunCount(line: *const Line) usize;
pub extern fn ztypesetLineVisualRuns(line: *const Line) ?[*]const VisualRun;
pub extern fn ztypesetLineShapingRunCount(line: *const Line) usize;
pub extern fn ztypesetLineShapingRuns(line: *const Line) ?[*]const ShapingRun;
