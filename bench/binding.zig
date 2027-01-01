//! Shaping and rasterising against the same work written in C over HarfBuzz
//! and FreeType themselves (bench/baseline.c), measured through shakedown in
//! ReleaseFast, and what analysing a paragraph costs. Timings are evidence,
//! never a correctness gate; `--smoke` runs each row once.
const std = @import("std");
const shakedown = @import("shakedown");
const ztypeset = @import("ztypeset");
const fonts = @import("fonts");
const baseline = @import("baseline");
const provenance = @import("preflight_bench_options");

const ppem = 32;
const sentence = "The quick brown fox jumps over the lazy dog";
/// A paragraph of this many sentences.
const copies = 100;

const Context = struct {
    face: ztypeset.Face,
    shaper: ztypeset.Shaper,
    paragraph: ztypeset.Paragraph,
    long: []const u8,
    glyph: u32,

    fn shapeZig(c: *Context, n: u64) error{Failed}!void {
        var glyphs: usize = 0;
        for (0..n) |_| {
            glyphs += (c.shaper.shape(c.face, sentence, .{ .direction = .ltr, .script = ztypeset.tag("Latn") }) catch return error.Failed).len;
        }
        std.mem.doNotOptimizeAway(glyphs);
    }

    fn shapeC(_: *Context, n: u64) error{Failed}!void {
        if (baseline.ztypeset_baseline_shape(sentence, sentence.len, n) == 0) return error.Failed;
    }

    /// The same sentence as a run of a paragraph a hundred times its length:
    /// its cost must not grow with the text around the run.
    fn shapeRun(c: *Context, n: u64) error{Failed}!void {
        var glyphs: usize = 0;
        const run: ztypeset.ShapingRun = .{ .offset = 0, .length = sentence.len, .script = ztypeset.tag("Latn"), .level = 0 };
        for (0..n) |_| glyphs += (c.shaper.shapeRun(c.face, &c.paragraph, run, .{}) catch return error.Failed).len;
        std.mem.doNotOptimizeAway(glyphs);
    }

    fn renderZig(c: *Context, n: u64) error{Failed}!void {
        var rows: usize = 0;
        for (0..n) |_| rows += (c.face.renderGlyph(c.glyph, .a8, .none, 0, 0) catch return error.Failed).height;
        std.mem.doNotOptimizeAway(rows);
    }

    fn renderC(c: *Context, n: u64) error{Failed}!void {
        if (baseline.ztypeset_baseline_render(c.glyph, n) == 0) return error.Failed;
    }

    fn renderSdf(c: *Context, n: u64) error{Failed}!void {
        var rows: usize = 0;
        for (0..n) |_| rows += (c.face.renderGlyph(c.glyph, .sdf, .none, 0, 0) catch return error.Failed).height;
        std.mem.doNotOptimizeAway(rows);
    }

    fn analyse(c: *Context, n: u64) error{Failed}!void {
        for (0..n) |_| (ztypeset.Paragraph.init(std.heap.smp_allocator, c.long, .{}) catch return error.Failed).deinit();
    }

    fn analyseUnsegmented(c: *Context, n: u64) error{Failed}!void {
        for (0..n) |_| (ztypeset.Paragraph.init(std.heap.smp_allocator, c.long, .{ .segmentation = .none }) catch return error.Failed).deinit();
    }
};

pub fn main(init: std.process.Init) !void {
    const gpa = init.gpa;
    const args = try init.minimal.args.toSlice(init.arena.allocator());
    const options = try shakedown.bench.Options.fromArguments(args[1..]);

    const long = try gpa.alloc(u8, sentence.len * copies);
    defer gpa.free(long);
    for (0..copies) |i| @memcpy(long[i * sentence.len ..][0..sentence.len], sentence);

    const library = try ztypeset.Library.init();
    defer library.deinit();
    const font = try library.createFont(fonts.latin, 0);
    defer font.deinit();
    const face = try font.face(0, ppem);
    defer face.deinit();
    const shaper = try ztypeset.Shaper.init();
    defer shaper.deinit();
    const paragraph = try ztypeset.Paragraph.init(std.heap.smp_allocator, long, .{});
    defer paragraph.deinit();
    if (baseline.ztypeset_baseline_open(fonts.latin, fonts.latin.len, ppem) != 0) return error.Baseline;
    defer baseline.ztypeset_baseline_close();
    var context: Context = .{ .face = face, .shaper = shaper, .paragraph = paragraph, .long = long, .glyph = font.glyphIndex('g') };

    var stdout_buffer: [4096]u8 = undefined;
    var stdout = std.Io.File.stdout().writerStreaming(init.io, &stdout_buffer);
    const Row = shakedown.bench.Row(Context, error{Failed});
    const rows = [_]Row{
        .{ .name = "shape_zig", .unit = "sentence", .initial = 1, .run = Context.shapeZig },
        .{ .name = "shape_c", .unit = "sentence", .initial = 1, .run = Context.shapeC },
        .{ .name = "shape_run", .unit = "sentence", .initial = 1, .run = Context.shapeRun },
        .{ .name = "render_a8_zig", .unit = "glyph", .initial = 1, .run = Context.renderZig },
        .{ .name = "render_a8_c", .unit = "glyph", .initial = 1, .run = Context.renderC },
        .{ .name = "render_sdf", .unit = "glyph", .initial = 1, .run = Context.renderSdf },
        .{ .name = "paragraph", .unit = "paragraph", .initial = 1, .run = Context.analyse },
        .{ .name = "paragraph_unsegmented", .unit = "paragraph", .initial = 1, .run = Context.analyseUnsegmented },
    };
    try shakedown.bench.run(error{Failed}, gpa, init.io, &stdout.interface, &context, &rows, .{ .commit = provenance.commit }, options);
    try stdout.interface.flush();
}
