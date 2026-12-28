//! The test runner of a planted defect (build.zig, `Mutations`): names each test before it
//! runs, so a defect that takes the process with it is placed, and ends with 1 when one fails
//! or leaks. A failed test is what the build wants here, so it speaks no test protocol.
const builtin = @import("builtin");
const std = @import("std");
const testing = std.testing;

pub fn main(init: std.process.Init.Minimal) void {
    var refused = false;
    for (builtin.test_functions) |case| {
        testing.allocator_instance = .init(std.heap.page_allocator, .{ .check_write_after_free = true });
        testing.io_instance = .init(testing.allocator, .{ .argv0 = .init(init.args), .environ = init.environ });
        testing.environ = init.environ;
        std.debug.print("{s}...", .{case.name});
        if (case.func()) {
            std.debug.print("OK\n", .{});
        } else |err| {
            std.debug.print("{t}\n", .{err});
            refused = refused or err != error.SkipZigTest;
        }
        testing.io_instance.deinit();
        if (testing.allocator_instance.deinit() != 0) refused = true;
    }
    if (refused) std.process.exit(1);
}

/// `std.testing.fuzz` comes here. Its corpus and one empty input, as a run that does not
/// fuzz has it.
pub fn fuzz(
    context: anytype,
    comptime testOne: fn (context: @TypeOf(context), *testing.Smith) anyerror!void,
    options: testing.FuzzInputOptions,
) anyerror!void {
    for (options.corpus) |input| {
        var smith: testing.Smith = .{ .in = input };
        try testOne(context, &smith);
    }
    var smith: testing.Smith = .{ .in = "" };
    try testOne(context, &smith);
}
