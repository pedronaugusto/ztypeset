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

fn drawEverything() !void {
    const library = try ztypeset.Library.init();
    defer library.deinit();
    const font = try library.createFont(fonts.variable, 0);
    defer font.deinit();
    const face = try font.face(0, 32);
    defer face.deinit();
    const shaper = try ztypeset.Shaper.init();
    defer shaper.deinit();
    const glyphs = try shaper.shape(face, "\u{5E9}\u{5DC}\u{5D5}\u{5DD}", .{ .direction = .rtl, .script = ztypeset.tag("Hebr") });
    const glyph = glyphs[0].glyph_id;
    try face.setStroke(ztypeset.outline(1));
    for ([_]ztypeset.RenderMode{ .a8, .sdf }) |mode| _ = try face.renderGlyph(glyph, mode, .light, 0, 0);
}

/// Installed by address: an installed allocator is remembered for the life of
/// the process.
var failing: std.testing.FailingAllocator = undefined;

test "loading, shaping and drawing survive every allocation failure" {
    failing = .init(std.testing.allocator, .{});
    try ztypeset.setAllocator(failing.allocator());
    defer ztypeset.resetAllocator();
    // Once before counting: the upstreams' process-lifetime caches.
    try drawEverything();

    // Until a run ends before the allocation to refuse: the number a run makes
    // is not the same every time (591, then 589, measured).
    var index: usize = 0;
    while (true) : (index += 1) {
        failing = .init(std.testing.allocator, .{ .fail_index = index });
        const drawn = drawEverything();
        try std.testing.expectEqual(failing.allocated_bytes, failing.freed_bytes);
        if (!failing.has_induced_failure) {
            try drawn;
            break;
        }
        // Never a success: an upstream that did without what it was refused
        // shapes or draws something else.
        std.testing.expectError(error.OutOfMemory, drawn) catch |err| {
            std.debug.print("allocation {d}\n", .{index});
            return err;
        };
    }
    try std.testing.expect(index > 20);
}
