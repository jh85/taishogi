#!/usr/bin/env python3
"""Write golden/: test data for a move generator (the next step of the project).

Every expected value in golden/ is printed by the Lean model
(`.lake/build/bin/tai`) and compared here, line by line, with the independent
Python implementation in crosscheck.py. Nothing is written unless the two
agree. The format of the files is described in golden/README.md.

  golden/perft.txt                  perft of the initial position
  golden/special.txt                hand-picked positions for the special rules
  golden/sfen.txt                   SFEN strings a reader must accept or reject
  golden/games.txt                  games: repetition, perpetual check, game end, move limit
  golden/games-limit.txt            one game that ends by the move limit of the rules (10,000 plies)
  golden/positions-games-NN.txt.gz  positions from pseudo-random games
  golden/positions-random-NN.txt.gz random placements of pieces
  golden/positions-enwiki-NN.txt.gz random placements under the English Wikipedia promotion table

and the files of the English Wikipedia option (`*-enwiki*`).

Two things are not made here and are kept as they are:
  * the lines `perft 4` and `divide 4` of the two perft files. They are written by
    `engine/scripts/check_perft4.py --all --golden` (Lean and the C++ engine; Python is too slow
    for depth 4) and copied from the existing file when it is written again;
  * the move records of the two games of `games-limit*.txt`, in `scripts/limit_games/`. They are
    games of the engine's random player (`tai-engine [--promotion enwiki] replay SEED --avoid`,
    seeds 15877557680026113759 and 13991493778801662421). Lean and Python replay them here.

Usage (from the project root, after `lake build tai`):
    python3 scripts/make_golden.py [--jobs N] [--no-perft3]
"""
import argparse
import concurrent.futures
import gzip
import io
import os
import random
import re
import subprocess
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crosscheck as cc  # the independent Python rules implementation

ROOT = cc.ROOT
OUT = os.path.join(ROOT, "golden")
EXE = os.path.join(ROOT, ".lake", "build", "bin", "tai")
with open(os.path.join(ROOT, "tai_startpos.sfen"), encoding="utf-8") as f:
    START = f.read().strip()

PER_FILE = 25  # positions per positions-*.txt.gz


def die(msg):
    sys.exit("make_golden.py: " + msg)


def lean(command, lines, extra=(), options=()):
    return cc.run_lean(EXE, command, lines, extra, options)


# ------------------------------------------------------------------ hand-picked positions

def piece_of_token(tok):
    prom = tok.startswith("+")
    body = tok.lstrip("+")
    return ("b" if body.isupper() else "w", body.upper(), prom)


def sfen_of(turn, pieces, n=1, royals=True):
    """SFEN from {square: token}. A Crown prince is added on 25y / 25a for a
    side that has no royal among the given pieces."""
    board = {cc.parse_square(sq): piece_of_token(tok) for sq, tok in pieces.items()}
    if royals:
        for side, sq, tok in (("b", "25y", "CP"), ("w", "25a", "cp")):
            if cc.royal_count(board, side) == 0:
                s = cc.parse_square(sq)
                if s in board:
                    die("default Crown prince square %s is taken" % sq)
                board[s] = piece_of_token(tok)
    return cc.to_sfen(board, turn, n)


# (id, title, side to move, pieces or None for the initial position, strings that must be valid,
#  strings that must not be valid)
SPECIAL = [
    ("initial", "The initial position: 304 moves, 271 of them of the Emperor", "b", None,
     ["13s13r", "13y13m", "13t13r", "13t13r13q", "22t22r", "8r8q"], ["13y13a", "13y13x", "13s13r+", "13t13s", "13g13h"]),

    # ---- the Emperor (5.5)
    ("emperor-example", "The example of 5.5: Sente's Emperor on 1e, a Gote Pawn on 1c and a Gote Rook on 1g. The "
     "Emperor cannot capture the Pawn, because after the capture the Rook attacks 1c along the file. (The test "
     "on the position before the move would allow it.) It may capture the Rook and the unprotected Crown prince",
     "b", {"1e": "EM", "1c": "pa", "1g": "ro"}, ["1e1g", "1e25a", "1e13m"], ["1e1c", "1e1e"]),
    ("emperor-example-2g", "The same with the Rook on 2g: the capture of the Pawn is legal", "b",
     {"1e": "EM", "1c": "pa", "2g": "ro"}, ["1e1c", "1e2g"], []),
    ("emperor-takes-emperor", "Two Emperors, nothing else: the side to move captures the enemy Emperor. Both "
     "sides are in check", "b", {"13y": "EM", "13a": "em"}, ["13y13a", "13y1a"], ["13y13y"]),
    ("emperor-protected", "Gote's Emperor is protected by a Gold general and cannot be captured. The Gold "
     "general is protected by the Emperor only, which does not count, and can be captured; so can the Pawn. "
     "Sente is in check: Gote's Emperor could capture Sente's", "b",
     {"13y": "EM", "13a": "em", "12a": "go", "5e": "pa"}, ["13y12a", "13y5e"], ["13y13a"]),
    ("emperor-special-attackers", "Pieces that the Emperor cannot capture because it would be recaptured by a "
     "hook move round a corner (5e), by a flying slide over two pieces (20e), by the landing 3 of a Lion dog "
     "over two pieces (12e), by a Knight's leap (3m)", "b",
     {"13y": "EM", "5e": "pa", "9i": "hm", "20e": "pa", "17b": "+bb", "18c": "go", "19d": "go",
      "12e": "pa", "12b": "ld", "12c": "go", "12d": "go", "3m": "pa", "4k": "kn"},
     ["13y13m"], ["13y5e", "13y20e", "13y12e", "13y3m"]),
    ("emperor-blocked-attacker", "A Rook behind its own Pawn does not protect the Pawn on 22m", "b",
     {"13y": "EM", "22m": "pa", "22j": "ro", "22k": "pa"}, ["13y22m"], ["13y22k"]),
    ("emperor-last-royal", "The test applies when the piece is the enemy's last royal: the Crown prince is "
     "protected by the Gold general and cannot be captured, although the game would end; the Gold general is "
     "protected by the Crown prince", "b",
     {"13y": "EM", "13a": "cp", "12a": "go"}, ["13y13m"], ["13y13a", "13y12a"]),
    ("emperor-own-pieces", "The Emperor moves to attacked empty squares and never onto a friendly piece; it "
     "cannot stay where it is", "b",
     {"13y": "EM", "12y": "GO", "1a": "ro"}, ["13y1m", "13y2a", "13y1a"], ["13y12y", "13y13y"]),
    ("emperor-gote", "Gote to move: the same rule for Gote's Emperor (the Pawn on 1w is protected by the Rook "
     "through the Emperor's own square)", "w",
     {"1u": "em", "1w": "PA", "1s": "RO", "9m": "GO"}, ["1u9m", "1u1s"], ["1u1w"]),

    # ---- line multi-step move (5.2)
    ("line-open", "Lion dog alone: 80 valid strings (10 sequences in 8 directions), 25 moves: 24 destinations "
     "and one pass", "b", {"13m": "LD"},
     ["13m13l", "13m13l13m", "13m13l13k", "13m13l13k13l", "13m13l13k13j", "13m13l13j", "13m13k", "13m13k13l",
      "13m13k13j", "13m13j", "13m12l13m", "13m16p"], ["13m13i", "13m13l13l", "13m13k13m", "13m13j13k", "13m12k"]),
    ("line-captures", "Lion dog with three Gote Pawns in front: every landing sequence of 5.2 is valid; 1 2 1 "
     "is the same move as 2 1; every capture promotes", "b",
     {"13m": "LD", "13l": "pa", "13k": "pa", "13j": "pa"},
     ["13m13l+", "13m13l13m+", "13m13l13k+", "13m13l13k13l+", "13m13l13k13j+", "13m13l13j+", "13m13k+",
      "13m13k13l+", "13m13k13j+", "13m13j+"], ["13m13l", "13m13l13k13j", "13m13j13k+", "13m13k13m+"]),
    ("line-deva-dark-spirit", "Lion dog with a Deva on the first square and a Dark spirit on the second: 1 2 1 "
     "leaves a Buddhist spirit on 13l and 2 1 a Teaching king, so here they are different moves (5.6: the one "
     "captured last decides)", "b",
     {"13m": "LD", "13l": "dv", "13k": "ds", "13j": "pa"},
     ["13m13l13k13l+", "13m13k13l+", "13m13l13k13j+", "13m13l13j+", "13m13j+", "13m13l13m+"], ["13m13l"]),
    ("line-jumps", "A friendly piece on the first square: no sequence that lands there, but the Lion dog jumps "
     "it. Horned falcon (&2 forward) and Soaring eagle (&2 diagonally forward) with a friendly Pawn in front", "b",
     {"13m": "LD", "13l": "PA", "13k": "pa", "5m": "HF", "5l": "PA", "9m": "SE", "9l": "PA"},
     ["13m13k+", "13m13j", "13m13k13j+", "5m5k", "9m8l9m", "9m7k", "9m8l7k", "9m10l9m"],
     ["13m13l", "13m13k13l+", "5m5j", "5m5l", "9m9k"]),
    ("line-teaching-king", "Teaching king (+DV): the Lion dog's move and slides in all 8 directions. The slide "
     "is blocked by the Pawn on 13k; the line move jumps it", "b",
     {"13m": "+DV", "13k": "pa", "13j": "pa", "13i": "pa"},
     ["13m13l", "13m13k", "13m13j", "13m13k13j", "13m13l13k13j", "13m1m", "13m1y", "13m13l13m"],
     ["13m13i", "13m13k+", "13m13h"]),
    ("line-furious-fiend", "Furious fiend (+LI): the lion move and the Lion dog's move. 13m13l12k is a lion "
     "move, 13m13l13j a line move, and 13m13k is both", "b",
     {"13m": "+LI", "13l": "pa", "12k": "pa", "13j": "pa"},
     ["13m13l", "13m13l12k", "13m13l13j", "13m13k", "13m13l13k13j", "13m13j", "13m12k", "13m13l13m"],
     ["13m12k13j", "13m13l+", "13m13i"]),
    ("line-gote", "Gote to move: Gote's Horned falcon and Soaring eagle point towards rank y", "w",
     {"13m": "hf", "13n": "PA", "13o": "PA", "9m": "se", "8n": "PA", "10n": "PA"},
     ["13m13n+", "13m13n13o+", "13m13n13m+", "13m13o+", "9m8n9m+", "9m8n7o+", "9m10n+", "9m9o", "9m7o"],
     ["13m13l13k", "9m6p", "13m13p"]),

    # ---- lion move (5.1), one move per result (7.5)
    ("lion-open", "Lion alone: 88 valid strings, 25 moves", "b",
     {"13m": "LI"}, ["13m12l13m", "13m14n13m", "13m12l11k", "13m11k", "13m12m11m"], ["13m13j", "13m12l13m+", "13m11k12l"]),
    ("lion-igui-pass", "Lion with a Gote Pawn in front, and a Lion dog elsewhere: igui (13m13l13m+), and one "
     "pass among the legal moves although 15 strings pass", "b",
     {"13m": "LI", "13l": "pa", "5e": "LD"},
     ["13m13l13m+", "13m13l+", "13m12l13m", "5e5d5e", "5e4e5e", "13m13l12k+"], ["13m13l13m", "13m13l"]),
    ("lion-two-fiends", "Two Furious fiends beside one Gote Pawn: capturing the Pawn and returning is one move, "
     "whichever piece makes it; so is the pass", "b",
     {"13m": "+LI", "11m": "+LI", "12l": "pa"},
     ["13m12l13m", "11m12l11m", "13m12l", "11m12l", "13m13l13m"], ["13m12l13m+"]),
    ("lion-buddhist-spirit", "Buddhist spirit (+DS): the lion move and slides in all 8 directions. It reaches "
     "13k by a step and a step, by a leap and by a slide", "b",
     {"13m": "+DS", "13l": "pa", "13j": "pa"},
     ["13m13l", "13m13l13k", "13m13k", "13m13l13m", "13m1a", "13m13y", "13m12l13k"], ["13m13j", "13m13l+", "13m13l13j"]),
    ("lion-eastern-barbarian", "The Lion promoted from an Eastern barbarian (+EB) is a Lion that cannot promote; "
     "the Lion promotes to Furious fiend on any capture", "b",
     {"13m": "+EB", "13l": "pa", "5m": "LI", "5l": "pa"},
     ["13m13l", "13m13l13m", "5m5l+", "5m5l5m+", "5m5l5k+"], ["13m13l+", "5m5l", "5m5l5m"]),
    ("lion-blocked", "Lion with eight friendly neighbours: no step and no pass, only the 16 leaps", "b",
     {"13m": "LI", "12l": "GO", "13l": "GO", "14l": "GO", "12m": "GO", "14m": "GO", "12n": "GO", "13n": "GO", "14n": "GO"},
     ["13m11k", "13m13k", "13m15o"], ["13m12l13m", "13m12l", "13m12l11k"]),

    # ---- hook move (5.3)
    ("hook-open", "Hook mover alone: every square of the board, most by two paths (1198 paths, 623 moves)", "b",
     {"13m": "HM"}, ["13m1a", "13m25a+", "13m1y", "13m12l", "13m13a"], ["13m25y", "13m13m", "13m25a"]),
    ("hook-blocked", "Hook mover: it does not jump, stops where it captures, and turns on empty squares only", "b",
     {"13m": "HM", "13k": "pa", "12m": "PA", "14m": "pa"},
     ["13m13k+", "13m14m+", "13m14n", "13m12l", "13m14l"], ["13m13j", "13m15m", "13m14k", "13m12k", "13m12m", "13m13k"]),
    ("hook-peacock", "Peacock alone: it starts diagonally forward and may turn diagonally backward (13m15m, "
     "13m11m), reaches 13k by either diagonal, and has BL2 BR2 as ordinary slides", "b",
     {"13m": "PE"}, ["13m15m", "13m11m", "13m13k", "13m1a", "13m25a+", "13m15o", "13m11o", "13m14n"],
     ["13m10p", "13m13o", "13m12m", "13m13l"]),
    ("hook-peacock-blocked", "Peacock: no turn on the square of a capture, no passing a piece", "b",
     {"13m": "PE", "14l": "pa", "11k": "PA"},
     ["13m14l+", "13m12l", "13m11m"], ["13m15m", "13m15k", "13m11k", "13m10j", "13m14l"]),
    ("hook-diagonal", "Tengu (hook diagonally, and one step orthogonally) and Capricorn (hook diagonally)", "b",
     {"13m": "TE", "5e": "CA", "20t": "pa"},
     ["13m13l", "13m12m", "13m20t+", "13m6f", "13m13k", "5e1a", "5e1i", "5e5c"], ["13m13j", "13m4d", "5e5d", "5e4e"]),
    ("hook-promoted", "The promoted pieces with a hook move: +PN (Hook mover) and +OK (Tengu); and a Gote "
     "Peacock, which points the other way", "b",
     {"13m": "+PN", "5e": "+OK", "20j": "pe", "13e": "pa"},
     ["13m13e", "13m1a", "5e5d", "5e1a", "5e9a", "5e5c"], ["13m13e+", "13m13d", "5e5d5c", "5e5b"]),

    # ---- flying slide (5.4)
    ("fly-free-bear", "Free bear (+BB): diagonally forward it lands on every empty square and every enemy "
     "piece, over anything, but not on friendly pieces; its captures have no +", "b",
     {"13m": "+BB", "14l": "PA", "15k": "pa", "16j": "pa", "12l": "pa", "11k": "PA"},
     ["13m15k", "13m16j", "13m17i", "13m25a", "13m24b", "13m12l", "13m10j", "13m1a", "13m1m", "13m1y"],
     ["13m14l", "13m11k", "13m15k+", "13m13l"]),
    ("fly-gote", "Gote's Free bear: diagonally forward is towards rank y", "w",
     {"13m": "+bb", "12n": "pa", "11o": "PA", "14n": "PA"},
     ["13m11o", "13m10p", "13m14n", "13m15o", "13m1y", "13m12l", "13m1a"], ["13m12n", "13m11o+", "13m13n"]),

    # ---- the two Great dragons (3.1, 3.2)
    ("great-dragons", "GD on 13m with a friendly Pawn on 14m: it leaps to 15m and 16m. +KR (the Great dragon "
     "promoted from a Kirin) on 10m with Gote Pawns on 9m and 8m: no leap, and it moves diagonally forward", "b",
     {"13m": "GD", "14m": "PA", "10m": "+KR", "9m": "pa", "8m": "pa"},
     ["13m15m", "13m16m", "13m11m", "13m12m", "10m9m", "10m11l", "10m7j", "10m11m"],
     ["13m14m", "13m17m", "13m14l", "13m10m", "10m8m", "10m6i", "10m9m+"]),
    ("great-dragon-leaps", "GD with Gote Pawns on the four squares to its right: it captures the first by "
     "sliding and the second and third by leaping, and promotes", "b",
     {"13m": "GD", "12m": "pa", "11m": "pa", "10m": "pa", "9m": "pa"},
     ["13m12m+", "13m11m+", "13m10m+"], ["13m9m+", "13m11m", "13m12m11m+"]),

    # ---- conversion (5.6)
    ("conversion-cases", "One capture of each kind: a Pawn, a promoted Pawn and a Dragon horse (which cannot "
     "promote) convert; the Drunk elephant promotes to +DE; +DE, the Crown prince and the Emperor stay as they "
     "are; a Teaching king that captures a Deva stays +DV without +, and becomes +DS by capturing a Dark "
     "spirit; a Deva that captures a Dark spirit becomes +DS", "b",
     {"13m": "PA", "13l": "dv", "10m": "+PA", "10l": "dv", "7m": "DH", "7l": "ds", "4m": "DE", "4l": "dv",
      "20m": "+DE", "20l": "ds", "24y": "EM", "24x": "+dv", "17m": "+DV", "17l": "dv", "16m": "+DV", "16l": "ds",
      "22m": "DV", "21l": "ds", "19m": "DS", "18l": "pa", "25y": "CP"},
     ["13m13l+", "10m10l+", "7m7l+", "4m4l+", "20m20l", "24y24x", "25y24x", "17m17l", "16m16l+", "22m21l+", "19m18l+"],
     ["13m13l", "10m10l", "7m7l", "4m4l", "20m20l+", "24y24x+", "25y24x+", "17m17l+", "16m16l"]),
    ("conversion-two-captures", "A Lion next to a Deva, a Dark spirit, a Buddhist spirit and a Pawn. Deva then "
     "Pawn: +DV, not a Furious fiend. Deva then Dark spirit: +DS; Dark spirit then Deva: +DV. Igui of the "
     "Deva: +DV on the start square", "b",
     {"13m": "LI", "13l": "dv", "13k": "pa", "12l": "ds", "14l": "+ds"},
     ["13m13l13k+", "13m13l13m+", "13m13l12l+", "13m12l13l+", "13m14l13l+", "13m13l14l+", "13m13k+"],
     ["13m13k13l+", "13m13l13k", "13m13l"]),
    ("conversion-gote", "Gote to move: a Gote Pawn captures a Dark spirit and a Gote Lion dog captures a "
     "Teaching king and a Buddhist spirit in either order", "w",
     {"13m": "pa", "13n": "DS", "5e": "ld", "5f": "+DV", "5g": "+DS"},
     ["13m13n+", "5e5f5g+", "5e5g5f+", "5e5f5g5f+", "5e5f+", "5e5f5e+"], ["13m13n", "5e5f"]),

    # ---- the end of the game inside a move, check (6)
    ("last-royal", "Lion dog in front of Gote's only royal with a Pawn behind it: the move ends on the capture "
     "of the last royal, and no string goes on from 13l. 13m13k13l+ captures the Pawn first. Gote is in check", "b",
     {"13m": "LD", "13l": "cp", "13k": "pa"},
     ["13m13l+", "13m13k13l+", "13m13k+", "13m13j", "13m13k13j+"],
     ["13m13l", "13m13l13k+", "13m13l13m+", "13m13l13k13l+", "13m13l13k13j+", "13m13l13j+"]),
    ("last-royal-of-two", "The same with a second Gote royal elsewhere: the move goes on, and Gote is not in check",
     "b", {"13m": "LD", "13l": "cp", "13k": "pa", "1a": "em"},
     ["13m13l+", "13m13l13k+", "13m13l13m+", "13m13l13k13j+"], ["13m13l"]),
    ("lion-two-royals", "A Lion beside the opponent's two royals: Gote is in check, because the Lion can "
     "capture both in one move, which ends the game", "b",
     {"13m": "LI", "13l": "cp", "12k": "em"},
     ["13m13l12k+", "13m13l+", "13m13l13m+", "13m12k+"], ["13m12k13l+", "13m13l12k"]),
    ("check-two-royals", "Sente has two royals. The Lion dog on 13v captures both with the sequence 1 3, so "
     "Sente is in check; Sente may leave the check where it is", "b",
     {"13y": "CP", "13w": "+DE", "13v": "ld"}, ["13y12y", "13w13v", "13w12v"], []),
    ("check-one-of-two", "A Rook attacks one of Sente's two royals: not check", "b",
     {"13y": "CP", "13x": "+DE", "13p": "ro"}, ["13x13w", "13y12y"], []),
    ("check-three-royals", "Three Sente royals in a row in front of a Lion dog: check (1 2 3). The Emperor may "
     "capture the Lion dog: nothing protects it", "b",
     {"13y": "CP", "13x": "+DE", "13w": "EM", "13v": "ld"}, ["13w13v", "13w1a"], []),

    # ---- pieces without a move, no legal move (6)
    ("no-move-pieces", "A Pawn, a Lance, a Stone general and an Iron general on the last rank and a Knight on "
     "the second have no move; neither have +ST and +IR on the last rank", "b",
     {"13a": "PA", "12a": "LA", "11b": "KN", "10a": "ST", "9a": "IR", "8a": "+ST", "7a": "+IR", "6a": "WO", "5a": "RL"},
     ["25y24x"], ["13a13b", "11b10a", "10a9b"]),
    ("no-legal-move", "Sente to move: Crown prince 1a, Iron general 2a, Knight 1b, Pawn 2b. No legal move: "
     "Sente loses. Sente is also in check (Gote's Emperor could capture the Crown prince)", "b",
     {"1a": "CP", "2a": "IR", "1b": "KN", "2b": "PA", "13m": "em"}, [], ["1a1b", "2b2a", "1b2a"]),
    ("no-legal-move-no-check", "The same against a Crown prince and a Lion dog that attacks nothing royal: no "
     "legal move, not in check, and Sente loses all the same", "b",
     {"1a": "CP", "2a": "IR", "1b": "KN", "2b": "PA", "13m": "cp", "2c": "ld"}, [], ["1a1b"]),
]


def rows_sfen(rows, turn="b", tail="- 1", ranks=25):
    """SFEN from {rank number: rank string}; other ranks are empty."""
    return "/".join(rows.get(r, "25") for r in range(1, ranks + 1)) + " " + turn + " " + tail


SFEN_TESTS = [
    ("the initial position", "accept", START),
    ("a Crown prince each", "accept", rows_sfen({1: "12cp12", 25: "12CP12"})),
    ("Gote to move", "accept", rows_sfen({1: "12cp12", 25: "12CP12"}, turn="w")),
    ("a move number of several digits", "accept", rows_sfen({1: "12cp12", 25: "12CP12"}, tail="- 468")),
    ("+DE is a royal: Sente has no other", "accept", rows_sfen({1: "12cp12", 25: "12+DE12"})),
    ("an Emperor as the only royal", "accept", rows_sfen({1: "12em12", 25: "12EM12"})),
    ("the two Great dragons, GD and +KR", "accept", rows_sfen({1: "12cp12", 13: "GD+KR23", 25: "12CP12"})),
    ("a Teaching king and a Buddhist spirit", "accept", rows_sfen({1: "12cp12", 13: "+DV+ds23", 25: "12CP12"})),
    ("promoted pieces of different origin that move alike", "accept",
     rows_sfen({1: "12cp12", 13: "GO+PA+RO22", 25: "12CP12"})),
    ("a rank written as pieces and several counts", "accept", rows_sfen({1: "1cp10pa12", 25: "12CP12"})),
    ("four royals of one side: more than can arise in play, accepted by the reader", "accept",
     rows_sfen({1: "12cp12", 25: "CPCPEM+DE21"})),
    ("two Emperors of one side", "accept", rows_sfen({1: "12cp12", 25: "EMEM23"})),
    ("an unpromoted Pawn on the last rank: it has no move, but the position is accepted", "accept",
     rows_sfen({1: "PA11cp12", 25: "12CP12"})),
    ("two Sente Pawns on one file", "accept", rows_sfen({1: "12cp12", 10: "PA24", 11: "PA24", 25: "12CP12"})),
    ("a `+` on a kind that cannot promote (Crown prince)", "reject", rows_sfen({1: "12cp12", 25: "12+CP12"})),
    ("a `+` on a kind that cannot promote (Emperor)", "reject", rows_sfen({1: "12cp12", 25: "11+EMCP12"})),
    ("a `+` on a kind that cannot promote (Dragon horse)", "reject", rows_sfen({1: "12cp12", 13: "+DH24", 25: "12CP12"})),
    ("a `+` on a kind that cannot promote (Dragon king, Gote)", "reject", rows_sfen({1: "12cp12", 13: "+dk24", 25: "12CP12"})),
    ("a `+` on a kind that cannot promote (Free king)", "reject", rows_sfen({1: "12cp12", 13: "+FK24", 25: "12CP12"})),
    ("Sente has no royal: an unpromoted Drunk elephant is not one", "reject", rows_sfen({1: "12cp12", 25: "12DE12"})),
    ("Gote has no royal", "reject", rows_sfen({1: "12go12", 25: "12CP12"})),
    ("an empty board", "reject", rows_sfen({})),
    ("a leading zero in an empty-square count", "reject", rows_sfen({1: "012cp12", 25: "12CP12"})),
    ("a count of zero", "reject", rows_sfen({1: "12cp12", 25: "0CP24"})),
    ("a rank of 24 squares", "reject", rows_sfen({1: "12cp11", 25: "12CP12"})),
    ("a rank of 26 squares", "reject", rows_sfen({1: "12cp13", 25: "12CP12"})),
    ("digits run together are one number: 1212 is not 12 and 12", "reject", rows_sfen({1: "cp1212", 25: "12CP12"})),
    ("an empty-square count over 25", "reject", rows_sfen({1: "12cp12", 13: "26", 25: "12CP12"})),
    ("24 ranks", "reject", rows_sfen({1: "12cp12", 24: "12CP12"}, ranks=24)),
    ("26 ranks", "reject", rows_sfen({1: "12cp12", 26: "12CP12"}, ranks=26)),
    ("an unknown code", "reject", rows_sfen({1: "12cp12", 13: "KI24", 25: "12CP12"})),
    ("a code in mixed case", "reject", rows_sfen({1: "12cp12", 25: "12Cp12"})),
    ("a single letter", "reject", rows_sfen({1: "12cp12", 13: "P24", 25: "12CP12"})),
    ("a `+` before a count", "reject", rows_sfen({1: "12cp12", 13: "+25", 25: "12CP12"})),
    ("a bad side to move", "reject", rows_sfen({1: "12cp12", 25: "12CP12"}, turn="x")),
    ("three fields", "reject", rows_sfen({1: "12cp12", 25: "12CP12"}, tail="-")),
    # added for v0.2 of the specification (7.1: exactly four fields; the third field and the move number are ignored)
    ("five fields", "reject", rows_sfen({1: "12cp12", 25: "12CP12"}, tail="- 1 x")),
    ("a third field other than `-`: ignored", "accept", rows_sfen({1: "12cp12", 25: "12CP12"}, tail="5e 1")),
    ("a move number that is not a number: ignored", "accept", rows_sfen({1: "12cp12", 25: "12CP12"}, tail="- x")),
]


def stalemate_game():
    with open(os.path.join(ROOT, "Tai", "Generated", "StalemateGame.lean"), encoding="utf-8") as f:
        return re.findall(r'"((?:\d+[a-y])+\+?)"', f.read())


ROOK_CHECK = sfen_of("w", {"13y": "CP", "1x": "ro"})
ROOK_QUIET = sfen_of("w", {"13y": "CP", "1w": "ro"})
TWO_DOGS = sfen_of("b", {"13m": "LD", "5e": "ld"})

# (id, title, start SFEN, move limit or None, moves, expected end of the last ply line)
GAMES = [
    ("repetition-draw", "Fourfold repetition without check: a draw. The position after ply 12 is the fourth "
     "occurrence of the starting position", ROOK_QUIET, None,
     ["1w2w", "13y13x", "2w1w", "13x13y"] * 3, "draw repetition"),
    ("repetition-from-initial", "Fourfold repetition from the initial position: both sides move a Go-between "
     "forward and back", START, None, ["8r8q", "18h18i", "8q8r", "18i18h"] * 3, "draw repetition"),
    ("perpetual-check-by-gote", "Gote's Rook checks Sente's only royal with every move: at the fourth "
     "occurrence Gote, the side giving check, loses", ROOK_CHECK, None,
     ["1x1y", "13y13x", "1y1x", "13x13y"] * 3, "sente_wins perpetual_check"),
    ("perpetual-check-by-sente", "The same with the colours reversed: Sente loses",
     sfen_of("b", {"13a": "cp", "25b": "RO"}), None, ["25b25a", "13a13b", "25a25b", "13b13a"] * 3,
     "gote_wins perpetual_check"),
    ("check-on-some-moves", "Gote gives check with the first and the fourth move of a cycle of eight plies "
     "only: a draw", ROOK_CHECK, None,
     ["1x1y", "13y13x", "1y1w", "13x13y", "1w1v", "13y13x", "1v1x", "13x13y"] * 3, "draw repetition"),
    ("perpetual-check-by-emperor", "Gote's Emperor could capture Sente's unprotected Crown prince wherever it "
     "stands, so every move of Gote gives check, here those of a Gold general: Gote loses at the fourth occurrence",
     sfen_of("w", {"13y": "CP", "1a": "em", "5e": "go"}), None,
     ["5e5f", "13y13x", "5f5e", "13x13y"] * 3, "sente_wins perpetual_check"),
    ("mutual-check-by-emperors", "An unprotected Emperor is the only royal of each side: both sides give check "
     "with every move, and the fourth occurrence is a draw",
     sfen_of("w", {"13y": "EM", "1a": "em"}), None, ["1a2a", "13y13x", "2a1a", "13x13y"] * 3, "draw repetition"),
    ("repetition-with-aliases", "Both sides pass with a Lion dog, written with different valid strings: a "
     "reader must take them for the same move, and the position repeats", TWO_DOGS, None,
     ["13m13l13m", "5e5f5e", "13m14m13m", "5e4e5e", "13m12n13m", "5e6d5e"], "draw repetition"),
    ("royal-capture", "A Lance captures the only royal: the game is over and no further move is accepted",
     sfen_of("b", {"5m": "LA", "5c": "cp"}), None, ["5m5c+", "25y24y"], "game_over"),
    ("emperor-takes-emperor", "Sente's Emperor captures Gote's unprotected Emperor, Gote's only royal",
     sfen_of("b", {"13y": "EM", "13a": "em"}), None, ["13y13a"], "sente_wins royals_captured"),
    ("last-royal-inside-a-move", "A Lion dog captures the last royal at its first landing: the move is "
     "13m13l+",
     sfen_of("b", {"13m": "LD", "13l": "cp", "13k": "pa"}), None, ["13m13l+"], "sente_wins royals_captured"),
    ("last-royal-move-too-long", "The same position: a string that goes on after the capture of the last "
     "royal is not a move",
     sfen_of("b", {"13m": "LD", "13l": "cp", "13k": "pa"}), None, ["13m13l13k+"], "illegal"),
    ("two-royals-in-one-move", "A Lion captures the opponent's two royals in one move",
     sfen_of("b", {"13m": "LI", "13l": "cp", "12k": "em"}), None, ["13m13l12k+"], "sente_wins royals_captured"),
    ("one-royal-left", "A Lion captures one of two royals and the game goes on; the Emperor then captures the "
     "Furious fiend",
     sfen_of("b", {"13m": "LI", "13l": "cp", "1a": "em"}), None, ["13m13l+", "1a13l"], "ongoing"),
    ("conversion-in-play", "A Pawn captures a Deva and becomes a Teaching king; Gote's Dark spirit captures "
     "it and becomes a Teaching king in turn; a Lion captures that and a Pawn in one move",
     sfen_of("b", {"13m": "PA", "13l": "dv", "12k": "ds", "14m": "LI", "12j": "pa"}), None,
     ["13m13l+", "12k13l+", "14m13l12k+"], "ongoing"),
    ("no-legal-move", "A game of 468 plies from the initial position after which Sente has no legal move and loses",
     START, None, stalemate_game(), "gote_wins no_legal_move"),
    ("move-limit", "With a move limit of 5 the game is a draw after ply 5",
     ROOK_QUIET, 5, ["1w2w", "13y13x", "2w1w", "13x13y", "1w2w"], "draw move_limit"),
    ("move-limit-then-move", "No move is accepted after the limit",
     ROOK_QUIET, 5, ["1w2w", "13y13x", "2w1w", "13x13y", "1w2w", "13y13x"], "game_over"),
    ("move-limit-and-repetition", "A limit of 12 and a fourth occurrence at ply 12: the repetition rule decides",
     ROOK_CHECK, 12, ["1x1y", "13y13x", "1y1x", "13x13y"] * 3, "sente_wins perpetual_check"),
    ("move-limit-and-royal-capture", "A limit of 1 and a capture of the last royal at ply 1: the capture decides",
     sfen_of("b", {"5m": "LA", "5c": "cp"}), 1, ["5m5c+"], "sente_wins royals_captured"),
    # added for v0.2 of the specification (6: the limit counts plies from the start of the game; 7.1: the move
    # number of the SFEN is ignored)
    ("move-limit-and-move-number", "The limit counts the plies of the game; the move number of the starting SFEN "
     "plays no part", ROOK_QUIET[:-1] + "100", 5, ["1w2w", "13y13x", "2w1w", "13x13y", "1w2w"], "draw move_limit"),
]


def check_special(special=None, name="special.txt", options=(),
                  header="# Hand-picked positions for the special rules. Format: see README.md."):
    """Expected output for the hand-picked positions, from Lean, compared with Python."""
    special = SPECIAL if special is None else special
    sfens = [START if pieces is None else sfen_of(turn, pieces) for (_, _, turn, pieces, _, _) in special]
    lean_g = cc.split_blocks(lean("golden", sfens, options=options), "sfen")
    lean_s = cc.split_blocks(lean("strings", sfens, options=options), "sfen")
    out = io.StringIO()
    out.write(header + "\n")
    nmoves = 0
    wrong = []
    for i, (pid, title, _turn, _pieces, accept, reject) in enumerate(special):
        mine_g, mine_s = cc.golden_block(sfens[i]), cc.strings_block(sfens[i])
        if lean_g[i] != mine_g or lean_s[i] != mine_s:
            diff = sorted(set(lean_g[i] + lean_s[i]) ^ set(mine_g + mine_s))
            die("special position %s: Lean and Python differ: %s" % (pid, [d[:60] for d in diff[:6]]))
        canon = {ln.split()[0] for ln in mine_g[3:]}
        alias = {ln.split()[1] for ln in mine_s[2:]}
        valid = canon | alias
        for s in accept:
            if s not in valid:
                wrong.append("%s: %s should be a valid string" % (pid, s))
        for s in reject:
            if s in valid:
                wrong.append("%s: %s should not be a valid string" % (pid, s))
        nmoves += len(canon)
        out.write("\nposition %s\ntitle %s\n" % (pid, title))
        out.write("\n".join(mine_g) + "\n")
        out.write("\n".join(mine_s[1:]) + "\n")
        out.write("rejects %d\n" % len(reject))
        for s in reject:
            out.write("reject %s\n" % s)
        out.write("end\n")
    if wrong:
        die("hand-picked positions:\n  " + "\n  ".join(wrong))
    with open(os.path.join(OUT, name), "w", encoding="utf-8") as f:
        f.write(out.getvalue())
    return len(special), nmoves


def check_sfen_tests(tests=None, name="sfen.txt", options=(),
                     header="# SFEN strings for the reader (spec 7.1, 7.3). Format: see README.md."):
    tests = SFEN_TESTS if tests is None else tests
    lines = [s for (_, _, s) in tests]
    blocks = cc.split_blocks(lean("golden", lines, options=options), "sfen")
    out = [header]
    for i, (text, verdict, sfen) in enumerate(tests):
        lean_ok = not (len(blocks[i]) == 2 and blocks[i][1].startswith("error"))
        try:
            cc.load_sfen(sfen)
            py_ok = True
        except ValueError:
            py_ok = False
        if lean_ok != py_ok or lean_ok != (verdict == "accept"):
            die("SFEN test %r: expected %s, Lean %s, Python %s" % (text, verdict, lean_ok, py_ok))
        out.append("# " + text)
        out.append("%s %s" % (verdict, sfen))
    with open(os.path.join(OUT, name), "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")
    return len(tests)


RULE = "rule"   # as a limit: the move limit of the rules (spec 6), `--limit rule` for the Lean executable


def kept_depth4(name, moves):
    """The lines `perft 4` and `divide 4` of an existing perft file (see the docstring): the line for
    the total, and the lines below the first moves. Empty if the file has none."""
    path = os.path.join(OUT, name)
    if not os.path.exists(path):
        return [], []
    with open(path, encoding="utf-8") as f:
        lines = f.read().split("\n")
    total = [l for l in lines if l.startswith("perft 4 ")]
    div = [l for l in lines if l.startswith("divide 4 ")]
    if not total and not div:
        return [], []
    if len(total) != 1 or [l.split()[2] for l in div] != list(moves) \
            or sum(int(l.split()[3]) for l in div) != int(total[0].split()[2]):
        die("%s: the lines of depth 4 do not fit the first moves or their sum" % name)
    return total, div


def limit_game(table):
    """The game of scripts/limit_games/ for a table, as an entry of a list of games."""
    with open(os.path.join(ROOT, "scripts", "limit_games", table + ".txt"), encoding="utf-8") as f:
        lines = [l for l in f.read().split("\n") if l.strip()]
    if lines[0] != START or len(lines) != 1 + cc.MOVE_LIMIT:
        die("scripts/limit_games/%s.txt: expected the initial position and %d moves" % (table, cc.MOVE_LIMIT))
    return ("move-limit-of-the-rules",
            "A game of the engine's random player from the initial position that is still going on after "
            "%d plies: a draw by the move limit of the rules" % cc.MOVE_LIMIT,
            START, RULE, lines[1:], "draw move_limit")


def check_games(games=None, name="games.txt", base_options=(), header="# Games. Format: see README.md."):
    games = GAMES if games is None else games
    out = [header]
    for (gid, title, start, limit, moves, expect) in games:
        options = list(base_options) + (["--limit", str(limit)] if limit is not None else [])
        if limit == RULE:
            limit = cc.MOVE_LIMIT
        blocks = cc.split_blocks(lean("game", [start] + moves + [""], options=options), "start")
        mine = cc.game_block([start] + moves, limit)
        if len(blocks) != 1 or blocks[0] != mine:
            diff = sorted(set(blocks[0] if blocks else []) ^ set(mine))
            die("game %s: Lean and Python differ: %s" % (gid, [d[:80] for d in diff[:6]]))
        last = mine[-2]
        if expect is not None and not last.endswith(" " + expect):
            die("game %s: expected the last ply to end with %r, got %r" % (gid, expect, last[:120]))
        out += ["", "game " + gid, "title " + title]
        out += [mine[0]] + (["limit %d" % limit] if limit is not None else []) + mine[1:] + ["end"]
    with open(os.path.join(OUT, name), "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")
    return len(games)


# ------------------------------------------------------------------ the English Wikipedia option
#
# Everything below belongs to the promotion table of spec 4, "Option": 36 kinds promote instead of 88,
# and `+OR` is a Wizard stork. The files are written by enwiki_stage() and have `enwiki` in their name.

SPECIAL_ENWIKI = [
    ("enwiki-initial", "The initial position: the same 304 moves as under the default table", "b", None,
     ["13s13r", "13y13m", "13t13r13q"], ["13s13r+", "13y13a"]),
    ("enwiki-pawn-captures", "A Pawn does not promote under the option: the capture has no `+` and the Pawn "
     "stays a Pawn", "b", {"13m": "PA", "13l": "pa"}, ["13m13l"], ["13m13l+"]),
    ("enwiki-kinds-that-do-not-promote", "Captures by a Lance, a Gold general, a Soaring eagle, a Peacock, a "
     "Great dragon and a Blind bear: none of them promotes under the option, and none of the moves has a `+`",
     "b", {"1m": "LA", "1e": "pa", "5m": "GO", "5l": "pa", "9m": "SE", "9l": "pa", "13m": "PE", "12l": "pa",
           "17m": "GD", "17l": "pa", "21m": "BB", "20l": "pa"},
     ["1m1e", "5m5l", "9m9l", "13m12l", "17m17l", "21m20l"],
     ["1m1e+", "5m5l+", "9m9l+", "13m12l+", "17m17l+", "21m20l+"]),
    ("enwiki-kinds-that-promote", "Captures by a Rook, a Hook mover, a Lion, a Lion dog, a Kirin and a Drunk "
     "elephant: they promote under the option as well, and capturing is compulsory promotion", "b",
     {"1m": "RO", "1e": "pa", "5m": "HM", "5e": "pa", "9m": "LI", "9l": "pa", "13m": "LD", "13l": "pa",
      "17m": "KR", "18l": "pa", "21m": "DE", "21l": "pa"},
     ["1m1e+", "5m5e+", "9m9l+", "13m13l+", "17m18l+", "21m21l+"],
     ["1m1e", "5m5e", "9m9l", "13m13l", "17m18l", "21m21l"]),
    ("enwiki-old-rat", "`+OR` is a Wizard stork under the option (a Bat by default). The Old rat on 5m becomes "
     "one by capturing; the `+OR` on 13m moves as one: one square backward and along all four diagonals, "
     "which a Bat cannot do forward", "b", {"5m": "OR", "4l": "pa", "13m": "+OR"},
     ["5m4l+", "13m13n", "13m12l", "13m1a", "13m13a", "13m14n"], ["5m4l", "13m13o", "13m12m"]),
    ("enwiki-kirin", "`+KR` is a Great dragon with three squares along every diagonal, under both tables; the "
     "initial Great dragon `GD` has no forward diagonal", "b",
     {"5m": "KR", "4l": "pa", "13m": "+KR", "20m": "GD"},
     ["5m4l+", "13m12l", "13m10j", "20m20k"], ["5m4l", "13m9i", "20m19l"]),
    ("enwiki-conversion", "Conversion (5.6) applies to pieces that do not promote: a Pawn that captures a Deva "
     "and a Gold general that captures a Teaching king become Teaching kings, a Pawn that captures a Dark "
     "spirit and a Lance that captures a Buddhist spirit become Buddhist spirits. The moves have a `+`", "b",
     {"13m": "PA", "13l": "dv", "10m": "PA", "10l": "ds", "7m": "GO", "7l": "+dv", "4m": "LA", "4e": "+ds"},
     ["13m13l+", "10m10l+", "7m7l+", "4m4e+"], ["13m13l", "10m10l", "7m7l", "4m4e"]),
    ("enwiki-royals-do-not-convert", "An Emperor, a Crown prince and a `+DE` that capture a Deva or a Dark "
     "spirit stay what they are; a Drunk elephant promotes to Crown prince instead of converting", "b",
     {"13y": "EM", "5e": "dv", "20m": "+DE", "20l": "ds", "2y": "CP", "2x": "dv", "9m": "DE", "9l": "dv"},
     ["13y5e", "20m20l", "2y2x", "9m9l+"], ["13y5e+", "20m20l+", "2y2x+", "9m9l"]),
    ("enwiki-eagle-two-captures", "A Soaring eagle, which does not promote under the option, captures a Deva "
     "and a Dark spirit along its line: the piece captured last decides what it becomes", "b",
     {"13m": "SE", "12l": "dv", "11k": "ds"},
     ["13m12l11k+", "13m12l13m+", "13m11k+", "13m12l+"], ["13m12l11k", "13m12l13m", "13m11k", "13m12l"]),
    ("enwiki-two-eagles-igui", "Two Soaring eagles can each capture the Pawn and step back. They do not "
     "promote, so the two strings lead to the same position and are one move (7.5), written `12m13l12m`. "
     "By default each eagle becomes a Gold general on its own square and the moves are two", "b",
     {"12m": "SE", "14m": "SE", "13l": "pa"}, ["12m13l12m", "14m13l14m"], ["12m13l12m+", "14m13l14m+"]),
    ("enwiki-last-royal-no-promotion", "The last royal is captured at the first landing by a piece that does "
     "not promote: the move ends there (6) and has no `+`", "b",
     {"13m": "SE", "12l": "cp", "11k": "pa"}, ["13m12l", "13m11k"], ["13m12l+", "13m12l11k", "13m12l13m"]),
    ("enwiki-last-royal-promotion", "The same with a Lion dog, which promotes under the option: the move ends "
     "at the capture and the Lion dog still becomes a Great elephant", "b",
     {"13m": "LD", "13l": "cp", "13k": "pa"}, ["13m13l+", "13m13k+", "13m13k13l+"],
     ["13m13l", "13m13l13k+", "13m13l13m+"]),
    ("enwiki-promoted-pieces", "Promoted pieces do not change when they capture: a `+RO` (Gold general), a "
     "Furious fiend and a Teaching king that capture Pawns", "b",
     {"13m": "+RO", "13l": "pa", "9m": "+LI", "9l": "pa", "5m": "+DV", "5l": "pa"},
     ["13m13l", "9m9l", "5m5l"], ["13m13l+", "9m9l+", "5m5l+"]),
]

SFEN_TESTS_ENWIKI = [
    ("the initial position", "accept", START),
    ("a promoted Rook (it promotes under the option)", "accept", rows_sfen({1: "12cp12", 13: "+RO24", 25: "12CP12"})),
    ("a Teaching king and a Buddhist spirit", "accept", rows_sfen({1: "12cp12", 13: "+DV+ds23", 25: "12CP12"})),
    ("`+OR`, a Wizard stork under the option", "accept", rows_sfen({1: "12cp12", 13: "+OR+or23", 25: "12CP12"})),
    ("`+KR`, the Great dragon from a Kirin", "accept", rows_sfen({1: "12cp12", 13: "GD+KR23", 25: "12CP12"})),
    ("`+DE` is a royal: Sente has no other", "accept", rows_sfen({1: "12cp12", 25: "12+DE12"})),
    ("promoted Hook mover, Lion, Lion dog, Pig general, Chinese cock", "accept",
     rows_sfen({1: "12cp12", 13: "+HM+LI+LD+PN+cc20", 25: "12CP12"})),
    ("a `+` on a kind that does not promote under the option (Pawn)", "reject",
     rows_sfen({1: "12cp12", 13: "+PA24", 25: "12CP12"})),
    ("a `+` on a kind that does not promote under the option (Lance, Gote)", "reject",
     rows_sfen({1: "12cp12", 13: "+la24", 25: "12CP12"})),
    ("a `+` on a kind that does not promote under the option (Gold general)", "reject",
     rows_sfen({1: "12cp12", 13: "+GO24", 25: "12CP12"})),
    ("a `+` on a kind that does not promote under the option (Soaring eagle)", "reject",
     rows_sfen({1: "12cp12", 13: "+SE24", 25: "12CP12"})),
    ("a `+` on a kind that does not promote under the option (Blind bear: there is no Free bear)", "reject",
     rows_sfen({1: "12cp12", 13: "+BB24", 25: "12CP12"})),
    ("a `+` on a kind that does not promote under the option (Great dragon)", "reject",
     rows_sfen({1: "12cp12", 13: "+GD24", 25: "12CP12"})),
    ("a `+` on a kind that does not promote under the option (Peacock)", "reject",
     rows_sfen({1: "12cp12", 13: "+pe24", 25: "12CP12"})),
    ("a `+` on a kind that promotes under neither table (Crown prince)", "reject",
     rows_sfen({1: "12cp12", 25: "12+CP12"})),
    ("a `+` on a kind that promotes under neither table (Dragon horse)", "reject",
     rows_sfen({1: "12cp12", 13: "+DH24", 25: "12CP12"})),
    ("Sente has no royal: an unpromoted Drunk elephant is not one", "reject", rows_sfen({1: "12cp12", 25: "12DE12"})),
    ("five fields", "reject", rows_sfen({1: "12cp12", 25: "12CP12"}, tail="- 1 x")),
]

# Games of the default table that do not promote anything: the same result is expected under the option.
ENWIKI_SAME_GAMES = ["repetition-draw", "repetition-from-initial", "perpetual-check-by-gote",
                     "perpetual-check-by-sente", "mutual-check-by-emperors", "repetition-with-aliases",
                     "emperor-takes-emperor", "move-limit", "move-limit-and-repetition"]

# (id, title, start SFEN, move limit or None, moves, expected end of the last ply line or None)
GAMES_ENWIKI_OWN = [
    ("enwiki-captures-without-promotion", "A Pawn captures a Pawn and a Gold general recaptures: neither "
     "promotes under the option, and the strings have no `+`",
     sfen_of("b", {"13m": "PA", "13l": "pa", "12k": "go"}), None, ["13m13l", "12k13l", "25y24y"], "ongoing"),
    ("enwiki-plus-is-not-a-move", "The string of the default table, with `+`, is not a move under the option",
     sfen_of("b", {"13m": "PA", "13l": "pa", "12k": "go"}), None, ["13m13l+"], "illegal"),
    ("enwiki-missing-plus-is-not-a-move", "A Rook promotes under the option: the string without `+` is not a move",
     sfen_of("b", {"13m": "RO", "13e": "pa"}), None, ["13m13e"], "illegal"),
    ("enwiki-lance-takes-the-royal", "A Lance captures the last royal and stays a Lance",
     sfen_of("b", {"5m": "LA", "5c": "cp"}), None, ["5m5c"], "sente_wins royals_captured"),
    ("enwiki-conversion-in-play", "A Pawn captures a Deva and becomes a Teaching king; a Lance captures the "
     "Teaching king and becomes one itself. Neither kind promotes under the option",
     sfen_of("b", {"13m": "PA", "13l": "dv", "13e": "la"}), None, ["13m13l+", "13e13l+", "25y24y"], "ongoing"),
    ("enwiki-old-rat-in-play", "An Old rat captures, becomes a Wizard stork and steps one square backward, "
     "which a Bat could not do",
     sfen_of("b", {"5m": "OR", "4l": "pa"}), None, ["5m4l+", "25a24a", "4l4m"], "ongoing"),
    ("enwiki-eagle-ends-the-game", "A Soaring eagle captures the last royal at its first landing; the move "
     "that goes on to the Pawn is not a move",
     sfen_of("b", {"13m": "SE", "12l": "cp", "11k": "pa"}), None, ["13m12l11k"], "illegal"),
    ("enwiki-move-limit-with-captures", "The move limit with captures on the way",
     sfen_of("b", {"13m": "PA", "13l": "pa", "12k": "go"}), 3, ["13m13l", "12k13l", "25y24y", "25a24a"], "game_over"),
]

# (number of games, plies, sample every) for positions-enwiki-games-*; (seed offset, plies) for games-enwiki.txt
ENWIKI_GAME_PLAN = [(3, 40, 4), (3, 120, 8), (3, 300, 12), (3, 700, 14)]
ENWIKI_RECORDS = [(1, 150), (2, 300), (3, 600)]


def enwiki_stage(pool, args, summary):
    """The files of the English Wikipedia option. They use their own random numbers, so that the
    files of the default table do not depend on what is added here."""
    opt = ["--enwiki"]
    cc.use_option(True)
    try:
        n, moves = check_special(SPECIAL_ENWIKI, "special-enwiki.txt", opt,
                                 "# Hand-picked positions for the English Wikipedia promotion table (spec 4, "
                                 "\"Option\").\n# Use them with that table only. Format: see README.md.")
        summary.append("special-enwiki.txt: %d positions, %d moves" % (n, moves))
        summary.append("sfen-enwiki.txt: %d strings" % check_sfen_tests(
            SFEN_TESTS_ENWIKI, "sfen-enwiki.txt", opt,
            "# SFEN strings for a reader under the English Wikipedia promotion table (spec 4, 7.3). "
            "Format: see README.md."))
        by_id = {g[0]: g for g in GAMES}
        games = list(GAMES_ENWIKI_OWN)
        for gid in ENWIKI_SAME_GAMES:
            g = by_id[gid]
            games.append(("enwiki-" + gid, g[1] + " (a game of games.txt; the same under the option)") + g[2:])
        for k, plies in ENWIKI_RECORDS:
            rec = random_game_record(args.seed + 7000 + k, plies)
            games.append(("enwiki-random-game-%d" % k, "A pseudo-random game of %d plies from the initial "
                          "position, with many captures" % len(rec), START, None, rec, None))
        summary.append("games-enwiki.txt: %d games" % check_games(
            games, "games-enwiki.txt", opt,
            "# Games under the English Wikipedia promotion table (spec 4, \"Option\"). Format: see README.md."))
        summary.append("games-limit-enwiki.txt: %d game" % check_games(
            [limit_game("enwiki")], "games-limit-enwiki.txt", opt,
            "# A game under the English Wikipedia promotion table that ends by the move limit of the rules "
            "(spec 6: %d plies).\n# Format: see README.md." % cc.MOVE_LIMIT))
        print("\n".join(summary[-4:]), flush=True)

        # perft under the option: Lean and Python both count every depth
        first = cc.golden_block(START)[3:]
        children = [(ln.split(" ")[0], " ".join(ln.split(" ")[4:])) for ln in first]
        counts = {1: len(children)}
        if lean_count((START, 1, True)) != counts[1]:
            die("perft 1 under the option: Lean and Python differ")
        depth = 2 if args.no_perft3 else 3
        divide = {}
        for d in range(2, depth + 1):
            jobs = [(sfen, d - 1, True) for _, sfen in children]
            l = list(pool.map(lean_count, jobs, chunksize=1))
            p = list(pool.map(python_count, jobs, chunksize=1))
            if l != p:
                die("perft %d under the option: Lean and Python differ" % d)
            counts[d] = sum(l)
            divide[d] = l
        total4, divide4 = kept_depth4("perft-enwiki.txt", [mv for mv, _ in children])
        with open(os.path.join(OUT, "perft-enwiki.txt"), "w", encoding="utf-8") as f:
            f.write("# Perft of the initial position under the English Wikipedia promotion table, Sente to move.\n"
                    "# Format: see README.md.\n")
            f.write("sfen %s\n" % START)
            for d in sorted(counts):
                f.write("perft %d %d\n" % (d, counts[d]))
            f.write("".join(l + "\n" for l in total4))
            for d in sorted(divide):
                for (mv, _), c in zip(children, divide[d]):
                    f.write("divide %d %s %d\n" % (d, mv, c))
            f.write("".join(l + "\n" for l in divide4))
        print("perft-enwiki.txt: " + ", ".join("perft %d = %d" % (d, counts[d]) for d in sorted(counts))
              + " (Lean and Python)", flush=True)

        # positions from games played under the option
        rng = random.Random(args.seed + 7000)
        jobs = []
        gi = 0
        for count, plies, every in ENWIKI_GAME_PLAN:
            for _ in range(count):
                gi += 1
                jobs.append((gi, plies, every, rng.randrange(1 << 30)))
        items = [it for res in pool.map(play_game_enwiki, jobs) for it in res]
        groups = [("positions-enwiki-games-%02d" % (k // PER_FILE + 1), items[k:k + PER_FILE], True)
                  for k in range(0, len(items), PER_FILE)]
        t = [0] * 8
        tokens = set()
        for name, stats, err in pool.map(write_group, groups, chunksize=1):
            if err:
                die("%s: %s" % (name, err))
            t[0] += 1
            for j in range(7):
                t[j + 1] += stats[j]
            tokens |= stats[7]
        print("positions-enwiki-games-*.txt.gz: %d files, %d positions, %d moves (%d promote or convert, %d capture, "
              "%d end the game), %.0f MB of text, %.1f MB compressed; %d different tokens"
              % (t[0], t[1], t[2], t[5], t[6], t[7], t[3] / 1e6, t[4] / 1e6, len(tokens)))
    finally:
        cc.use_option(False)


# ------------------------------------------------------------------ the bulk positions

# (number of games, plies, sample every)
GAME_PLAN = [(4, 40, 4), (4, 120, 8), (4, 300, 12), (3, 700, 14)]
# (number of positions, pieces drawn, special pieces only)
RANDOM_PLAN = [(40, 4, False), (40, 12, False), (40, 40, False), (40, 120, False), (40, 300, False),
               (30, 8, True), (30, 20, True), (20, 60, True)]
ENWIKI_PLAN = [(15, 12, False), (15, 60, False), (10, 200, False), (10, 20, True)]


def play_game(args):
    gi, plies, every, seed = args
    rng = random.Random(seed)
    sfens = cc.random_game_positions(rng, START, plies, every)
    return [("game%02d-ply%04d" % (gi, int(s.split()[3])), s) for s in sfens]


def write_group(args):
    """Lean output for a group of positions, compared with Python, written as one .gz file."""
    name, items, enwiki = args
    cc.use_option(enwiki)
    blocks = cc.split_blocks(lean("golden", [s for _, s in items], options=["--enwiki"] if enwiki else []), "sfen")
    buf = io.StringIO()
    buf.write("# %s. Format: see README.md.\n" % name)
    moves = prom = caps = ends = 0
    seen = set()
    for i, (pid, sfen) in enumerate(items):
        mine = cc.golden_block(sfen)
        if i >= len(blocks) or blocks[i] != mine:
            return (name, None, "position %s: Lean and Python differ" % pid)
        if mine[1] == "error":
            return (name, None, "position %s: not a valid SFEN" % pid)
        moves += len(mine) - 3
        for ln in mine[3:]:
            f = ln.split(" ")
            prom += f[1] == "1"
            caps += f[2] != "-"
            ends += f[3] == "1"
        seen |= set(re.findall(r"\+?[A-Za-z]{2}", sfen.split()[0]))
        buf.write("\nposition %s\n" % pid)
        buf.write("\n".join(mine) + "\nend\n")
    data = buf.getvalue().encode("utf-8")
    path = os.path.join(OUT, name + ".txt.gz")
    with open(path, "wb") as raw:
        with gzip.GzipFile(filename="", mode="wb", fileobj=raw, compresslevel=9, mtime=0) as gz:
            gz.write(data)
    return (name, (len(items), moves, len(data), os.path.getsize(path), prom, caps, ends, seen), None)


def play_game_enwiki(args):
    gi, plies, every, seed = args
    cc.use_option(True)
    rng = random.Random(seed)
    sfens = cc.random_game_positions(rng, START, plies, every)
    return [("enwiki-game%02d-ply%04d" % (gi, int(s.split()[3])), s) for s in sfens]


def random_game_record(seed, plies):
    """The moves of one pseudo-random game from the initial position under the table in use:
    as random_game_positions chooses them, written with their canonical strings."""
    rng = random.Random(seed)
    board, turn = cc.parse_sfen(START)
    out = []
    for _ in range(plies):
        moves = sorted(cc.legal_moves(board, turn), key=lambda m: cc.move_string(m).encode("ascii"))
        if not moves:
            break
        others = [m for m in moves if not cc.MOVE_OF[cc.notation(board[m[0]])].emperor]
        pool = moves if (not others or rng.random() < 0.15) else others
        caps = [m for m in pool if m[2]]
        m = rng.choice(caps) if caps and rng.random() < 0.5 else rng.choice(pool)
        out.append(cc.move_string(m))
        board = cc.apply(board, m)
        turn = cc.other(turn)
        if cc.royal_count(board, turn) == 0:
            break
    return out


def lean_count(args):
    """perft at `depth` of one position, by the Lean executable."""
    sfen, depth = args[0], args[1]
    out = lean("count", [sfen], [str(depth)], options=["--enwiki"] if len(args) > 2 and args[2] else [])
    for ln in out:
        if ln.startswith("count "):
            return int(ln.split()[2])
    raise RuntimeError("no count for " + sfen)


def python_count(args):
    sfen, depth = args[0], args[1]
    cc.use_option(len(args) > 2 and args[2])
    board, turn = cc.parse_sfen(sfen)
    return cc.perft(board, turn, depth)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 2) - 2))
    ap.add_argument("--no-perft3", action="store_true", help="perft to depth 2 only")
    ap.add_argument("--seed", type=int, default=20261228)
    ap.add_argument("--only-enwiki", action="store_true",
                    help="write only the files added for the English Wikipedia option")
    args = ap.parse_args()
    if not os.path.exists(EXE):
        die("build the executable first: lake build tai")
    os.makedirs(OUT, exist_ok=True)
    for name in os.listdir(OUT):
        if name.startswith("positions-") and name.endswith(".txt.gz"):
            if name.startswith("positions-enwiki-games-") or not args.only_enwiki:
                os.unlink(os.path.join(OUT, name))
    summary = []
    if args.only_enwiki:
        with concurrent.futures.ProcessPoolExecutor(max_workers=args.jobs) as pool:
            enwiki_stage(pool, args, summary)
        return 0

    # small files first: mistakes in the hand-written scenarios show up at once
    n, moves = check_special()
    summary.append("special.txt: %d positions, %d moves" % (n, moves))
    summary.append("sfen.txt: %d strings" % check_sfen_tests())
    summary.append("games.txt: %d games" % check_games())
    summary.append("games-limit.txt: %d game" % check_games(
        [limit_game("default")], "games-limit.txt", (),
        "# A game that ends by the move limit of the rules (spec 6: %d plies). Format: see README.md."
        % cc.MOVE_LIMIT))
    print("\n".join(summary), flush=True)

    with concurrent.futures.ProcessPoolExecutor(max_workers=args.jobs) as pool:
        # perft: Lean and Python both count every depth
        first = cc.golden_block(START)[3:]
        children = [(ln.split(" ")[0], " ".join(ln.split(" ")[4:])) for ln in first]
        counts = {1: len(children)}
        if lean_count((START, 1)) != counts[1]:
            die("perft 1: Lean and Python differ")
        depth = 2 if args.no_perft3 else 3
        divide = {}
        for d in range(2, depth + 1):
            jobs = [(sfen, d - 1) for _, sfen in children]
            l = list(pool.map(lean_count, jobs, chunksize=1))
            p = list(pool.map(python_count, jobs, chunksize=1))
            if l != p:
                bad = [children[i][0] for i in range(len(l)) if l[i] != p[i]]
                die("perft %d: Lean and Python differ below %s" % (d, bad[:5]))
            counts[d] = sum(l)
            divide[d] = l
        total4, divide4 = kept_depth4("perft.txt", [mv for mv, _ in children])
        with open(os.path.join(OUT, "perft.txt"), "w", encoding="utf-8") as f:
            f.write("# Perft of the initial position, Sente to move. Format: see README.md.\n")
            f.write("sfen %s\n" % START)
            for d in sorted(counts):
                f.write("perft %d %d\n" % (d, counts[d]))
            f.write("".join(l + "\n" for l in total4))
            for d in sorted(divide):
                for (mv, _), c in zip(children, divide[d]):
                    f.write("divide %d %s %d\n" % (d, mv, c))
            f.write("".join(l + "\n" for l in divide4))
        print("perft.txt: " + ", ".join("perft %d = %d" % (d, counts[d]) for d in sorted(counts))
              + " (Lean and Python)", flush=True)

        # positions from games
        rng = random.Random(args.seed)
        jobs = []
        gi = 0
        for count, plies, every in GAME_PLAN:
            for _ in range(count):
                gi += 1
                jobs.append((gi, plies, every, rng.randrange(1 << 30)))
        game_items = [it for res in pool.map(play_game, jobs) for it in res]
        # random placements
        random_items = []
        for count, pieces, special in RANDOM_PLAN:
            for k in range(count):
                tag = "special" if special else "all"
                random_items.append(("random-%s-%03d-%02d" % (tag, pieces, k + 1),
                                     cc.random_placement(rng, pieces, cc.special_notations() if special else None)))
        cc.use_option(True)
        enwiki_items = []
        for count, pieces, special in ENWIKI_PLAN:
            for k in range(count):
                tag = "special" if special else "all"
                enwiki_items.append(("enwiki-%s-%03d-%02d" % (tag, pieces, k + 1),
                                     cc.random_placement(rng, pieces, cc.special_notations() if special else None)))
        cc.use_option(False)
        groups = []
        for prefix, items, enwiki in (("positions-games", game_items, False), ("positions-random", random_items, False),
                                      ("positions-enwiki", enwiki_items, True)):
            for k in range(0, len(items), PER_FILE):
                groups.append(("%s-%02d" % (prefix, k // PER_FILE + 1), items[k:k + PER_FILE], enwiki))
        totals = {}
        tokens = set()
        for name, stats, err in pool.map(write_group, groups, chunksize=1):
            if err:
                die("%s: %s" % (name, err))
            t = totals.setdefault(name.rsplit("-", 1)[0], [0] * 8)
            t[0] += 1
            for j in range(7):
                t[j + 1] += stats[j]
            if not name.startswith("positions-enwiki"):
                tokens |= stats[7]
        for prefix, t in totals.items():
            print("%s-*.txt.gz: %d files, %d positions, %d moves (%d promote or convert, %d capture, %d end the "
                  "game), %.0f MB of text, %.1f MB compressed" % (prefix, t[0], t[1], t[2], t[5], t[6], t[7],
                                                                  t[3] / 1e6, t[4] / 1e6))
        all_tokens = {("+" if p else "") + (c if s == "b" else c.lower()) for c, p in cc.all_notations() for s in "bw"}
        print("tokens in the default-table positions: %d of %d; missing: %s" % (
            len(tokens & all_tokens), len(all_tokens), sorted(all_tokens - tokens)))
        enwiki_stage(pool, args, summary)
    return 0


if __name__ == "__main__":
    sys.exit(main())
