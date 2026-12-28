const std = @import("std");
const retrofit = @import("retrofit");
const Compile = std.Build.Step.Compile;
const LazyPath = std.Build.LazyPath;

//=============================================================================
// What is compiled.
//
// Every list is explicit: a glob would silently compile what the next release
// adds, and silently stop compiling a file it renamed.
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

/// The C boundary, one translation unit per concern.
const ztypeset_sources = [_][]const u8{
    "ffi/ztypeset_core.c",
    "ffi/ztypeset_face.c",
    "ffi/ztypeset_shape.c",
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
        .imports = &moduleImports(b, target, optimize),
    });
    module.linkLibrary(libraries.ztypeset);
}

/// What the sources under `src/` import by name.
fn moduleImports(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) [2]std.Build.Module.Import {
    return .{
        .{ .name = "aegis", .module = b.dependency("aegis", .{ .target = target, .optimize = optimize }).module("aegis") },
        .{ .name = "xenoglyph", .module = b.dependency("xenoglyph", .{ .target = target, .optimize = optimize }).module("xenoglyph") },
    };
}

/// The C libraries of one configuration.
const Libraries = struct {
    ztypeset: *Compile,
    freetype: *Compile,
    harfbuzz: *Compile,

    /// `sanitize` is `.off` in what ships: Zig's C sanitizer calls into a
    /// runtime linked only into a compilation that is itself sanitized.
    fn create(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize, sanitize: std.zig.SanitizeC) Libraries {
        const c: Configuration = .{ .b = b, .target = target, .optimize = optimize, .sanitize = sanitize, .own = b.path(""), .upstreams = .of(b) };
        const freetype = c.freetype();
        const harfbuzz = c.harfbuzz(freetype);
        const lib = c.library("ztypeset");
        c.addBoundary(lib.root_module, &.{ freetype, harfbuzz });
        lib.installHeader(c.own.path(b, "ffi/ztypeset.h"), "ztypeset.h");
        return .{ .ztypeset = lib, .freetype = freetype, .harfbuzz = harfbuzz };
    }

    fn all(l: Libraries) [3]*Compile {
        return .{ l.ztypeset, l.freetype, l.harfbuzz };
    }
};

/// Where each upstream's tree is: HarfBuzz's is its `src/` alone.
const Upstreams = struct {
    freetype: LazyPath,
    harfbuzz: LazyPath,

    fn of(b: *std.Build) Upstreams {
        return .{
            .freetype = retrofit.patched(b, b.dependency("freetype", .{}).path(""), b.path("patches/freetype")),
            .harfbuzz = retrofit.patched(b, b.dependency("harfbuzz", .{}).path(""), b.path("patches/harfbuzz")),
        };
    }
};

const Configuration = struct {
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    sanitize: std.zig.SanitizeC,
    /// The package's own sources.
    own: LazyPath,
    upstreams: Upstreams,
    freetype_files: []const []const u8 = &freetype_sources,
    harfbuzz_macros: []const []const u8 = &harfbuzz_defines,
    harfbuzz_headers: []const []const u8 = &harfbuzz_public_headers,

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
        lib.root_module.addIncludePath(c.own.path(b, "ffi"));
        lib.root_module.addCSourceFiles(.{ .root = c.upstreams.freetype, .files = c.freetype_files, .flags = &(c_base ++ freetype_defines) });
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

    /// `freetype_lib`: null where what links it brings a FreeType of its own.
    fn harfbuzz(c: Configuration, freetype_lib: ?*Compile) *Compile {
        const b = c.b;
        const lib = c.library("harfbuzz");
        const msvc = c.target.result.abi == .msvc;
        if (!msvc) lib.root_module.link_libcpp = true;
        lib.root_module.addIncludePath(c.upstreams.harfbuzz);
        lib.root_module.addIncludePath(c.upstreams.freetype.path(b, "include"));
        lib.root_module.addIncludePath(c.own.path(b, "ffi"));
        lib.root_module.addCSourceFiles(.{
            .root = c.upstreams.harfbuzz,
            .files = &harfbuzz_sources,
            .flags = std.mem.concat(b.allocator, []const u8, &.{ if (msvc) &cxx_msvc else &cxx_other, &freetype_defines, c.harfbuzz_macros }) catch @panic("OOM"),
        });
        if (freetype_lib) |linked| lib.root_module.linkLibrary(linked);
        // At the include root, where the `#include <hb.h>` HarfBuzz documents
        // resolves without pkg-config.
        for (c.harfbuzz_headers) |header| lib.installHeader(c.upstreams.harfbuzz.path(b, header), header);
        return lib;
    }

    /// Compiles the package's own C into `module`, over `upstreams`.
    fn addBoundary(c: Configuration, module: *std.Build.Module, upstream_libs: []const *Compile) void {
        const b = c.b;
        if (c.target.result.abi != .msvc) module.link_libcpp = true;
        module.addIncludePath(c.own.path(b, "ffi"));
        module.addIncludePath(c.upstreams.freetype.path(b, "include"));
        module.addIncludePath(c.upstreams.harfbuzz);
        module.addCSourceFiles(.{ .root = c.own, .files = &ztypeset_sources, .flags = &(c_base ++ freetype_defines ++ warnings) });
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
    // The sanitized half finds nothing where it does not run, and takes both C
    // libraries once more: another system's build has it in its own step alone.
    const host = b.graph.host.result;
    var sanitized = suite;
    if (target.result.os.tag != host.os.tag or target.result.cpu.arch != host.cpu.arch) {
        for ([_]**std.Build.Step{ &sanitized.test_step, &sanitized.check_step, &sanitized.c_step }) |step| step.* = suite.ubsan_step;
    }
    sanitized.add(.full);
    suite.add(.off);
    suite.addExamples();
    const mutations: Mutations = .{
        .suite = suite,
        .harfbuzz_alone = (Configuration{ .b = p, .target = target, .optimize = optimize, .sanitize = .off, .own = p.path(""), .upstreams = .of(p) }).harfbuzz(null),
        .step = b.step("check-mutations", "Plant each defect in ci/mutations.zon and require its refusal"),
        .tool_target = preflight.toolTarget(b),
        .only = b.option([]const u8, "mutation", "Plant only the defects whose name holds this") orelse "",
        .half = b.option(u1, "mutation-half", "Plant every other defect: 0 from the first, 1 from the second"),
    };
    mutations.add();

    for (checks) |c| withAegis(p, preflight.addCheck(b, p, c.name, c.source));
    preflight.addConsumerCheck(b, p, .{ .package = "ztypeset", .program = p.path("ci/consumer.zig") });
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
                    .{ .name = "ztypeset_h", .module = s.translated(&libraries.all(), s.p.path("ffi/ztypeset.h")) },
                    .{ .name = "upstream_h", .module = s.translated(&libraries.all(), s.everyHeader(&harfbuzz_public_headers)) },
                },
            }),
        });
        for (moduleImports(s.p, s.target, s.optimize)) |import| tests.root_module.addImport(import.name, import.module);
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

        const consumer = s.program(libraries, sanitize, "consumer", suffix);
        consumer.root_module.addCSourceFile(.{ .file = s.p.path("tests/c_consumer.c"), .flags = &(c_base ++ warnings) });
        for ([_]*Compile{ libraries.freetype, libraries.harfbuzz }) |lib| consumer.root_module.linkLibrary(lib);
        _ = s.runC(consumer);

        // The helpers ztypeset.h does not declare, reached by compiling the
        // boundary's units into the test.
        const internal = s.b.addExecutable(.{
            .name = s.b.fmt("ztypeset-c-internal{s}", .{suffix}),
            .root_module = s.cModule(sanitize),
        });
        internal.bundle_ubsan_rt = sanitized;
        const c: Configuration = .{ .b = s.p, .target = s.target, .optimize = s.optimize, .sanitize = sanitize, .own = s.p.path(""), .upstreams = .of(s.p) };
        c.addBoundary(internal.root_module, &.{ libraries.freetype, libraries.harfbuzz });
        internal.root_module.addCSourceFile(.{ .file = s.p.path("tests/c_internal.c"), .flags = &(c_base ++ freetype_defines ++ warnings) });
        _ = s.runC(internal);
    }

    /// What sets HarfBuzz's environment variables to values that change what it
    /// does: with HB_NO_GETENV they change nothing.
    fn hostileEnvironment(s: Suite, exe: *Compile) void {
        // An object of its own: in the fuzzed module clang would count its
        // branches in Zig's section, and Zig's fuzzer refuse the sum.
        const object = s.b.addObject(.{ .name = s.b.fmt("{s}-environment", .{exe.name}), .root_module = s.cModule(.off) });
        object.root_module.addCSourceFile(.{ .file = s.p.path("tests/environment.c"), .flags = &(c_base ++ warnings) });
        exe.root_module.addObject(object);
    }

    /// A header read through the installed headers alone.
    fn translated(s: Suite, libraries: []const *Compile, header: LazyPath) *std.Build.Module {
        const step = s.b.addTranslateC(.{ .root_source_file = header, .target = s.target, .optimize = s.optimize });
        for (libraries) |lib| step.addIncludePath(lib.getEmittedIncludeTree());
        return step.createModule();
    }

    /// A header that includes every upstream header the artifacts install, for
    /// src/testing/headers.zig: written from the lists they are installed by.
    fn everyHeader(s: Suite, harfbuzz_headers: []const []const u8) LazyPath {
        var text: std.Io.Writer.Allocating = .init(s.b.allocator);
        write(&text.writer, harfbuzz_headers) catch @panic("OOM");
        return s.b.addWriteFiles().add("upstream.h", text.written());
    }

    fn write(out: *std.Io.Writer, harfbuzz_headers: []const []const u8) !void {
        // HarfBuzz's headers refuse to be included one by one without this.
        try out.writeAll("#define HB_NO_SINGLE_HEADER_ERROR\n#include <ft2build.h>\n");
        for (freetype_public_headers) |header| {
            // The body of fterrors.h, which defines the macros it is made of.
            if (std.mem.eql(u8, header, "fterrdef.h")) continue;
            try out.print("#include <freetype/{s}>\n", .{header});
        }
        for (harfbuzz_headers) |header| try out.print("#include <{s}>\n", .{header});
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
            const run = s.b.addRunArtifact(example);
            if (std.mem.eql(u8, source, example_sources[0])) {
                example.root_module.addAnonymousImport("font.ttf", .{ .root_source_file = s.p.path("tests/fonts/NotoSans-Regular.ttf") });
                run.expectStdOutEqual("3 runs, 18 glyphs, 146 pixels wide\n");
            }
            step.dependOn(&run.step);
            s.check_step.dependOn(&example.step);
        }
        s.test_step.dependOn(step);
    }
};

/// One defect of ci/mutations.zon and what has to refuse it. ci/plant.zig reads
/// the edits; the build reads the rest.
const Mutation = struct {
    name: []const u8,
    by: enum {
        /// The compiler or the linker: a line of its errors ends in `refusal`.
        compile,
        /// The test named `refusal`, which fails.
        tests,
        /// The test named `refusal`, which panics.
        tests_abort,
        /// The test named `refusal`, which reads an address it may not.
        tests_crash,
        /// The test named `refusal`, which frees a block through the wrong
        /// allocator.
        tests_mismatch,
        /// A C program, which prints `refusal`.
        smoke,
        smoke_aborts,
        internal,
    },
    refusal: []const u8,
    /// What the build leaves out: a macro HarfBuzz is compiled with, a
    /// FreeType source or a patch.
    without: ?[]const u8 = null,
    /// A HarfBuzz header installed besides.
    installs: ?[]const u8 = null,
    edits: []const struct { file: []const u8, from: []const u8, to: []const u8 } = &.{},
};

/// A guard that passes is indistinguishable from one that checks nothing, so
/// each defect is planted in a copy of the package's sources, and that copy
/// has to be refused the way the defect names. A test or a C program is built
/// over the planted boundary and the upstreams the suite already compiled.
const Mutations = struct {
    suite: Suite,
    /// For the defects of FreeType: HarfBuzz's own code is the same in each,
    /// and takes longer to compile than all else of them.
    harfbuzz_alone: *Compile,
    step: *std.Build.Step,
    /// What ci/plant.zig is built for.
    tool_target: std.Build.ResolvedTarget,
    only: []const u8,
    /// Of the defects in their order, so the two together plant every one.
    half: ?u1,

    const path = "ci/mutations.zon";

    fn add(m: Mutations) void {
        const s = m.suite;
        const b = s.b;
        var diagnostics: std.zon.parse.Diagnostics = undefined;
        const cases = std.zon.parse.fromSlice([]const Mutation, .{
            .gpa = b.allocator,
            .arena = b.allocator,
            .source = m.configured(path),
            .diagnostics = &diagnostics,
        }) catch |err| switch (err) {
            error.ParseZon => diagnostics.fatal(path),
            error.OutOfMemory => @panic("OOM"),
        };
        const plant = b.addExecutable(.{
            .name = "plant",
            .root_module = b.createModule(.{ .root_source_file = s.p.path("ci/plant.zig"), .target = m.tool_target, .optimize = .debug }),
        });
        s.test_step.dependOn(&b.addRunArtifact(b.addTest(.{ .name = "plant-tests", .root_module = plant.root_module })).step);
        const sources = b.addWriteFiles();
        for ([_][]const u8{ "src", "ffi", "tests" }) |dir| _ = sources.addCopyDirectory(s.p.path(dir), dir, .{ .exclude_extensions = &.{".ttf"} });
        const upstream_h = s.translated(&.{ s.package.artifact("freetype"), s.package.artifact("harfbuzz") }, s.everyHeader(&harfbuzz_public_headers));

        var planted: usize = 0;
        for (cases, 0..) |case, i| {
            if (std.mem.find(u8, case.name, m.only) == null) continue;
            if (m.half) |half| if (i % 2 != half) continue;
            planted += 1;
            const run = b.addRunArtifact(plant);
            run.setName(b.fmt("plant: {s}", .{case.name}));
            run.addFileArg2(s.p.path(path), .{});
            run.addArg(case.name);
            run.addDirectoryArg2(sources.getDirectory(), .{});
            m.require(case, run.addOutputDirectoryArg2("planted", .{}), upstream_h);
        }
        if (planted == 0) m.step.dependOn(&b.addFail(b.fmt("{s} has no defect whose name holds \"{s}\"", .{ path, m.only })).step);
    }

    fn require(m: Mutations, case: Mutation, tree: LazyPath, upstream_h: *std.Build.Module) void {
        const s = m.suite;
        const b = s.b;
        var c: Configuration = .{ .b = s.p, .target = s.target, .optimize = s.optimize, .sanitize = .off, .own = s.p.path(""), .upstreams = .of(s.p) };
        var freetype = s.package.artifact("freetype");
        var harfbuzz = s.package.artifact("harfbuzz");
        var headers = upstream_h;
        if (case.without) |left_out| {
            if (without(b, &harfbuzz_defines, left_out)) |macros| {
                c.harfbuzz_macros = macros;
                harfbuzz = c.harfbuzz(freetype);
            } else if (without(b, &freetype_sources, left_out)) |files| {
                c.freetype_files = files;
                freetype = c.freetype();
                harfbuzz = m.harfbuzz_alone;
            } else {
                const patched = m.withoutPatch(case, left_out);
                var changed = c;
                changed.upstreams.freetype = patched;
                freetype = changed.freetype();
                harfbuzz = m.harfbuzz_alone;
            }
        }
        if (case.installs) |header| {
            c.harfbuzz_headers = std.mem.concat(b.allocator, []const u8, &.{ &harfbuzz_public_headers, &.{header} }) catch @panic("OOM");
            // For what it installs, which no code is compiled for.
            headers = s.translated(&.{ freetype, c.harfbuzz(freetype) }, s.everyHeader(c.harfbuzz_headers));
        }
        c.own = tree;

        const module = switch (case.by) {
            .compile, .tests, .tests_abort, .tests_crash, .tests_mismatch => m.testModule(case, tree, headers),
            .smoke, .smoke_aborts, .internal => s.cModule(.off),
        };
        c.addBoundary(module, &.{ freetype, harfbuzz });
        const refused = switch (case.by) {
            .smoke, .smoke_aborts, .internal => b.addExecutable(.{ .name = "ztypeset-planted-c", .root_module = module }),
            else => b.addTest(.{
                .name = "ztypeset-planted",
                .filters = if (case.by != .compile) b.graph.dupeStrings(&.{case.refusal}) else &.{},
                .root_module = module,
                .test_runner = .{ .path = s.p.path("ci/planted_runner.zig"), .mode = .simple },
            }),
        };
        refused.step.name = case.name;
        switch (case.by) {
            .smoke, .smoke_aborts => module.addCSourceFile(.{ .file = tree.path(b, "tests/c_smoke.c"), .flags = &(c_base ++ warnings) }),
            .internal => module.addCSourceFile(.{ .file = tree.path(b, "tests/c_internal.c"), .flags = &(c_base ++ freetype_defines ++ warnings) }),
            else => {},
        }
        if (case.by != .internal) s.hostileEnvironment(refused);
        if (case.by == .compile) {
            // What only the linker sees is seen when there is a binary to make.
            _ = refused.getEmittedBin();
            refused.expect_errors = .{ .contains = case.refusal };
            m.step.dependOn(&refused.step);
            return;
        }
        // Not as a test the build runs: a failed one is what is wanted.
        const run: *std.Build.Step.Run = .create(b, case.name);
        run.addArtifactArg2(refused, .{});
        if (case.by == .smoke or case.by == .smoke_aborts) run.addFileArg(s.p.path("tests/fonts/NotoSansHebrew-Regular.ttf"));
        // The runner names the test it begins. One that fails ends the run with
        // 1; one that takes the process with it is followed by the thread that
        // panicked, and has no exit code to expect.
        run.addCheck(switch (case.by) {
            .tests, .tests_mismatch => .{ .expect_stderr_match = b.fmt("{s}...", .{case.refusal}) },
            .tests_abort => .{ .expect_stderr_match = b.fmt("{s}...thread ", .{case.refusal}) },
            .tests_crash => .{ .expect_stderr_match = b.fmt("{s}...Segmentation fault", .{case.refusal}) },
            .smoke_aborts => .{ .expect_stderr_match = case.refusal },
            else => .{ .expect_stdout_match = case.refusal },
        });
        if (case.by == .tests) run.addCheck(.{ .expect_term = .{ .exited = 1 } });
        // ZTYPESET_EXIT_ALLOCATOR_MISMATCH.
        if (case.by == .tests_mismatch) run.addCheck(.{ .expect_term = .{ .exited = 70 } });
        m.step.dependOn(&run.step);
    }

    /// The suite's own module, but for the planted tree. The root is embedded,
    /// for the lint reads a test's root as configured.
    fn testModule(m: Mutations, case: Mutation, tree: LazyPath, upstream_h: *std.Build.Module) *std.Build.Module {
        const s = m.suite;
        const b = s.b;
        const files = b.addWriteFiles();
        const root = files.add("tests.zig", m.configured("src/tests.zig"));
        _ = files.addCopyDirectory(tree.path(b, "src"), "", .{ .exclude_extensions = &.{"tests.zig"} });
        var fonts = s.fonts;
        for (case.edits) |edit| if (std.mem.eql(u8, edit.file, "tests/fonts.zig")) {
            const beside = b.addWriteFiles();
            _ = beside.addCopyDirectory(s.p.path("tests/fonts"), "fonts", .{});
            fonts = b.createModule(.{ .root_source_file = beside.addCopyFile(tree.path(b, edit.file), "fonts.zig"), .target = s.target, .optimize = s.optimize });
        };
        const module = b.createModule(.{
            .root_source_file = root,
            .target = s.target,
            .optimize = s.optimize,
            .link_libc = true,
            .sanitize_c = .off,
            .imports = &.{
                .{ .name = "fonts", .module = fonts },
                .{ .name = "shakedown", .module = s.shakedown },
                .{ .name = "ztypeset_h", .module = s.translated(&.{}, tree.path(b, "ffi/ztypeset.h")) },
                .{ .name = "upstream_h", .module = upstream_h },
            },
        });
        for (moduleImports(s.p, s.target, s.optimize)) |import| module.addImport(import.name, import.module);
        return module;
    }

    /// FreeType with every patch but `dropped`, a path under patches/freetype.
    fn withoutPatch(m: Mutations, case: Mutation, dropped: []const u8) LazyPath {
        const s = m.suite;
        const b = s.b;
        const run = b.addRunArtifact(s.p.dependency("retrofit", .{ .target = b.graph.host, .optimize = .safe }).artifact("retrofit"));
        run.setName(case.name);
        run.addDirectoryArg2(s.p.dependency("freetype", .{}).path(""), .{});
        const tree = run.addOutputDirectoryArg2("patched", .{});
        const series = m.patches("patches/freetype") catch |err| std.debug.panic("patches/freetype: {t}", .{err});
        run.addDirectoryArg2(s.p.path("patches/freetype"), .{});
        for (without(b, series, dropped) orelse std.debug.panic("{s}: nothing in the build is \"{s}\"", .{ path, dropped })) |patch| {
            run.addArg(std.Io.Dir.path.basename(patch));
            run.addFileInput(s.p.path(patch));
        }
        return tree;
    }

    /// The patches of `sub_path`, in the order they are applied.
    fn patches(m: Mutations, sub_path: []const u8) ![]const []const u8 {
        const b = m.suite.b;
        const io = b.graph.io;
        var dir = try m.suite.p.root.openDir(io, sub_path, .{ .iterate = true });
        defer dir.close(io);
        var found: std.ArrayList([]const u8) = .empty;
        var entries = dir.iterate();
        while (try entries.next(io)) |entry| try found.append(b.allocator, b.fmt("{s}/{s}", .{ sub_path, entry.name }));
        std.mem.sort([]const u8, found.items, {}, struct {
            fn before(_: void, x: []const u8, y: []const u8) bool {
                return std.mem.order(u8, x, y) == .lt;
            }
        }.before);
        return found.items;
    }

    /// `list` but for `left_out`, or null when it is not in it.
    fn without(b: *std.Build, list: []const []const u8, left_out: []const u8) ?[]const []const u8 {
        for (list, 0..) |item, at| if (std.mem.eql(u8, item, left_out))
            return std.mem.concat(b.allocator, []const u8, &.{ list[0..at], list[at + 1 ..] }) catch @panic("OOM");
        return null;
    }

    /// A file of the package the build itself reads.
    fn configured(m: Mutations, file: []const u8) [:0]const u8 {
        const p = m.suite.p;
        p.dependOnFileContents(p.path(file));
        return p.root.root_dir.handle.readFileAllocOptions(m.suite.b.graph.io, file, p.allocator, .limited(1 << 20), .of(u8), 0) catch |err|
            std.debug.panic("{s}: {t}", .{ file, err });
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
const example_sources = [_][]const u8{ "examples/usage.zig", "examples/quickstart.zig" };

/// The repository checks: each is built, its tests run, then it runs over the
/// tree. ci/preflight.json names each under `checks`.
const checks = [_]struct { name: []const u8, source: []const u8 }{
    .{ .name = "check-coverage", .source = "ci/coverage.zig" },
    .{ .name = "check-ignored", .source = "ci/ignored.zig" },
};

/// Gives a repository check aegis, whose `own.readFile` reads a file whole
/// with a limit.
fn withAegis(p: *std.Build, exe: *Compile) void {
    exe.root_module.addImport("aegis", p.dependency("aegis", .{ .target = exe.root_module.resolved_target.?, .optimize = .debug }).module("aegis"));
}
