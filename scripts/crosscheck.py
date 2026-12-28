#!/usr/bin/env python3
"""A second implementation of the Tai shogi rules, written from the text of
tai_spec_en.md, and a comparison of it with the Lean model.

It reads tai_pieces.json directly (move strings, promotions, the landing
sequences, the royals) and shares no code and no generated data with the Lean
project. It differs from the Lean model on purpose in three places:

* the Emperor's test (spec 5.5) asks, piece by piece, "can this piece land on
  that square" with a direct geometric test, where the Lean model generates
  every move of every enemy piece and looks for the square (`--selfcheck`
  compares the direct test with the generate-everything test inside Python);
* "the same move" (spec 7.5) is decided by comparing the boards two moves
  produce, where the Lean model uses a key;
* the Drunk elephant and the royals of spec 5.6 are named by their codes,
  where the Lean model recognises the Drunk elephant as "the piece that
  promotes to a royal".

For every sampled position the two programs must print the same text: the
canonical moves in order, the squares each captures, the `+` mark, whether it
ends the game, the position after it, which side is in check, and every other
valid string with the canonical string it stands for.

Usage:
  python3 scripts/crosscheck.py                 compare on sampled positions
  python3 scripts/crosscheck.py --selfcheck     the Emperor test against brute force
  python3 scripts/crosscheck.py --perft 3       perft of the initial position, in Python
"""
import argparse
import json
import multiprocessing
import os
import random
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
N = 25

with open(os.path.join(ROOT, "tai_pieces.json"), encoding="utf-8") as _f:
    DATA = json.load(_f)

KINDS = DATA["kinds"]
ROYALS = set(DATA["special"]["royals"])                    # notations: EM, CP, +DE
MOVE_LIMIT = DATA["move_limit_plies"]                      # spec 6 (v0.4): 10,000 plies
LINE_SEQS = {2: [[int(c) for c in q] for q in DATA["special"]["line2"]],
             3: [[int(c) for c in q] for q in DATA["special"]["line3"]]}

VEC = {"F": (0, 1), "B": (0, -1), "L": (-1, 0), "R": (1, 0),
       "FL": (-1, 1), "FR": (1, 1), "BL": (-1, -1), "BR": (1, -1)}
DIR_OF_VEC = {v: k for k, v in VEC.items()}

# English Wikipedia promotion table (spec 4, "Option"); set by --enwiki.
EN_OPTION = False


class Move_:
    """The move of one kind of piece, read from a move string of spec 3."""

    def __init__(self, text):
        self.steps = {}       # direction -> largest distance (N for `*`)
        self.leaps = set()    # (right, forward)
        self.fly = set()
        self.hook = []
        self.line = {}        # direction -> 2 or 3
        self.lion = False
        self.emperor = False
        for tok in text.split():
            if tok == ";":
                continue
            if tok == "lion":
                self.lion = True
            elif tok == "emperor":
                self.emperor = True
            elif tok.startswith("!("):
                x, y = tok[2:-1].split(",")
                self.leaps.add((int(x), int(y)))
            else:
                m = re.fullmatch(r"(FL|FR|BL|BR|F|B|L|R)(.+)", tok)
                d, rest = m.group(1), m.group(2)
                if rest == "*":
                    self.steps[d] = max(self.steps.get(d, 0), N)
                elif rest == "~":
                    self.fly.add(d)
                elif rest == "^":
                    self.hook.append(d)
                elif rest[0] == "&":
                    self.line[d] = int(rest[1:])
                elif rest[0] == "!":
                    k = int(rest[1:])
                    self.leaps.add((VEC[d][0] * k, VEC[d][1] * k))
                else:
                    self.steps[d] = max(self.steps.get(d, 0), int(rest))


# How each notation moves. `XX` moves as its own entry. `+XX` moves as the
# initial kind named in `same_move_as`, or else as the promoted form that is
# "written as" `+XX` (spec 3.2).
MOVE_OF = {}
PROMOTED_FORM = {}
for _e in DATA["promoted_only"]:
    for _w in _e["written_as"]:
        PROMOTED_FORM[_w] = _e
for _c, _k in KINDS.items():
    MOVE_OF[_c] = Move_(_k["move_text"])
    _p = _k["promotes_to"]
    if _p is not None:
        if _p["same_move_as"] is not None:
            MOVE_OF["+" + _c] = Move_(KINDS[_p["same_move_as"]]["move_text"])
        else:
            MOVE_OF["+" + _c] = Move_(PROMOTED_FORM["+" + _c]["move_text"])
MOVE_DEFAULT = dict(MOVE_OF)


def use_option(on):
    """Switch to the English Wikipedia promotion table (spec 4, "Option"), or back."""
    global EN_OPTION
    EN_OPTION = on
    MOVE_OF.clear()
    MOVE_OF.update(MOVE_DEFAULT)
    if on:
        option = DATA["promotion_option_en_wikipedia"]
        by_name = {}
        for e in DATA["promoted_only"]:
            by_name[e["name"]] = e["move_text"]
        for c, k in KINDS.items():
            by_name.setdefault(k["name"], k["move_text"])   # "Great dragon": the promoted form wins
        for c in KINDS:
            MOVE_OF.pop("+" + c, None)
            if c in option:
                MOVE_OF["+" + c] = Move_(by_name[option[c]["name"]])


def can_promote(code):
    return ("+" + code) in MOVE_OF


def sq_name(sq):
    return "%d%s" % (sq[0], chr(96 + sq[1]))


def parse_square(name):
    m = re.fullmatch(r"([1-9][0-9]*)([a-z])", name)
    if not m:
        return None
    return (int(m.group(1)), ord(m.group(2)) - 96)


# A piece is (side, code, promoted); side is "b" (Sente) or "w" (Gote).

def notation(p):
    return ("+" if p[2] else "") + p[1]


def token(p):
    t = notation(p)
    return t if p[0] == "b" else t.lower()


def is_royal(p):
    return notation(p) in ROYALS


def other(side):
    return "w" if side == "b" else "b"


# --------------------------------------------------------------------- SFEN

def parse_board(board_s):
    rows = board_s.split("/")
    if len(rows) != N:
        raise ValueError("ranks")
    board = {}
    for r, row in enumerate(rows, start=1):
        f = N
        i = 0
        while i < len(row):
            ch = row[i]
            if ch.isdigit():
                j = i
                while j < len(row) and row[j].isdigit():
                    j += 1
                if ch == "0":
                    raise ValueError("leading zero")
                n = int(row[i:j])
                if n > f:
                    raise ValueError("rank too long")
                f -= n
                i = j
                continue
            prom = ch == "+"
            if prom:
                i += 1
            code = row[i:i + 2]
            if len(code) != 2 or not code.isalpha() or not code.isascii():
                raise ValueError("piece")
            if code.isupper():
                side = "b"
            elif code.islower():
                side = "w"
            else:
                raise ValueError("mixed case")
            code = code.upper()
            if code not in KINDS:
                raise ValueError("unknown code")
            if prom and not can_promote(code):
                raise ValueError("+ on a kind that cannot promote")
            if f < 1:
                raise ValueError("rank too long")
            board[(f, r)] = (side, code, prom)
            f -= 1
            i += 2
        if f != 0:
            raise ValueError("rank too short")
    return board


def parse_sfen(text):
    fields = text.split(" ")
    if len(fields) != 4:
        raise ValueError("fields")
    if fields[1] not in ("b", "w"):
        raise ValueError("side to move")
    return parse_board(fields[0]), fields[1]


def royal_count(board, side):
    return sum(1 for p in board.values() if p[0] == side and is_royal(p))


def load_sfen(text):
    """The reader of spec 7.1 and 7.3."""
    board, turn = parse_sfen(text)
    if royal_count(board, "b") == 0 or royal_count(board, "w") == 0:
        raise ValueError("a side has no royal")
    return board, turn


def row_string(board, r):
    out = []
    run = 0
    for f in range(N, 0, -1):
        p = board.get((f, r))
        if p is None:
            run += 1
        else:
            if run:
                out.append(str(run))
                run = 0
            out.append(token(p))
    if run:
        out.append(str(run))
    return "".join(out)


def board_string(board):
    return "/".join(row_string(board, r) for r in range(1, N + 1))


def to_sfen(board, turn, n):
    return "%s %s - %d" % (board_string(board), turn, n)


# ---------------------------------------------------------- move generation

def on_board(sq):
    return 1 <= sq[0] <= N and 1 <= sq[1] <= N


def delta(side, v):
    """Board step (file, rank) of an owner-frame vector (right, forward)."""
    return (-v[0], -v[1]) if side == "b" else (v[0], v[1])


def raw_paths(board, src, p):
    """Every move of the piece `p` on `src` as a tuple of landing squares,
    without the Emperor's move (spec 3, 5.1 to 5.4)."""
    side = p[0]
    mv = MOVE_OF[notation(p)]
    out = []

    def friend(sq):
        q = board.get(sq)
        return q is not None and q[0] == side

    def can_land(sq):
        return on_board(sq) and not friend(sq)

    def slide(origin, d, limit):
        # up to `limit` squares; cannot pass over a piece; captures the first enemy
        sq = origin
        for _ in range(limit):
            sq = (sq[0] + d[0], sq[1] + d[1])
            if not on_board(sq):
                return
            q = board.get(sq)
            if q is None:
                out.append((sq,))
            else:
                if q[0] != side:
                    out.append((sq,))
                return

    for dname, limit in mv.steps.items():
        slide(src, delta(side, VEC[dname]), limit)

    for v in mv.leaps:
        d = delta(side, v)
        sq = (src[0] + d[0], src[1] + d[1])
        if can_land(sq):
            out.append((sq,))

    for dname in mv.fly:
        d = delta(side, VEC[dname])
        sq = (src[0] + d[0], src[1] + d[1])
        while on_board(sq):
            if not friend(sq):
                out.append((sq,))
            sq = (sq[0] + d[0], sq[1] + d[1])

    for dname in mv.hook:
        d = delta(side, VEC[dname])
        sq = (src[0] + d[0], src[1] + d[1])
        while on_board(sq):
            q = board.get(sq)
            if q is not None:
                if q[0] != side:
                    out.append((sq,))
                break
            out.append((sq,))
            # an empty square: the piece may turn 90 degrees to either side
            slide(sq, (-d[1], d[0]), N)
            slide(sq, (d[1], -d[0]), N)
            sq = (sq[0] + d[0], sq[1] + d[1])

    if mv.lion:
        near = [(a, b) for a in (-1, 0, 1) for b in (-1, 0, 1) if (a, b) != (0, 0)]
        for a in range(-2, 3):
            for b in range(-2, 3):
                if (a, b) != (0, 0):
                    sq = (src[0] + a, src[1] + b)
                    if can_land(sq):
                        out.append((sq,))          # one step, or a leap to the second square
        for a, b in near:
            first = (src[0] + a, src[1] + b)
            if not can_land(first):
                continue
            for c, e in near:
                second = (first[0] + c, first[1] + e)
                if second == src or can_land(second):
                    out.append((first, second))

    for dname, n in mv.line.items():
        d = delta(side, VEC[dname])
        for seq in LINE_SEQS[n]:
            path = tuple((src[0] + k * d[0], src[1] + k * d[1]) for k in seq)
            if all(sq == src or can_land(sq) for sq in path):
                out.append(path)
    return out


def clear_between(board, a, d, k):
    """The squares a+d, …, a+(k-1)d are all empty."""
    sq = a
    for _ in range(k - 1):
        sq = (sq[0] + d[0], sq[1] + d[1])
        if sq in board:
            return False
    return True


def can_reach(board, t, p, q):
    """Does the piece `p` on `t` have a move that lands on `q`, where `q` holds
    an enemy piece of `p`? A direct test, not a search through its moves."""
    side = p[0]
    mv = MOVE_OF[notation(p)]
    bx, by = q[0] - t[0], q[1] - t[1]
    rx, ry = (-bx, -by) if side == "b" else (bx, by)        # owner frame: (right, forward)
    if (rx, ry) in mv.leaps:
        return True
    ax, ay = abs(rx), abs(ry)
    k = max(ax, ay)
    if mv.lion and k <= 2:
        return True               # a step, or the direct leap to a square two away
    if rx == 0 or ry == 0 or ax == ay:
        dname = DIR_OF_VEC[((rx > 0) - (rx < 0), (ry > 0) - (ry < 0))]
        if mv.line.get(dname, 0) >= k:
            return True           # the single landing `k` jumps whatever is in between
        if dname in mv.fly:
            return True
        if mv.steps.get(dname, 0) >= k:
            d = ((bx > 0) - (bx < 0), (by > 0) - (by < 0))
            if clear_between(board, t, d, k):
                return True
    for dname in mv.hook:
        d = delta(side, VEC[dname])
        sq = (t[0] + d[0], t[1] + d[1])
        while on_board(sq):
            if sq == q:
                return True
            if sq in board:
                break
            # turn on this empty square: is q on one of the two perpendicular lines, with a clear way?
            ex, ey = q[0] - sq[0], q[1] - sq[1]
            for e in ((-d[1], d[0]), (d[1], -d[0])):
                # q = sq + j*e for some j >= 1
                j = ex * e[0] if e[0] != 0 else ey * e[1]
                if j >= 1 and ex == j * e[0] and ey == j * e[1] and clear_between(board, sq, e, j):
                    return True
            sq = (sq[0] + d[0], sq[1] + d[1])
    return False


def emperor_paths(board, src, p, brute=False):
    """Spec 5.5. Every empty square; an enemy piece only if, with the Emperor
    standing there and gone from its start square, no enemy piece other than
    an Emperor could capture it."""
    side = p[0]
    out = []
    enemies = [(t, e) for t, e in board.items() if e[0] != side and not MOVE_OF[notation(e)].emperor]
    after = dict(board)
    del after[src]
    for f in range(1, N + 1):
        for r in range(1, N + 1):
            q = (f, r)
            if q == src:
                continue
            target = board.get(q)
            if target is None:
                out.append((q,))
                continue
            if target[0] == side:
                continue
            after[q] = p
            if brute:
                safe = not any(t != q and any(q in path for path in raw_paths(after, t, e)) for t, e in enemies)
            else:
                safe = not any(t != q and can_reach(after, t, e, q) for t, e in enemies)
            after[q] = target
            if safe:
                out.append((q,))
    return out


def piece_after(p, victims):
    """Spec 4 and 5.6: the moving piece after a move that captured `victims`
    (in the order of capture)."""
    if not victims:
        return p                                   # no capture, no promotion
    if is_royal(p):
        return p                                   # EM, CP, +DE: never change
    if p[1] == "DE" and not p[2]:
        return (p[0], "DE", True)                  # promotes to Crown prince as on any capture
    last = None
    for v in victims:
        if v[1] in ("DV", "DS"):                   # Deva / Teaching king, Dark spirit / Buddhist spirit
            last = v[1]
    if last is not None:
        return (p[0], last, True)                  # conversion replaces promotion
    if not p[2] and can_promote(p[1]):
        return (p[0], p[1], True)                  # compulsory promotion
    return p


def make_move(board, src, p, path):
    """(src, path, captured squares in order, piece after, `+`)."""
    side = p[0]
    caps = []
    for sq in path:
        q = board.get(sq)
        if q is not None and q[0] != side and sq not in caps:
            caps.append(sq)
    after = piece_after(p, [board[sq] for sq in caps])
    return (src, path, tuple(caps), after, after != p)


def valid_moves(board, turn, brute=False):
    """Every valid move string of the position with its result (spec 7.5),
    one entry per string."""
    opp_royals = {sq for sq, p in board.items() if p[0] != turn and is_royal(p)}
    seen = {}
    for src, p in board.items():
        if p[0] != turn:
            continue
        paths = raw_paths(board, src, p)
        if MOVE_OF[notation(p)].emperor:
            paths = paths + emperor_paths(board, src, p, brute)
        for path in set(paths):
            if len(path) > 1 and opp_royals:
                # spec 6: the move stops when the last royal is captured
                taken = set()
                stop = False
                for sq in path[:-1]:
                    taken.add(sq)
                    if opp_royals <= taken:
                        stop = True
                        break
                if stop:
                    continue
            m = make_move(board, src, p, path)
            seen[move_string(m)] = m
    return list(seen.values())


def move_string(m):
    return sq_name(m[0]) + "".join(sq_name(sq) for sq in m[1]) + ("+" if m[4] else "")


def apply(board, m):
    new = dict(board)
    del new[m[0]]
    for sq in m[2]:
        new.pop(sq, None)
    new[m[1][-1]] = m[3]
    return new


def difference(board, m):
    """What the move changes on the board: a set of (square, content after).
    Two moves of one position lead to the same position exactly when their
    differences are equal."""
    changed = {m[0]: None}
    for sq in m[2]:
        changed[sq] = None
    changed[m[1][-1]] = m[3]
    return frozenset((sq, c) for sq, c in changed.items() if board.get(sq) != c)


def canonical_classes(board, turn, brute=False):
    """Spec 7.5: (the canonical move of every class, valid string -> canonical move)."""
    classes = {}
    for m in valid_moves(board, turn, brute):
        classes.setdefault(difference(board, m), []).append(m)
    canon = []
    of_string = {}
    for ms in classes.values():
        best = min(ms, key=lambda m: (len(m[1]), move_string(m).encode("ascii")))
        canon.append(best)
        for m in ms:
            of_string[move_string(m)] = best
    return canon, of_string


def legal_moves(board, turn):
    return canonical_classes(board, turn)[0]


def in_check(board, side):
    """Spec 6: the opponent could capture all royals of `side` with one move."""
    royals = {sq for sq, p in board.items() if p[0] == side and is_royal(p)}
    if not royals:
        return False
    return any(royals <= set(m[2]) for m in valid_moves(board, other(side)))


def perft(board, turn, depth):
    if depth == 0:
        return 1
    if royal_count(board, "b") == 0 or royal_count(board, "w") == 0:
        return 0
    moves = legal_moves(board, turn)
    if depth == 1:
        return len(moves)
    return sum(perft(apply(board, m), other(turn), depth - 1) for m in moves)


# ------------------------------------------------------------------- games

class Game:
    """Spec 6: end of the game, repetition, the move limit."""

    def __init__(self, board, turn, limit=None):
        self.board, self.turn, self.limit = board, turn, limit
        self.history = []          # (position key, mover, gave check)

    def key(self):
        return (board_string(self.board), self.turn)

    def status(self):
        x = self.turn
        if royal_count(self.board, x) == 0:
            return wins(other(x)) + " royals_captured"
        if royal_count(self.board, other(x)) == 0:
            return wins(x) + " royals_captured"
        k = self.key()
        earlier = [i for i, h in enumerate(self.history) if h[0] == k]
        if len(earlier) >= 3:
            cycle = self.history[earlier[0]:]
            every = {s: all(h[2] for h in cycle if h[1] == s) for s in "bw"}
            if every["b"] == every["w"]:
                return "draw repetition"
            return wins("w" if every["b"] else "b") + " perpetual_check"
        if not valid_moves(self.board, x):
            return wins(other(x)) + " no_legal_move"
        if self.limit is not None and len(self.history) >= self.limit:
            return "draw move_limit"
        return "ongoing"

    def read(self, s):
        return canonical_classes(self.board, self.turn)[1].get(s)

    def play(self, m):
        k = self.key()
        mover = self.turn
        self.board = apply(self.board, m)
        self.turn = other(mover)
        self.history.append((k, mover, in_check(self.board, self.turn)))


def wins(side):
    return "sente_wins" if side == "b" else "gote_wins"


# ---------------------------------------------- the text the Lean model prints

def golden_block(line):
    """The block that `tai golden` prints for one SFEN line."""
    line = line.strip()
    try:
        board, turn = load_sfen(line)
    except ValueError:
        return ["sfen " + line, "error"]
    fields = line.split()
    n = int(fields[3]) if fields[3].isdigit() else 1
    rows = [row_string(board, r) for r in range(1, N + 1)]
    nxt = other(turn)
    out = []
    for m in sorted(legal_moves(board, turn), key=lambda m: move_string(m).encode("ascii")):
        after = apply(board, m)
        new_rows = list(rows)
        for r in {sq[1] for sq in m[2]} | {m[0][1], m[1][-1][1]}:
            new_rows[r - 1] = row_string(after, r)
        over = royal_count(after, nxt) == 0
        caps = ",".join(sorted(sq_name(s) for s in m[2])) or "-"
        out.append("%s %d %s %d %s %s - %d" % (move_string(m), 1 if m[4] else 0, caps, 1 if over else 0,
                                               "/".join(new_rows), nxt, n + 1))
    return ["sfen " + line,
            "check %d %d" % (in_check(board, "b"), in_check(board, "w")),
            "moves %d" % len(out)] + out


def strings_block(line):
    """The block that `tai strings` prints for one SFEN line."""
    line = line.strip()
    try:
        board, turn = load_sfen(line)
    except ValueError:
        return ["sfen " + line, "error"]
    _canon, of_string = canonical_classes(board, turn)
    pairs = sorted(("alias %s %s" % (s, move_string(c)) for s, c in of_string.items() if s != move_string(c)),
                   key=lambda x: x.encode("ascii"))
    return ["sfen " + line, "aliases %d" % len(pairs)] + pairs


def game_block(lines, limit=None):
    """The block that `tai game` prints for an SFEN line followed by move strings."""
    sfen = lines[0].strip()
    try:
        board, turn = load_sfen(sfen)
    except ValueError:
        return ["start " + sfen, "error"]
    fields = sfen.split()
    n0 = int(fields[3]) if fields[3].isdigit() else 1
    g = Game(board, turn, limit)
    out = ["start " + sfen, "status " + g.status()]
    for k, s in enumerate(lines[1:], start=1):
        s = s.strip()
        if g.status() != "ongoing":
            out.append("ply %d %s game_over" % (k, s))
            break
        m = g.read(s)
        if m is None:
            out.append("ply %d %s illegal" % (k, s))
            break
        g.play(m)
        out.append("ply %d %s %s %d %s" % (k, s, move_string(m), 1 if g.history[-1][2] else 0, g.status()))
    out.append("final " + to_sfen(g.board, g.turn, n0 + len(g.history)))
    return out


def run_lean(exe, command, lines, extra=(), options=()):
    """Run the Lean executable on a temporary file holding `lines`."""
    with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False, encoding="utf-8") as tf:
        for ln in lines:
            tf.write(ln + "\n")
        path = tf.name
    try:
        res = subprocess.run([exe] + list(options) + [command, path] + list(extra),
                             capture_output=True, text=True, check=True)
    finally:
        os.unlink(path)
    return res.stdout.split("\n")


def split_blocks(lines, first_word):
    """Split output lines into blocks that start with a line `first_word ...`."""
    blocks = []
    for ln in lines:
        if ln.startswith(first_word + " "):
            blocks.append([ln])
        elif ln.strip() and blocks:
            blocks[-1].append(ln)
    return blocks


def same_block(lean, mine):
    """Equal, except that the text of an error message is the Lean model's own."""
    if len(mine) == 2 and mine[1] == "error":
        return len(lean) == 2 and lean[0] == mine[0] and lean[1].startswith("error")
    return lean == mine


# ------------------------------------------------------------------ sampling

def random_game_positions(rng, start, plies, every, emperor_share=0.15):
    """SFENs sampled from one pseudo-random game. The Emperor has some 270 of
    the 300 moves of a typical position, so a move chosen uniformly would
    almost always be an Emperor move; `emperor_share` is the chance of letting
    the Emperor move at all."""
    board, turn = parse_sfen(start)
    out = []
    for ply in range(plies):
        moves = legal_moves(board, turn)
        if ply % every == 0 or not moves:
            out.append(to_sfen(board, turn, ply + 1))
        if not moves:
            break
        others = [m for m in moves if not MOVE_OF[notation(board[m[0]])].emperor]
        pool = moves if (not others or rng.random() < emperor_share) else others
        r = rng.random()
        if r < 0.3:
            caps = [m for m in pool if m[2]]
            m = rng.choice(caps or pool)
        elif r < 0.65:
            srcs = sorted({m[0] for m in pool})
            s0 = rng.choice(srcs)
            m = rng.choice([m for m in pool if m[0] == s0])
        else:
            m = rng.choice(pool)
        board = apply(board, m)
        turn = other(turn)
        if royal_count(board, turn) == 0:
            break
    return out


def all_notations():
    return [(c, False) for c in KINDS] + [(c, True) for c in KINDS if can_promote(c)]


SPECIAL = ["LI", "+LI", "+DS", "+EB", "LD", "+WU", "+DV", "HF", "SE", "HM", "+PN", "TE", "+OK", "CA", "PE",
           "+BB", "GD", "+KR", "DV", "DS", "DE", "+DE", "CP", "EM", "PA", "KN", "LA", "IR", "ST", "KR", "PH", "PN"]


def random_placement(rng, count, notations=None, royals=("EM", "CP", "+DE")):
    """An SFEN with one royal of each side and up to `count` random pieces of
    either side, drawn from `notations` (default: every notation)."""
    notations = notations or all_notations()
    board = {}
    for side in "bw":
        while True:
            sq = (rng.randint(1, N), rng.randint(1, N))
            if sq not in board:
                r = rng.choice(royals)
                board[sq] = (side, r.lstrip("+"), r.startswith("+"))
                break
    for _ in range(count):
        code, prom = rng.choice(notations)
        sq = (rng.randint(1, N), rng.randint(1, N))
        if sq in board:
            continue
        board[sq] = (rng.choice("bw"), code, prom)
    return to_sfen(board, rng.choice("bw"), 1)


def special_notations():
    return [(x.lstrip("+"), x.startswith("+")) for x in SPECIAL if x in MOVE_OF]


# -------------------------------------------------------------------- main

def _perft_child(args):
    sfen, depth = args
    board, turn = parse_sfen(sfen)
    return perft(board, turn, depth)


def python_perft(start, depth, jobs):
    board, turn = parse_sfen(start)
    moves = sorted(legal_moves(board, turn), key=lambda m: move_string(m).encode("ascii"))
    if depth == 1:
        return len(moves), [(move_string(m), 1) for m in moves]
    children = [(to_sfen(apply(board, m), other(turn), 2), depth - 1) for m in moves]
    with multiprocessing.Pool(jobs) as pool:
        counts = pool.map(_perft_child, children, chunksize=1)
    return sum(counts), list(zip([move_string(m) for m in moves], counts))


def _compare_child(sfen):
    return golden_block(sfen), strings_block(sfen)


def selfcheck(rng, count):
    """The direct Emperor test against the brute-force one, on placements with Emperors."""
    bad = 0
    for i in range(count):
        sfen = random_placement(rng, rng.choice([20, 60, 150, 300]),
                                special_notations() if i % 2 else None, royals=("EM",))
        board, turn = parse_sfen(sfen)
        a = sorted(move_string(m) for m in valid_moves(board, turn))
        b = sorted(move_string(m) for m in valid_moves(board, turn, brute=True))
        if a != b:
            bad += 1
            print("SELFCHECK MISMATCH:", sfen)
    print("selfcheck: %d positions, %d mismatches" % (count, bad))
    return bad


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--games", type=int, default=8)
    ap.add_argument("--plies", type=int, default=400)
    ap.add_argument("--every", type=int, default=8)
    ap.add_argument("--scatter", type=int, default=300, help="number of random scattered positions")
    ap.add_argument("--seed", type=int, default=2026)
    ap.add_argument("--jobs", type=int, default=max(1, (os.cpu_count() or 2) - 2))
    ap.add_argument("--enwiki", action="store_true", help="the English Wikipedia promotion table")
    ap.add_argument("--selfcheck", type=int, nargs="?", const=200, default=0)
    ap.add_argument("--perft", type=int, default=0)
    ap.add_argument("--exe", default=os.path.join(ROOT, ".lake", "build", "bin", "tai"))
    args = ap.parse_args()

    use_option(args.enwiki)
    options = ["--enwiki"] if args.enwiki else []
    with open(os.path.join(ROOT, "tai_startpos.sfen"), encoding="utf-8") as f:
        start = f.read().strip()
    rng = random.Random(args.seed)

    if args.selfcheck:
        return 1 if selfcheck(rng, args.selfcheck) else 0
    if args.perft:
        total, _div = python_perft(start, args.perft, args.jobs)
        print("perft %d %d" % (args.perft, total))
        return 0

    sfens = []
    for _ in range(args.games):
        sfens += random_game_positions(rng, start, args.plies, args.every)
    for i in range(args.scatter):
        sfens.append(random_placement(rng, rng.choice([12, 40, 120, 300, 500]),
                                      special_notations() if i % 3 == 0 else None))

    bad = 0
    moves = aliases = 0
    lean_golden = split_blocks(run_lean(args.exe, "golden", sfens, options=options), "sfen")
    lean_strings = split_blocks(run_lean(args.exe, "strings", sfens, options=options), "sfen")
    with multiprocessing.Pool(args.jobs, initializer=use_option, initargs=(args.enwiki,)) as pool:
        mine = pool.map(_compare_child, sfens, chunksize=4)
    for i, sfen in enumerate(sfens):
        mine_g, mine_s = mine[i]
        moves += max(len(mine_g) - 3, 0)
        aliases += max(len(mine_s) - 2, 0)
        lg = lean_golden[i] if i < len(lean_golden) else None
        ls = lean_strings[i] if i < len(lean_strings) else None
        if lg is None or ls is None or not same_block(lg, mine_g) or not same_block(ls, mine_s):
            bad += 1
            if bad <= 5:
                print("MISMATCH in sample %d: %s" % (i, sfen))
                for name, a, b in (("golden", lg, mine_g), ("strings", ls, mine_s)):
                    sa, sb = set(a or []), set(b)
                    print("  %s, only Lean  : %s" % (name, [x[:70] for x in sorted(sa - sb)[:6]]))
                    print("  %s, only Python: %s" % (name, [x[:70] for x in sorted(sb - sa)[:6]]))
    print("positions compared: %d, moves compared: %d, other valid strings compared: %d, "
          "mismatching positions: %d" % (len(sfens), moves, aliases, bad))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
