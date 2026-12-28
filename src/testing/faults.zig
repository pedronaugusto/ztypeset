//! Every allocation refused once, in turn: each call either succeeds or fails
//! with an error of the API's own, and frees all it took.
const std = @import("std");
const fonts = @import("fonts");
const ztypeset = @import("../ztypeset.zig");

fn analyseAndWrap(comptime Unit: type) fn (std.mem.Allocator, []const Unit) anyerror!void {
    return struct {
        fn run(gpa: std.mem.Allocator, text: []const Unit) anyerror!void {
            const paragraph = try ztypeset.Paragraph.init(gpa, text, .{});
            defer paragraph.deinit();
            const line = try paragraph.line(0, paragraph.length());
            line.deinit();
        }
    }.run;
}

test "a paragraph and its lines survive every allocation failure" {
    const gpa = std.testing.allocator;
    try std.testing.checkAllAllocationFailures(gpa, analyseAndWrap(u8), .{"a \u{5E9}\u{5DC} (b) \u{627}"});
    const units = std.unicode.utf8ToUtf16LeStringLiteral("a \u{5E9}\u{5DC} \u{1F600}");
    try std.testing.checkAllAllocationFailures(gpa, analyseAndWrap(u16), .{units});
}

fn varyFirstAxis(font: ztypeset.Font) !void {
    const axis = try font.axis(0);
    try font.setVariations(&.{.{ .tag = axis.tag, .value = axis.max_value }});
}

fn drawEverything() !void {
    const library = try ztypeset.Library.init();
    defer library.deinit();
    const font = try library.createFont(fonts.variable, 0);
    defer font.deinit();
    // Off the default, which is what loads the tables glyphs vary by.
    try varyFirstAxis(font);
    _ = try font.namedInstanceNameLen(0);
    const face = try font.face(0, 32);
    defer face.deinit();
    const shaper = try ztypeset.Shaper.init();
    defer shaper.deinit();
    const text = "\u{5E9}\u{5DC}\u{5D5}\u{5DD}";
    _ = try shaper.shape(face, text, .{ .use_freetype_metrics = true });
    const glyphs = try shaper.shape(face, text, .{ .direction = .rtl, .script = ztypeset.tag("Hebr") });
    const glyph = glyphs[0].glyph_id;
    try face.setStroke(ztypeset.outline(1));
    for ([_]ztypeset.RenderMode{ .a8, .sdf }) |mode| _ = try face.renderGlyph(glyph, mode, .light, 0, 0);
}

/// `std.testing.allocator`, but for one allocation, or for that one and all
/// after it. An upstream that carries on without what it was refused shows only
/// where the next allocation is granted.
const Refusing = struct {
    at: usize = std.math.maxInt(usize),
    lasting: bool = false,
    asked: usize = 0,
    refused: bool = false,
    /// What is allocated and not freed.
    held: usize = 0,

    fn allocator(r: *Refusing) std.mem.Allocator {
        return .{ .ptr = r, .vtable = &.{ .alloc = alloc, .resize = resize, .remap = remap, .free = free } };
    }

    fn of(context: *anyopaque) *Refusing {
        return @ptrCast(@alignCast(context));
    }

    fn alloc(context: *anyopaque, len: usize, alignment: std.mem.Alignment, return_address: usize) ?[*]u8 {
        const r = of(context);
        defer r.asked += 1;
        if (r.asked == r.at or (r.lasting and r.asked > r.at)) {
            r.refused = true;
            return null;
        }
        const memory = std.testing.allocator.rawAlloc(len, alignment, return_address) orelse return null;
        r.held += len;
        return memory;
    }

    // Neither grows a block where it is, so each growth is an allocation to refuse.
    fn resize(_: *anyopaque, _: []u8, _: std.mem.Alignment, _: usize, _: usize) bool {
        return false;
    }

    fn remap(_: *anyopaque, _: []u8, _: std.mem.Alignment, _: usize, _: usize) ?[*]u8 {
        return null;
    }

    fn free(context: *anyopaque, memory: []u8, alignment: std.mem.Alignment, return_address: usize) void {
        std.testing.allocator.rawFree(memory, alignment, return_address);
        of(context).held -= memory.len;
    }
};

/// Installed by address: an installed allocator is remembered for the life of
/// the process.
var refusing: Refusing = .{};

test "loading, shaping and drawing survive every allocation failure" {
    // Once before installing: the upstreams' process-lifetime caches.
    try drawEverything();
    refusing = .{};
    try ztypeset.setAllocator(refusing.allocator());
    defer ztypeset.resetAllocator();

    for ([_]bool{ false, true }) |lasting| {
        // Until a run ends before the allocation to refuse: the number a run
        // makes is not the same every time (591, then 589, measured).
        var index: usize = 0;
        while (true) : (index += 1) {
            refusing = .{ .at = index, .lasting = lasting };
            const drawn = drawEverything();
            try std.testing.expectEqual(0, refusing.held);
            if (!refusing.refused) {
                try drawn;
                break;
            }
            // Never a success: an upstream that did without what it was refused
            // shapes or draws something else.
            std.testing.expectError(error.OutOfMemory, drawn) catch |err| {
                std.debug.print("allocation {d}, lasting {}\n", .{ index, lasting });
                return err;
            };
        }
        try std.testing.expect(index > 20);
    }
}

/// Every answer that comes through a font.
fn askEverything(shaper: ztypeset.Shaper, font: ztypeset.Font, face: ztypeset.Face) !void {
    _ = try shaper.shape(face, "\u{5E9}\u{5DC}", .{});
    _ = try shaper.extents(face);
    _ = try shaper.shape(face, "\u{5E9}\u{5DC}", .{ .use_freetype_metrics = true });
    _ = try face.metricWithFallback(.x_height);
    _ = try font.namedInstanceNameLen(0);
    try varyFirstAxis(font);
}

test "a font that lost a table to a refused allocation answers no more" {
    try drawEverything();
    refusing = .{};
    try ztypeset.setAllocator(refusing.allocator());
    defer ztypeset.resetAllocator();

    var lost: usize = 0;
    var index: usize = 0;
    while (true) : (index += 1) {
        refusing = .{};
        {
            const library = try ztypeset.Library.init();
            defer library.deinit();
            const shaper = try ztypeset.Shaper.init();
            defer shaper.deinit();
            const font = try library.createFont(fonts.variable, 0);
            defer font.deinit();
            const face = try font.face(0, 32);
            defer face.deinit();

            const whole = try shaper.shape(face, "\u{5E9}\u{5DC}", .{});
            const expected = [2]u32{ whole[0].glyph_id, whole[1].glyph_id };

            const second = try library.createFont(fonts.variable, 0);
            defer second.deinit();
            const second_face = try second.face(0, 32);
            defer second_face.deinit();
            refusing.at = refusing.asked + index;
            const asked = askEverything(shaper, second, second_face);
            if (!refusing.refused) {
                try asked;
                break;
            }
            try std.testing.expectError(error.OutOfMemory, asked);

            // With memory again: the right glyphs, or none at all.
            if (shaper.shape(second_face, "\u{5E9}\u{5DC}", .{})) |glyphs| {
                try std.testing.expectEqual(expected, [2]u32{ glyphs[0].glyph_id, glyphs[1].glyph_id });
                // What was refused is asked for again, over what it left.
                try varyFirstAxis(second);
            } else |err| {
                lost += 1;
                try std.testing.expectEqual(error.OutOfMemory, err);
                try std.testing.expectError(error.OutOfMemory, second_face.metricWithFallback(.x_height));
                try std.testing.expectError(error.OutOfMemory, second.namedInstanceNameLen(0));
                try std.testing.expectError(error.OutOfMemory, second.face(0, 16));
                try std.testing.expectError(error.OutOfMemory, varyFirstAxis(second));
            }
        }
        try std.testing.expectEqual(0, refusing.held);
    }
    try std.testing.expect(lost > 20);
}

test "a glyph is never drawn without a hint there was no memory for" {
    try drawEverything();
    refusing = .{};
    try ztypeset.setAllocator(refusing.allocator());
    defer ztypeset.resetAllocator();
    const library = try ztypeset.Library.init();
    defer library.deinit();

    // Each allocation of the first ones, which make what the hinter keeps for
    // Latin, then one in many of the thousand that fill its map: each index
    // takes a font of its own, and the hinter a while for each.
    var lost: usize = 0;
    var index: usize = 0;
    while (true) : (index += if (index < 24) 1 else 151) {
        const font = try library.createFont(fonts.latin, 0);
        defer font.deinit();
        const face = try font.face(0, 32);
        defer face.deinit();
        const other = font.glyphIndex('\u{3B1}');
        _ = try face.renderGlyph(other, .a8, .light, 0, 0);

        // A capital with a mark above and one below, which the map moves.
        const marked = font.glyphIndex('\u{1E68}');
        refusing = .{ .at = index, .held = refusing.held };
        const drawn = face.renderGlyph(marked, .a8, .light, 0, 0);
        const refused = refusing.refused;
        refusing.at = std.math.maxInt(usize);
        if (!refused) {
            _ = try drawn;
            break;
        }
        try std.testing.expectError(error.OutOfMemory, drawn);

        // With memory again: what lost a part of the map draws no more.
        if (face.renderGlyph(other, .a8, .light, 0, 0)) |_| {} else |err| {
            try std.testing.expectEqual(error.OutOfMemory, err);
            try std.testing.expectError(error.OutOfMemory, face.glyphExtents(marked, .light));
            lost += 1;
        }
    }
    try std.testing.expect(lost > 20);
}
