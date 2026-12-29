#!/usr/bin/env python3
"""Compare the legal moves of this specification with Shogitter's reference
engine (https://github.com/na2hiro/haitaka-variants, feature `taishogi`).

The engine is not part of this project. Build it and pass the binary:

    git clone https://github.com/na2hiro/haitaka-variants && cd haitaka-variants
    git checkout 4cb91f0
    cargo build --release -p haitaka_cli --features taishogi
    python3 scripts/compare_shogitter.py /path/to/haitaka-variants/target/release/haitaka_cli

Pseudo-random games are played from the initial position in both
implementations at once. At every ply the engine's move list is compared with
two lists from crosscheck.py:

  spec        the valid move strings of the specification (7.5);
  shogitter   the same with the differences of spec 8.2 switched to Shogitter's
              side: the moves of TS, PN, NK, GU, VR and +LI, and the Emperor's
              test on the position before the move.

The lion rules of Chu shogi (8.2) are not modelled; a difference in a move by
or against a piece with the lion move is counted under "lion". Everything else
that differs from the `shogitter` list is printed: it is a difference that
8.2 does not list.

With `--perft` the script prints the engine's own perft of the initial
position at depths 1 and 2, the number of different positions behind it, and
the same two counts from crosscheck.py.

With `--cases` the script prints, for a list of hand-made positions, what the
engine and the specification say about the moves that the text of the
specification leaves open.

The engine lists one move per path (it does not merge moves with the same
result), so its list is compared with the valid strings, not with the
canonical moves.
"""
import argparse
import json
import os
import random
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import crosscheck as cc

LION_NOTATIONS = {"LI", "+EB", "+LI", "+DS"}


def shogitter_table():
    """MOVE_OF with Shogitter's moves for the six pieces of spec 8.2."""
    table = dict(cc.MOVE_DEFAULT)
    for code, k in cc.KINDS.items():
        if k.get("shogitter_move_text"):
            new = cc.Move_(k["shogitter_move_text"])
            table[code] = new
            for c2, k2 in cc.KINDS.items():           # pieces that promote to this kind
                p = k2["promotes_to"]
                if p is not None and p["same_move_as"] == code:
                    table["+" + c2] = new
    for e in cc.DATA["promoted_only"]:                # the Furious fiend +LI (spec 8.2)
        if e.get("shogitter_move_text"):
            for w in e["written_as"]:
                table[w] = cc.Move_(e["shogitter_move_text"])
    if table["+LI"] is cc.MOVE_DEFAULT["+LI"]:
        sys.exit("the JSON has no shogitter_move_text for +LI")
    return table


def emperor_paths_before(board, src, p, brute=False):
    """Shogitter's test: the Emperor stays on its start square while the
    protection of the captured piece is judged (spec 5.5, 8.2)."""
    side = p[0]
    out = []
    enemies = [(t, e) for t, e in board.items() if e[0] != side and not cc.MOVE_OF[cc.notation(e)].emperor]
    after = dict(board)
    for f in range(1, cc.N + 1):
        for r in range(1, cc.N + 1):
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
            safe = not any(t != q and cc.can_reach(after, t, e, q) for t, e in enemies)
            after[q] = target
            if safe:
                out.append((q,))
    return out


SPEC_TABLE = dict(cc.MOVE_DEFAULT)
SHOG_TABLE = shogitter_table()
EMPEROR_AFTER = cc.emperor_paths


def strings(board, turn, shogitter):
    cc.MOVE_OF.clear()
    cc.MOVE_OF.update(SHOG_TABLE if shogitter else SPEC_TABLE)
    cc.emperor_paths = emperor_paths_before if shogitter else EMPEROR_AFTER
    try:
        return {cc.move_string(m): m for m in cc.valid_moves(board, turn)}
    finally:
        cc.MOVE_OF.clear()
        cc.MOVE_OF.update(SPEC_TABLE)
        cc.emperor_paths = EMPEROR_AFTER


def engine(exe, command, text, extra=()):
    res = subprocess.run([exe, "json"] + list(extra) + [command], input=text, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError("%s failed: %s" % (command, res.stderr.strip()[:300]))
    return res.stdout


def their_string(mv):
    return (cc.sq_name(tuple(mv["from"])) + "".join(cc.sq_name(tuple(s)) for s in mv["path"])
            + ("+" if mv["promotion"] else ""))


def same_placement(board, their_json):
    """Same squares, same sides, and the same kind for every unpromoted piece."""
    theirs = {tuple(p["at"]): p for p in json.loads(their_json)["position"]["pieces"]}
    if set(theirs) != set(board):
        return False
    for sq, p in board.items():
        t = theirs[sq]
        if t["color"] != (0 if p[0] == "b" else 1):
            return False
        if (not p[2]) != (t["piece"] == cc.KINDS[p[1]]["shogitter_id"]):
            return False
    return True


def classify(board, src, path):
    n = cc.notation(board[src])
    if cc.MOVE_OF[n].emperor:
        return "emperor"
    victims = [cc.notation(board[q]) for q in path if q in board and board[q][0] != board[src][0]]
    if n in LION_NOTATIONS or any(v in LION_NOTATIONS for v in victims):
        return "lion"
    if n == "+LI" or SHOG_TABLE[n] is not SPEC_TABLE[n]:
        return "piece-move"
    return "other"


def parse_move_string(s):
    body = s.rstrip("+")
    sqs = []
    i = 0
    while i < len(body):
        j = i
        while body[j].isdigit():
            j += 1
        sqs.append(cc.parse_square(body[i:j + 1]))
        i = j + 1
    return sqs[0], tuple(sqs[1:])


# ---------------------------------------------------------------- hand-made cases

# Positions for the points that the text of the specification leaves open or
# that 8.2 lists. (title, side to move, {square: token}, move strings without `+`)
ROYALS = {"25y": "CP", "25a": "cp"}
CASES = [
    ("5.6 a Deva captures a Dark spirit / a Pawn", "b",
     dict(ROYALS, **{"13m": "DV", "12l": "ds", "14l": "pa"}), ["13m12l", "13m14l"]),
    ("5.6 Lion dog, Deva on the first square and Dark spirit on the second: order of capture", "b",
     dict(ROYALS, **{"13m": "LD", "13l": "dv", "13k": "ds"}), ["13m13l13k13l", "13m13k13l", "13m13l13m"]),
    ("5.6 a converted piece captures a piece of its own kind", "b",
     dict(ROYALS, **{"13m": "+DS", "13l": "ds", "12l": "+ds", "14l": "dv", "5m": "+DV", "5l": "+dv", "4l": "dv"}),
     ["13m13l", "13m12l", "13m14l", "5m5l", "5m4l"]),
    ("5.6 royals and the Drunk elephant capture a Deva", "b",
     {"13m": "CP", "13l": "dv", "5m": "EM", "5l": "dv", "9m": "DE", "9l": "dv", "25a": "cp"},
     ["13m13l", "5m5l", "9m9l"]),
    ("7.5 a piece that cannot promote captures a Dark spirit, a Deva, a Pawn", "b",
     dict(ROYALS, **{"7m": "DH", "7l": "ds", "10m": "FK", "10l": "dv", "16m": "DK", "16l": "pa"}),
     ["7m7l", "10m10l", "16m16l"]),
    ("5.5 the example: Emperor 1e, Pawn 1c, Rook 1g", "b",
     {"1e": "EM", "1c": "pa", "1g": "ro", "25a": "cp"}, ["1e1c", "1e1g"]),
    ("5.5 the Emperor and a protected last royal", "b", {"13y": "EM", "13a": "cp", "12a": "go"}, ["13y13a", "13y12a"]),
    ("5.5 Emperor against Emperor; the Emperor cannot pass", "b", {"13y": "EM", "13a": "em"}, ["13y13a", "13y13y"]),
    ("6 the last royal at the first landing of a Lion dog", "b",
     {"13m": "LD", "13l": "cp", "13k": "pa", "25y": "CP"}, ["13m13l", "13m13l13k", "13m13l13m", "13m13k13l"]),
    ("6 the last royal at the first step of a Lion, and by its leap", "b",
     {"13m": "LI", "13l": "cp", "11k": "pa", "25y": "CP"}, ["13m13l", "13m13l12k"]),
    ("6 the last royal at the leap of a Lion", "b", {"13m": "LI", "13k": "cp", "25y": "CP"}, ["13m13k"]),
    ("6 the last royal at landing 1 and at landing 2 of a Horned falcon", "b",
     {"13m": "HF", "13l": "cp", "25y": "CP"}, ["13m13l"]),
    ("6 the last royal at landing 2 of a Horned falcon", "b", {"13m": "HF", "13k": "cp", "25y": "CP"}, ["13m13k"]),
    ("6 a royal that is not the last at the first landing of a Lion dog", "b",
     {"13m": "LD", "13l": "cp", "1a": "em", "25y": "CP"}, ["13m13l", "13m13l13k"]),
    ("6 no legal move, in check", "b", {"1a": "CP", "2a": "IR", "1b": "KN", "2b": "PA", "13m": "em"}, []),
    ("6 no legal move, not in check", "b", {"1a": "CP", "2a": "IR", "1b": "KN", "2b": "PA", "13m": "cp", "2c": "ld"}, []),
    ("8.2 lion rules: a Lion and a protected Lion two squares away", "b",
     dict(ROYALS, **{"13m": "LI", "13k": "li", "13j": "go"}), ["13m13k"]),
]


def piece_of_token(tok):
    body = tok.lstrip("+")
    return ("b" if body.isupper() else "w", body.upper(), tok.startswith("+"))


def run_cases(exe):
    ids = {c: k["shogitter_id"] for c, k in cc.KINDS.items()}
    ids.update({"+DV": "jb", "+DS": "iz", "+DE": "uc"})          # from the engine's docs/taishogi.md
    names = {v: k for k, v in ids.items()}
    for title, turn, pieces, wanted in CASES:
        board = {cc.parse_square(sq): piece_of_token(tok) for sq, tok in pieces.items()}
        ps = [{"at": list(sq), "piece": ids[cc.notation(p)], "color": 0 if p[0] == "b" else 1} for sq, p in board.items()]
        pos = {"sideToMove": 0 if turn == "b" else 1, "pieces": ps, "hands": [{}, {}],
               "state": {"senjishi": False, "shitenno": []}}
        req = {"schemaVersion": 4, "ruleId": 63, "position": pos, "history": {"initial": pos, "moves": []}, "pending": None}
        out = json.loads(engine(exe, "oracle", json.dumps(req) + "\n"))
        theirs = {their_string(t["move"]): t for t in out["transitions"]}
        mine = strings(board, turn, False)
        print("%s" % title)
        print("   moves: model %d, engine %d; engine's outcome of the position: %s" % (
            len(mine), len(theirs), out["outcome"]["kind"] + ("" if out["outcome"]["winner"] is None
                                                               else " %d" % out["outcome"]["winner"])))
        for w in wanted:
            a = [s for s in mine if s.rstrip("+") == w]
            b = [s for s in theirs if s.rstrip("+") == w]
            ma = "not a move"
            if a:
                ma = "%s, piece after: %s" % (a[0], cc.notation(mine[a[0]][3]))
            mb = "not a move"
            if b:
                t = theirs[b[0]]
                dest = t["move"]["path"][-1]
                pc = [p for p in t["position"]["pieces"] if p["at"] == dest][0]
                mb = "%s, piece after: %s%s" % (b[0], names.get(pc["piece"], "id " + pc["piece"]),
                                               ", game over" if t["outcome"]["kind"] != "ongoing" else "")
            print("   %-14s model: %-34s engine: %s%s" % (w, ma, mb, "" if (a[:1] == b[:1]) else "   <-- differs"))
    return 0


def position_key(their_json):
    pos = json.loads(their_json)
    pos = pos.get("position", pos)
    return json.dumps([pos["sideToMove"], sorted((tuple(p["at"]), p["piece"], p["color"], str(p.get("origin")))
                                                  for p in pos["pieces"])])


def run_perft(exe):
    """Spec 8.2 "Counting moves": the engine counts by path."""
    start_json = engine(exe, "startpos", "")
    own = [json.loads(engine(exe, "perft", start_json, ["--depth", str(d)]))["nodes"] for d in (1, 2)]
    print("engine, its own perft command:           depth 1 = %d, depth 2 = %d" % tuple(own))
    children = {}
    for mv in json.loads(engine(exe, "moves", start_json)):
        st = engine(exe, "apply", start_json, ["--move", json.dumps(mv)])
        children.setdefault(position_key(st), st)
    total = 0
    for st in children.values():
        out = json.loads(engine(exe, "oracle", json.dumps(json.loads(st)) + "\n"))
        total += len({position_key(json.dumps(t)) for t in out["transitions"]})
    print("engine, different positions:             depth 1 = %d, depth 2 = %d" % (len(children), total))
    with open(os.path.join(cc.ROOT, "tai_startpos.sfen"), encoding="utf-8") as f:
        board, turn = cc.parse_sfen(f.read().strip())
    first = cc.valid_moves(board, turn)
    paths2 = sum(len(cc.valid_moves(cc.apply(board, m), cc.other(turn))) for m in first)
    print("specification, valid strings (by path):  depth 1 = %d, depth 2 = %d" % (len(first), paths2))
    moves1 = cc.legal_moves(board, turn)
    moves2 = sum(len(cc.legal_moves(cc.apply(board, m), cc.other(turn))) for m in moves1)
    print("specification, moves (7.5):              depth 1 = %d, depth 2 = %d" % (len(moves1), moves2))
    ok = own == [len(first), paths2] and [len(children), total] == [len(moves1), moves2]
    print("agree" if ok else "DIFFER")
    return 0 if ok else 1


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("exe", help="path of the binary haitaka_cli of Shogitter's engine, built with the feature "
                                "`taishogi` from https://github.com/na2hiro/haitaka-variants (commit 4cb91f0); "
                                "the engine is not part of this repository")
    ap.add_argument("--cases", action="store_true", help="the hand-made cases instead of the games")
    ap.add_argument("--perft", action="store_true", help="perft 1 and 2 of the initial position, by path and by position")
    ap.add_argument("--games", type=int, default=6)
    ap.add_argument("--plies", type=int, default=300)
    ap.add_argument("--seed", type=int, default=63)
    args = ap.parse_args()
    if args.cases:
        return run_cases(args.exe)
    if args.perft:
        return run_perft(args.exe)
    rng = random.Random(args.seed)
    with open(os.path.join(cc.ROOT, "tai_startpos.sfen"), encoding="utf-8") as f:
        start = f.read().strip()
    start_json = engine(args.exe, "startpos", "")
    board0, turn0 = cc.parse_sfen(start)
    if not same_placement(board0, start_json):
        sys.exit("the engine's initial position is not tai_startpos.sfen")

    positions = moves_compared = 0
    same_as_spec = 0
    by_kind = {}          # differences from the spec list, by point of 8.2
    unexplained = []      # differences from the shogitter-side list that are not lion moves
    lion_left = 0
    for g in range(args.games):
        board, turn, state = dict(board0), turn0, start_json
        for ply in range(args.plies):
            if cc.royal_count(board, "b") == 0 or cc.royal_count(board, "w") == 0:
                break
            spec = strings(board, turn, False)
            shog = strings(board, turn, True)
            theirs = {their_string(mv): mv for mv in json.loads(engine(args.exe, "moves", state))}
            positions += 1
            moves_compared += len(theirs)
            if set(spec) == set(theirs):
                same_as_spec += 1
            for s in set(spec) ^ set(theirs):
                src, path = parse_move_string(s)
                k = classify(board, src, path) + (" (only spec)" if s in spec else " (only Shogitter)")
                by_kind[k] = by_kind.get(k, 0) + 1
            for s in set(shog) ^ set(theirs):
                src, path = parse_move_string(s)
                if classify(board, src, path) == "lion":
                    lion_left += 1
                else:
                    unexplained.append((g, ply, cc.to_sfen(board, turn, ply + 1), s,
                                        "only this model" if s in shog else "only the engine",
                                        cc.notation(board[src])))
            common = sorted(set(spec) & set(theirs))
            if not common:
                break
            others = [s for s in common if not cc.MOVE_OF[cc.notation(board[spec[s][0]])].emperor]
            pool = common if (not others or rng.random() < 0.15) else others
            caps = [s for s in pool if spec[s][2]]
            s = rng.choice(caps) if (caps and rng.random() < 0.4) else rng.choice(pool)
            state = engine(args.exe, "apply", state, ["--move", json.dumps(theirs[s])])
            board = cc.apply(board, spec[s])
            turn = cc.other(turn)
            if not same_placement(board, state):
                unexplained.append((g, ply, cc.to_sfen(board, turn, ply + 2), s, "the position after the move differs", ""))
                break
    print("positions compared: %d (%d games), engine moves compared: %d" % (positions, args.games, moves_compared))
    print("positions where the engine's list equals the list of the specification: %d" % same_as_spec)
    print("differences from the specification, by point of 8.2:")
    for k in sorted(by_kind):
        print("  %-32s %d" % (k, by_kind[k]))
    print("differences left after switching to Shogitter's piece moves and Emperor test:")
    print("  moves by or against a piece with the lion move (lion rules, not modelled): %d" % lion_left)
    print("  other: %d" % len(unexplained))
    for u in unexplained[:20]:
        print("   game %d ply %d: %s %s (%s)\n      %s" % (u[0], u[1] + 1, u[3], u[4], u[5], u[2]))
    return 1 if unexplained else 0


if __name__ == "__main__":
    sys.exit(main())
