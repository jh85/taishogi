#!/usr/bin/env python3
"""Check part of perft 4 of the initial position against the Lean executable.

Perft 4 is the sum, over the 304 first moves, of perft 3 of the position after
the move. For a set of first moves this script lets the Lean executable count
perft 3 of that position (`tai perft FILE 3`), and compares

  * Lean's whole output (perft 1 to 3 and the count below every move of the
    position at depth 3) with the engine's output for the same command, and
  * Lean's perft 3 with the number the engine printed for that first move in
    its own perft 4 run (`tai-engine perft START 4`, line `divide 4 MOVE N`).

Usage (from the project root, after building both programs):
    python3 engine/scripts/check_perft4.py [--promotion default|enwiki] [--threads N] [--all | MOVE ...]

Without moves it checks
  * every first move that is not a move of the Emperor (33 moves), and
  * every first move below which the two promotion tables give different counts
    (25 moves of the Emperor to a square where Gote can capture it, see REPORT.md).
--all checks all 304 first moves, which is the whole of perft 4. Lean needs about
13 minutes of one core per first move. Exit status 0 if everything agrees.

--save DIR keeps Lean's output for every first move in DIR/<table>/ and uses what
is already there, so a run that was interrupted goes on where it stopped. Delete
the directory after a change of the rules or of the Lean model.

--golden (with --all) writes depth 4 into golden/perft.txt or
golden/perft-enwiki.txt when everything agrees: the line `perft 4 N` after
`perft 3 N`, and a line `divide 4 MOVE N` for every first move at the end, with
Lean's numbers. `scripts/make_golden.py` keeps these lines when it writes the
file again.
"""
import argparse
import concurrent.futures
import os
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("moves", nargs="*")
    ap.add_argument("--promotion", choices=["default", "enwiki"], default="default")
    ap.add_argument("--all", action="store_true", help="check all 304 first moves")
    ap.add_argument("--threads", type=int, default=os.cpu_count() or 1)
    ap.add_argument("--lean", default=os.path.join(ROOT, ".lake", "build", "bin", "tai"))
    ap.add_argument("--engine", default=os.path.join(ROOT, "engine", "build", "tai-engine"))
    ap.add_argument("--save", metavar="DIR", help="keep Lean's outputs there and reuse them")
    ap.add_argument("--golden", action="store_true", help="with --all: write depth 4 into the file of golden/")
    args = ap.parse_args()
    if args.golden and not args.all:
        ap.error("--golden needs --all")
    save = None
    if args.save:
        save = os.path.join(args.save, args.promotion)
        os.makedirs(save, exist_ok=True)
    lean = [args.lean] + (["--enwiki"] if args.promotion == "enwiki" else [])
    engine = [args.engine, "--promotion", args.promotion]

    with tempfile.TemporaryDirectory() as tmp:
        start = os.path.join(tmp, "start.sfen")
        with open(os.path.join(ROOT, "tai_startpos.sfen")) as f:
            start_sfen = f.read().split("\n")[0].strip()
        with open(start, "w") as f:
            f.write(start_sfen + "\n")

        # The position after every first move, from the engine's move list.
        child = {}
        out = subprocess.run(engine + ["golden", start], capture_output=True, text=True, check=True).stdout
        for line in out.split("\n"):
            p = line.split(" ")
            if len(p) == 8 and p[0][0].isdigit():
                child[p[0]] = " ".join(p[4:8])
        assert len(child) == 304, len(child)

        # The engine's perft 4 with the count below every first move, under both tables.
        def perft4(table):
            t0 = time.time()
            text = subprocess.run([args.engine, "--promotion", table, "perft", start, "4", str(args.threads)],
                                  capture_output=True, text=True, check=True).stdout
            seconds = time.time() - t0
            div, total = {}, None
            for line in text.split("\n"):
                p = line.split()
                if p[:2] == ["perft", "4"]:
                    total = int(p[2])
                elif p[:2] == ["divide", "4"]:
                    div[p[2]] = int(p[3])
            assert sum(div.values()) == total and len(div) == 304
            return div, total, seconds

        divide, total4, engine_seconds = perft4(args.promotion)
        other_divide, other_total, _ = perft4("enwiki" if args.promotion == "default" else "default")
        differ = sorted(m for m in divide if divide[m] != other_divide[m])
        emperor_from = "13y"   # Sente's Emperor in the initial position
        if args.all:
            moves = sorted(child)
        elif args.moves:
            moves = args.moves
        else:
            moves = sorted(m for m in child if not m.startswith(emperor_from)) + differ

        def check(move):
            path = os.path.join(tmp, "child-%d.sfen" % moves.index(move))
            with open(path, "w") as f:
                f.write(child[move] + "\n")
            kept = os.path.join(save, move + ".txt") if save else None
            if kept and os.path.exists(kept):
                with open(kept) as f:
                    head, a = f.read().split("\n", 1)
                sfen_kept, lean_seconds = head[2:].rsplit(" seconds ", 1)
                assert sfen_kept == child[move], "kept output of %s is for another position" % move
                lean_seconds = float(lean_seconds)
            else:
                t = time.time()
                a = subprocess.run(lean + ["perft", path, "3"], capture_output=True, text=True, check=True).stdout
                lean_seconds = time.time() - t
                if kept:
                    with open(kept + ".tmp", "w") as f:
                        f.write("# %s seconds %.1f\n%s" % (child[move], lean_seconds, a))
                    os.replace(kept + ".tmp", kept)
            t = time.time()
            b = subprocess.run(engine + ["perft", path, "3"], capture_output=True, text=True, check=True).stdout
            eng_seconds = time.time() - t
            lean3 = [int(l.split()[2]) for l in a.split("\n") if l.startswith("perft 3 ")][0]
            return move, lean3, a == b, lean3 == divide[move], lean_seconds, eng_seconds, a.count("\ndivide 3 ")

        bad = 0
        checked = 0
        lean_divide = {}
        lean_start = time.time()
        lean_total = 0.0
        print("Promotion table: %s. Engine: perft 4 = %s (%.1f s on %d threads); under the other table %s. "
              "First moves below which the two tables differ: %d."
              % (args.promotion, "{:,}".format(total4), engine_seconds, args.threads, "{:,}".format(other_total),
                 len(differ)))
        print()
        print("| first move | perft 3 after it (Lean) | moves after it | Lean = engine, whole output | "
              "= engine's `divide 4` | under the other table | Lean (s) | engine (s) |")
        print("| --- | --- | --- | --- | --- | --- | --- | --- |")
        with concurrent.futures.ThreadPoolExecutor(max_workers=min(args.threads, len(moves))) as pool:
            for move, n, same, same4, ls, es, nmoves in pool.map(check, moves):
                print("| `%s` | %s | %d | %s | %s | %s | %.0f | %.2f |" % (
                    move, "{:,}".format(n), nmoves, "yes" if same else "NO", "yes" if same4 else "NO",
                    "same" if other_divide[move] == divide[move] else "{:,}".format(other_divide[move]), ls, es),
                    flush=True)
                bad += (not same) + (not same4)
                checked += n
                lean_divide[move] = n
                lean_total += ls
        print()
        print("Checked with Lean: %d of 304 first moves, %s of the %s nodes (%.2f %%). Lean time: %.0f s in all "
              "(one process per move, run in parallel), %.0f s from the first start to the last end. "
              "Disagreements: %d."
              % (len(moves), "{:,}".format(checked), "{:,}".format(total4), 100.0 * checked / total4, lean_total,
                 time.time() - lean_start, bad))
        if args.golden and not bad:
            assert len(lean_divide) == 304 and sum(lean_divide.values()) == total4
            name = "perft.txt" if args.promotion == "default" else "perft-enwiki.txt"
            path = os.path.join(ROOT, "golden", name)
            with open(path) as f:
                lines = [l for l in f.read().split("\n") if not l.startswith(("perft 4 ", "divide 4 "))]
            while lines and lines[-1] == "":
                lines.pop()
            at = [i for i, l in enumerate(lines) if l.startswith("perft 3 ")]
            assert len(at) == 1 and sorted(l.split()[2] for l in lines if l.startswith("divide 3 ")) == sorted(lean_divide)
            lines.insert(at[0] + 1, "perft 4 %d" % sum(lean_divide.values()))
            # the order of the other divide lines: ASCII order of the move strings
            lines += ["divide 4 %s %d" % (m, lean_divide[m]) for m in sorted(lean_divide)]
            with open(path, "w") as f:
                f.write("\n".join(lines) + "\n")
            print()
            print("Wrote depth 4 into golden/%s." % name)
        return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
