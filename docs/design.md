# ztypeset design

ztypeset binds FreeType and HarfBuzz and joins them to a Zig implementation of
Unicode's text algorithms. Its facts are here: how it is built, who owns what,
what it trusts, what the upstreams do that it works around, and how each claim
is checked.

## Layers

`ci/layers.zig` is the map the gate holds, lowest first:

1. **The externs**, `src/c.zig`: every declaration of `ffi/ztypeset.h`,
   hand-written.
2. **The vocabulary**: errors, plain types, the C array to slice conversion.
3. **Text**: `src/text.zig` (which encoding a slice is in), `src/source.zig` (a
   paragraph's text and its offsets as UTF-8), `src/script.zig` (UAX #24).
4. **The allocator bridge**, `src/memory.zig`.
5. **Fonts and paragraphs**: `src/face.zig`, `src/paragraph.zig`.
6. **Shaping**, `src/shaper.zig`, and the package, `src/ztypeset.zig`.

The C boundary in `ffi/` exists because FreeType's `FT_FaceRec` and
`FT_GlyphSlotRec` are large, nested and conditional on FreeType's configuration
macros. Mirrored in Zig, a release that moved a field would be silent memory
corruption; behind a C boundary the C compiler reads the real headers, and only
small structs of ztypeset's own cross into Zig.

The package takes no build option but the target and mode, so two packages that
depend on it get one instance. The tests build a second set of libraries with
the C under Zig's undefined-behaviour sanitizer, whose runtime Zig links only
into a compilation that is itself sanitized.

## The upstreams

| | FreeType | HarfBuzz | xenoglyph |
|---|---|---|---|
| Version | 2.15.0 (`VER-2-15-0`) | 15.2.0 | 0.6.3 |
| Released | 2026-10-11 | 2026-11-19 | |
| Commit | `37515cf56ba3349656049edbed89ffc6f6466f2d` | `ed51d202cfd0c29372d3ee056eb0dc715688a410` | `499a3ff84764b9f3db0c8dabc151cab5136a0d79` |
| Licence | FreeType License | Old MIT | MIT |

The newest releases as of 2026-12-21 (their GitHub repositories). `build.zig.zon`
pins each by hash. HarfBuzz is compiled with `patches/harfbuzz`, one
upstream commit made after 15.2.0: a constant that Windows' C runtime 10.0.19041
defines in a way Clang refuses. FreeType is compiled with `patches/freetype`: three
upstream commits made after 2.15.0, each naming
its commit, and one fix of ztypeset's own, which belongs upstream too.

- `0001` and `0002`: the autohinter goes on without its reverse character map
  and reads through null; a hash table loses its nodes when it cannot grow.
  `src/testing/faults.zig` crashed there on 2.15.0 as released (2026-12-22).
- `0003`: a format 4 character map read past its table.
- `0004`, not upstream as of 2026-12-22: the signed distance field renderer leaks
  its shape when an allocation is refused, which the same sweep found.

HarfBuzz's pin is the archive of its `src/` tree alone, by git tree id: the
whole archive holds a symbolic link, which `zig fetch` cannot create on Windows without a privilege.

What compiles is an explicit list in `build.zig`, never a glob, and only headers
whose implementation is in it are installed; `src/testing/headers.zig` links
every function they declare.

FreeType is reduced: `ffi/ztypeset_ftmodules.h` names the modules and
`ffi/ztypeset_ftoption.h` includes upstream's options and changes a few. Dropped
are Type 1, CID, Type 42, PFR, Windows FNT, PCF, BDF, the monochrome rasteriser,
OT-SVG, zlib (and WOFF with it) and Mac resource forks, with their heuristics
over untrusted bytes. `ffi/ztypeset_abi.c` fails the build if a switch that is
off comes back on.

Moving a pin: read the release notes between the two versions, change the url
and hash, drop the patches the release has, compare the source and header lists
with the new tree, update the versions `src/testing/layout.zig` asserts, and run
the gate. A golden result that moved is a changed layout for every consumer:
read it before accepting it.

## Handles

`Font` is one parsed image and `Face` is that font at one size, as both
upstreams divide them (`hb_face_t` and `hb_font_t`, `FT_Face` and `FT_Size`), so
a second size costs a size and not a parse.

FreeType keeps one glyph slot per `FT_Face`, which faces of a font share, and
the next load through any of them frees what it held. `renderGlyph` therefore
copies the glyph into a buffer its face owns, tightly packed and top-down. The
pixels are valid until the next `renderGlyph` on the same face, whatever its
siblings do.

There is no destruction order. `FT_Done_Library` frees every face registered
with it, so a library released first would leave its fonts reading freed memory;
each handle counts what is alive under it and the last release frees.

A handle is released once. A second release reads freed memory, and nothing can
say so without reading it.

## Threads

- A `Library`, its fonts and their faces belong to one thread. Use a library per
  thread.
- A `Shaper` runs one call at a time.
- A `Paragraph` and a `Line` are immutable and readable from any thread.
- `setAllocator` changes process-wide state without a lock: call it before other
  threads use ztypeset. The allocator itself must be thread-safe if they do.

## Text

The algorithms are xenoglyph's, in place of SheenBidi 3.0.0 and libunibreak 7.0.
Failures on the Unicode 18.0.0 conformance files, by one harness over both
(2026-12-22):

| | Cases | C libraries | xenoglyph |
|---|---|---|---|
| BidiTest | 770241 | 1514 | 0 |
| BidiCharacterTest | 91707 | 0 | 0 |
| LineBreakTest | 19346 | 1179 | 0 |
| GraphemeBreakTest | 853 | 19 | 0 |
| WordBreakTest | 1944 | 3 | 0 |

**Runs, not lines.** ztypeset says where a line may break; where one does needs
a width, which is not a property of text.

**`shapeRun` takes the paragraph.** An offset means something only against the
buffer it was computed from, and a slice passed with offsets into the whole
gives text that is almost right. The run carries the direction and script, so
`ShapeParams` may not, and the text was validated when the paragraph was made,
so it is not walked again for each run (`ztypesetShaperShapeWellFormed`).

**A line is reordered on its own.** UAX #9 resolves levels over the paragraph
and applies rules L1 and L2 per line. The difference is the space between two
right-to-left words, which the paragraph puts in the middle and the line at its
end.

**A shaping run is a visual run split where the script changes.** Inside a
right-to-left visual run the pieces come out in reverse.

**Offsets.** xenoglyph works on UTF-8. A UTF-16 or UTF-32 paragraph is
transcoded once and keeps the map between the two, and every offset reported is
in the caller's code units. A break is reported per code unit: entry `i` is the
boundary after unit `i`, and the last entry of `lineBreaks` is always
`.mandatory`.

**Scripts.** A Common or Inherited character joins the run around it, and a
closing bracket takes the script its opening one was in, as UAX #24 5.1 and 5.2
advise.

**Mirroring** (rule L4) is HarfBuzz's, applied when it shapes.

**Malformed text** is `error.InvalidText` in every encoding. HarfBuzz would
substitute U+FFFD, which hides a corrupt localisation table.

## Allocation

A paragraph and its lines take a `std.mem.Allocator`. The rest goes through
`setAllocator`:

| | Seam | Scope |
|---|---|---|
| FreeType | `FT_MemoryRec` per `FT_Library` | the allocator installed when the `Library` was made |
| HarfBuzz | four macros, at compile time | process-wide |

Both free with a bare pointer, so each block carries a header of sixteen bytes
on a 64-bit target: its size, its alignment and which installed allocator made
it. A free or a grow goes to that allocator, whatever is installed by then, so
replacing the allocator with live handles is defined. A block released through
the wrong one, a defect in ztypeset, stops the process with exit code
`ZTYPESET_EXIT_ALLOCATOR_MISMATCH` (70) rather than corrupt a heap. Each distinct
allocator installed costs one small `malloc` that is never freed.

A `reallocate` that returns null declines; it does not report failure. ztypeset
then allocates, copies and frees. HarfBuzz treats a failed allocation as a
reason to skip optional work, so passing the null on would shape Arabic as
unjoined letters without an error. A shape during which any allocation was
refused is `error.OutOfMemory` for the same reason. What HarfBuzz did without
stays missing from that font, and so does the map FreeType's autohinter moves
marks by, so the font answers `error.OutOfMemory` to every later shape, metric,
glyph, name and face: release it and create it again.

HarfBuzz keeps caches for the life of the process, and `-DHB_NO_ATEXIT` keeps it
from freeing them in an exit handler that could outlive the host's allocator.
`setAllocator` fills them first (`warmup`), so a counting allocator sees a
balanced heap. Three need a font: the font functions behind
`use_freetype_metrics`, one entry per language tag shaped with or named in a font
whose instance names are read, and the pen of a font with a VARC table. Use each
once before installing if you count.

## Untrusted input

A font is bytes from anywhere. FreeType and HarfBuzz parse it, and both are
fuzzed continuously by OSS-Fuzz (`projects/freetype2`, `projects/harfbuzz`; read
2026-08-31). ztypeset adds:

- every entry point refuses a null handle, an empty buffer, a range outside its
  text or inside a character, and a scalar that is not finite;
- a font longer than HarfBuzz's 32-bit blob length is refused, not truncated;
- a glyph whose bitmap would be over `Library.setMaxBitmap` is
  `error.BitmapTooLarge`, computed from the outline before FreeType allocates or
  draws it: a font chooses its own outlines, and at an ordinary size one glyph
  can otherwise ask for a gigabyte;
- a paragraph's UTF-8 is held to `Paragraph.Options.limit`. The analysis takes
  up to 32 bytes of working memory for each byte of text.

`src/testing/fuzz.zig` drives mutated fonts through loading, shaping and drawing
and arbitrary text through a paragraph and its lines. `src/testing/faults.zig`
refuses every allocation once. This is evidence, not proof: sign the fonts you
fetch.

`createFont` takes a `[]const u8` and not an untrusted-input wrapper because
nothing in ztypeset reads the bytes itself; they go to the parsers whole.

## Determinism

- HarfBuzz fills an unset language from the process locale. ztypeset sets it to
  `und` for the guess and clears it after, and compiles with
  `-DHB_NO_SETLOCALE`, which covers the autohinter's own use.
- `FT_Init_FreeType` reads `FREETYPE_PROPERTIES`. ztypeset uses `FT_New_Library`
  and does not call the function that reads it.
- HarfBuzz reads `HB_SHAPER_LIST`, `HB_FONT_FUNCS` and `HB_FACE_LOADER`.
  `-DHB_NO_GETENV` stops it, and the suite runs with all three set to values
  that would change its results (`tests/environment.c`).

## What the upstreams do

Behaviour a caller or a new pin can trip on; each was found by running the code.

**FreeType**

- Face metrics are rounded to whole pixels and glyph metrics are not
  (`GRID_FIT_METRICS`): 18.0 and 18.5 pixels report the same line height.
- `FT_Set_Var_Design_Coordinates` updates the design metrics and not the scaled
  ones, so `setVariations` sets each face's size again.
- The SDF renderer reports 255 grey levels where the others report 256. Both use
  the whole byte.
- A subpixel bitmap counts its width (or its height) in samples. `GlyphBitmap`
  is in pixels in every format, and `pitch * height` is the buffer.
- `underlinePosition` is the middle of the stroke in `FaceMetrics` and its top
  edge in `Face.metric`, which is HarfBuzz's.
- The autohinter takes its coverage from GSUB (`FT_CONFIG_OPTION_USE_HARFBUZZ`):
  a glyph only shaping reaches, such as an Arabic medial form, is otherwise
  hinted against no script. This is why `freetype` needs `harfbuzz` at link time.
- Bitmap strikes (CBDT, sbix) need libpng and are not decoded.

**HarfBuzz**

- `hb_face_create` returns a face with no tables for bytes it refuses, and shapes
  everything as `.notdef`. ztypeset uses `hb_face_create_or_fail`.
- `hb_ft_font_set_funcs` opens an `FT_Face` of its own; `hb_ft_font_create` uses
  the one it is given, with hinting off unless its load flags are set.
- `hb_ft_font_changed` does not carry variation coordinates in this
  configuration, so ztypeset sets them on the font itself.

## The declarations, held to the header

`src/testing/abi.zig` translates `ffi/ztypeset.h`, in the tests only, and
compares it with `src/c.zig` at compile time in both directions: every function,
struct field and enumerator. `ztypesetAbiLayout` reports the sizes and offsets
the C compiler chose, and `ztypesetAbiProbe` writes a different value into every
field, which is what catches two fields of one type swapped.
`ffi/ztypeset_abi.c` asserts what the boundary assumes of the upstream types.
`ci/coverage.zig` holds every entry point to a Zig caller and a null call.

## The guards, held to what they guard

A guard that passes looks exactly like one that checks nothing.
`bay check-mutations` plants each defect of `ci/mutations.zon` in a copy of the
sources, or leaves a macro, a source or a patch out of the build, and requires
the refusal the defect names: the compiler's or the linker's error, the failure
of one named test, or what a C program prints. `-Dmutation=<text>` plants the
defects whose name holds the text, `-Dmutation-half=0` or `1` every other
one, as the two hosted jobs do.
