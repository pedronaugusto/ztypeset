//! One paragraph of text analysed for shaping: the Unicode Bidirectional
//! Algorithm (UAX #9), script itemisation (UAX #24), and line, word and
//! grapheme boundaries (UAX #14 and #29).
//!
//! What comes out is the input a shaper needs, runs of one direction and one
//! script, and where a line may break. Choosing breaks, justification and
//! placement belong to a layout engine.
//!
//! UAX #9 resolves levels over a paragraph but reorders over a line (rules L1
//! and L2). `Paragraph`'s runs are the paragraph laid out as one line; a host
//! that wraps takes each line's from `Paragraph.line`.
const std = @import("std");
const aegis = @import("aegis");
const xenoglyph = @import("xenoglyph");
const script_mod = @import("script.zig");
const source_mod = @import("source.zig");
const types = @import("types.zig");

const bidi = xenoglyph.bidi;
const Source = source_mod.Source;
const Break = types.Break;

/// The most bytes, as UTF-8, one paragraph may take.
pub const max_bytes = bidi.max_paragraph;

/// What to analyse, beyond the text itself.
pub const Options = struct {
    /// The base direction; `.auto` reads it from the first strong character
    /// (rules P2 and P3) and is left to right when there is none.
    base: types.BaseDirection = .auto,
    /// Which boundaries to find. Each costs a walk of the text and a byte per
    /// code unit while the paragraph lives; the accessor of one not asked for
    /// returns an empty slice.
    segmentation: types.Segmentation = .all,
    /// The most bytes of UTF-8 the paragraph may take. The analysis holds up
    /// to 32 bytes of working memory for each while it runs. A limit over
    /// `max_bytes` is `max_bytes`.
    limit: aegis.bounded.Limit(usize) = .init(max_bytes),
};

/// One analysed paragraph. Immutable once made, so several threads may read
/// it. It owns a copy of its text and no reference to the one it was given.
pub const Paragraph = struct {
    pub const Error = error{
        OutOfMemory,
        /// The text is not well-formed in its encoding.
        InvalidText,
        /// The paragraph takes more bytes as UTF-8 than `Options.limit`.
        TextTooLong,
    };

    /// Fields are read through the functions below.
    gpa: std.mem.Allocator,
    source: Source,
    segmented: types.Segmentation,
    base: bidi.Level,
    /// One per byte of the text as UTF-8.
    byte_levels: []bidi.Level = &.{},
    /// One per code unit.
    unit_levels: []u8 = &.{},
    lines: []Break = &.{},
    graphemes: []Break = &.{},
    words: []Break = &.{},
    scripts: []types.ScriptRun = &.{},
    whole: Runs = .{},

    /// Analyses the first paragraph of `input`: up to and including its first
    /// paragraph separator, or all of it. `length` says how much that was.
    ///
    /// `input` is a slice of `u8`, `u16` or `u32`, and its element type is the
    /// encoding. Every offset and length is counted in those code units.
    pub fn init(gpa: std.mem.Allocator, input: anytype, options: Options) Error!Paragraph {
        const limit = if (options.limit.exceeds(max_bytes)) options.limit else aegis.bounded.Limit(usize).init(max_bytes);
        var p: Paragraph = .{
            .gpa = gpa,
            .source = try .init(gpa, input, limit),
            .segmented = options.segmentation,
            .base = if (options.base == .rtl) 1 else 0,
        };
        errdefer p.deinit();
        if (p.length() == 0) return p;
        try p.resolve(options.base);
        try p.segment();
        try p.itemize();
        p.whole = try p.order(0, p.length());
        return p;
    }

    /// Frees the paragraph. A `Line` taken from it is freed on its own, before
    /// or after.
    pub fn deinit(p: Paragraph) void {
        const gpa = p.gpa;
        p.source.deinit(gpa);
        gpa.free(p.byte_levels);
        gpa.free(p.unit_levels);
        gpa.free(p.lines);
        gpa.free(p.graphemes);
        gpa.free(p.words);
        gpa.free(p.scripts);
        p.whole.deinit(gpa);
    }

    fn resolve(p: *Paragraph, base: types.BaseDirection) Error!void {
        const bytes = p.source.bytes;
        p.byte_levels = try p.gpa.alloc(bidi.Level, bytes.len);
        const scratch = try p.gpa.alloc(bidi.Scratch, bytes.len);
        defer p.gpa.free(scratch);
        const resolved: bidi.Paragraph = .resolve(bytes, .fromRaw(0), .{ .direction = switch (base) {
            .auto => .auto,
            .ltr => .ltr,
            .rtl => .rtl,
        } }, .{ .levels = p.byte_levels, .scratch = scratch });
        aegis.assert.invariant(resolved.levels.len == bytes.len, "the source holds one paragraph");
        p.base = resolved.level;
        p.unit_levels = try p.gpa.alloc(u8, p.length());
        for (p.unit_levels, 0..) |*level, unit| level.* = p.byte_levels[p.source.characterStart(unit)];
    }

    fn segment(p: *Paragraph) Error!void {
        const bytes = p.source.bytes;
        if (p.segmented.lines) {
            p.lines = try p.unbroken();
            var it = xenoglyph.lines(bytes);
            while (it.nextBreak()) |segment_break| p.mark(p.lines, segment_break.span, if (segment_break.mandatory) .mandatory else .allowed);
            // The paragraph's end ends its last line, separator or not.
            p.lines[p.lines.len - 1] = .mandatory;
        }
        if (p.segmented.graphemes) {
            p.graphemes = try p.unbroken();
            var it = xenoglyph.graphemes(bytes);
            while (it.nextSpan()) |span| p.mark(p.graphemes, span, .allowed);
        }
        if (p.segmented.words) {
            p.words = try p.unbroken();
            var it = xenoglyph.words(bytes);
            while (it.nextSpan()) |span| p.mark(p.words, span, .allowed);
        }
    }

    fn unbroken(p: *const Paragraph) Error![]Break {
        const breaks = try p.gpa.alloc(Break, p.length());
        @memset(breaks, .none);
        return breaks;
    }

    fn mark(p: *const Paragraph, breaks: []Break, span: xenoglyph.Span, kind: Break) void {
        breaks[p.source.unitAt(span.end.raw()) - 1] = kind;
    }

    fn itemize(p: *Paragraph) Error!void {
        var scripts: std.ArrayList(types.ScriptRun) = .empty;
        errdefer scripts.deinit(p.gpa);
        var it: script_mod.Itemizer = .{ .text = p.source.bytes };
        while (it.next()) |item| {
            const start = p.source.unitAt(item.start);
            try scripts.append(p.gpa, .{
                .offset = offset32(start),
                .length = offset32(p.source.unitAt(item.end) - start),
                .script = script_mod.tagOf(item.script),
            });
        }
        p.scripts = try scripts.toOwnedSlice(p.gpa);
    }

    /// The runs of `[start, end)`, in code units, reordered as one line.
    fn order(p: *const Paragraph, start: usize, end: usize) Error!Runs {
        const from = p.source.byteAt(start);
        const to = p.source.byteAt(end);
        const buffer = try p.gpa.alloc(bidi.Run, to - from);
        defer p.gpa.free(buffer);
        const resolved: bidi.Paragraph = .{
            .text = p.source.bytes,
            .span = .fromRaw(0, p.source.bytes.len),
            .level = p.base,
            .levels = p.byte_levels,
        };
        const ordered = resolved.line(.fromRaw(from, to), buffer).runs;

        var visual: std.ArrayList(types.VisualRun) = .empty;
        errdefer visual.deinit(p.gpa);
        try visual.ensureTotalCapacityPrecise(p.gpa, ordered.len);
        for (ordered) |run| {
            const run_start = p.source.unitAt(run.span.start.raw());
            visual.appendAssumeCapacity(.{
                .offset = offset32(run_start),
                .length = offset32(p.source.unitAt(run.span.end.raw()) - run_start),
                .level = run.level,
            });
        }
        var shaping: std.ArrayList(types.ShapingRun) = .empty;
        errdefer shaping.deinit(p.gpa);
        for (visual.items) |run| try p.intersect(run, &shaping);
        const shaping_runs = try shaping.toOwnedSlice(p.gpa);
        errdefer p.gpa.free(shaping_runs);
        return .{ .visual = try visual.toOwnedSlice(p.gpa), .shaping = shaping_runs };
    }

    /// Appends the pieces of `run` of one script, in visual order: a
    /// right-to-left run's last piece is its leftmost.
    fn intersect(p: *const Paragraph, run: types.VisualRun, out: *std.ArrayList(types.ShapingRun)) Error!void {
        const end = run.offset + run.length;
        const first = std.sort.partitionPoint(types.ScriptRun, p.scripts, run.offset, endsAtOrBefore);
        const from = out.items.len;
        for (p.scripts[first..]) |script| {
            if (script.offset >= end) break;
            const start = @max(script.offset, run.offset);
            try out.append(p.gpa, .{
                .offset = start,
                .length = @min(script.offset + script.length, end) - start,
                .script = script.script,
                .level = run.level,
            });
        }
        if (runDirection(run.level) == .rtl) std.mem.reverse(types.ShapingRun, out.items[from..]);
    }

    fn endsAtOrBefore(offset: u32, script: types.ScriptRun) bool {
        return script.offset + script.length <= offset;
    }

    /// The boundaries this paragraph looked for.
    pub fn segmentation(p: *const Paragraph) types.Segmentation {
        return p.segmented;
    }

    /// Code units analysed: the input's, or fewer when it held a paragraph
    /// separator, which is counted.
    pub fn length(p: *const Paragraph) usize {
        return p.source.len();
    }

    /// The encoding of the text this paragraph was made from, whose code units
    /// its offsets count.
    pub fn encoding(p: *const Paragraph) types.Encoding {
        return p.source.units;
    }

    /// The paragraph's own copy of its text.
    pub fn text(p: *const Paragraph) types.Text {
        return p.source.units;
    }

    /// The base embedding level: even for left to right, odd for right to left.
    pub fn baseLevel(p: *const Paragraph) u8 {
        return p.base;
    }

    pub fn baseDirection(p: *const Paragraph) types.Direction {
        return runDirection(p.base);
    }

    /// The embedding level of each code unit, before rule L1 resets a line's
    /// trailing whitespace: where a `Line`'s runs differ, they are right.
    pub fn levels(p: *const Paragraph) []const u8 {
        return p.unit_levels;
    }

    /// Whether a line may break after each code unit. The last is always
    /// `.mandatory`: the paragraph ends there.
    pub fn lineBreaks(p: *const Paragraph) []const Break {
        return p.lines;
    }

    /// Whether a grapheme cluster, what a caret moves by, ends after each code
    /// unit.
    pub fn graphemeBreaks(p: *const Paragraph) []const Break {
        return p.graphemes;
    }

    /// Whether a word, what a double click selects, ends after each code unit.
    pub fn wordBreaks(p: *const Paragraph) []const Break {
        return p.words;
    }

    /// The first grapheme boundary after `offset`, or the paragraph's end.
    /// `offset` itself when graphemes were not asked for.
    pub fn nextGrapheme(p: *const Paragraph, offset: usize) usize {
        if (!p.segmented.graphemes) return offset;
        if (offset >= p.length()) return p.length();
        for (p.graphemes[offset..], offset + 1..) |kind, after| if (kind != .none) return after;
        aegis.assert.never("a paragraph's last unit ends a grapheme");
    }

    /// The last grapheme boundary before `offset`, or 0. `offset` itself when
    /// graphemes were not asked for.
    pub fn previousGrapheme(p: *const Paragraph, offset: usize) usize {
        if (!p.segmented.graphemes) return offset;
        var at = @min(offset, p.length()) -| 1;
        while (at > 0) : (at -= 1) if (p.graphemes[at - 1] != .none) return at;
        return 0;
    }

    /// Runs of one level in visual order, leftmost first, with the paragraph
    /// laid out as one line.
    pub fn visualRuns(p: *const Paragraph) []const types.VisualRun {
        return p.whole.visual;
    }

    /// Runs of one script in logical order.
    pub fn scriptRuns(p: *const Paragraph) []const types.ScriptRun {
        return p.scripts;
    }

    /// What to shape: the visual runs split where the script changes, in
    /// visual order. For a paragraph on one line; `line` gives a wrapped one's.
    pub fn shapingRuns(p: *const Paragraph) []const types.ShapingRun {
        return p.whole.shaping;
    }

    /// `[offset, offset + len)` of this paragraph as a line of its own. Its
    /// runs' offsets are the paragraph's.
    ///
    /// `error.InvalidArgument` when the range ends past `length` or either end
    /// is inside a character.
    pub fn line(p: *const Paragraph, offset: usize, len: usize) error{ OutOfMemory, InvalidArgument }!Line {
        if (offset > p.length() or len > p.length() - offset) return error.InvalidArgument;
        if (p.source.splitsCharacter(offset) or p.source.splitsCharacter(offset + len)) return error.InvalidArgument;
        const runs: Runs = if (len == 0) .{} else p.order(offset, offset + len) catch |err| switch (err) {
            error.OutOfMemory => return error.OutOfMemory,
            error.InvalidText, error.TextTooLong => aegis.assert.never("the text was held to both when the paragraph was made"),
        };
        return .{ .gpa = p.gpa, .start = offset, .len = len, .runs = runs };
    }
};

/// One line of a paragraph, reordered over its own range. It holds no
/// reference to its paragraph and may outlive it.
pub const Line = struct {
    gpa: std.mem.Allocator,
    start: usize,
    len: usize,
    runs: Runs,

    pub fn deinit(l: Line) void {
        l.runs.deinit(l.gpa);
    }

    /// Where the line starts in its paragraph, in code units.
    pub fn offset(l: *const Line) usize {
        return l.start;
    }

    pub fn length(l: *const Line) usize {
        return l.len;
    }

    /// Runs of one level in visual order, leftmost first.
    pub fn visualRuns(l: *const Line) []const types.VisualRun {
        return l.runs.visual;
    }

    /// What to shape: the visual runs split where the script changes.
    pub fn shapingRuns(l: *const Line) []const types.ShapingRun {
        return l.runs.shaping;
    }
};

pub const Runs = struct {
    visual: []const types.VisualRun = &.{},
    shaping: []const types.ShapingRun = &.{},

    fn deinit(r: Runs, gpa: std.mem.Allocator) void {
        gpa.free(r.visual);
        gpa.free(r.shaping);
    }
};

/// An offset into a paragraph, whose units `max_bytes` bounds.
fn offset32(offset: usize) u32 {
    return aegis.int.cast(u32, offset) catch aegis.assert.never("a paragraph is at most max_bytes units");
}

/// The direction of an embedding level: even is left to right.
pub fn runDirection(level: u8) types.Direction {
    return if (level % 2 == 0) .ltr else .rtl;
}
