#!/usr/bin/env python3
"""What the capturing pieces become: the moves with `+` of games of the experiment, by the kind
of the piece after the move.

Usage (from the project root):
    python3 engine/scripts/promotion_kinds.py [--games N] [--jobs J] NAME=CSV ...

For the first N games (default 1,000) of every CSV file of the experiment the game is played again
from its seed (`tai-engine replay SEED`), and the pieces are followed through the record by this
script alone: which piece moves, what it captures, and what it becomes when the move has a `+`
(promotion by the table in force, or conversion, spec 5.6). The final position of every game is
compared with the one the engine gives for the record; a difference stops the script.

Output: Markdown, one column per CSV file.
"""
import argparse
import concurrent.futures
import csv
import json
import os
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ENGINE = os.path.join(ROOT, "engine", "build", "tai-engine")
with open(os.path.join(ROOT, "tai_pieces.json"), encoding="utf-8") as _f:
    DATA = json.load(_f)
PROMO = {
    "default": {c: e["promotes_to"]["name"] for c, e in DATA["kinds"].items() if e["promotes_to"]},
    "enwiki": {c: e["name"] for c, e in DATA["promotion_option_en_wikipedia"].items()},
}
ROYALS = set(DATA["special"]["royals"])       # EM, CP, +DE
CONVERT = {"DV": "+DV", "+DV": "+DV", "DS": "+DS", "+DS": "+DS"}
CONVERT_NAME = {"+DV": "Teaching king", "+DS": "Buddhist spirit"}
SQUARE = re.compile(r"\d{1,2}[a-y]")
TOKEN = re.compile(r"\d+|\+?[A-Za-z]{2}")


def read_board(field):
    """SFEN board field -> {square: (side, notation)}; side 0 Sente, 1 Gote."""
    board = {}
    for r, row in enumerate(field.split("/")):
        f = 25
        for t in TOKEN.findall(row):
            if t.isdigit():
                f -= int(t)
            else:
                board["%d%s" % (f, "abcdefghijklmnopqrstuvwxy"[r])] = (0 if t[-1].isupper() else 1, t.upper())
                f -= 1
    return board


def write_board(board):
    rows = []
    for r in "abcdefghijklmnopqrstuvwxy":
        out, gap = "", 0
        for f in range(25, 0, -1):
            p = board.get("%d%s" % (f, r))
            if p is None:
                gap += 1
                continue
            if gap:
                out, gap = out + str(gap), 0
            out += p[1] if p[0] == 0 else p[1].lower()
        rows.append(out + (str(gap) if gap else ""))
    return "/".join(rows)


def one_game(job):
    table, seed, flags = job
    opt = ["--promotion", table]
    rec = subprocess.run([ENGINE] + opt + ["replay", seed] + flags, capture_output=True, text=True, check=True).stdout
    lines = [l for l in rec.split("\n") if l.strip()]
    board = read_board(lines[0].split()[0])
    counts = {}
    captures = 0
    for mv in lines[1:]:
        plus = mv.endswith("+")
        sq = SQUARE.findall(mv)
        side, piece = board.pop(sq[0])
        taken = []
        for s in sq[1:]:
            if s in board:
                assert board[s][0] != side, mv
                taken.append(board.pop(s)[1])
        captures += 1 if taken else 0
        after = piece
        if plus:
            conv = [CONVERT[t] for t in taken if t in CONVERT]
            code = piece.lstrip("+")
            exempt = piece in ROYALS or piece == "DE"
            if conv and not exempt:
                after = conv[-1]
                name = CONVERT_NAME[after] + (" (promotion)" if piece == after[1:] and not piece.startswith("+")
                                              and PROMO[table].get(code) == CONVERT_NAME[after] else " (conversion)")
            else:
                assert not piece.startswith("+") and code in PROMO[table], mv
                after = "+" + code
                name = PROMO[table][code]
            assert after != piece, mv
            counts[name] = counts.get(name, 0) + 1
        board[sq[-1]] = (side, after)
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as tf:
        tf.write(rec)
        path = tf.name
    try:
        out = subprocess.run([ENGINE] + opt + ["game", path], capture_output=True, text=True, check=True).stdout
    finally:
        os.unlink(path)
    final = [l for l in out.split("\n") if l.startswith("final ")][0].split()[1]
    assert final == write_board(board), "seed %s: the final position differs from the engine's" % seed
    return counts, captures, len(lines) - 1


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("files", nargs="+", metavar="NAME=CSV")
    ap.add_argument("--games", type=int, default=1000)
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 1)
    args = ap.parse_args()
    cols = []
    with concurrent.futures.ProcessPoolExecutor(max_workers=args.jobs) as pool:
        for spec in args.files:
            name, path = spec.split("=", 1)
            jobs = []
            with open(path, newline="") as f:
                for row in csv.DictReader(f):
                    if len(jobs) >= args.games:
                        break
                    flags = (["--avoid"] if row["avoid"] == "1" else []) + (["--no-mate"] if row["no_mate"] == "1" else [])
                    jobs.append((row["promotion"], row["seed"], flags + ["--limit", row["limit"]]))
            total, captures, plies = {}, 0, 0
            for counts, c, n in pool.map(one_game, jobs, chunksize=4):
                captures += c
                plies += n
                for k, v in counts.items():
                    total[k] = total.get(k, 0) + v
            cols.append((name, len(jobs), plies, captures, total))
    names = sorted({k for c in cols for k in c[4]}, key=lambda k: -max(c[4].get(k, 0) / max(1, c[3]) for c in cols))
    print("| | " + " | ".join(c[0] for c in cols) + " |")
    print("| --- |" + " --- |" * len(cols))
    print("| games | " + " | ".join("{:,}".format(c[1]) for c in cols) + " |")
    print("| capturing moves | " + " | ".join("{:,}".format(c[3]) for c in cols) + " |")
    print("| of them with `+` | " + " | ".join(
        "{:,} ({:.1f} %)".format(sum(c[4].values()), 100.0 * sum(c[4].values()) / c[3]) for c in cols) + " |")
    print("| **of the moves with `+`: the piece becomes a Gold general** | " + " | ".join(
        "{:.1f} %".format(100.0 * c[4].get("Gold general", 0) / max(1, sum(c[4].values()))) for c in cols) + " |")
    for k in [k for k in names if k != "Gold general"][:14]:
        print("| %s, share of the moves with `+` | " % k + " | ".join(
            "{:.1f} %".format(100.0 * c[4].get(k, 0) / max(1, sum(c[4].values()))) for c in cols) + " |")
    return 0


if __name__ == "__main__":
    sys.exit(main())
