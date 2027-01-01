//! ztypeset usage: a text of three scripts is split, shaped and drawn. The
//! block below is README.md's, whole; the tests build it, run it and compare
//! what it prints. `font.ttf` is a file of tests/fonts.

// --- README:usage ---
const std = @import("std");
const ztypeset = @import("ztypeset");

pub fn main(init: std.process.Init) !void {
    const library = try ztypeset.Library.init();
    defer library.deinit();
    const font = try library.createFont(@embedFile("font.ttf"), 0); // borrowed: outlives the font
    defer font.deinit();
    const face = try font.face(0, 16); // the font at 16 pixels
    defer face.deinit();
    const shaper = try ztypeset.Shaper.init();
    defer shaper.deinit();

    const paragraph = try ztypeset.Paragraph.init(init.gpa, "Hello Ελληνικά мир", .{});
    defer paragraph.deinit();
    var glyphs: usize = 0;
    var width: f32 = 0;
    for (paragraph.shapingRuns()) |run| { // one script and one direction each
        for (try shaper.shapeRun(face, &paragraph, run, .{})) |glyph| {
            // Its pixels, yours to copy before the next call on this face.
            _ = try face.renderGlyph(glyph.glyph_id, .a8, .light, 0, 0);
            glyphs += 1;
            width += glyph.x_advance;
        }
    }
    var stdout = std.Io.File.stdout().writerStreaming(init.io, &.{});
    try stdout.interface.print("{d} runs, {d} glyphs, {d:.0} pixels wide\n", .{ paragraph.shapingRuns().len, glyphs, width });
}
// --- README:usage ---
