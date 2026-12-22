//! Script itemisation (UAX #24): text split into runs of one script, and the
//! ISO 15924 tag a shaper takes for each.
const std = @import("std");
const xenoglyph = @import("xenoglyph");
const types = @import("types.zig");

const tag = types.tag;
const Script = xenoglyph.Script;

/// A run of one script, in bytes of the text.
pub const Item = struct { start: usize, end: usize, script: Script };

/// Splits well-formed UTF-8 into runs of one script. A Common or Inherited
/// character joins the run it is in, a run takes the script of its first
/// character that has one, and a closing bracket takes the script its opening
/// one was in, so that "(" and ")" are shaped alike.
pub const Itemizer = struct {
    text: []const u8,
    at: usize = 0,
    brackets: Brackets = .{},

    pub fn next(it: *Itemizer) ?Item {
        if (it.at == it.text.len) return null;
        const start = it.at;
        var script: Script = .common;
        while (it.at < it.text.len) {
            const decoded = xenoglyph.utf8.decode(it.text[it.at..]);
            var own = xenoglyph.script(decoded.code_point);
            var closes = false;
            if (own == .common) if (xenoglyph.bidi.pairedBracket(decoded.code_point)) |bracket| {
                if (bracket.opening) {
                    it.brackets.open(script, bracket.pair);
                } else if (it.brackets.opener(decoded.code_point)) |opener| {
                    own = opener;
                    closes = true;
                }
            };
            if (!neutral(script) and !neutral(own) and script != own) break;
            if (neutral(script) and !neutral(own)) {
                script = own;
                it.brackets.resolve(own);
            }
            if (closes) it.brackets.close();
            it.at += decoded.len;
        }
        it.brackets.endRun();
        return .{ .start = start, .end = it.at, .script = script };
    }
};

fn neutral(script: Script) bool {
    return script == .common or script == .inherited;
}

/// The brackets still open, innermost last. Past `capacity` the outermost is
/// forgotten, and its closing bracket joins the run it is in.
const Brackets = struct {
    const capacity = 64;
    const Open = struct { script: Script, pair: u21 };

    items: [capacity]Open = undefined,
    len: usize = 0,
    /// How many of the innermost were opened in the run being read, before its
    /// script was known.
    unresolved: usize = 0,

    fn open(b: *Brackets, script: Script, pair: u21) void {
        if (b.len == capacity) {
            @memmove(b.items[0 .. capacity - 1], b.items[1..]);
            b.len -= 1;
        }
        b.items[b.len] = .{ .script = script, .pair = pair };
        b.len += 1;
        b.unresolved = @min(b.unresolved + 1, capacity);
    }

    /// The script the bracket `closing` closes was opened in. Brackets opened
    /// inside it and never closed are forgotten.
    fn opener(b: *Brackets, closing: u21) ?Script {
        while (b.len > 0) {
            const last = b.items[b.len - 1];
            if (last.pair == closing) return last.script;
            b.close();
        }
        return null;
    }

    fn close(b: *Brackets) void {
        b.len -= 1;
        b.unresolved -|= 1;
    }

    fn resolve(b: *Brackets, script: Script) void {
        for (b.items[b.len - b.unresolved .. b.len]) |*item| item.script = script;
        b.unresolved = 0;
    }

    fn endRun(b: *Brackets) void {
        b.unresolved = 0;
    }
};

/// A script's ISO 15924 code as an OpenType-style tag.
pub fn tagOf(script: Script) u32 {
    return tags.get(script);
}

const tags: std.EnumArray(Script, u32) = blk: {
    @setEvalBranchQuota(20_000);
    break :blk .init(.{
        .unknown = tag("Zzzz"),
        .adlam = tag("Adlm"),
        .ahom = tag("Ahom"),
        .anatolian_hieroglyphs = tag("Hluw"),
        .arabic = tag("Arab"),
        .armenian = tag("Armn"),
        .avestan = tag("Avst"),
        .balinese = tag("Bali"),
        .bamum = tag("Bamu"),
        .bassa_vah = tag("Bass"),
        .batak = tag("Batk"),
        .bengali = tag("Beng"),
        .beria_erfe = tag("Berf"),
        .bhaiksuki = tag("Bhks"),
        .bopomofo = tag("Bopo"),
        .brahmi = tag("Brah"),
        .braille = tag("Brai"),
        .buginese = tag("Bugi"),
        .buhid = tag("Buhd"),
        .canadian_aboriginal = tag("Cans"),
        .carian = tag("Cari"),
        .caucasian_albanian = tag("Aghb"),
        .chakma = tag("Cakm"),
        .cham = tag("Cham"),
        .cherokee = tag("Cher"),
        .chorasmian = tag("Chrs"),
        .common = tag("Zyyy"),
        .coptic = tag("Copt"),
        .cuneiform = tag("Xsux"),
        .cypriot = tag("Cprt"),
        .cypro_minoan = tag("Cpmn"),
        .cyrillic = tag("Cyrl"),
        .deseret = tag("Dsrt"),
        .devanagari = tag("Deva"),
        .dives_akuru = tag("Diak"),
        .dogra = tag("Dogr"),
        .duployan = tag("Dupl"),
        .egyptian_hieroglyphs = tag("Egyp"),
        .elbasan = tag("Elba"),
        .elymaic = tag("Elym"),
        .ethiopic = tag("Ethi"),
        .garay = tag("Gara"),
        .georgian = tag("Geor"),
        .glagolitic = tag("Glag"),
        .gothic = tag("Goth"),
        .grantha = tag("Gran"),
        .greek = tag("Grek"),
        .gujarati = tag("Gujr"),
        .gunjala_gondi = tag("Gong"),
        .gurmukhi = tag("Guru"),
        .gurung_khema = tag("Gukh"),
        .han = tag("Hani"),
        .hangul = tag("Hang"),
        .hanifi_rohingya = tag("Rohg"),
        .hanunoo = tag("Hano"),
        .hatran = tag("Hatr"),
        .hebrew = tag("Hebr"),
        .hiragana = tag("Hira"),
        .imperial_aramaic = tag("Armi"),
        .inherited = tag("Zinh"),
        .inscriptional_pahlavi = tag("Phli"),
        .inscriptional_parthian = tag("Prti"),
        .javanese = tag("Java"),
        .jurchen = tag("Jurc"),
        .kaithi = tag("Kthi"),
        .kannada = tag("Knda"),
        .katakana = tag("Kana"),
        .katakana_or_hiragana = tag("Hrkt"),
        .kawi = tag("Kawi"),
        .kayah_li = tag("Kali"),
        .kharoshthi = tag("Khar"),
        .khitan_small_script = tag("Kits"),
        .khmer = tag("Khmr"),
        .khojki = tag("Khoj"),
        .khudawadi = tag("Sind"),
        .kirat_rai = tag("Krai"),
        .lao = tag("Laoo"),
        .latin = tag("Latn"),
        .lepcha = tag("Lepc"),
        .limbu = tag("Limb"),
        .linear_a = tag("Lina"),
        .linear_b = tag("Linb"),
        .lisu = tag("Lisu"),
        .lycian = tag("Lyci"),
        .lydian = tag("Lydi"),
        .mahajani = tag("Mahj"),
        .makasar = tag("Maka"),
        .malayalam = tag("Mlym"),
        .mandaic = tag("Mand"),
        .manichaean = tag("Mani"),
        .marchen = tag("Marc"),
        .masaram_gondi = tag("Gonm"),
        .medefaidrin = tag("Medf"),
        .meetei_mayek = tag("Mtei"),
        .mende_kikakui = tag("Mend"),
        .meroitic_cursive = tag("Merc"),
        .meroitic_hieroglyphs = tag("Mero"),
        .miao = tag("Plrd"),
        .modi = tag("Modi"),
        .mongolian = tag("Mong"),
        .mro = tag("Mroo"),
        .multani = tag("Mult"),
        .myanmar = tag("Mymr"),
        .nabataean = tag("Nbat"),
        .nag_mundari = tag("Nagm"),
        .nandinagari = tag("Nand"),
        .new_tai_lue = tag("Talu"),
        .newa = tag("Newa"),
        .nko = tag("Nkoo"),
        .nushu = tag("Nshu"),
        .nyiakeng_puachue_hmong = tag("Hmnp"),
        .ogham = tag("Ogam"),
        .ol_chiki = tag("Olck"),
        .ol_onal = tag("Onao"),
        .old_hungarian = tag("Hung"),
        .old_italic = tag("Ital"),
        .old_north_arabian = tag("Narb"),
        .old_permic = tag("Perm"),
        .old_persian = tag("Xpeo"),
        .old_sogdian = tag("Sogo"),
        .old_south_arabian = tag("Sarb"),
        .old_turkic = tag("Orkh"),
        .old_uyghur = tag("Ougr"),
        .oriya = tag("Orya"),
        .osage = tag("Osge"),
        .osmanya = tag("Osma"),
        .pahawh_hmong = tag("Hmng"),
        .palmyrene = tag("Palm"),
        .pau_cin_hau = tag("Pauc"),
        .phags_pa = tag("Phag"),
        .phoenician = tag("Phnx"),
        .proto_cuneiform = tag("Pcun"),
        .psalter_pahlavi = tag("Phlp"),
        .rejang = tag("Rjng"),
        .runic = tag("Runr"),
        .samaritan = tag("Samr"),
        .saurashtra = tag("Saur"),
        .seal = tag("Seal"),
        .sharada = tag("Shrd"),
        .shavian = tag("Shaw"),
        .siddham = tag("Sidd"),
        .sidetic = tag("Sidt"),
        .signwriting = tag("Sgnw"),
        .sinhala = tag("Sinh"),
        .sogdian = tag("Sogd"),
        .sora_sompeng = tag("Sora"),
        .soyombo = tag("Soyo"),
        .sundanese = tag("Sund"),
        .sunuwar = tag("Sunu"),
        .syloti_nagri = tag("Sylo"),
        .syriac = tag("Syrc"),
        .tagalog = tag("Tglg"),
        .tagbanwa = tag("Tagb"),
        .tai_le = tag("Tale"),
        .tai_tham = tag("Lana"),
        .tai_viet = tag("Tavt"),
        .tai_yo = tag("Tayo"),
        .takri = tag("Takr"),
        .tamil = tag("Taml"),
        .tangsa = tag("Tnsa"),
        .tangut = tag("Tang"),
        .telugu = tag("Telu"),
        .thaana = tag("Thaa"),
        .thai = tag("Thai"),
        .tibetan = tag("Tibt"),
        .tifinagh = tag("Tfng"),
        .tirhuta = tag("Tirh"),
        .todhri = tag("Todr"),
        .tolong_siki = tag("Tols"),
        .toto = tag("Toto"),
        .tulu_tigalari = tag("Tutg"),
        .ugaritic = tag("Ugar"),
        .vai = tag("Vaii"),
        .vithkuqi = tag("Vith"),
        .wancho = tag("Wcho"),
        .warang_citi = tag("Wara"),
        .yezidi = tag("Yezi"),
        .yi = tag("Yiii"),
        .zanabazar_square = tag("Zanb"),
    });
};

test "every tag is the script's own ISO 15924 code" {
    for (std.enums.values(Script)) |script| {
        var code: [4]u8 = undefined;
        std.mem.writeInt(u32, &code, tagOf(script), .big);
        try std.testing.expectEqual(script, xenoglyph.properties.scriptNamed(&code, .exact).?);
    }
}

fn expectItems(text: []const u8, expected: []const struct { usize, Script }) !void {
    var it: Itemizer = .{ .text = text };
    var start: usize = 0;
    for (expected) |want| {
        const item = it.next() orelse return error.TooFewItems;
        try std.testing.expectEqual(start, item.start);
        try std.testing.expectEqual(want[0], item.end);
        try std.testing.expectEqual(want[1], item.script);
        start = item.end;
    }
    try std.testing.expect(it.next() == null);
}

test "text splits where the script changes" {
    try expectItems("", &.{});
    try expectItems("1, 2", &.{.{ 4, .common }});
    try expectItems("..ab \u{5D0}!", &.{ .{ 5, .latin }, .{ 8, .hebrew } });
    // An inherited mark stays with its base.
    try expectItems("a\u{301}\u{3B1}\u{301}", &.{ .{ 3, .latin }, .{ 7, .greek } });
}

test "a closing bracket is in its opening one's script" {
    // "a(אב)c": the ")" goes back to Latin.
    try expectItems("a(\u{5D0}\u{5D1})c", &.{ .{ 2, .latin }, .{ 6, .hebrew }, .{ 8, .latin } });
    // Opened before the run's script is known, it takes the one found.
    try expectItems("(a\u{5D0})", &.{ .{ 2, .latin }, .{ 4, .hebrew }, .{ 5, .latin } });
    // A bracket never opened, and one opened inside and never closed.
    try expectItems("\u{5D0})", &.{.{ 3, .hebrew }});
    try expectItems("a(\u{5D0}[)", &.{ .{ 2, .latin }, .{ 5, .hebrew }, .{ 6, .latin } });
}

test "brackets nested past the stack's depth still cover the text" {
    const text: [203]u8 = @as([101]u8, .{'a'} ++ @as([100]u8, @splat('('))) ++ "\u{5D0}".* ++ @as([100]u8, @splat(')'));
    try expectItems(&text, &.{ .{ 101, .latin }, .{ 103, .hebrew }, .{ 203, .latin } });
}
