//! What a project that depends on ztypeset writes.
const std = @import("std");
const ztypeset = @import("ztypeset");

pub fn main() !void {
    var debug: std.heap.SafeAllocator = .init(std.heap.page_allocator, .{});
    defer std.debug.assert(debug.deinit() == 0);
    try ztypeset.setAllocator(debug.allocator());
    defer ztypeset.resetAllocator();

    const library = try ztypeset.Library.init();
    defer library.deinit();
    if (library.createFont("not a font", 0)) |font| {
        font.deinit();
        return error.AcceptedGarbage;
    } else |err| if (err != error.BadFont) return err;

    const shaper = try ztypeset.Shaper.init();
    defer shaper.deinit();
    const paragraph = try ztypeset.Paragraph.init(debug.allocator(), "a \u{5E9}\u{5DC}\u{5D5}\u{5DD} b", .{});
    defer paragraph.deinit();
    if (paragraph.shapingRuns().len != 3) return error.UnexpectedRunCount;
}
