#!/usr/bin/env python3
"""Construct a legal game from the initial position to a position in which the
side to move (Sente) has no legal move.

Spec 9.3 asks "whether a position with no legal move can actually occur".
This script answers by construction; the Lean model then replays the game
(`Tai/Checks/Stalemate.lean`), so nothing here has to be trusted.

Target (Sente to move, no legal move):
    Sente  Crown prince 1a, Iron general 2a, Knight 1b, Pawn 2b
    Gote   the Emperor

A side with an Emperor always has a move (`emperor_has_move`), so Sente's
Emperor has to be captured on the way.

Plan (the play is cooperative):
  1. Both sides capture whenever they can, except that Sente's four keepers
     neither capture nor are captured, Gote's Emperor is never captured, and
     Sente's Emperor is captured last. A side that cannot capture "offers" a
     piece (a move after which the enemy Emperor may take one of its pieces:
     an Emperor captures any piece that no other enemy piece protects, 5.5),
     or else moves a piece forward, or else moves its Emperor.
  2. When Gote has only its Emperor and Sente only its Emperor and the
     keepers, Gote's Emperor captures Sente's.
  3. The keepers walk into the corner while Gote's Emperor moves to and fro.

Output: Tai/Generated/StalemateGame.lean (the list of move strings).

Usage:  python3 scripts/find_stalemate_game.py      (from the project root)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crosscheck as cc  # the independent Python rules implementation

ROOT = cc.ROOT


def is_emperor(p):
    return cc.MOVE_OF[cc.notation(p)].emperor


class Builder:
    def __init__(self):
        with open(os.path.join(ROOT, "tai_startpos.sfen"), encoding="utf-8") as f:
            self.start = f.read().strip()
        self.board, self.turn = cc.parse_sfen(self.start)
        self.moves = []
        self.seen = {self.key(): 1}
        # the keepers, tracked by square
        self.keep = {"CP": (13, 24), "IR": (7, 21), "KN": (4, 24), "PA": (2, 19)}
        for name, sq in self.keep.items():
            assert self.board[sq] == ("b", name, False), (name, sq, self.board.get(sq))

    def key(self, board=None, turn=None):
        return (cc.board_string(self.board if board is None else board), self.turn if turn is None else turn)

    def play(self, m):
        self.moves.append(cc.move_string(m))
        for name, sq in self.keep.items():
            if m[0] == sq:
                self.keep[name] = m[1][-1]
        self.board = cc.apply(self.board, m)
        self.turn = cc.other(self.turn)
        k = self.key()
        self.seen[k] = self.seen.get(k, 0) + 1
        assert self.seen[k] == 1, "the plan never repeats a position"

    def emperor(self, side):
        for sq, p in self.board.items():
            if p[0] == side and is_emperor(p):
                return sq
        return None

    def eligible(self, board, side):
        """Squares of the pieces of `side` that the enemy Emperor is to capture now."""
        if side == "b":
            ks = set(self.keep.values())
            rest = [sq for sq, p in board.items() if p[0] == "b" and sq not in ks and not is_emperor(p)]
            if rest:
                return set(rest)
            # Sente's Emperor goes last, when Gote has nothing but its Emperor
            if all(is_emperor(p) for p in board.values() if p[0] == "w"):
                return {sq for sq, p in board.items() if p[0] == "b" and is_emperor(p)}
            return set()
        return {sq for sq, p in board.items() if p[0] == "w" and not is_emperor(p)}

    def emperor_captures(self, board, side):
        """Legal captures by the Emperor of `side` of eligible pieces of the other side."""
        src = next((sq for sq, p in board.items() if p[0] == side and is_emperor(p)), None)
        if src is None:
            return []
        targets = self.eligible(board, cc.other(side))
        if not targets:
            return []
        p = board[src]
        return [cc.make_move(board, src, p, path) for path in cc.emperor_paths(board, src, p)
                if path[0] in targets]

    def new(self, side, m):
        return self.key(cc.apply(self.board, m), cc.other(side)) not in self.seen

    def capture(self, side, moves):
        """A capture of eligible pieces only, not made by a keeper."""
        ks = set(self.keep.values())
        targets = self.eligible(self.board, cc.other(side))
        cands = [m for m in moves if m[2] and m[0] not in ks and set(m[2]) <= targets]
        if not cands:
            return None
        # most pieces first; then the capture deepest in the enemy camp
        cands.sort(key=lambda m: (-len(m[2]), m[1][-1][1] if side == "b" else -m[1][-1][1], m[0], m[1]))
        return cands[0]

    def quiet(self, side, moves):
        """Moves that capture nothing and do not move a keeper or the Emperor."""
        ks = set(self.keep.values())
        return [m for m in moves if not m[2] and m[0] not in ks and len(m[1]) == 1
                and not is_emperor(self.board[m[0]])]

    def offer(self, side, moves):
        """A quiet move after which the enemy Emperor has an eligible capture."""
        enemy = cc.other(side)
        if self.emperor(enemy) is None:
            return None
        cands = self.quiet(side, moves)
        cands.sort(key=lambda m: (abs(m[1][0][0] - m[0][0]) + abs(m[1][0][1] - m[0][1]), m[0], m[1]))
        for m in cands[:80]:
            if self.new(side, m) and self.emperor_captures(cc.apply(self.board, m), enemy):
                return m
        return None

    def advance(self, side, moves):
        """The quiet move that goes farthest towards the enemy's back rank."""
        def gain(m):
            d = m[0][1] - m[1][0][1]
            return d if side == "b" else -d
        cands = [m for m in self.quiet(side, moves) if gain(m) > 0 and self.new(side, m)]
        if not cands:
            return None
        return max(cands, key=lambda m: (gain(m), m[0], m[1]))

    def tempo(self, side, moves):
        """An Emperor move to an empty square, or any quiet move, to a position not seen before."""
        ks = set(self.keep.values())
        cands = [m for m in moves if not m[2] and m[0] not in ks and len(m[1]) == 1]
        cands.sort(key=lambda m: (not is_emperor(self.board[m[0]]), m[0], m[1]))
        for m in cands:
            if self.new(side, m):
                return m
        raise RuntimeError("no tempo move for " + side)

    def phase_captures(self):
        guard = 0
        while True:
            guard += 1
            if guard % 100 == 0 and os.environ.get("TRACE"):
                print(guard, sum(1 for p in self.board.values() if p[0] == "b"),
                      sum(1 for p in self.board.values() if p[0] == "w"), self.moves[-6:], flush=True)
            assert guard < 5000
            side = self.turn
            sente_left = [sq for sq, p in self.board.items() if p[0] == "b" and sq not in set(self.keep.values())]
            gote_left = [sq for sq, p in self.board.items() if p[0] == "w" and not is_emperor(p)]
            if not sente_left and not gote_left:
                return
            moves = cc.valid_moves(self.board, side)
            own_left = [sq for sq in (sente_left if side == "b" else gote_left)
                        if not is_emperor(self.board[sq])]
            m = self.capture(side, moves)
            if m is None and own_left:
                m = self.offer(side, moves)
            if m is None and own_left:
                m = self.advance(side, moves)
            if m is None:
                m = self.tempo(side, moves)
            self.play(m)

    def gote_wait(self):
        em = self.emperor("w")
        for dest in ((13, 13), (14, 13), (13, 12), (14, 12), (15, 13), (15, 12)):
            if dest != em and dest not in self.board:
                m = cc.make_move(self.board, em, self.board[em], (dest,))
                if self.key(cc.apply(self.board, m), "b") not in self.seen:
                    return m
        raise RuntimeError("no waiting move for Gote")

    def step(self, name, dest):
        if self.turn == "w":
            self.play(self.gote_wait())
        src = self.keep[name]
        ms = [m for m in cc.valid_moves(self.board, "b") if m[0] == src and m[1] == (dest,) and not m[2]]
        assert len(ms) == 1, "keeper %s cannot go from %s to %s" % (name, cc.sq_name(src), cc.sq_name(dest))
        self.play(ms[0])

    def phase_walk(self):
        # Crown prince: diagonally to file 1, then up the file to 1a
        while self.keep["CP"] != (1, 1):
            f, r = self.keep["CP"]
            self.step("CP", (max(f - 1, 1), r - 1))
        # Knight: 4x to 1b in eleven jumps
        for df in (1, -1, 1, -1, 1, -1, 1, -1, -1, -1, -1):
            f, r = self.keep["KN"]
            self.step("KN", (f + df, r - 2))
        # Iron general: diagonally to file 2, then up the file to 2a
        while self.keep["IR"] != (2, 1):
            f, r = self.keep["IR"]
            self.step("IR", (max(f - 1, 2), r - 1))
        # Pawn: up the file to 2b
        while self.keep["PA"] != (2, 2):
            f, r = self.keep["PA"]
            self.step("PA", (f, r - 1))
        if self.turn == "w":
            self.play(self.gote_wait())


def verify(start, moves):
    """Replay with the game logic of crosscheck.py: every string is a legal
    move, the game is not over before the last one, and Sente then has no move."""
    board, turn = cc.parse_sfen(start)
    g = cc.Game(board, turn)
    for i, s in enumerate(moves):
        assert g.status() == "ongoing", (i, g.status())
        m = g.read(s)
        assert m is not None, (i, s)
        g.play(m)
    return g


def main():
    b = Builder()
    b.phase_captures()
    print("captures done after %d plies; pieces left: Sente %d, Gote %d" % (
        len(b.moves), sum(1 for p in b.board.values() if p[0] == "b"), sum(1 for p in b.board.values() if p[0] == "w")))
    b.phase_walk()
    g = verify(b.start, b.moves)
    status = g.status()
    print("%d plies; final status: %s" % (len(b.moves), status))
    print(cc.to_sfen(g.board, g.turn, len(b.moves) + 1))
    assert status == "gote_wins no_legal_move", status
    out = os.path.join(ROOT, "Tai", "Generated", "StalemateGame.lean")
    with open(out, "w", encoding="utf-8") as f:
        f.write("-- Generated by scripts/find_stalemate_game.py. Do not edit.\n")
        f.write("namespace Tai.Gen\n\n")
        f.write("/-- A game from the initial position after which Sente, to move, has no legal move. -/\n")
        f.write("def stalemateGame : List String := [\n")
        for i in range(0, len(b.moves), 8):
            chunk = ", ".join('"%s"' % s for s in b.moves[i:i + 8])
            f.write("  " + chunk + ("," if i + 8 < len(b.moves) else "") + "\n")
        f.write("]\n\nend Tai.Gen\n")
    print("wrote", out)


if __name__ == "__main__":
    main()
