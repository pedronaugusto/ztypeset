# ztypeset

Text shaping and glyph rasterisation for Zig over FreeType, HarfBuzz and
[xenoglyph](https://github.com/pedronaugusto/xenoglyph). It orders a paragraph,
splits it into runs of one direction and one script, finds where lines, words
and graphemes break, shapes each run and rasterises its glyphs. Choosing line
breaks, the atlas and drawing are the host's.

## Usage

<!-- BEGIN GENERATED zig build docs -- usage -->
```zig
const std = @import("std");
const ztypeset = @import("ztypeset");

pub fn main(init: std.process.Init) !void {
    const library = try ztypeset.Library.init();
    defer library.deinit();
    const font = try library.createFont(@embedFile("font.ttf"), 0); // borrowed: outlives the font
    defer font.deinit();
    const face = try font.face(0, 16); // the font at 16 pixels
    defer face.deinit();
    const shaper = try ztypeset.Shaper.init();
    defer shaper.deinit();

    const paragraph = try ztypeset.Paragraph.init(init.gpa, "Hello Ελληνικά мир", .{});
    defer paragraph.deinit();
    var glyphs: usize = 0;
    var width: f32 = 0;
    for (paragraph.shapingRuns()) |run| { // one script and one direction each
        for (try shaper.shapeRun(face, &paragraph, run, .{})) |glyph| {
            // Its pixels, yours to copy before the next call on this face.
            _ = try face.renderGlyph(glyph.glyph_id, .a8, .light, 0, 0);
            glyphs += 1;
            width += glyph.x_advance;
        }
    }
    var stdout = std.Io.File.stdout().writerStreaming(init.io, &.{});
    try stdout.interface.print("{d} runs, {d} glyphs, {d:.0} pixels wide\n", .{ paragraph.shapingRuns().len, glyphs, width });
}
```
<!-- END GENERATED -->

`shapingRuns`, not `visualRuns`: one visual run can span several scripts, and
HarfBuzz shapes one script at a time. Pick the face per run from `run.script`
when you carry more than one font; ztypeset has no fallback chain of its own.
`Font.coveredPrefix` says how much of a text one font covers.

When the text wraps, ask where it may break, decide with your own width, and
take a `Line` for each line. [`examples/quickstart.zig`](examples/quickstart.zig)
has the whole of it, and an allocator of the host's own:

<!-- BEGIN GENERATED zig build docs -- wrapping -->
```zig
const breaks = paragraph.lineBreaks(); // one entry per code unit
var start: usize = 0;
while (start < text.len) {
    // Furthest permitted break that still fits. ztypeset says where a break is
    // ALLOWED; only you know how wide the box is.
    const end = chooseBreak(breaks, start, box_width);

    const line = try paragraph.line(start, end - start);
    defer line.deinit();
    for (line.shapingRuns()) |run| {
        // Shaped and rendered exactly as above, per line this time.
        const glyphs = try shaper.shapeRun(face, &paragraph, run, .{});
        _ = glyphs;
    }
    start = end;
}
```
<!-- END GENERATED -->

A `Line` is not a convenience: the Unicode Bidirectional Algorithm reorders per
line (rules L1 and L2), so `paragraph.shapingRuns()` is right only when the
paragraph is one line.

## Install

Requires Zig 0.17.1 and libc:

```sh
zig fetch --save git+https://github.com/pedronaugusto/ztypeset#v0.4.0
```

Then in `build.zig`:

```zig
const ztypeset_dep = b.dependency("ztypeset", .{ .target = target, .optimize = optimize });
exe.root_module.addImport("ztypeset", ztypeset_dep.module("ztypeset"));
```

Forward `optimize` as shown, or a release executable links Debug libraries. Zig
fetches FreeType 2.15.0 and HarfBuzz 15.2.0 itself, pinned by hash, and compiles
them; no system library is linked.

A C or C++ host links the libraries and includes the headers they install:

```zig
exe.root_module.linkLibrary(ztypeset_dep.artifact("ztypeset")); // #include <ztypeset.h>
exe.root_module.linkLibrary(ztypeset_dep.artifact("harfbuzz")); // #include <hb.h>
```

`freetype` and `harfbuzz` are linked beside `ztypeset`, never alone: the
autohinter calls HarfBuzz, and HarfBuzz allocates through ztypeset. The
paragraph analysis is Zig alone; the C header covers fonts, faces, shaping and
rasterising.

## Features

- UTF-8, UTF-16 and UTF-32, told apart by the slice's element type. Every offset
  and cluster is in the code units you passed.
- Paragraphs: embedding levels and visual runs (UAX #9), script runs (UAX #24),
  line breaks (UAX #14), grapheme and word breaks (UAX #29), all at Unicode 18.0.
  Each segmentation is optional.
- TrueType and CFF/CFF2 fonts and collections, variable fonts with their axes
  and named instances, character maps, variation sequences, and the OpenType
  metrics. WOFF, WOFF2, Type 1 and bitmap formats are `error.Unsupported`.
- Shaping with OpenType features, language, cluster level, and metrics from
  HarfBuzz's tables or from FreeType's hinted outlines.
- Rasterising to 8-bit coverage, a signed distance field, or horizontal and
  vertical subpixel coverage, with a hinting mode, a subpixel offset, synthetic
  bold and oblique, a stroke and a 2x2 transform. `decomposeOutline` hands the
  outline to your own rasteriser.
- Fonts are untrusted input. Text is validated before a library sees it, a
  glyph over the library's bitmap limit (`Library.setMaxBitmap`, 16 MiB unless
  set) is refused before it is allocated, a paragraph takes a byte limit, and
  the suite fuzzes both.
- Allocation through any `std.mem.Allocator`: a paragraph's is an argument, and
  `setAllocator` installs one for FreeType and HarfBuzz, whose seam is
  process-wide.
- The same text, font and build give the same glyphs on every machine: neither
  the locale nor an environment variable is read.
- Handles have no destruction order: a font keeps its library alive, and a face
  its font.

| | |
|---|---|
| `Library` | One FreeType library, for one thread: `createFont`, `countFaces`, `setSdfSpread`, `setMaxBitmap` |
| `Font` | One parsed font over bytes it borrows: names, character maps, axes and instances, `face` |
| `Face` | That font at one size: `metrics`, `metric`, `renderGlyph`, `glyphExtents`, `decomposeOutline`, the styles |
| `Shaper` | One reused buffer: `shapeRun` for a paragraph's run, `shape` and `shapeRange` for text without one, `extents` |
| `Paragraph` | Analysed text, readable from any thread: `shapingRuns`, `lineBreaks`, `nextGrapheme`, `line` |
| `Line` | One line of a paragraph, reordered: `shapingRuns`, `visualRuns` |
| `ztypeset.c` | The C declarations |

[docs/design.md](docs/design.md) has the ownership and threading rules, what
the upstreams do that ztypeset works around, and the measurements.

## Testing

```sh
bay test
```

runs the gate: formatting, structure, lint and documentation, the checks in
`ci/`, a consumer build, and the suite twice, against the C under Zig's
undefined-behaviour sanitizer and against the C a consumer gets. The suite holds
the declarations to the header, sweeps every C entry point with null, refuses
every allocation once, fuzzes fonts and text, compares shaping with golden
results over the fonts in `tests/fonts`, and runs the example and the bench.
`bay dev bench` runs the bench in full.

## Licence

MIT, see [LICENSE](LICENSE). A binary also carries FreeType, under the FreeType
License, and HarfBuzz, under its "Old MIT" licence:
[LICENSES.md](LICENSES.md) says what to ship.
