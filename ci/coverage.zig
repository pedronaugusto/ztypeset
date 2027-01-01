//! Every entry point `ffi/ztypeset.h` declares has a caller in the Zig layer
//! or a reason in `excused`, and is called with nothing by
//! tests/null_sweep.c; and every excuse still names an uncalled one. Whether
//! src/c.zig binds all of the header is src/testing/abi.zig's question.
const std = @import("std");
const aegis = @import("aegis");
const Io = std.Io;

const Excuse = struct { name: []const u8, reason: []const u8 };

/// Entry points the Zig layer leaves to `ztypeset.c`.
const excused = [_]Excuse{
    .{ .name = "ztypesetAbiLayout", .reason = "the layout handshake: src/testing/layout.zig reads it" },
    .{ .name = "ztypesetAbiProbe", .reason = "the layout handshake: src/testing/layout.zig reads it" },
    .{ .name = "ztypesetFaceFont", .reason = "a Zig Face carries its Font as a field" },
};

/// The largest source file read.
const max_file_bytes = 1 << 20;

pub fn main(init: std.process.Init) !u8 {
    const io = init.io;
    var arena: std.heap.ArenaAllocator = .init(init.gpa);
    defer arena.deinit();
    const a = arena.allocator();
    var declared: Names = .empty;
    var called: Names = .empty;
    var swept: Names = .empty;
    const cwd = Io.Dir.cwd();
    try entryPoints(a, try read(a, io, cwd, "ffi/ztypeset.h"), &declared);
    try mentions(a, try read(a, io, cwd, "tests/null_sweep.c"), &swept);
    var src = try cwd.openDir(io, "src", .{ .iterate = true });
    defer src.close(io);
    var it = src.iterate();
    while (try it.next(io)) |entry| {
        if (entry.kind != .file or !std.mem.endsWith(u8, entry.name, ".zig")) continue;
        if (std.mem.eql(u8, entry.name, "c.zig")) continue;
        try mentions(a, try read(a, io, src, entry.name), &called);
    }
    var findings: std.ArrayList(u8) = .empty;
    try judge(a, &excused, declared, called, swept, &findings);
    if (findings.items.len == 0) return 0;
    var buffer: [4096]u8 = undefined;
    var stderr = Io.File.stderr().writerStreaming(io, &buffer);
    try stderr.interface.writeAll(findings.items);
    try stderr.interface.flush();
    return 1;
}

fn read(a: std.mem.Allocator, io: Io, dir: Io.Dir, path: []const u8) ![]const u8 {
    return aegis.own.readFile(io, dir, path, a, .fromRaw(max_file_bytes));
}

const Names = std.array_hash_map.String(void);
const prefix = "ztypeset";

/// The name each `ZTYPESET_API` declaration gives, which its first `ztypeset`
/// identifier followed by `(` is.
fn entryPoints(a: std.mem.Allocator, header: []const u8, names: *Names) !void {
    var rest = header;
    while (std.mem.find(u8, rest, "\nZTYPESET_API ")) |at| {
        rest = rest[at + 1 ..];
        const open = std.mem.findScalar(u8, rest, '(') orelse return error.MalformedHeader;
        const start = std.mem.findLast(u8, rest[0..open], prefix) orelse return error.MalformedHeader;
        try names.put(a, rest[start..open], {});
    }
}

/// Every `ztypeset…` identifier in the code of `text`, comments excluded.
fn mentions(a: std.mem.Allocator, text: []const u8, names: *Names) !void {
    var lines = std.mem.splitScalar(u8, text, '\n');
    while (lines.next()) |line| {
        const code = if (std.mem.find(u8, line, "//")) |at| line[0..at] else line;
        var from: usize = 0;
        while (std.mem.findPos(u8, code, from, prefix)) |at| {
            var end = at;
            while (end < code.len and std.ascii.isAlphanumeric(code[end])) end += 1;
            try names.put(a, code[at..end], {});
            from = end;
        }
    }
}

fn judge(a: std.mem.Allocator, excuses: []const Excuse, declared: Names, called: Names, swept: Names, findings: *std.ArrayList(u8)) !void {
    if (declared.count() == 0) try findings.appendSlice(a, "ffi/ztypeset.h declares no entry point\n");
    for (declared.keys()) |name| {
        if (!swept.contains(name)) try findings.print(a, "{s}: never called by tests/null_sweep.c\n", .{name});
        if (!called.contains(name) and !isExcused(excuses, name)) try findings.print(a, "{s}: no caller in src/ and no excuse in ci/coverage.zig\n", .{name});
    }
    for (excuses) |e| {
        if (!declared.contains(e.name)) try findings.print(a, "{s}: excused, but the header declares no such entry point\n", .{e.name});
        if (called.contains(e.name)) try findings.print(a, "{s}: excused, but src/ calls it\n", .{e.name});
    }
}

fn isExcused(excuses: []const Excuse, name: []const u8) bool {
    for (excuses) |e| if (std.mem.eql(u8, e.name, name)) return true;
    return false;
}

test "an entry point needs a sweep and a caller or an excuse, and an excuse an uncalled one" {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();
    const a = arena.allocator();
    var declared: Names = .empty;
    var called: Names = .empty;
    var swept: Names = .empty;
    try entryPoints(a, "\nZTYPESET_API uint32_t ztypesetA(void);\nZTYPESET_API ZtypesetResult ztypesetB(\n    int x);\nZTYPESET_API void ztypesetC(void);\nZTYPESET_API void ztypesetD(void);\n", &declared);
    try mentions(a, "try check(c.ztypesetA()); // ztypesetB is only named\n c.ztypesetC();\n", &called);
    try mentions(a, "ztypesetA(); ztypesetB(0); ztypesetC();", &swept);
    var findings: std.ArrayList(u8) = .empty;
    const excuses = [_]Excuse{ .{ .name = "ztypesetC", .reason = "" }, .{ .name = "ztypesetD", .reason = "" }, .{ .name = "ztypesetE", .reason = "" } };
    try judge(a, &excuses, declared, called, swept, &findings);
    try std.testing.expectEqualStrings(
        "ztypesetB: no caller in src/ and no excuse in ci/coverage.zig\n" ++
            "ztypesetD: never called by tests/null_sweep.c\n" ++
            "ztypesetC: excused, but src/ calls it\n" ++
            "ztypesetE: excused, but the header declares no such entry point\n",
        findings.items,
    );
}
