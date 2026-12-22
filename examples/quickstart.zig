//! Shapes and rasterises a paragraph, whole and then line by line. README.md
//! quotes the two regions (`bay docs`); what is outside them is what a host
//! supplies: the allocator, the font bytes, the text and the line's width.

const std = @import("std");
const fonts = @import("fonts");
const ztypeset = @import("ztypeset");

pub fn main() !void {
    var gpa_state: std.heap.SafeAllocator = .init(std.heap.page_allocator, .{});
    defer std.debug.assert(gpa_state.deinit() == 0);

    const gpa = gpa_state.allocator();
    const font_bytes = fonts.latin;
    const text = "Hello \u{395}\u{3bb}\u{3bb}\u{3b7}\u{3bd}\u{3b9}\u{3ba}\u{3ac} \u{43c}\u{438}\u{440}";

    // --- README:usage ---
    // Copied, not borrowed: ztypeset keeps its own copy for as long as any handle
    // can reach it. Installing also warms the caches the upstreams keep for the
    // life of the process, so this allocator only ever sees ztypeset's working set.
    try ztypeset.setAllocator(gpa);
    defer ztypeset.resetAllocator();

    const library = try ztypeset.Library.init();
    defer library.deinit();

    // The bytes are BORROWED and must outlive the font. Handles have no
    // destruction order: whichever of a pair goes second frees what they share.
    const font = try library.createFont(font_bytes, 0);
    defer font.deinit();

    // A face is the font at one size. Make one per size you draw; a second size
    // costs a size, not another parse.
    const face = try font.face(0, 16);
    defer face.deinit();

    const shaper = try ztypeset.Shaper.init();
    defer shaper.deinit();

    const paragraph = try ztypeset.Paragraph.init(gpa, text, .{});
    defer paragraph.deinit();

    // shapingRuns, not visualRuns: one visual run can span several scripts, and
    // HarfBuzz shapes one script at a time.
    for (paragraph.shapingRuns()) |run| {
        // shapeRun, not shape: the PARAGRAPH owns the text, so a run can only be
        // applied to the text it came from, HarfBuzz sees the characters either
        // side of the run, direction and script come from the run itself, and
        // text a paragraph already validated is not validated again per run.
        const glyphs = try shaper.shapeRun(face, &paragraph, run, .{});
        for (glyphs) |glyph| {
            const bitmap = try face.renderGlyph(glyph.glyph_id, .a8, .light, 0, 0);
            // ... into your atlas, before the next call on this face.
            _ = bitmap;
        }
    }
    // --- README:usage ---

    // --- README:wrapping ---
    const breaks = paragraph.lineBreaks(); // one entry per code unit
    var start: usize = 0;
    while (start < text.len) {
        // Furthest permitted break that still fits. ztypeset says where a break is
        // ALLOWED; only you know how wide the box is.
        const end = chooseBreak(breaks, start, box_width);

        const line = try paragraph.line(start, end - start);
        defer line.deinit();
        for (line.shapingRuns()) |run| {
            // Shaped and rendered exactly as above, per line this time.
            const glyphs = try shaper.shapeRun(face, &paragraph, run, .{});
            _ = glyphs;
        }
        start = end;
    }
    // --- README:wrapping ---
}

/// The host's decision, which is why it is not in the example: ztypeset reports
/// where a break is permitted and has no opinion about how wide a line is.
///
/// This one takes the furthest allowed break at or before `start + width`, and
/// falls back to the end of the text when there is none -- a real host would
/// measure the shaped advance instead of counting bytes.
fn chooseBreak(
    breaks: []const ztypeset.Break,
    start: usize,
    width: usize,
) usize {
    var best: usize = 0;
    var i = start;
    const limit = @min(breaks.len, start + width);
    while (i < limit) : (i += 1) {
        if (breaks[i] != .none) best = i + 1;
    }
    if (best <= start) return @min(breaks.len, start + width);
    return best;
}

/// Bytes, because this example measures nothing. See `chooseBreak`.
const box_width: usize = 12;
