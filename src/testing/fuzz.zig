//! The fuzz targets: whatever bytes arrive as a font, and whatever arrives as
//! text, each call refuses or succeeds, stays inside what it was given, and
//! frees all it allocated. Under `bay fuzz` Zig's fuzzer drives the same
//! properties.
const std = @import("std");
const shakedown = @import("shakedown");
const fonts = @import("fonts");
const ztypeset = @import("../ztypeset.zig");

const gen = shakedown.gen;

/// The most bytes a glyph of a mutated font may take: the default limit is
/// for a host, and a megabyte a case is what makes a run slow.
const max_bitmap = 1 << 16;

/// One of the seed fonts with up to eight bytes changed near the start of a
/// table, where its counts and offsets are, and sometimes its tail cut off.
fn mutatedFont(s: *shakedown.Source, out: []u8) []u8 {
    const seed = gen.oneOf(s, []const u8, &.{ fonts.hebrew, fonts.variable });
    const bytes = out[0..seed.len];
    @memcpy(bytes, seed);
    const tables = std.mem.readInt(u16, seed[4..6], .big);
    for (0..gen.intRange(s, usize, 0, 8)) |_| {
        const record = 12 + 16 * gen.intRange(s, usize, 0, tables - 1);
        // One edit in eight is of the directory itself.
        const at = if (gen.weighted(s, &.{ 7, 1 }) == 1)
            record + gen.intRange(s, usize, 0, 15)
        else
            std.mem.readInt(u32, seed[record + 8 ..][0..4], .big) + gen.intRange(s, usize, 0, 127);
        if (at < bytes.len) bytes[at] = gen.int(s, u8);
    }
    const end = if (gen.weighted(s, &.{ 7, 1 }) == 1) gen.intRange(s, usize, 1, bytes.len) else bytes.len;
    return bytes[0..end];
}

fn anyFont(storage: []u8, case: *shakedown.Case) !void {
    const s = case.source;
    const bytes = if (gen.weighted(s, &.{ 15, 1 }) == 1)
        gen.mutated(s, storage[0..256], &.{fonts.hebrew})
    else
        mutatedFont(s, storage);
    if (bytes.len == 0) return;

    const library = try ztypeset.Library.init();
    defer library.deinit();
    try library.setMaxBitmap(max_bitmap);
    _ = library.countFaces(bytes) catch {};
    const font = library.createFont(bytes, 0) catch return;
    defer font.deinit();
    std.mem.doNotOptimizeAway(font.familyName());
    std.mem.doNotOptimizeAway(font.styleName());
    const face = font.face(0, 32) catch return;
    defer face.deinit();
    std.mem.doNotOptimizeAway(face.metrics() catch null);

    const shaper = try ztypeset.Shaper.init();
    defer shaper.deinit();
    const text = "\u{5E9}\u{5B8}\u{5DC}\u{5D5}\u{5DD} fi 12";
    const glyphs = shaper.shape(face, text, .{ .use_freetype_metrics = gen.boolean(s) }) catch return;
    var ids: [8]u32 = undefined;
    const count = @min(ids.len, glyphs.len);
    for (ids[0..count], glyphs[0..count]) |*id, glyph| {
        if (glyph.cluster >= text.len) return error.ClusterOutsideTheText;
        id.* = glyph.glyph_id;
    }
    if (shaper.extents(face)) |_| {} else |_| {}
    if (gen.boolean(s)) face.setStroke(ztypeset.outline(1)) catch {};
    for (ids[0..count]) |id| {
        const mode = gen.enumValue(s, ztypeset.RenderMode);
        const hinting = gen.enumValue(s, ztypeset.Hinting);
        const bitmap = face.renderGlyph(id, mode, hinting, 0, 0) catch continue;
        const size = @as(usize, @intCast(bitmap.pitch)) * bitmap.height;
        if (size > max_bitmap) return error.OverTheLimit;
        if (bitmap.pixels) |pixels| std.mem.doNotOptimizeAway(std.hash.Crc32.hash(pixels[0..size]));
    }
}

test "any bytes loaded as a font are refused or shape and draw within their limits" {
    const storage = try std.testing.allocator.alloc(u8, @max(fonts.hebrew.len, fonts.variable.len));
    defer std.testing.allocator.free(storage);
    // The caches HarfBuzz keeps for the life of the process are filled before
    // the allocator that counts is installed; one takes a face to fill.
    try warm();
    try ztypeset.setAllocator(std.testing.allocator);
    defer ztypeset.resetAllocator();
    try shakedown.check(std.testing.allocator, storage, anyFont, .{});
}

fn warm() !void {
    const library = try ztypeset.Library.init();
    defer library.deinit();
    const font = try library.createFont(fonts.hebrew, 0);
    defer font.deinit();
    const face = try font.face(0, 32);
    defer face.deinit();
    const shaper = try ztypeset.Shaper.init();
    defer shaper.deinit();
    _ = try shaper.shape(face, "a", .{ .use_freetype_metrics = true });
}

const texts = [_][]const u8{
    "a \u{5E9}\u{5DC}\u{5D5}\u{5DD} (b) 12.5\u{2029}next",
    "\u{202E}abc\u{2067}\u{627}\u{644}\u{202C}\u{2069}\r\n",
    "\u{1F468}\u{200D}\u{1F469}\u{200D}\u{1F467} e\u{301} \u{AC00}\u{11A8}",
};

fn anyText(_: void, case: *shakedown.Case) !void {
    const s = case.source;
    const gpa = std.testing.allocator;
    var storage: [256]u8 align(4) = undefined;
    const bytes = gen.mutated(s, &storage, &texts);
    switch (gen.enumValue(s, ztypeset.Encoding)) {
        .utf8 => try analyse(gpa, s, bytes),
        .utf16 => {
            // Well-formed bytes as UTF-16, or any units at all.
            var units: [256]u16 = undefined;
            const len = std.unicode.utf8ToUtf16Le(&units, bytes) catch 0;
            if (len > 0) return analyse(gpa, s, @as([]const u16, units[0..len]));
            try analyse(gpa, s, @as([]const u16, @alignCast(std.mem.bytesAsSlice(u16, bytes[0 .. bytes.len / 2 * 2]))));
        },
        .utf32 => try analyse(gpa, s, @as([]const u32, @alignCast(std.mem.bytesAsSlice(u32, bytes[0 .. bytes.len / 4 * 4])))),
    }
}

fn analyse(gpa: std.mem.Allocator, s: *shakedown.Source, text: anytype) !void {
    const paragraph = ztypeset.Paragraph.init(gpa, text, .{ .base = gen.enumValue(s, ztypeset.BaseDirection) }) catch |err| switch (err) {
        error.InvalidText => return,
        else => return err,
    };
    defer paragraph.deinit();
    const length = paragraph.length();
    if (length > text.len) return error.LongerThanTheText;
    if (paragraph.levels().len != length) return error.LevelsMissing;
    if (length > 0 and paragraph.lineBreaks()[length - 1] != .mandatory) return error.UnendedParagraph;
    try covers(paragraph.shapingRuns(), 0, length);
    try covers(paragraph.scriptRuns(), 0, length);

    // Greedy lines at every place one may end.
    var start: usize = 0;
    for (paragraph.lineBreaks(), 1..) |kind, end| {
        if (kind == .none) continue;
        const line = try paragraph.line(start, end - start);
        defer line.deinit();
        try covers(line.visualRuns(), start, end);
        try covers(line.shapingRuns(), start, end);
        start = end;
    }
    var caret: usize = 0;
    while (caret < length) {
        const next = paragraph.nextGrapheme(caret);
        if (next <= caret or paragraph.previousGrapheme(next) != caret) return error.CaretLost;
        caret = next;
    }
}

/// `runs` cover `[start, end)`, each unit once.
fn covers(runs: anytype, start: usize, end: usize) !void {
    var covered: std.bit_set.Array(usize, 256) = .empty;
    for (runs) |run| {
        if (run.length == 0 or run.offset < start or run.offset + run.length > end) return error.RunOutside;
        for (run.offset..run.offset + run.length) |unit| {
            if (covered.isSet(unit)) return error.UnitTwice;
            covered.set(unit);
        }
    }
    if (covered.count() != end - start) return error.UnitMissing;
}

test "any text is refused or split into lines and runs that cover it" {
    try shakedown.check(std.testing.allocator, {}, anyText, .{});
}
