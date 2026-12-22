const std = @import("std");
const Compile = std.Build.Step.Compile;
const LazyPath = std.Build.LazyPath;

//=============================================================================
// What is compiled.
//
// Every list is explicit: a glob would silently compile what the next upstream
// drops in, and silently stop compiling a file it renamed.
//=============================================================================

/// FreeType, reduced to the modules `ffi/ztypeset_ftmodules.h` registers; the
/// linker holds the two in step. Each `.c` is one of FreeType's own aggregate
/// translation units.
const freetype_sources = [_][]const u8{
    "src/base/ftbase.c",
    "src/base/ftbbox.c",
    "src/base/ftbitmap.c",
    "src/base/ftdebug.c",
    "src/base/ftinit.c",
    "src/base/ftmm.c",
    "src/base/ftsystem.c",
    "src/base/ftfstype.c",
    "src/base/ftglyph.c",
    "src/base/ftpatent.c",
    "src/base/ftstroke.c",
    "src/autofit/autofit.c",
    "src/pshinter/pshinter.c",
    "src/truetype/truetype.c",
    "src/cff/cff.c",
    "src/sfnt/sfnt.c",
    "src/psaux/psaux.c",
    "src/psnames/psnames.c",
    "src/smooth/smooth.c",
    "src/sdf/sdf.c",
};

/// The public FreeType headers whose implementation is in `freetype_sources`.
/// src/testing/headers.zig links every function they declare.
const freetype_public_headers = [_][]const u8{
    "freetype.h",
    "ftadvanc.h",
    "ftbbox.h",
    "ftbitmap.h",
    "ftchapters.h",
    "ftcolor.h",
    "ftdriver.h",
    "fterrdef.h",
    "fterrors.h",
    "ftfntfmt.h",
    "ftglyph.h",
    "ftimage.h",
    "ftincrem.h",
    "ftlcdfil.h",
    "ftlist.h",
    "ftlogging.h",
    "ftmm.h",
    "ftmodapi.h",
    "ftmoderr.h",
    "ftoutln.h",
    "ftparams.h",
    "ftrender.h",
    "ftsizes.h",
    "ftsnames.h",
    "ftstroke.h",
    "ftsystem.h",
    "fttrigon.h",
    "fttypes.h",
    "ttnameid.h",
    "tttables.h",
    "tttags.h",
};

/// HarfBuzz: upstream's `src/harfbuzz.cc` manifest without the platform
/// integrations, listed one by one so a unit that appears or disappears
/// upstream is a link error.
const harfbuzz_sources = [_][]const u8{
    "OT/Var/VARC/VARC.cc",
    "hb-aat-layout.cc",
    "hb-aat-map.cc",
    "hb-blob.cc",
    "hb-buffer-serialize.cc",
    "hb-buffer-verify.cc",
    "hb-buffer.cc",
    "hb-common.cc",
    "hb-draw.cc",
    "hb-face-builder.cc",
    "hb-face.cc",
    "hb-fallback-shape.cc",
    "hb-font.cc",
    "hb-ft.cc",
    "hb-map.cc",
    "hb-number.cc",
    "hb-ot-cff1-table.cc",
    "hb-ot-cff2-table.cc",
    "hb-ot-color.cc",
    "hb-ot-face.cc",
    "hb-ot-fetch.cc",
    "hb-ot-font.cc",
    "hb-ot-layout.cc",
    "hb-ot-map.cc",
    "hb-ot-math.cc",
    "hb-ot-meta.cc",
    "hb-ot-metrics.cc",
    "hb-ot-name.cc",
    "hb-ot-shape-fallback.cc",
    "hb-ot-shape-normalize.cc",
    "hb-ot-shape.cc",
    "hb-ot-shaper-arabic.cc",
    "hb-ot-shaper-default.cc",
    "hb-ot-shaper-hangul.cc",
    "hb-ot-shaper-hebrew.cc",
    "hb-ot-shaper-indic-table.cc",
    "hb-ot-shaper-indic.cc",
    "hb-ot-shaper-khmer.cc",
    "hb-ot-shaper-myanmar.cc",
    "hb-ot-shaper-syllabic.cc",
    "hb-ot-shaper-thai.cc",
    "hb-ot-shaper-use.cc",
    "hb-ot-shaper-vowel-constraints.cc",
    "hb-ot-tag.cc",
    "hb-ot-var.cc",
    "hb-outline.cc",
    "hb-paint-bounded.cc",
    "hb-paint-extents.cc",
    "hb-paint.cc",
    "hb-set.cc",
    "hb-shape-plan.cc",
    "hb-shape.cc",
    "hb-shaper.cc",
    "hb-static.cc",
    "hb-style.cc",
    "hb-ucd.cc",
    "hb-unicode.cc",
};

/// The public HarfBuzz headers whose units are in `harfbuzz_sources`. The
/// subset, raster, vector and GPU headers belong to libraries of their own.
const harfbuzz_public_headers = [_][]const u8{
    "hb-aat-layout.h",
    "hb-aat.h",
    "hb-blob.h",
    "hb-buffer.h",
    "hb-common.h",
    "hb-deprecated.h",
    "hb-draw.h",
    "hb-face.h",
    "hb-font.h",
    "hb-ft.h",
    "hb-map.h",
    "hb-ot-color.h",
    "hb-ot-deprecated.h",
    "hb-ot-fetch.h",
    "hb-ot-font.h",
    "hb-ot-layout.h",
    "hb-ot-math.h",
    "hb-ot-meta.h",
    "hb-ot-metrics.h",
    "hb-ot-name.h",
    "hb-ot-shape.h",
    "hb-ot-var.h",
    "hb-ot.h",
    "hb-paint.h",
    "hb-script-list.h",
    "hb-set.h",
    "hb-shape-plan.h",
    "hb-shape.h",
    "hb-style.h",
    "hb-unicode.h",
    "hb-version.h",
    "hb.h",
};

/// libunibreak. Five of its tables are included by the unit that reads them.
const libunibreak_sources = [_][]const u8{
    "src/eastasianwidthdef.c",
    "src/emojidef.c",
    "src/graphemebreak.c",
    "src/linebreak.c",
    "src/linebreakdata.c",
    "src/linebreakdef.c",
    "src/unibreakbase.c",
    "src/unibreakdef.c",
    "src/wordbreak.c",
};

/// SheenBidi, without its unity wrapper.
const sheenbidi_sources = [_][]const u8{
    "Source/API/SBAlgorithm.c",
    "Source/API/SBAllocator.c",
    "Source/API/SBAttributeList.c",
    "Source/API/SBAttributeRegistry.c",
    "Source/API/SBBase.c",
    "Source/API/SBCodepoint.c",
    "Source/API/SBCodepointSequence.c",
    "Source/API/SBLine.c",
    "Source/API/SBLog.c",
    "Source/API/SBMirrorLocator.c",
    "Source/API/SBParagraph.c",
    "Source/API/SBScriptLocator.c",
    "Source/API/SBText.c",
    "Source/API/SBTextConfig.c",
    "Source/API/SBTextIterators.c",
    "Source/Core/List.c",
    "Source/Core/Memory.c",
    "Source/Core/Object.c",
    "Source/Core/Once.c",
    "Source/Data/BidiTypeLookup.c",
    "Source/Data/GeneralCategoryLookup.c",
    "Source/Data/PairingLookup.c",
    "Source/Data/ScriptLookup.c",
    "Source/Script/ScriptStack.c",
    "Source/Text/AttributeDictionary.c",
    "Source/Text/AttributeManager.c",
    "Source/UBA/BidiChain.c",
    "Source/UBA/BracketQueue.c",
    "Source/UBA/IsolatingRun.c",
    "Source/UBA/LevelRun.c",
    "Source/UBA/RunQueue.c",
    "Source/UBA/StatusStack.c",
};

/// The C boundary, one translation unit per concern.
const ztypeset_sources = [_][]const u8{
    "ffi/ztypeset_core.c",
    "ffi/ztypeset_face.c",
    "ffi/ztypeset_shape.c",
    "ffi/ztypeset_bidi.c",
    "ffi/ztypeset_raster.c",
    "ffi/ztypeset_abi.c",
};

//=============================================================================
// How it is compiled.
//=============================================================================

/// Tells FreeType it is being compiled, and points it at the configuration in
/// `ffi/`. Every unit that includes a FreeType header needs these, or it sees
/// a FreeType other than the one that was compiled.
const freetype_defines = [_][]const u8{
    "-DFT2_BUILD_LIBRARY",
    "-DFT_CONFIG_OPTIONS_H=<ztypeset_ftoption.h>",
    "-DFT_CONFIG_MODULES_H=<ztypeset_ftmodules.h>",
};

const harfbuzz_defines = [_][]const u8{
    "-DHAVE_FREETYPE=1",
    // Its process-lifetime caches are not freed at exit: an atexit handler
    // calling the installed allocator would run after a host has torn its
    // allocator down. ztypesetWarmup() fills them before a host audits.
    "-DHB_NO_ATEXIT",
    // HB_SHAPER_LIST and HB_FONT_FUNCS change what is rendered, and
    // HB_FACE_LOADER would for a face opened by name. With this no
    // environment variable is read; the tests run with all three set.
    "-DHB_NO_GETENV",
    // hb_language_get_default() asks the C library's locale, and the
    // autohinter reaches it. With this the answer is "C" on every host.
    "-DHB_NO_SETLOCALE",
    // The allocator seam, which is compile-time: ffi/ztypeset_core.c defines
    // these four.
    "-Dhb_malloc_impl=ztypeset_hb_malloc",
    "-Dhb_calloc_impl=ztypeset_hb_calloc",
    "-Dhb_realloc_impl=ztypeset_hb_realloc",
    "-Dhb_free_impl=ztypeset_hb_free",
};

/// Microsoft's standard library headers assume exceptions, so the MSVC ABI
/// keeps the defaults.
const cxx_msvc = [_][]const u8{"-std=c++17"};
const cxx_other = [_][]const u8{ "-std=c++17", "-fno-exceptions", "-fno-rtti" };
const c_base = [_][]const u8{"-std=c11"};

/// For the package's own C, never an upstream's. A callback takes the
/// parameters its signature has, read or not.
const warnings = [_][]const u8{ "-Wall", "-Wextra", "-Werror", "-Wno-unused-parameter" };

/// What a project that depends on ztypeset builds: the static `ztypeset`
/// library with the upstreams it links, and the `ztypeset` module over it.
pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const libraries = Libraries.create(b, target, optimize, .off);
    // Registered unconditionally: `std.Build.Dependency.artifact` scans the
    // dependency's install step. A dependency's install step runs only when
    // something depends on it, so a consumer's prefix stays clean.
    //
    // freetype and harfbuzz are linked beside ztypeset, never alone: the
    // autohinter calls HarfBuzz, and HarfBuzz's allocator is ztypeset's.
    for (libraries.all()) |lib| b.installArtifact(lib);

    // No include path: the externs are hand-written, so nothing Zig-side
    // translates C.
    const module = b.addModule("ztypeset", .{
        .root_source_file = b.path("src/ztypeset.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    module.linkLibrary(libraries.ztypeset);
}

/// The C libraries of one configuration.
const Libraries = struct {
    ztypeset: *Compile,
    freetype: *Compile,
    harfbuzz: *Compile,
    sheenbidi: *Compile,
    unibreak: *Compile,

    /// `sanitize` is `.off` in what ships: Zig's C sanitizer calls into a
    /// runtime linked only into a compilation that is itself sanitized.
    fn create(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize, sanitize: std.zig.SanitizeC) Libraries {
        const upstreams: Upstreams = .of(b);
        const c: Configuration = .{ .b = b, .target = target, .optimize = optimize, .sanitize = sanitize, .upstreams = upstreams };
        const freetype = c.freetype();
        const harfbuzz = c.harfbuzz(freetype);
        const sheenbidi = c.sheenbidi();
        const unibreak = c.unibreak();
        const lib = c.library("ztypeset");
        c.addBoundary(lib.root_module, &.{ freetype, harfbuzz, sheenbidi, unibreak });
        lib.installHeader(b.path("ffi/ztypeset.h"), "ztypeset.h");
        return .{ .ztypeset = lib, .freetype = freetype, .harfbuzz = harfbuzz, .sheenbidi = sheenbidi, .unibreak = unibreak };
    }

    fn all(l: Libraries) [5]*Compile {
        return .{ l.ztypeset, l.freetype, l.harfbuzz, l.sheenbidi, l.unibreak };
    }
};

/// Where each upstream's tree is.
const Upstreams = struct {
    freetype: LazyPath,
    harfbuzz: LazyPath,
    sheenbidi: LazyPath,
    unibreak: LazyPath,

    fn of(b: *std.Build) Upstreams {
        return .{
            .freetype = b.path("libs/freetype"),
            .harfbuzz = b.path("libs/harfbuzz/src"),
            .sheenbidi = b.path("libs/sheenbidi"),
            .unibreak = b.path("libs/libunibreak"),
        };
    }
};

const Configuration = struct {
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    sanitize: std.zig.SanitizeC,
    upstreams: Upstreams,

    fn library(c: Configuration, name: []const u8) *Compile {
        return c.b.addLibrary(.{
            .name = name,
            .linkage = .static,
            .root_module = c.b.createModule(.{ .target = c.target, .optimize = c.optimize, .link_libc = true, .sanitize_c = c.sanitize }),
        });
    }

    fn freetype(c: Configuration) *Compile {
        const b = c.b;
        const lib = c.library("freetype");
        const include = c.upstreams.freetype.path(b, "include");
        lib.root_module.addIncludePath(include);
        lib.root_module.addIncludePath(b.path("ffi"));
        lib.root_module.addCSourceFiles(.{ .root = c.upstreams.freetype, .files = &freetype_sources, .flags = &(c_base ++ freetype_defines) });
        // Header by header: include/freetype holds internal/ too, which
        // upstream does not install.
        lib.installHeader(include.path(b, "ft2build.h"), "ft2build.h");
        lib.installHeadersDirectory(include.path(b, "freetype/config"), "freetype/config", .{ .include_extensions = &.{".h"} });
        for (freetype_public_headers) |header| {
            const path = b.fmt("freetype/{s}", .{header});
            lib.installHeader(include.path(b, path), path);
        }
        return lib;
    }

    fn harfbuzz(c: Configuration, freetype_lib: *Compile) *Compile {
        const b = c.b;
        const lib = c.library("harfbuzz");
        const msvc = c.target.result.abi == .msvc;
        if (!msvc) lib.root_module.link_libcpp = true;
        lib.root_module.addIncludePath(c.upstreams.harfbuzz);
        lib.root_module.addIncludePath(c.upstreams.freetype.path(b, "include"));
        lib.root_module.addIncludePath(b.path("ffi"));
        lib.root_module.addCSourceFiles(.{
            .root = c.upstreams.harfbuzz,
            .files = &harfbuzz_sources,
            .flags = if (msvc) &(cxx_msvc ++ freetype_defines ++ harfbuzz_defines) else &(cxx_other ++ freetype_defines ++ harfbuzz_defines),
        });
        lib.root_module.linkLibrary(freetype_lib);
        // At the include root, where the `#include <hb.h>` HarfBuzz documents
        // resolves without pkg-config.
        for (harfbuzz_public_headers) |header| lib.installHeader(c.upstreams.harfbuzz.path(b, header), header);
        return lib;
    }

    fn sheenbidi(c: Configuration) *Compile {
        const b = c.b;
        const lib = c.library("sheenbidi");
        lib.root_module.addIncludePath(c.upstreams.sheenbidi.path(b, "Headers"));
        lib.root_module.addIncludePath(c.upstreams.sheenbidi.path(b, "Source"));
        lib.root_module.addCSourceFiles(.{ .root = c.upstreams.sheenbidi, .files = &sheenbidi_sources, .flags = &.{"-std=c99"} });
        lib.installHeadersDirectory(c.upstreams.sheenbidi.path(b, "Headers"), "", .{ .include_extensions = &.{".h"} });
        return lib;
    }

    fn unibreak(c: Configuration) *Compile {
        const b = c.b;
        const lib = c.library("unibreak");
        lib.root_module.addIncludePath(c.upstreams.unibreak.path(b, "src"));
        lib.root_module.addCSourceFiles(.{ .root = c.upstreams.unibreak, .files = &libunibreak_sources, .flags = &.{"-std=c99"} });
        lib.installHeadersDirectory(c.upstreams.unibreak.path(b, "src"), "", .{
            .include_extensions = &.{ "linebreak.h", "graphemebreak.h", "wordbreak.h", "unibreakbase.h" },
        });
        return lib;
    }

    /// Compiles the package's own C into `module`, over `upstreams`.
    fn addBoundary(c: Configuration, module: *std.Build.Module, upstream_libs: []const *Compile) void {
        const b = c.b;
        if (c.target.result.abi != .msvc) module.link_libcpp = true;
        module.addIncludePath(b.path("ffi"));
        module.addIncludePath(c.upstreams.freetype.path(b, "include"));
        module.addIncludePath(c.upstreams.harfbuzz);
        module.addIncludePath(c.upstreams.sheenbidi.path(b, "Headers"));
        module.addIncludePath(c.upstreams.unibreak.path(b, "src"));
        module.addCSourceFiles(.{ .root = b.path(""), .files = &ztypeset_sources, .flags = &(c_base ++ freetype_defines ++ warnings) });
        for (upstream_libs) |lib| module.linkLibrary(lib);
    }
};

/// The package's development: its tests, examples and checks, under
/// preflight's gate. Run through bay. The package is reached as a dependency,
/// the way a consumer reaches it, so the artifacts, their installed headers
/// and the module are the ones a consumer gets.
pub fn dev(b: *std.Build, tools: type) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const preflight = tools.preflight;
    const package = b.dependency("ztypeset", .{ .target = target, .optimize = optimize });
    const p = package.builder;
    const filters: []const []const u8 = if (b.option([]const u8, "test-filter", "Select tests by name")) |filter| b.allocator.dupe([]const u8, &.{filter}) catch @panic("OOM") else &.{};

    const suite: Suite = .{
        .b = b,
        .p = p,
        .package = package,
        .target = target,
        .optimize = optimize,
        .filters = filters,
        .shakedown = b.dependency("shakedown", .{ .target = target, .optimize = optimize }).module("shakedown"),
        .fonts = b.createModule(.{ .root_source_file = p.path("tests/fonts.zig"), .target = target, .optimize = optimize }),
        .test_step = b.step("test", "Run the tests, against the sanitized C and against the C a consumer gets"),
        .check_step = b.step("check", "Compile the tests and examples without running them"),
        // The one binary the hardened tier fuzzes: Zig keeps a fuzz test's
        // corpus by its name, so two binaries would contend for one.
        .ubsan_step = b.step("test-ubsan", "Run the Zig tests against the sanitized C alone"),
        .c_step = b.step("test-c", "Run the C tests alone"),
    };
    suite.add(.full);
    suite.add(.off);
    suite.addExamples();

    for (checks) |c| withAegis(p, preflight.addCheck(b, p, c.name, c.source));
    preflight.addCi(b, p, .{
        .tests = suite.test_step,
        .hardened = .{ .fuzz_step = "test-ubsan", .tsan_step = "test-ubsan" },
        .bench = .{
            .programs = &.{.{ .name = "ztypeset-bench", .source = "bench/binding.zig" }},
            .imports = preflight.Bench.importsFrom(benchImports),
            .target = target,
            .optimize = optimize,
        },
    });
    preflight.addConsumerCheck(b, p, .{ .package = "ztypeset", .program = p.path("ci/consumer.zig") });
}

const Suite = struct {
    b: *std.Build,
    p: *std.Build,
    package: *std.Build.Dependency,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    filters: []const []const u8,
    shakedown: *std.Build.Module,
    fonts: *std.Build.Module,
    test_step: *std.Build.Step,
    check_step: *std.Build.Step,
    ubsan_step: *std.Build.Step,
    c_step: *std.Build.Step,

    /// Every test over one build of the C: `.full` is Zig's undefined
    /// behaviour sanitizer, `.off` the artifacts a consumer gets.
    fn add(s: Suite, sanitize: std.zig.SanitizeC) void {
        const sanitized = sanitize == .full;
        const libraries: Libraries = if (sanitized) .create(s.p, s.target, s.optimize, sanitize) else .{
            .ztypeset = s.package.artifact("ztypeset"),
            .freetype = s.package.artifact("freetype"),
            .harfbuzz = s.package.artifact("harfbuzz"),
            .sheenbidi = s.package.artifact("sheenbidi"),
            .unibreak = s.package.artifact("unibreak"),
        };
        const suffix = if (sanitized) "-ubsan" else "";

        const tests = s.b.addTest(.{
            .name = s.b.fmt("ztypeset-tests{s}", .{suffix}),
            .filters = s.filters,
            .root_module = s.b.createModule(.{
                .root_source_file = s.p.path("src/tests.zig"),
                .target = s.target,
                .optimize = s.optimize,
                .link_libc = true,
                .sanitize_c = sanitize,
                .imports = &.{
                    .{ .name = "fonts", .module = s.fonts },
                    .{ .name = "shakedown", .module = s.shakedown },
                    .{ .name = "ztypeset_h", .module = s.translated(libraries, "ffi/ztypeset.h") },
                    .{ .name = "upstream_h", .module = s.translated(libraries, "tests/upstream.h") },
                },
            }),
        });
        tests.root_module.linkLibrary(libraries.ztypeset);
        // Zig bundles the sanitizer's runtime by itself only in Debug.
        tests.bundle_ubsan_rt = sanitized;
        s.check_step.dependOn(&tests.step);
        s.hostileEnvironment(tests);
        const run = s.b.addRunArtifact(tests);
        s.test_step.dependOn(&run.step);
        if (sanitized) s.ubsan_step.dependOn(&run.step);

        const font = "tests/fonts/NotoSansHebrew-Regular.ttf";
        const smoke = s.program(libraries, sanitize, "smoke", suffix);
        smoke.root_module.addCSourceFile(.{ .file = s.p.path("tests/c_smoke.c"), .flags = &(c_base ++ warnings) });
        s.hostileEnvironment(smoke);
        const run_smoke = s.runC(smoke);
        run_smoke.addFileArg(s.p.path(font));

        const sweep = s.program(libraries, sanitize, "null-sweep", suffix);
        sweep.root_module.addCSourceFile(.{ .file = s.p.path("tests/null_sweep.c"), .flags = &(c_base ++ warnings) });
        s.runC(sweep).addFileArg(s.p.path(font));

        // The helpers ztypeset.h does not declare, reached by compiling the
        // boundary's units into the test.
        const internal = s.b.addExecutable(.{
            .name = s.b.fmt("ztypeset-c-internal{s}", .{suffix}),
            .root_module = s.cModule(sanitize),
        });
        internal.bundle_ubsan_rt = sanitized;
        const c: Configuration = .{ .b = s.p, .target = s.target, .optimize = s.optimize, .sanitize = sanitize, .upstreams = .of(s.p) };
        c.addBoundary(internal.root_module, &.{ libraries.freetype, libraries.harfbuzz, libraries.sheenbidi, libraries.unibreak });
        internal.root_module.addCSourceFile(.{ .file = s.p.path("tests/c_internal.c"), .flags = &(c_base ++ freetype_defines ++ warnings) });
        _ = s.runC(internal);
    }

    /// What sets HarfBuzz's environment variables to values that change what it
    /// does: with HB_NO_GETENV they change nothing.
    fn hostileEnvironment(s: Suite, exe: *Compile) void {
        exe.root_module.addCSourceFile(.{ .file = s.p.path("tests/environment.c"), .flags = &(c_base ++ warnings) });
    }

    /// A header read through the installed headers alone.
    fn translated(s: Suite, libraries: Libraries, header: []const u8) *std.Build.Module {
        const step = s.b.addTranslateC(.{ .root_source_file = s.p.path(header), .target = s.target, .optimize = s.optimize });
        for (libraries.all()) |lib| step.addIncludePath(lib.getEmittedIncludeTree());
        return step.createModule();
    }

    fn cModule(s: Suite, sanitize: std.zig.SanitizeC) *std.Build.Module {
        return s.b.createModule(.{ .target = s.target, .optimize = s.optimize, .link_libc = true, .sanitize_c = sanitize });
    }

    /// A C test against the installed library, sanitized as it is.
    fn program(s: Suite, libraries: Libraries, sanitize: std.zig.SanitizeC, name: []const u8, suffix: []const u8) *Compile {
        const exe = s.b.addExecutable(.{ .name = s.b.fmt("ztypeset-c-{s}{s}", .{ name, suffix }), .root_module = s.cModule(sanitize) });
        exe.bundle_ubsan_rt = sanitize == .full;
        exe.root_module.linkLibrary(libraries.ztypeset);
        return exe;
    }

    fn runC(s: Suite, exe: *Compile) *std.Build.Step.Run {
        s.check_step.dependOn(&exe.step);
        const run = s.b.addRunArtifact(exe);
        s.c_step.dependOn(&run.step);
        s.test_step.dependOn(&run.step);
        return run;
    }

    /// Built and run against the module a consumer gets. README.md quotes
    /// their regions (`bay docs`).
    fn addExamples(s: Suite) void {
        const step = s.b.step("examples", "Build and run the examples");
        for (example_sources) |source| {
            const example = s.b.addExecutable(.{
                .name = std.Io.Dir.path.stem(source),
                .root_module = s.b.createModule(.{
                    .root_source_file = s.p.path(source),
                    .target = s.target,
                    .optimize = s.optimize,
                    .imports = &.{
                        .{ .name = "ztypeset", .module = s.package.module("ztypeset") },
                        .{ .name = "fonts", .module = s.fonts },
                    },
                }),
            });
            step.dependOn(&s.b.addRunArtifact(example).step);
            s.check_step.dependOn(&example.step);
        }
        s.test_step.dependOn(step);
    }
};

/// What the bench imports, in the mode it builds in. `baseline` is the same
/// work in C against FreeType and HarfBuzz themselves (bench/baseline.c).
fn benchImports(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) []const std.Build.Module.Import {
    const package = b.dependency("ztypeset", .{ .target = target, .optimize = optimize });
    const p = package.builder;
    const ztypeset = package.module("ztypeset");
    const baseline = b.createModule(.{
        .root_source_file = p.path("bench/baseline.zig"),
        .target = target,
        .optimize = optimize,
        .link_libc = true,
    });
    for ([_][]const u8{ "freetype", "harfbuzz" }) |name| baseline.addIncludePath(package.artifact(name).getEmittedIncludeTree());
    baseline.addCSourceFile(.{ .file = p.path("bench/baseline.c"), .flags = &(c_base ++ warnings) });
    return b.allocator.dupe(std.Build.Module.Import, &.{
        .{ .name = "ztypeset", .module = ztypeset },
        .{ .name = "baseline", .module = baseline },
        .{ .name = "fonts", .module = b.createModule(.{ .root_source_file = p.path("tests/fonts.zig"), .target = target, .optimize = optimize }) },
    }) catch @panic("OOM");
}

/// Listed rather than globbed, so the graph is what the manifest says.
const example_sources = [_][]const u8{"examples/quickstart.zig"};

/// The repository checks: each is built, its tests run, then it runs over the
/// tree. ci/preflight.json runs each as an extra check.
const checks = [_]struct { name: []const u8, source: []const u8 }{
    .{ .name = "check-coverage", .source = "ci/coverage.zig" },
    .{ .name = "check-ignored", .source = "ci/ignored.zig" },
};

/// Gives a repository check aegis, whose `own.readFile` reads a file whole
/// with a limit.
fn withAegis(p: *std.Build, exe: *Compile) void {
    exe.root_module.addImport("aegis", p.dependency("aegis", .{ .target = exe.root_module.resolved_target.?, .optimize = .debug }).module("aegis"));
}
