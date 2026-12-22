//! A paragraph's text: its own copy in the code units it came in, the same
//! text as UTF-8, and the map between their offsets.
const std = @import("std");
const aegis = @import("aegis");
const xenoglyph = @import("xenoglyph");
const text_mod = @import("text.zig");
const types = @import("types.zig");

pub const Source = struct {
    units: types.Text,
    /// The text as UTF-8; the units themselves when they are UTF-8.
    bytes: []const u8,
    /// Where each unit's character starts in `bytes`, and the end last; a
    /// surrogate pair's second unit has the next character's. Empty when the
    /// units are UTF-8.
    starts: []const u32,

    const Limit = aegis.bounded.Limit(usize);
    pub const Error = error{ OutOfMemory, InvalidText, TextTooLong };

    /// Copies the first paragraph of `text`. All of `text` must be
    /// well-formed.
    pub fn init(gpa: std.mem.Allocator, text: anytype, limit: Limit) Error!Source {
        return switch (text_mod.of(text)) {
            .utf8 => |units| initUtf8(gpa, units, limit),
            inline .utf16, .utf32 => |units| transcode(gpa, units, limit),
        };
    }

    fn initUtf8(gpa: std.mem.Allocator, units: []const u8, limit: Limit) Error!Source {
        if (xenoglyph.utf8.wellFormed(units) != units.len) return error.InvalidText;
        var end: usize = 0;
        while (end < units.len) {
            const decoded = xenoglyph.utf8.decode(units[end..]);
            end += decoded.len;
            if (!separator(decoded.code_point)) continue;
            if (decoded.code_point == '\r' and end < units.len and units[end] == '\n') end += 1;
            break;
        }
        limit.check(end) catch return error.TextTooLong;
        const bytes = try gpa.dupe(u8, units[0..end]);
        return .{ .units = .{ .utf8 = bytes }, .bytes = bytes, .starts = &.{} };
    }

    fn transcode(gpa: std.mem.Allocator, units: anytype, limit: Limit) Error!Source {
        const measured = try measure(units);
        limit.check(measured.bytes) catch return error.TextTooLong;
        const kept = try gpa.dupe(std.meta.Elem(@TypeOf(units)), units[0..measured.units]);
        errdefer gpa.free(kept);
        const bytes = try gpa.alloc(u8, measured.bytes);
        errdefer gpa.free(bytes);
        const starts = try gpa.alloc(u32, kept.len + 1);
        errdefer comptime unreachable;
        var at: usize = 0;
        var unit: usize = 0;
        while (unit < kept.len) {
            const character = decode(kept, unit) orelse aegis.assert.never("the text was held to be well-formed");
            starts[unit] = offset32(at);
            at += std.unicode.utf8Encode(character.code_point, bytes[at..]) catch aegis.assert.never("a scalar value encodes in the room measured for it");
            unit += character.units;
            if (character.units == 2) starts[unit - 1] = offset32(at);
        }
        starts[kept.len] = offset32(at);
        return .{
            .units = if (@TypeOf(units) == []const u16) .{ .utf16 = kept } else .{ .utf32 = kept },
            .bytes = bytes,
            .starts = starts,
        };
    }

    pub fn deinit(s: Source, gpa: std.mem.Allocator) void {
        switch (s.units) {
            .utf8 => |units| gpa.free(units),
            inline .utf16, .utf32 => |units| {
                gpa.free(units);
                gpa.free(s.bytes);
                gpa.free(s.starts);
            },
        }
    }

    /// Its length in code units.
    pub fn len(s: *const Source) usize {
        return switch (s.units) {
            inline else => |units| units.len,
        };
    }

    /// The byte offset of the boundary before `unit`.
    pub fn byteAt(s: *const Source, unit: usize) usize {
        return if (s.units == .utf8) unit else s.starts[unit];
    }

    /// The unit offset of `byte`, a character boundary.
    pub fn unitAt(s: *const Source, byte: usize) usize {
        if (s.units == .utf8) return byte;
        // The last unit with this start: a pair's second unit shares the next
        // character's.
        return std.sort.upperBound(u32, s.starts, byte, order) - 1;
    }

    fn order(byte: usize, start: u32) std.math.Order {
        return std.math.order(byte, start);
    }

    /// The byte the character `unit` is part of starts at.
    pub fn characterStart(s: *const Source, unit: usize) usize {
        return s.byteAt(if (s.units == .utf16 and s.splitsCharacter(unit)) unit - 1 else unit);
    }

    /// Whether `offset` is between two units of one character.
    pub fn splitsCharacter(s: *const Source, offset: usize) bool {
        if (offset >= s.len()) return false;
        return switch (s.units) {
            .utf8 => |units| units[offset] & 0xC0 == 0x80,
            .utf16 => |units| std.unicode.utf16IsLowSurrogate(units[offset]),
            .utf32 => false,
        };
    }
};

fn offset32(offset: usize) u32 {
    return aegis.int.cast(u32, offset) catch aegis.assert.never("the limit is under 4 GiB");
}

/// Holds all of `units` to be well-formed; returns the first paragraph's
/// length in units and in UTF-8 bytes.
fn measure(units: anytype) error{InvalidText}!struct { units: usize, bytes: usize } {
    var end: ?usize = null;
    var bytes: usize = 0;
    var at: usize = 0;
    while (at < units.len) {
        const character = decode(units, at) orelse return error.InvalidText;
        const follows_cr = character.code_point == '\n' and at > 0 and units[at - 1] == '\r';
        at += character.units;
        if (end) |e| {
            if (!(follows_cr and e == at - 1)) continue;
        }
        bytes += std.unicode.utf8CodepointSequenceLength(character.code_point) catch return error.InvalidText;
        if (separator(character.code_point)) end = at;
    }
    return .{ .units = end orelse units.len, .bytes = bytes };
}

const Character = struct { code_point: u21, units: usize };

/// The character starting at `at`, or null when none is.
fn decode(units: anytype, at: usize) ?Character {
    if (@TypeOf(units) == []const u32 or @TypeOf(units) == []u32) {
        const unit = std.math.cast(u21, units[at]) orelse return null;
        return if (std.unicode.utf8ValidCodepoint(unit)) .{ .code_point = unit, .units = 1 } else null;
    }
    const first = units[at];
    if (!std.unicode.utf16IsHighSurrogate(first)) {
        return if (std.unicode.utf16IsLowSurrogate(first)) null else .{ .code_point = first, .units = 1 };
    }
    if (at + 1 == units.len) return null;
    const pair: [2]u16 = units[at..][0..2].*;
    return .{ .code_point = std.unicode.utf16DecodeSurrogatePair(&pair) catch return null, .units = 2 };
}

/// Bidi_Class B, what ends a paragraph (rule P1).
fn separator(code_point: u21) bool {
    return switch (code_point) {
        '\n', '\r', 0x1C...0x1E, 0x85, 0x2029 => true,
        else => false,
    };
}

test "the separators are the characters of Bidi_Class B" {
    for (0..0x110000) |value| {
        const code_point: u21 = @intCast(value); // safe: under 0x110000
        try std.testing.expectEqual(xenoglyph.bidiClass(code_point) == .paragraph_separator, separator(code_point));
    }
}

fn expectParagraph(text: anytype, units: usize, bytes: []const u8) !void {
    const source: Source = try .init(std.testing.allocator, text, .init(1 << 20));
    defer source.deinit(std.testing.allocator);
    try std.testing.expectEqual(units, source.len());
    try std.testing.expectEqualStrings(bytes, source.bytes);
    for (0..source.len() + 1) |unit| {
        if (source.splitsCharacter(unit)) continue;
        try std.testing.expectEqual(unit, source.unitAt(source.byteAt(unit)));
    }
}

test "a source is the first paragraph, its separator included" {
    inline for (.{ u16, u32 }) |Unit| {
        const text = [_]Unit{ 'a', '\r', '\n', 'b' };
        try expectParagraph(&text, 3, "a\r\n");
        try expectParagraph(text[0..2], 2, "a\r");
        try expectParagraph(&[_]Unit{ '\r', 'x', '\r', '\n' }, 1, "\r");
        try expectParagraph(&[_]Unit{ '\n', '\n' }, 1, "\n");
        try expectParagraph(&[_]Unit{}, 0, "");
    }
    try expectParagraph("a\r\nb", 3, "a\r\n");
    try expectParagraph("a\u{2029}b", 4, "a\u{2029}");
    try expectParagraph("ab", 2, "ab");
}

test "a surrogate pair is one character, and half of one is refused" {
    const text = [_]u16{ 'a', 0xD83D, 0xDE00, 'b' };
    try expectParagraph(&text, 4, "a\u{1F600}b");
    const source: Source = try .init(std.testing.allocator, &text, .init(6));
    defer source.deinit(std.testing.allocator);
    try std.testing.expect(source.splitsCharacter(2));
    try std.testing.expectEqual(@as(usize, 1), source.characterStart(2));
    try std.testing.expectError(error.TextTooLong, Source.init(std.testing.allocator, &text, .init(5)));
    for ([_][]const u16{ text[0..2], text[2..], &.{ 0xD83D, 'a' } }) |half| {
        try std.testing.expectError(error.InvalidText, Source.init(std.testing.allocator, half, .init(6)));
    }
    for ([_]u32{ 0xD800, 0x110000, 0xFFFFFFFF }) |value| {
        try std.testing.expectError(error.InvalidText, Source.init(std.testing.allocator, &[_]u32{value}, .init(6)));
    }
}
