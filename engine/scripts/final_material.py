#!/usr/bin/env python3
"""What kinds of pieces are left at the end of the games of the experiment.

    python3 engine/scripts/final_material.py [--games N] [--jobs N] NAME=FILE.csv [NAME=FILE.csv ...]

NAME is <table>_<plain|avoid>. The first N games of every CSV file (default 4,000) are played
again from their seeds (`tai-engine replay SEED --at ...`), and the pieces of the final position
are counted by kind. A promoted piece is counted by what it is under the table of the game:
`+LA` is a Gold general, `+OR` a Bat by default and a Wizard stork under the option.
Prints Markdown.
"""
import argparse
import collections
import concurrent.futures
import csv
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TITLES = {"default_plain": "default", "default_avoid": "default, `--avoid`", "enwiki_plain": "enwiki",
          "enwiki_avoid": "enwiki, `--avoid`"}


def promotion_names():
    """{table: {code: name of the kind the code promotes to}}"""
    with open(os.path.join(ROOT, "tai_pieces.json"), encoding="utf-8") as f:
        data = json.load(f)
    default = {code: k["promotes_to"]["name"] for code, k in data["kinds"].items() if k.get("promotes_to")}
    option = {code: k["name"] for code, k in data["promotion_option_en_wikipedia"].items()}
    # Conversion (spec 5.6) writes +DV and +DS under both tables.
    return {"default": default, "enwiki": option}, {code: k["name"] for code, k in data["kinds"].items()}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("files", nargs="+")
    ap.add_argument("--games", type=int, default=4000)
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 1)
    ap.add_argument("--engine", default=os.path.join(ROOT, "engine", "build", "tai-engine"))
    args = ap.parse_args()
    promoted_name, base_name = promotion_names()
    columns = []
    for item in args.files:
        name, path = item.split("=", 1)
        table, flag = name.split("_")
        games = []
        with open(path, newline="") as f:
            for row in csv.DictReader(f):
                games.append((row["seed"], row["limit"]))
                if len(games) == args.games:
                    break

        def final(g):
            cmd = [args.engine, "--promotion", table, "replay", g[0], "--limit", g[1], "--at", "999999999"]
            if flag == "avoid":
                cmd.append("--avoid")
            return subprocess.run(cmd, capture_output=True, text=True, check=True).stdout.strip()

        with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
            sfens = list(pool.map(final, games))
        kinds = collections.Counter()     # name of the kind as it stands on the board, "+" if promoted
        pieces = promoted = gold_promoted = gold_initial = 0
        for sfen in sfens:
            for tok in re.findall(r"\+?[A-Za-z]{2}", sfen.split(" ")[0]):
                pieces += 1
                code = tok.lstrip("+").upper()
                if tok[0] == "+":
                    promoted += 1
                    what = promoted_name[table][code]
                    kinds[what] += 1
                    gold_promoted += what == "Gold general"
                else:
                    gold_initial += code == "GO"
        columns.append((name, len(sfens), pieces, promoted, gold_promoted, gold_initial, kinds))

    print("| | " + " | ".join(TITLES.get(c[0], c[0]) for c in columns) + " |")
    print("| --- |" + " --- |" * len(columns))

    def row(title, f):
        print("| " + title + " | " + " | ".join(f(c) for c in columns) + " |")

    row("games looked at", lambda c: "{:,}".format(c[1]))
    row("pieces left at the end: mean", lambda c: "{:.1f}".format(c[2] / c[1]))
    row("promoted pieces left: mean", lambda c: "{:.1f}".format(c[3] / c[1]))
    row("of them Gold generals: mean", lambda c: "{:.1f}".format(c[4] / c[1]))
    row("Gold generals, share of the promoted pieces left", lambda c: "{:.1f} %".format(100.0 * c[4] / max(1, c[3])))
    row("Gold generals of the initial position left (of 4): mean", lambda c: "{:.1f}".format(c[5] / c[1]))
    row("Gold generals of both origins, share of all pieces left",
        lambda c: "{:.1f} %".format(100.0 * (c[4] + c[5]) / max(1, c[2])))
    print()
    print("The promoted pieces left, by what they are (mean number per game, the ten most frequent of each variant):")
    print()
    names = []
    for c in columns:
        for n, _ in c[6].most_common(10):
            if n not in names:
                names.append(n)
    print("| promoted to | " + " | ".join(TITLES.get(c[0], c[0]) for c in columns) + " |")
    print("| --- |" + " --- |" * len(columns))
    for n in names:
        row(n, lambda c: "{:.2f}".format(c[6][n] / c[1]))


if __name__ == "__main__":
    sys.exit(main())
