#!/usr/bin/env python3
"""Generate engine/src/piece_data.inc from ../tai_pieces.json and ../tai_startpos.sfen.

    python3 engine/scripts/gen_tables.py            write src/piece_data.inc
    python3 engine/scripts/gen_tables.py --check    fail if the file is not what the JSON gives

The file holds the 93 initial kinds and the 26 promoted forms with their moves, both promotion
tables (the default one and the English Wikipedia option of spec section 4), the royals, the two
codes of spec 5.6, the landing sequences of spec 5.2 and the initial position. Standard library only.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
JSON_PATH = os.path.join(ROOT, "tai_pieces.json")
SFEN_PATH = os.path.join(ROOT, "tai_startpos.sfen")
OUT_PATH = os.path.join(os.path.dirname(HERE), "src", "piece_data.inc")

DIRS = ["F", "B", "L", "R", "FL", "FR", "BL", "BR"]
VEC = {"F": (0, 1), "B": (0, -1), "L": (-1, 0), "R": (1, 0),
       "FL": (-1, 1), "FR": (1, 1), "BL": (-1, -1), "BR": (1, -1)}
UNLIMITED = 255
TOKEN = re.compile(r"^(F|B|L|R|FL|FR|BL|BR)(\*|~|\^|&[23]|![0-9]+|[0-9]+)$")
LEAP = re.compile(r"^!\((-?[0-9]+),(-?[0-9]+)\)$")


def die(msg):
    sys.exit("gen_tables.py: " + msg)


def parse_move(text, where):
    """A move string of spec section 3. Directions and leaps stay in the owner's frame."""
    m = {"slide": [0] * 8, "fly": 0, "hook": 0, "line": [0] * 8, "lion": False, "emperor": False, "leaps": []}
    for tok in text.split():
        if tok == ";":
            continue
        if tok == "lion":
            m["lion"] = True
            continue
        if tok == "emperor":
            m["emperor"] = True
            continue
        lp = LEAP.match(tok)
        if lp:
            m["leaps"].append((int(lp.group(1)), int(lp.group(2))))
            continue
        t = TOKEN.match(tok)
        if not t:
            die("%s: cannot read the move token %r" % (where, tok))
        d, rest = DIRS.index(t.group(1)), t.group(2)
        if rest == "*":
            m["slide"][d] = UNLIMITED
        elif rest == "~":
            m["fly"] |= 1 << d
        elif rest == "^":
            m["hook"] |= 1 << d
        elif rest[0] == "&":
            if m["line"][d]:
                die("%s: two line moves in one direction" % where)
            m["line"][d] = int(rest[1:])
        elif rest[0] == "!":
            k = int(rest[1:])
            v = VEC[t.group(1)]
            m["leaps"].append((v[0] * k, v[1] * k))
        else:
            k = int(rest)
            if not 1 <= k < UNLIMITED:
                die("%s: bad distance in %r" % (where, tok))
            m["slide"][d] = max(m["slide"][d], k)
    if len(m["leaps"]) > 8:
        die("%s: more than 8 leaps" % where)
    for (x, y) in m["leaps"]:
        if max(abs(x), abs(y)) > 3 or (x, y) == (0, 0):
            die("%s: a leap of more than 3 squares" % where)
    if m["emperor"] and (any(m["slide"]) or m["fly"] or m["hook"] or any(m["line"]) or m["lion"] or m["leaps"]):
        die("%s: the Emperor's move combined with another move" % where)
    return m


def cstr(x):
    return '"' + x.replace("\\", "\\\\").replace('"', '\\"') + '"'


TOP_KEYS = {"kinds", "promoted_only", "promotion_option_en_wikipedia", "startpos", "board", "special", "notes",
            "move_limit_plies"}


def generate():
    with open(JSON_PATH, encoding="utf-8") as f:
        data = json.load(f)
    with open(SFEN_PATH, encoding="utf-8") as f:
        start = f.read().strip()
    if set(data.keys()) != TOP_KEYS:
        die("unexpected top-level keys in the JSON: %s" % sorted(data.keys()))
    limit = data["move_limit_plies"]
    if type(limit) is not int or limit <= 0:
        die("move_limit_plies: expected a positive integer, found %r" % (limit,))
    kinds = data["kinds"]
    only = data["promoted_only"]
    codes = list(kinds.keys())
    index_of_code = {c: i for i, c in enumerate(codes)}
    n_init = len(codes)
    index_of_notation = {}
    for j, e in enumerate(only):
        for w in e["written_as"]:
            if w in index_of_notation:
                die("notation %s is listed twice in promoted_only" % w)
            index_of_notation[w] = n_init + j

    def default_promo(c):
        p = kinds[c]["promotes_to"]
        if p is None:
            return -1
        if p["notation"] != "+" + c:
            die("kinds.%s.promotes_to.notation is %r" % (c, p["notation"]))
        if p["same_move_as"] is not None:
            return index_of_code[p["same_move_as"]]
        return index_of_notation[p["notation"]]

    # The option names the promoted piece. The Great dragon is the one name that an initial kind
    # and a promoted form share; spec section 4 says the option uses the promoted form.
    option = data["promotion_option_en_wikipedia"]
    by_name = {}
    for j, e in enumerate(only):
        by_name.setdefault(e["name"], n_init + j)
    for c in codes:
        by_name.setdefault(kinds[c]["name"], index_of_code[c])
    for c in option:
        if c not in index_of_code:
            die("promotion_option_en_wikipedia: unknown code %s" % c)

    def option_promo(c):
        if c not in option:
            return -1
        return by_name[option[c]["name"]]

    special = data["special"]
    royals = special["royals"]
    for r in royals:
        if r.lstrip("+") not in index_of_code:
            die("special.royals: unknown notation %s" % r)
    conv = special["converted_pieces"]
    if conv != {"DS_or_+DS_captured": "+DS", "DV_or_+DV_captured": "+DV"}:
        die("special.converted_pieces is not what spec 5.6 says")

    out = []
    out.append("// Generated by engine/scripts/gen_tables.py from tai_pieces.json (version %s)"
               % data["notes"]["version"].split()[0])
    out.append("// and tai_startpos.sfen. Do not edit: run the script again.")
    out.append("")
    out.append("// Moves are in the owner's frame: directions F B L R FL FR BL BR, leaps as (right, forward).")
    out.append("// slide: 0 = no move in that direction, 255 = any distance. line: 0, 2 or 3 (spec 5.2).")
    out.append("struct KindData {")
    out.append("    const char* name;")
    out.append("    unsigned char slide[8];")
    out.append("    unsigned char fly, hook;       // bit i: direction i")
    out.append("    unsigned char line[8];")
    out.append("    bool lion, emperor;")
    out.append("    signed char nLeap;")
    out.append("    signed char leap[8][2];")
    out.append("};")
    out.append("")
    out.append("constexpr int kNumCodes = %d;     // initial kinds: the two-letter SFEN codes" % n_init)
    out.append("constexpr int kNumKinds = %d;    // the initial kinds, then the promoted forms of spec 3.2" % (n_init + len(only)))
    out.append("")
    out.append("static const KindData kKindData[kNumKinds] = {")
    entries = [(c, kinds[c]["name"], kinds[c]["move_text"], "kinds.%s" % c) for c in codes]
    entries += [("/".join(e["written_as"]), e["name"], e["move_text"], "promoted_only[%d]" % j)
                for j, e in enumerate(only)]
    for i, (tag, name, text, where) in enumerate(entries):
        m = parse_move(text, where)
        leaps = ", ".join("{%d, %d}" % v for v in m["leaps"])
        out.append("    {%s, {%s}, %d, %d, {%s}, %s, %s, %d, {%s}},  // %d %s: %s" % (
            cstr(name), ", ".join(str(x) for x in m["slide"]), m["fly"], m["hook"],
            ", ".join(str(x) for x in m["line"]), "true" if m["lion"] else "false",
            "true" if m["emperor"] else "false", len(m["leaps"]), leaps, i, tag, text))
    out.append("};")
    out.append("")
    out.append("// promo: the kind after promotion under the default table; promoEn: under the English Wikipedia")
    out.append("// option (spec 4); -1 if the piece does not promote. royal / royalPromoted: XX / +XX is a royal.")
    out.append("struct CodeData {")
    out.append("    char sfen[3];")
    out.append("    short promo, promoEn;")
    out.append("    bool royal, royalPromoted;")
    out.append("    unsigned char count;")
    out.append("};")
    out.append("")
    out.append("static const CodeData kCodeData[kNumCodes] = {")
    for c in codes:
        k = kinds[c]
        if k["sfen"] != c or not re.fullmatch(r"[A-Z]{2}", c):
            die("kinds.%s: bad code" % c)
        out.append("    {%s, %d, %d, %s, %s, %d},  // %d %s" % (
            cstr(c), default_promo(c), option_promo(c), "true" if c in royals else "false",
            "true" if "+" + c in royals else "false", k["count"], index_of_code[c], k["name"]))
    out.append("};")
    out.append("")
    out.append("// Spec 5.6: the codes of the Deva and the Dark spirit.")
    out.append("constexpr int kCodeDV = %d;" % index_of_code["DV"])
    out.append("constexpr int kCodeDS = %d;" % index_of_code["DS"])
    out.append("")
    out.append("// Spec 5.2: the landing sequences; a digit is the distance from the start square.")
    for name in ("line2", "line3"):
        seqs = special[name]
        for x in seqs:
            if not re.fullmatch(r"[0-3]{1,3}", x):
                die("special.%s: bad landing sequence %r" % (name, x))
        out.append("static const char* const k%s[] = {%s};" % (name.capitalize(), ", ".join(cstr(x) for x in seqs)))
        out.append("constexpr int kN%s = %d;" % (name.capitalize(), len(seqs)))
    out.append("")
    out.append("// Spec 6: the move limit in plies (move_limit_plies). The engine's constant kMoveLimit (tai.h) is")
    out.append("// defined from this number in tables.cpp; the number is written nowhere else in the engine.")
    out.append("constexpr long long kMoveLimitPliesData = %d;" % limit)
    out.append("")
    if data["startpos"] != start:
        die("startpos of the JSON differs from tai_startpos.sfen")
    out.append("static const char kStartSfenData[] =")
    for i in range(0, len(start), 100):
        out.append("    %s" % cstr(start[i:i + 100]))
    out[-1] += ";"
    return "\n".join(out) + "\n"


def main():
    text = generate()
    if "--check" in sys.argv[1:]:
        try:
            with open(OUT_PATH, encoding="utf-8") as f:
                old = f.read()
        except OSError:
            old = None
        if old != text:
            die("src/piece_data.inc is not up to date: run engine/scripts/gen_tables.py")
        print("src/piece_data.inc is up to date")
        return
    with open(OUT_PATH, "w", encoding="utf-8") as f:
        f.write(text)
    print("wrote %s" % os.path.relpath(OUT_PATH, ROOT))


if __name__ == "__main__":
    main()
