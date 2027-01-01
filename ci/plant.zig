//! Plants one defect of ci/mutations.zon in a copy of the package's sources, for the
//! build or a test to refuse (`bay check-mutations`).
//!
//!     plant <mutations.zon> <case> <sources> <out>

const std = @import("std");
const Io = std.Io;

/// The largest file read.
const max_file_bytes = 16 << 20;

/// The part of a case this program reads; the build reads the rest.
const Case = struct {
    name: []const u8,
    /// None in a case that only leaves something out of the build.
    edits: []const Edit = &.{},
};

const Edit = struct {
    /// Relative to the package.
    file: []const u8,
    from: []const u8,
    to: []const u8,
};

pub fn main(init: std.process.Init) !u8 {
    var arena_state: std.heap.ArenaAllocator = .init(init.gpa);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const io = init.io;

    const args = try init.minimal.args.toSlice(arena);
    if (args.len != 5) return refuse(io, "usage: plant <mutations.zon> <case> <sources> <out>\n", .{});
    const cwd: Io.Dir = .cwd();
    const text = try cwd.readFileAllocOptions(io, args[1], arena, .limited(max_file_bytes), .of(u8), 0);
    var diagnostics: std.zon.parse.Diagnostics = undefined;
    const cases = std.zon.parse.fromSlice([]const Case, .{
        .gpa = init.gpa,
        .arena = arena,
        .source = text,
        .diagnostics = &diagnostics,
        .ignore_unknown_fields = true,
    }) catch |err| switch (err) {
        error.ParseZon => return refuse(io, "{f}\n", .{diagnostics.fmt(args[1])}),
        error.OutOfMemory => return error.OutOfMemory,
    };
    const case = for (cases) |case| {
        if (std.mem.eql(u8, case.name, args[2])) break case;
    } else return refuse(io, "{s} has no case named \"{s}\"\n", .{ args[1], args[2] });

    var source = try cwd.openDir(io, args[3], .{ .iterate = true });
    defer source.close(io);
    var out = try cwd.createDirPathOpen(io, args[4], .{});
    defer out.close(io);

    var walker = try source.walk(arena);
    defer walker.deinit();
    while (try walker.next(io)) |entry| switch (entry.kind) {
        .directory => try out.createDirPath(io, entry.path),
        .file => try source.copyFile(entry.path, out, entry.path, io, .{}),
        else => return refuse(io, "{s} is no plain file\n", .{entry.path}),
    };

    for (case.edits) |edit| {
        const before = try out.readFileAlloc(io, edit.file, arena, .limited(max_file_bytes));
        const after = applied(arena, before, edit) catch |err| switch (err) {
            error.NotOnce => return refuse(io, "{s}: {s} does not hold the text to replace exactly once\n", .{
                case.name, edit.file,
            }),
            error.OutOfMemory => return error.OutOfMemory,
        };
        try out.writeFile(io, .{ .sub_path = edit.file, .data = after });
    }
    return 0;
}

/// `text` with the one occurrence of `edit.from` replaced.
fn applied(arena: std.mem.Allocator, text: []const u8, edit: Edit) error{ NotOnce, OutOfMemory }![]const u8 {
    const at = std.mem.find(u8, text, edit.from) orelse return error.NotOnce;
    const rest = text[at + edit.from.len ..];
    if (std.mem.find(u8, rest, edit.from) != null) return error.NotOnce;
    return std.mem.concat(arena, u8, &.{ text[0..at], edit.to, rest });
}

fn refuse(io: Io, comptime format: []const u8, args: anytype) !u8 {
    var buffer: [512]u8 = undefined;
    var stderr = Io.File.stderr().writerStreaming(io, &buffer);
    try stderr.interface.print(format, args);
    try stderr.interface.flush();
    return 1;
}

test "an edit applies to exactly one occurrence" {
    var arena_state: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena_state.deinit();
    const arena = arena_state.allocator();
    const edit: Edit = .{ .file = "", .from = "b", .to = "xy" };
    try std.testing.expectEqualStrings("axyc", try applied(arena, "abc", edit));
    try std.testing.expectError(error.NotOnce, applied(arena, "ac", edit));
    try std.testing.expectError(error.NotOnce, applied(arena, "abcb", edit));
}
