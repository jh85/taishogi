#!/usr/bin/env python3
"""Statistics of the game-length experiment, from the CSV files `tai-engine selfplay` writes.

    python3 engine/scripts/analyze_games.py [--pick FILE] [--long N FILE] NAME=FILE.csv [NAME=FILE.csv ...]

Prints Markdown: one section per file, then a comparison of all of them side by side.
A file may be compressed (.gz, .xz). Percentiles are nearest-rank: the p-th percentile of n
sorted values is the value at position ceil(p/100 * n).

--pick FILE    also writes the games whose move records should be saved: one line
               "name which game seed plies end_reason" per game (shortest, median, longest,
               and the longest that ended by capture).
--long N FILE  also writes one line "name game seed plies end_reason" for every game of more
               than N plies (for summarize_experiment.sh, which looks at what is on the board
               when such a game passes a candidate limit).
"""
import collections
import csv
import gzip
import lzma
import math
import sys

REASONS = [
    ("royals_captured", "all royals captured"),
    ("repetition_draw", "fourfold repetition, draw"),
    ("perpetual_check_loss", "fourfold repetition, perpetual check loses"),
    ("mutual_perpetual_check_draw", "fourfold repetition, mutual perpetual check, draw"),
    ("no_legal_move", "no legal move"),
    ("move_limit", "move limit reached"),
]
CANDIDATE_LIMITS = [2000, 3000, 4000, 5000, 6000, 8000, 10000, 12000, 15000, 20000, 30000, 50000, 100000]
INT_COLUMNS = ("game", "plies", "win_in_1", "win_in_3", "limit", "captures", "promotions", "pieces_sente",
               "pieces_gote", "promoted_sente", "promoted_gote", "royals_sente", "royals_gote", "mobility_sente",
               "mobility_gote")


def open_text(path):
    if path.endswith(".gz"):
        return gzip.open(path, "rt", newline="")
    if path.endswith(".xz"):
        return lzma.open(path, "rt", newline="")
    return open(path, newline="")


def percentile(sorted_values, p):
    if not sorted_values:
        return float("nan")
    k = max(1, math.ceil(p / 100.0 * len(sorted_values)))
    return sorted_values[k - 1]


def fmt(x):
    return "{:,}".format(x) if isinstance(x, int) else "{:,.1f}".format(x)


def pct(a, b, digits=3):
    return ("{:.%df} %%" % digits).format(100.0 * a / b) if b else "-"


def mean(values):
    values = list(values)
    return sum(values) / len(values) if values else float("nan")


def length_row(label, lengths):
    s = sorted(lengths)
    if not s:
        return "| %s | 0 | - | - | - | - | - | - |" % label
    return "| %s | %s | %s | %s | %s | %s | %s | %s |" % (
        label, fmt(len(s)), fmt(sum(s) / len(s)), fmt(percentile(s, 50)), fmt(percentile(s, 10)),
        fmt(percentile(s, 90)), fmt(percentile(s, 99)), fmt(s[-1]))


def histogram(rows, limit):
    """Text histogram of the games that ended; the games that reached the limit are the last line."""
    ended = sorted(r["plies"] for r in rows if r["end_reason"] != "move_limit")
    hit = len(rows) - len(ended)
    n = len(rows)
    top = percentile(ended, 99.5) if ended else 0
    width = next(w for w in (25, 50, 100, 200, 250, 500, 1000, 2000, 5000, 10000, 10 ** 9) if top / w <= 30)
    nbins = int(top // width) + 1
    counts = [0] * nbins
    over = 0
    for x in ended:
        if x // width < nbins:
            counts[x // width] += 1
        else:
            over += 1
    scale = max(counts) / 60.0 if max(counts) else 1
    out = ["```", "%-17s %9s %8s" % ("plies", "games", "share")]
    for i, c in enumerate(counts):
        out.append("%7d - %-7d %9d %7.2f%% %s" % (i * width, (i + 1) * width - 1, c, 100.0 * c / n,
                                                  "#" * int(round(c / scale))))
    if nbins * width <= limit:
        out.append("%7d - %-7d %9d %7.2f%%" % (nbins * width, limit, over, 100.0 * over / n))
    out.append("%-17s %9d %7.2f%%" % ("limit reached", hit, 100.0 * hit / n))
    out.append("```")
    return "\n".join(out)


def bare(r):
    """Only royals are left on the board."""
    return r["pieces_sente"] + r["pieces_gote"] == r["royals_sente"] + r["royals_gote"]


def load(path):
    with open_text(path) as f:
        rows = list(csv.DictReader(f))
    for r in rows:
        for k in INT_COLUMNS:
            r[k] = int(r[k])
        r["seconds"] = float(r["seconds"])
        r["mean_legal_moves"] = float(r["mean_legal_moves"])
    rows.sort(key=lambda r: r["game"])
    return rows


def heading(rows):
    table = "Default table" if rows[0]["promotion"] == "default" else "English Wikipedia table"
    return table + (", with `--avoid`" if rows[0]["avoid"] == "1" else ", without the flag")


def short(rows):
    return rows[0]["promotion"] + (", `--avoid`" if rows[0]["avoid"] == "1" else "")


def section(name, rows, picks, longs, long_over):
    n = len(rows)
    limit = rows[0]["limit"]
    ended = [r for r in rows if r["end_reason"] != "move_limit"]
    captured = [r for r in rows if r["end_reason"] == "royals_captured"]
    plies = sum(r["plies"] for r in rows)
    secs = sum(r["seconds"] for r in rows)

    print("### %s\n" % heading(rows))
    print("%s games, %s plies in all, move limit %s. File `games_%s.csv`.\n" % (fmt(n), fmt(plies), fmt(limit), name))
    print("| game length in plies | games | mean | median | p10 | p90 | p99 | max |")
    print("| --- | --- | --- | --- | --- | --- | --- | --- |")
    print(length_row("all games", [r["plies"] for r in rows]))
    if len(captured) != n:
        print(length_row("games that ended by capture of all royals", [r["plies"] for r in captured]))
        print(length_row("the other games", [r["plies"] for r in rows if r["end_reason"] != "royals_captured"]))
    print()
    print(histogram(rows, limit))
    print()
    print("| end reason | games | share |")
    print("| --- | --- | --- |")
    count = collections.Counter(r["end_reason"] for r in rows)
    for key, label in REASONS:
        print("| %s | %s | %s |" % (label, fmt(count.get(key, 0)), pct(count.get(key, 0), n)))
    unknown = set(count) - {k for k, _ in REASONS}
    assert not unknown, unknown
    print()
    w = collections.Counter(r["winner"] for r in rows)
    print("Winner: Sente %s (%s), Gote %s (%s), draw %s (%s), none because of the limit %s (%s).\n" % (
        fmt(w.get("sente", 0)), pct(w.get("sente", 0), n), fmt(w.get("gote", 0)), pct(w.get("gote", 0), n),
        fmt(w.get("draw", 0)), pct(w.get("draw", 0), n), fmt(w.get("none", 0)), pct(w.get("none", 0), n)))

    w1 = sum(r["win_in_1"] for r in rows)
    w3 = sum(r["win_in_3"] for r in rows)
    g1 = sum(1 for r in rows if r["win_in_1"])
    g3 = sum(1 for r in rows if r["win_in_3"])
    g3cap = sum(1 for r in captured if r["win_in_3"])
    print("| mate checker | moves played | per 1,000 plies | games with at least one | share of games |")
    print("| --- | --- | --- | --- | --- |")
    print("| win in 1 | %s | %.3f | %s | %s |" % (fmt(w1), 1000.0 * w1 / plies, fmt(g1), pct(g1, n)))
    print("| win in 3 | %s | %.3f | %s | %s |" % (fmt(w3), 1000.0 * w3 / plies, fmt(g3), pct(g3, n)))
    print()
    print("Of the %s games that ended by capture of all royals, %s (%s) had a win in 3 played before the "
          "final capture.\n" % (fmt(len(captured)), fmt(g3cap), pct(g3cap, len(captured))))
    print("Time: %.3f s per game and %.0f microseconds per ply (time of one thread, all threads busy); "
          "mean number of legal moves per position %.0f.\n"
          % (secs / n, 1e6 * secs / plies, sum(r["mean_legal_moves"] * r["plies"] for r in rows) / plies))

    left = sorted(r["pieces_sente"] + r["pieces_gote"] for r in rows)
    print("Pieces left on the board at the end (of 354): mean %.0f, median %s, p10 %s, p90 %s, minimum %s. "
          "Games that ended with only royals on the board: %s (%s)."
          % (sum(left) / n, fmt(percentile(left, 50)), fmt(percentile(left, 10)), fmt(percentile(left, 90)),
             fmt(left[0]), fmt(sum(1 for r in rows if bare(r))), pct(sum(1 for r in rows if bare(r)), n)))
    others = [r for r in rows if r["end_reason"] != "royals_captured"]
    if others:
        ol = sorted(r["pieces_sente"] + r["pieces_gote"] for r in others)
        print("\nIn the %s games that did not end by capture: pieces left median %s, maximum %s; %s of them had "
              "only royals left (%s with exactly one royal each)."
              % (fmt(len(others)), fmt(percentile(ol, 50)), fmt(ol[-1]), fmt(sum(1 for r in others if bare(r))),
                 fmt(sum(1 for r in others if bare(r) and r["royals_sente"] == 1 and r["royals_gote"] == 1))))
    print()

    print("| if the limit were | games cut off | share | of them with only royals left at the end of the game | "
          "plies played, relative to this run |")
    print("| --- | --- | --- | --- | --- |")
    for lim in CANDIDATE_LIMITS:
        if lim > limit:
            continue
        cut_rows = [r for r in rows if r["plies"] > lim or (r["plies"] == lim and r["end_reason"] == "move_limit")]
        cut = len(cut_rows)
        played = sum(min(r["plies"], lim) for r in rows)
        print("| %s | %s | %s | %s | %.2f %% |" % (fmt(lim), fmt(cut), pct(cut, n), fmt(sum(1 for r in cut_rows if bare(r))),
                                                    100.0 * played / plies))
    print()

    by_len = sorted(rows, key=lambda r: (r["plies"], r["game"]))
    chosen = [("shortest", by_len[0]), ("median", by_len[(n - 1) // 2]), ("longest", by_len[-1])]
    if captured and by_len[-1]["end_reason"] != "royals_captured":
        chosen.append(("longest-by-capture", sorted(captured, key=lambda r: (r["plies"], -r["game"]))[-1]))
    for which, r in chosen:
        picks.append("%s %s %d %s %d %s" % (name, which, r["game"], r["seed"], r["plies"], r["end_reason"]))
    for r in rows:
        if r["plies"] > long_over:
            longs.append("%s %d %s %d %s" % (name, r["game"], r["seed"], r["plies"], r["end_reason"]))


def comparison(sets):
    """All files side by side: length, and what is left at the end."""
    names = [short(rows) for _, rows in sets]
    print("### All variants side by side\n")
    print("| | " + " | ".join(names) + " |")
    print("| --- |" + " --- |" * len(names))

    def row(label, f):
        print("| %s | %s |" % (label, " | ".join(f(rows) for _, rows in sets)))

    def stat(key, p=None):
        def f(rows):
            v = sorted(key(r) for r in rows)
            return fmt(float(sum(v)) / len(v)) if p is None else fmt(percentile(v, p))
        return f

    total = lambda r: r["pieces_sente"] + r["pieces_gote"]
    promoted = lambda r: r["promoted_sente"] + r["promoted_gote"]
    mobility = lambda r: r["mobility_sente"] + r["mobility_gote"]
    nonroyal = lambda r: total(r) - r["royals_sente"] - r["royals_gote"]
    row("games", lambda rows: fmt(len(rows)))
    row("plies: mean", stat(lambda r: r["plies"]))
    row("plies: median", stat(lambda r: r["plies"], 50))
    row("plies: p10", stat(lambda r: r["plies"], 10))
    row("plies: p90", stat(lambda r: r["plies"], 90))
    row("plies: p99", stat(lambda r: r["plies"], 99))
    row("plies: p99.9", stat(lambda r: r["plies"], 99.9))
    row("plies: max", stat(lambda r: r["plies"], 100))
    row("plies: max of the games that ended by capture",
        lambda rows: fmt(max(r["plies"] for r in rows if r["end_reason"] == "royals_captured")))
    row("Sente wins", lambda rows: pct(sum(1 for r in rows if r["winner"] == "sente"), len(rows), 2))
    row("Gote wins", lambda rows: pct(sum(1 for r in rows if r["winner"] == "gote"), len(rows), 2))
    row("draws", lambda rows: pct(sum(1 for r in rows if r["winner"] == "draw"), len(rows), 3))
    row("mean legal moves per position",
        lambda rows: "%.0f" % (sum(r["mean_legal_moves"] * r["plies"] for r in rows) / sum(r["plies"] for r in rows)))
    row("capturing moves per game: mean", stat(lambda r: r["captures"]))
    row("capturing moves per 1,000 plies",
        lambda rows: "%.1f" % (1000.0 * sum(r["captures"] for r in rows) / sum(r["plies"] for r in rows)))
    row("moves with `+` per game: mean", stat(lambda r: r["promotions"]))
    row("moves with `+`, share of the capturing moves",
        lambda rows: pct(sum(r["promotions"] for r in rows), sum(r["captures"] for r in rows), 1))
    row("pieces left at the end: mean", stat(total))
    row("pieces left at the end: median", stat(total, 50))
    row("pieces left at the end: p10", stat(total, 10))
    row("promoted pieces (`+XX`) left at the end: mean", stat(promoted))
    row("promoted pieces, share of the pieces left",
        lambda rows: pct(sum(promoted(r) for r in rows), sum(total(r) for r in rows), 1))
    row("mobility of the pieces left, royals aside: mean per game", stat(mobility))
    row("mobility per piece left, royals aside",
        lambda rows: "%.1f" % (sum(mobility(r) for r in rows) / max(1, sum(nonroyal(r) for r in rows))))
    row("royals left at the end, winner and loser together: mean", stat(lambda r: r["royals_sente"] + r["royals_gote"]))
    row("games that ended with only royals on the board",
        lambda rows: "%s (%s)" % (fmt(sum(1 for r in rows if bare(r))), pct(sum(1 for r in rows if bare(r)), len(rows))))
    row("games longer than 10,000 plies",
        lambda rows: "%s (%s)" % (fmt(sum(1 for r in rows if r["plies"] > 10000)),
                                  pct(sum(1 for r in rows if r["plies"] > 10000), len(rows))))
    print()
    print("Mobility of a piece: the number of squares it can move to from the middle of an empty board "
          "(13m), counted once per square. The initial position has 177 pieces a side.\n")


def main():
    args = sys.argv[1:]
    pick_path = long_path = None
    long_over = 10 ** 18
    while args and args[0].startswith("--"):
        if args[0] == "--pick":
            pick_path = args[1]
            args = args[2:]
        elif args[0] == "--long":
            long_over = int(args[1])
            long_path = args[2]
            args = args[3:]
        else:
            sys.exit("unknown option " + args[0])
    picks, longs, sets = [], [], []
    for arg in args:
        name, path = arg.split("=", 1)
        rows = load(path)
        section(name, rows, picks, longs, long_over)
        sets.append((name, rows))
    if len(sets) > 1:
        comparison(sets)
    if pick_path:
        with open(pick_path, "w") as f:
            f.write("\n".join(picks) + "\n")
    if long_path:
        with open(long_path, "w") as f:
            f.write("".join(l + "\n" for l in longs))


if __name__ == "__main__":
    main()
