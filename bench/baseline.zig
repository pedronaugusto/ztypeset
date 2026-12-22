//! The C twins of the bench rows, defined in bench/baseline.c.
pub extern fn ztypeset_baseline_open(font: [*]const u8, size: usize, ppem: c_int) c_int;
pub extern fn ztypeset_baseline_close() void;
pub extern fn ztypeset_baseline_shape(text: [*]const u8, length: usize, times: u64) u64;
pub extern fn ztypeset_baseline_render(glyph: u32, times: u64) u64;
