#!/usr/bin/env python3
"""Spec 7.2 against the Taikyoku shogi data: "91 of the 93 codes are the codes
of the same pieces in jh85/taikyokushogi2", and the English names.

The Taikyoku file is not part of this project; give its path:
  python3 scripts/check_codes.py /path/to/taikyoku_pieces.json
"""
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    with open(os.path.join(ROOT, "tai_pieces.json"), encoding="utf-8") as f:
        tai = json.load(f)
    with open(sys.argv[1], encoding="utf-8") as f:
        tk = json.load(f)
    by_sfen = {k["sfen"]: k for k in tk["kinds"].values() if k.get("sfen")}
    by_kanji = {}
    for k in tk["kinds"].values():
        by_kanji.setdefault(k["kanji"], []).append(k)
    same = []
    for code, k in tai["kinds"].items():
        t = by_sfen.get(code)
        if t is None:
            print("%s %s %s: code not used in Taikyoku shogi; kanji there: %s" % (
                code, k["name"], k["kanji"], [(x.get("sfen"), x["name"]) for x in by_kanji.get(k["kanji"], [])]))
        elif t["kanji"] != k["kanji"]:
            print("%s %s %s: in Taikyoku shogi this code is %s %s" % (code, k["name"], k["kanji"], t["name"], t["kanji"]))
        else:
            same.append(code)
            if t["name"] != k["name"]:
                print("%s %s: same code and kanji, the name there is %s" % (code, k["name"], t["name"]))
    print("%d of %d codes are the code of the same piece (same kanji) in Taikyoku shogi" % (len(same), len(tai["kinds"])))
    # promoted forms: names by kanji
    for e in tai["promoted_only"]:
        there = sorted({x["name"] for x in by_kanji.get(e["kanji"], [])})
        if there != [e["name"]]:
            print("promoted form %s %s: name(s) in Taikyoku shogi: %s" % (e["name"], e["kanji"], there or "absent"))


if __name__ == "__main__":
    main()
