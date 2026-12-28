#!/usr/bin/env python3
"""What is on the board when a long game passes a candidate move limit.

    python3 engine/scripts/limit_positions.py LONG.txt LIMIT [LIMIT ...] [--game-limit N] [--sample N] [--jobs N]

LONG.txt is written by analyze_games.py --long: one line "name game seed plies end_reason" per
long game, where name is <table>_<plain|avoid>. Every game is played again from its seed
(`tai-engine replay SEED --at ...`), and the position after LIMIT plies is looked at, for every
LIMIT that the game outlasts. --game-limit is the move limit the games were played with.
If more than --sample games (default 2,000) of a variant outlast a limit, only that many of them are
looked at for this limit: the games are ordered by their number and taken at equal steps, so the
choice does not depend on anything random. The number of games still running is always exact.
Prints Markdown.
"""
import argparse
import collections
import concurrent.futures
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ROYAL = {"EM", "CP", "+DE"}
TITLES = {"default_plain": "Default table, without the flag", "default_avoid": "Default table, with `--avoid`",
          "enwiki_plain": "English Wikipedia table, without the flag",
          "enwiki_avoid": "English Wikipedia table, with `--avoid`"}


def look(sfen):
    """(pieces, royals, non-royal pieces of Sente, non-royal pieces of Gote, promoted pieces)."""
    board = sfen.split(" ")[0]
    pieces = royals = promoted = 0
    other = [0, 0]
    for tok in re.findall(r"\+?[A-Za-z]{2}", board):
        pieces += 1
        promoted += tok[0] == "+"
        if tok.upper() in ROYAL:
            royals += 1
        else:
            other[0 if tok[-1].isupper() else 1] += 1
    return pieces, royals, other[0], other[1], promoted


def median(values):
    s = sorted(values)
    return s[(len(s) - 1) // 2]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("long_file")
    ap.add_argument("limits", type=int, nargs="+")
    ap.add_argument("--game-limit", type=int, default=1000000)
    ap.add_argument("--sample", type=int, default=2000)
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 1)
    ap.add_argument("--engine", default=os.path.join(ROOT, "engine", "build", "tai-engine"))
    args = ap.parse_args()
    limits = sorted(args.limits)
    games = []
    with open(args.long_file) as f:
        for line in f:
            name, game, seed, plies, reason = line.split()
            if int(plies) > limits[0]:
                games.append((name, int(game), seed, int(plies), reason))

    # Which games are looked at for which limit.
    games.sort()
    chosen = collections.defaultdict(set)       # game -> limits
    running = collections.Counter()             # (name, limit) -> games still running
    for name in TITLES:
        for l in limits:
            pool = [g for g in games if g[0] == name and g[3] > l]
            running[name, l] = len(pool)
            if len(pool) > args.sample:
                pool = [pool[i * len(pool) // args.sample] for i in range(args.sample)]
            for g in pool:
                chosen[g].add(l)

    def replay(g):
        name, _game, seed, plies, _reason = g
        table, flag = name.split("_")
        at = sorted(chosen[g])
        cmd = [args.engine, "--promotion", table, "replay", seed, "--limit", str(args.game_limit), "--at",
               ",".join(map(str, at))] + (["--avoid"] if flag == "avoid" else [])
        out = subprocess.run(cmd, capture_output=True, text=True, check=True).stdout.strip().split("\n")
        assert len(out) == len(at), (g, out[:1])
        return g, dict(zip(at, map(look, out)))

    with concurrent.futures.ThreadPoolExecutor(max_workers=args.jobs) as pool:
        results = list(pool.map(replay, sorted(chosen)))
    by_name = collections.defaultdict(list)
    for g, at in results:
        by_name[g[0]].append((g, at))
    for name in TITLES:
        if name not in by_name:
            continue
        print("**%s**\n" % TITLES[name])
        print("| limit | games still running | looked at | pieces on the board: median | fewest | most | "
              "promoted pieces: median | only royals left | one side has only royals | later ended by capture | "
              "later a draw by repetition |")
        print("| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
        for l in limits:
            rows = [(g, at[l]) for g, at in by_name[name] if l in at]
            if not rows:
                print("| {:,} | 0 | 0 | - | - | - | - | - | - | - | - |".format(l))
                continue
            pieces = [x[0] for _, x in rows]
            bare = sum(1 for _, x in rows if x[2] == 0 and x[3] == 0)
            one = sum(1 for _, x in rows if (x[2] == 0) != (x[3] == 0))
            cap = sum(1 for g, _ in rows if g[4] == "royals_captured")
            rep = sum(1 for g, _ in rows if g[4] in ("repetition_draw", "mutual_perpetual_check_draw"))
            print("| {:,} | {:,} | {:,} | {} | {} | {} | {} | {:,} | {:,} | {:,} | {:,} |".format(
                l, running[name, l], len(rows), median(pieces), min(pieces), max(pieces),
                median([x[4] for _, x in rows]), bare, one, cap, rep))
        print()


if __name__ == "__main__":
    sys.exit(main())
