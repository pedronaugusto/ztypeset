//! A pointer and a count from C, as a slice. A null pointer is an empty one.

pub fn of(comptime T: type, pointer: ?[*]const T, count: usize) []const T {
    if (count == 0) return &.{};
    return (pointer orelse return &.{})[0..count];
}
