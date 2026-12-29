# Step 4 report: C++ engine core, the promotion table as an option, mate checker, random player, game length

2026-12-28. Build and usage: [README.md](README.md). The report on specification v0.3 (Part 0 of
this step) is [`../docs/REPORT-v0.3.md`](../docs/REPORT-v0.3.md). What `golden/` holds for each promotion table:
[`../golden/README.md`](../golden/README.md).

**After this report** (follow-up of the same day): the five points of section 9 were decided, and
specification v0.4 makes the move limit of 10,000 plies a rule. This report is kept as it was
written, on v0.3; only the references to the report on v0.3 were renamed. What changed with v0.4,
and the check of the whole of perft 4 by Lean, is in [`../docs/REPORT-v0.4.md`](../docs/REPORT-v0.4.md).

Rules: `tai_spec_en.md` v0.3, `tai_pieces.json` v0.3, `tai_startpos.sfen`. The three files were
not changed. "Default" is the promotion table of the specification (Shogitter's; 88 kinds
promote), "enwiki" or "the option" is the English Wikipedia table (36 kinds promote).

## Summary

- **Correctness.** Under both tables the engine agrees with every position, game, SFEN case and
  perft count of `golden/`, and prints the same bytes as the Lean executable on 108,920 positions
  sampled from random games (39.7 million moves, 2.9 million other move strings) and on
  172 games (387,639 plies). No disagreement between the engine and the Lean model was found at
  any point, so there was no case where I had to decide which of the two follows the
  specification.
- **The promotion table is a runtime setting** (`--promotion default|enwiki`), part of the rules
  object a position is created with. It costs nothing measurable against a build with the
  default table fixed at compile time (perft 3: 0.429 s against 0.431 s), so I kept the runtime
  setting and made no template.
- **Perft.** Perft 4 of the initial position is 8,756,798,986 under the default table and
  8,756,794,560 under the option. Depths 1 to 3 are the same under both tables and must be;
  depth 4 is the first that differs, below 25 first moves of the Emperor. Lean confirms the
  engine's counts below 58 of the 304 first moves under each table (19.2 % of the nodes), among
  them all 25 below which the tables differ.
- **Speed** (one thread): 67 million legal moves per second on the initial position, 69 to 179
  million on positions later in a game. Perft 3 takes 0.43 s, perft 4 takes 131 s (7.7 s on 32
  threads).
- **Mate checker.** Equal to a brute-force search on 1,288,205 positions under both tables,
  and on the hand-made positions of the brief.
- **Game length**, 2,320,000 games (4.6 billion plies), none of which reached the limit of
  1,000,000 plies:

  | | games | median | mean | 99th percentile | longest | not ended by capture |
  | --- | --- | --- | --- | --- | --- | --- |
  | default | 800,000 | 1,520 | 1,613 | 3,611 | 7,200 | 0 |
  | default, `--avoid` | 360,000 | 3,244 | 3,257 | 5,937 | 378,013 | 176 (0.049 %) |
  | enwiki | 800,000 | 1,376 | 1,448 | 3,127 | 5,906 | 0 |
  | enwiki, `--avoid` | 360,000 | 2,757 | 2,810 | 5,208 | 320,563 | 89 (0.025 %) |

- **The two tables.** Games under the option are 10 % shorter without the flag and 14 % shorter
  with it. Under the default table almost half of all captures change the capturing piece
  (47 %, against 16 % under the option), mostly into a Gold general, and the pieces left at the
  end are weaker for it. Section 5 has the numbers.
- **Suggested move limit: 10,000 plies, for both tables** (section 6). It is the provisional
  default of the engine. The decision is yours.
- **Readings** E1 to E8 are in section 7. Section 9 lists what you must decide.

## 0. Parts 0 and 1, in short

- **Part 0.** The Lean project was rebuilt on v0.3 with regenerated data. C1, M6 and W9 to W16
  are settled; `../docs/REPORT-v0.3.md` gives the sentence that settles each. One new sentence is wider
  than its rule (W17: "A piece that cannot promote still converts" in 7.5, but royals never
  convert), and there are three smaller remarks. After regeneration no existing file of
  `golden/` changed by a byte.
- **Part 1, data.** `golden/` has new files for the option, made by the Lean executable and
  checked by the Python implementation as the existing files were: `special-enwiki.txt`
  (13 hand-picked positions), `sfen-enwiki.txt` (18 strings), `games-enwiki.txt` (20 games),
  `perft-enwiki.txt`, and `positions-enwiki-games-NN.txt.gz` (300 positions from 12 games played
  under the option). `golden/README.md` says which files belong to which table.
- **Part 1, code.** Every command of the engine takes `--promotion`. Sections 1 and 2 below
  give the checks and the measurement.

## 1. Correctness

### Against `golden/`

`tai-engine [--promotion enwiki] verify FILE` reads a file of `golden/` and compares every line
with what the engine computes. All of it agrees.

| table | file | compared | differences |
| --- | --- | --- | --- |
| default | `special.txt` | 45 positions, 11,228 moves, 1,186 other valid strings, 131 strings to refuse | 0 |
| default | `positions-games-*.txt.gz`, `positions-random-*.txt.gz` | 630 positions, 348,709 moves | 0 |
| default | `games.txt` | 21 games, 610 plies, the state after every ply | 0 |
| default | `sfen.txt` | 39 strings to accept or reject | 0 |
| default | `perft.txt` | depths 1 to 3 with the count below every first move (611 lines) | 0 |
| enwiki | `special-enwiki.txt` | 13 positions, 2,351 moves, 315 other valid strings, 44 strings to refuse | 0 |
| enwiki | `positions-enwiki-*.txt.gz` | 350 positions, 141,112 moves | 0 |
| enwiki | `games-enwiki.txt` | 20 games, 819 plies | 0 |
| enwiki | `sfen-enwiki.txt` | 18 strings | 0 |
| enwiki | `perft-enwiki.txt` | depths 1 to 3 (306 lines) | 0 |

A move line is compared in full: the move string, the captured squares, the promotion flag and
the position after the move. The files of one table read with the other table do give
differences, as they should (for example 16 in `special-enwiki.txt` read with the default
table). `ctest` runs all of the above with the unit tests: 12 tests, all pass.

### Against the Lean executable

The commands `golden`, `strings`, `game`, `perft` and `count` print exactly what
`.lake/build/bin/tai` prints for the same input (`--enwiki` there, `--promotion enwiki` here).
`scripts/compare_lean.py` runs both programs on the same file and compares the outputs byte for
byte.

| command | table | input | output compared | differences |
| --- | --- | --- | --- | --- |
| `golden` | default | 57,599 positions | 20,335,353 moves with captures, flag and resulting position | 0 |
| `golden` | enwiki | 51,321 positions | 19,400,773 moves | 0 |
| `strings` | default | positions from the same games | 1,485,263 other valid move strings, each with its canonical string | 0 |
| `strings` | enwiki | | 1,424,182 strings | 0 |
| `game` | default | 80 games of the random player, with and without `--avoid`, with and without `--limit` | 143,898 plies: state after every ply, end, final position | 0 |
| `game` | enwiki | 80 games | 134,623 plies | 0 |
| `game` | both | the 10 move records of the experiment of up to 7,200 plies (section 5) | 22,487 plies | 0 |
| `game` | both | two games that end by fourfold repetition (pilot with `--avoid`): 31,313 plies under the default table, 55,318 under the option | 86,631 plies; the draw by repetition is found at the same ply | 0 |

The positions come from `tai-engine genpos` under the table in question: every k-th position of
games with uniformly random moves, of games in which a capture is preferred three times in ten,
and of games of the random player with and without its flag, up to 3,000 plies long. They hold
every special rule many times over: the Emperor, lion moves, line multi-step moves, hook moves,
conversion, and under the default table the flying slide of the Free bear.

### Unit tests

`tests/test_engine.cpp`, 1,138,577 checks, no failure. Every group runs under both tables.

| group | what it checks |
| --- | --- |
| tables | the generated tables: 88 and 36 kinds that promote, the notations that exist under each table, the 5 kinds that never promote, `+OR` as Bat and as Wizard stork, promotion and conversion of single pieces, the two Great dragons, Gote's moves as Sente's turned by 180 degrees |
| sfen | reader and writer; `+XX` accepted or refused by the table in force; the fields of 7.1, with the third field and the move number ignored; the error messages |
| make/unmake and 7.5 | every move of sampled positions made and taken back restores board, counters and hash; every move list has no two moves with the same result, and each is written with its canonical string |
| attacks and check | the reverse attack test against the full move lists, square by square; the Emperor's captures against the rule of 5.5 applied directly; check with one, two and three royals |
| examples | the examples of sections 5.1 to 5.6 and 7.5 of the specification |
| end of the game | each end condition and their order; fourfold repetition with each outcome; a capture between occurrences; the move limit. All of it also with a hash function that is constant and one that gives only the side to move (see below) |
| mate checker | section 3 |
| random player | section 4 |
| both tables in one process | perft and games of both tables in threads at the same time give what they give alone |

**Repetition is exact.** A game keeps every position since the last capture in full (side to
move and all pieces with their squares). A 64-bit hash selects the candidates, and an earlier
position counts as an occurrence only after the side to move and the whole board were compared.
A capture empties the store, because the number of pieces never grows and no earlier position
can come back. The tests replace the hash by a constant and by the side to move alone, so that
every kept position is a candidate and only the full comparison can tell positions apart, and
require the same results as with the real hash. The player's test of the fourth occurrence
(section 4) uses the same exact comparison.

### Perft of the initial position

| depth | default | enwiki | checked by |
| --- | --- | --- | --- |
| 1 | 304 | 304 | Lean and Python (`golden/perft.txt`, `golden/perft-enwiki.txt`) |
| 2 | 92,675 | 92,675 | Lean and Python, below every first move |
| 3 | 28,481,873 | 28,481,873 | Lean and Python, below every first move |
| 4 | 8,756,798,986 | 8,756,794,560 | engine; Lean below 58 of the 304 first moves, see below |

**From which depth the two tables can differ, and why.** A table has its first effect when a
piece other than an Emperor captures, since the Emperor never promotes and conversion (5.6) is
the same under both tables. The piece then stands on the board as another kind. That changes

1. the moves of this piece, from its side's next turn on, and
2. the moves of the opponent's Emperor, at once, because a different kind protects different
   squares (5.5). The rest of the opponent's move list does not depend on what kind an enemy
   piece is, except through conversion (5.6), and the kinds that conversion looks at are the
   same under both tables.

In the initial position no piece other than the Emperor can reach an enemy piece with its first
move. So the first capture by another piece is at ply 2 at the earliest, by Gote, and what Gote
can capture then is only Sente's Emperor, if it has moved to a square in reach of a Gote piece:
Sente's other pieces are still out of reach. With Sente's Emperor gone, effect 2 has nothing
to act on at ply 3. Effect 1 shows at ply 4, when the Gote piece moves again. **So depths 1
to 3 are equal under both tables whatever the piece data says in detail, and depth 4 is the
first that can differ.**

It does differ. After ply 1 Gote has 279 moves in all that capture Sente's Emperor: 243 by
Gote's own Emperor, 11 by pieces that promote under both tables, and 25 by pieces that promote
under the default table only (a Pawn that becomes a Gold general, for example: `13y10h`, then
`10g10h+` by default and `10g10h` under the option). Only these 25 give different counts, and
they lie below 25 different first moves of the Emperor to rank h or i:

| first moves | difference below each (default − enwiki) |
| --- | --- |
| `13y2h` … `13y6h`, `13y10h` … `13y16h`, `13y20h` … `13y24h` (17 moves) | 180 |
| `13y7h`, `13y9h`, `13y17h`, `13y19h` | 144 |
| `13y8i`, `13y18i` | 287 |
| `13y1h`, `13y25h` | 108 |
| sum | 17 × 180 + 4 × 144 + 2 × 287 + 2 × 108 = 4,426 = 8,756,798,986 − 8,756,794,560 |

Below the other 279 first moves the two tables give the same count. The difference is the
number of ply-3 moves of Sente times the moves the Gote piece gains by its promotion: a Gold
general has 6 moves where the Pawn has 1, and Sente has 36 moves there, which gives 5 × 36 = 180.

**Confirmation with Lean.** `scripts/check_perft4.py` takes the position after a first move,
lets Lean and the engine print perft 1 to 3 of it with the count below every move, compares
the two outputs byte for byte, and compares Lean's perft 3 with the line of this first move in
the engine's `divide 4`. I ran it under each table for 58 first moves: the 33 that are not
moves of the Emperor, and the 25 Emperor moves below which the tables differ.

| table | first moves checked with Lean | nodes below them | share of perft 4 | disagreements |
| --- | --- | --- | --- | --- |
| default | 58 of 304 | 1,680,161,287 | 19.19 % | 0 |
| enwiki | 58 of 304 | 1,680,156,861 | 19.19 % | 0 |

Below the 25 Emperor moves Lean gives the default count under the default table and the
smaller count under the option, so the difference of 4,426 is confirmed by Lean as a whole and
move by move. The 246 first moves that Lean did not count are all moves of the Emperor below
which the engine gives the same count under both tables. The full tables are in
`data/perft4_default.md` and `data/perft4_enwiki.md`.

Lean needs about 13 minutes of an idle core for one first move. The two runs together (116
Lean processes, 30 at a time on 16 cores) took 2 hours 16 minutes; the engine counts the same
subtree in about one second.

## 2. Speed

AMD Ryzen 9 9955HX (16 cores, 32 threads), g++ 15.2, `-O3 -march=native`, one thread, machine
otherwise idle. `tai-engine bench FILE`; "move lists per second" is how often the full list of
legal moves in the sense of 7.5 is produced, with canonical strings decided, per second. The
positions are those of the median games of the two `--avoid` variants (`data/bench_default.sfen`,
`data/bench_enwiki.sfen`).

| position | pieces | legal moves | move lists per second | legal moves per second | win-in-3 search |
| --- | --- | --- | --- | --- | --- |
| initial, default | 354 | 304 | 220,600 | 67.1 M | 0.018 ms |
| initial, enwiki | 354 | 304 | 221,800 | 67.4 M | 0.017 ms |
| default, after 100 plies | 354 | 321 | 216,200 | 69.4 M | 0.017 ms |
| default, after 300 | 349 | 358 | 213,900 | 76.6 M | 0.020 ms |
| default, after 600 | 338 | 211 | 455,000 | 96.0 M | 0.024 ms |
| default, after 1,000 | 309 | 217 | 483,300 | 104.9 M | 0.020 ms |
| default, after 1,500 | 271 | 358 | 410,200 | 146.8 M | 0.037 ms |
| default, after 2,000 | 247 | 445 | 362,100 | 161.1 M | 0.042 ms |
| default, after 2,500 | 206 | 389 | 421,400 | 163.9 M | 0.032 ms |
| default, after 3,000 | 173 | 427 | 395,000 | 168.7 M | 0.034 ms |
| enwiki, after 100 plies | 353 | 316 | 219,600 | 69.4 M | 0.017 ms |
| enwiki, after 300 | 350 | 186 | 491,700 | 91.5 M | 0.023 ms |
| enwiki, after 600 | 331 | 250 | 443,700 | 110.9 M | 0.029 ms |
| enwiki, after 1,000 | 301 | 369 | 396,900 | 146.5 M | 0.043 ms |
| enwiki, after 1,500 | 280 | 520 | 323,800 | 168.4 M | 0.058 ms |
| enwiki, after 2,000 | 254 | 505 | 338,100 | 170.8 M | 0.047 ms |
| enwiki, after 2,500 | 214 | 598 | 299,600 | 179.1 M | 0.061 ms |

A side that still has its Emperor has about 270 moves more than one that has lost it, which is
why the number of legal moves jumps between the rows.

| perft of the initial position | nodes | one thread | 32 threads |
| --- | --- | --- | --- |
| depth 3, either table | 28,481,873 | 0.427 s (66.7 M nodes/s) | |
| depth 4, default | 8,756,798,986 | 131 s | 7.7 s |
| depth 4, enwiki | 8,756,794,560 | | 7.8 s |

Self-play: 0.044 ms per ply on one thread of an idle machine, the mate checker included. In the
experiment, with all 32 threads of the 16 cores busy, a thread needed 0.098 to 0.116 ms per ply,
and the machine played 202 and 212 games per second without the flag (default, enwiki) and 96
and 98 with it.

The Lean executable needs about 0.04 s for the move list of one position and 13 minutes for
perft 3 of one position, so the engine is some 9,000 times faster on move lists.

### The promotion table: runtime setting against a table fixed at compile time

The table is a member of the rules object (`Rules`, obtained with `rulesFor(PromotionTable)`).
A position holds a pointer to the rules it was created with, and move generation reads from them
what a piece becomes when it captures. There is no global variable: the unit test "both tables
in one process" plays games and counts perft under both tables in threads at the same time.

For the measurement, `-DTAI_FIXED_TABLE` builds a variant in which `Position::rules()` is an
inline function that returns one object at a fixed address holding the default table, so the
compiler sees a constant where the normal build follows a pointer. Both builds were run seven
times in turn on one thread of the idle machine:

| | runtime setting | default table fixed at compile time |
| --- | --- | --- |
| perft 3 of the initial position, best of 7 | 0.4271 s | 0.4284 s |
| perft 3, median of 7 | 0.4292 s | 0.4312 s |
| move lists per second, initial position and 12 midgame positions, median over the runs | 183,000 to 395,000 | the same within 1 % (ratio of the times 0.994) |

The runtime setting is not slower: the differences are below the noise of the measurement (one
run of the fixed build was 20 % slower on every position, and one run of the normal build 7 %
slower in perft, for reasons outside the program). The code is not more complicated either: the
table is one array in an object that is passed anyway. **I kept the runtime setting and made no
template parameter.** The option `TAI_FIXED_TABLE` stays in the build so that the measurement can
be repeated; such a binary cannot play under the option.

## 3. The 3-ply mate checker

Definitions, as in the brief. **Win in 1**: a legal move that captures all of the opponent's
remaining royals. **Win in 3**: a legal move `m` that is not a win in 1, such that the opponent
has no legal reply, or every legal reply is followed by a win in 1 for us; a reply that captures
all of our royals refutes `m`. The search does not look at repetition or at the move limit.
`findWinIn1` and `findWinIn3` return the first such move in the order of the move list, which
is the ASCII order of the move strings, as in `golden/`.

How it works:

- **Win in 1** does not build move lists. With one royal left it asks whether a piece of the
  other side has a move that captures on that square (the reverse attack test) or whether the
  Emperor may capture there under 5.5. With two or three royals only a lion move or a line
  multi-step move can take them together, and only pieces near the royals are looked at. More
  than three royals cannot be taken by one move, since no move captures more than three pieces.
- **Win in 3** makes each of our moves and looks for a reply that refutes it. First the reply
  that refuted the previous move is tried, then whether the opponent can simply capture all our
  royals, then the replies piece by piece, without building the opponent's whole move list. A
  refutation is usually found early, which is why the search costs about as much as 4 to 18
  move lists (0.017 to 0.061 ms, section 2).

Checks:

- **Hand-made positions** (unit test "mate checker", under both tables): an Emperor captures an
  unprotected Emperor; a protected royal that the enemy Emperor may not capture, and the same
  with the protector attacked; two royals captured in one move by a lion move, and no win when
  the second royal is out of reach; three royals captured in one move by a line multi-step move,
  two with a jump over the square between, two by a piece with `&2`; a win in 3 by three Rooks
  against a lone Crown prince; the same position with a Gote Lance that captures our only royal,
  and with a Gote Lion that captures our two royals in one move, where the win is refuted; the
  Lion placed so that it reaches only one of the two royals, where the win stands; a win in 3
  because the opponent has no legal reply; a win in 3 that ends with the capture of two royals.
- **Against brute force.** `findWinIn3Slow` applies the definition with full move lists and
  none of the shortcuts. The unit tests compare the two on 1,600 small random placements per
  table, including every further win in 3 of a position, not only the first. `tai-engine mate
  FILE --slow` does the same for a file of positions:

  | positions | table | number | with a win in 1 | with a win in 3 | different from brute force |
  | --- | --- | --- | --- | --- | --- |
  | 1 to 16 pieces on 7 × 7 squares, one piece in ten an Emperor | default | 200,000 | 107,066 | 3,799 | 0 |
  | | enwiki | 200,000 | 108,419 | 4,609 | 0 |
  | 1 to 30 pieces on 9 × 9 squares, no Emperor | default | 100,000 | 52,318 | 1,996 | 0 |
  | | enwiki | 100,000 | 52,199 | 2,639 | 0 |
  | 1 to 8 pieces on 5 × 5 squares, three pieces in ten an Emperor | default | 100,000 | 60,004 | 2,139 | 0 |
  | | enwiki | 100,000 | 60,802 | 2,452 | 0 |
  | every 7th position of 300 games of the player with `--avoid` | default | 142,931 | 32 | 36 | 0 |
  | | enwiki | 120,763 | 53 | 47 | 0 |
  | every 5th position of 300 games of the player without the flag | default | 98,649 | 62 | 3 | 0 |
  | | enwiki | 87,039 | 58 | 2 | 0 |
  | every 5th position of 100 games of random moves that prefer captures | default | 21,717 | 328 | 31 | 0 |
  | | enwiki | 17,106 | 487 | 25 | 0 |
  | all | both | 1,288,205 | 441,828 | 17,778 | 0 |

  The random placements draw the kinds from all kinds of the table in force, promoted forms
  included, so they hold many positions that no game reaches. Most of the wins come from them:
  in a game a win is on the board only in its last positions.

## 4. The random player

`chooseMove` in `src/player.cpp`:

1. If there is a win in 1, play the first one of the move list.
2. Otherwise, if there is a win in 3, play the first one of the move list whose first move does
   not bring the position to its fourth occurrence.
3. Otherwise play a legal move drawn uniformly from the moves in the sense of 7.5. With
   `--avoid` (off by default): uniformly from the moves after which the opponent has no win in 1,
   and from all moves if there is no such move.

With `--avoid` the player draws a move, tests it, and draws again from the rest if the opponent
could then capture all royals. That is a uniform draw over the safe moves and does not need the
test for every move.

**A game is a function of its seed, the promotion table, the limit and the flags.** Each game
has its own generator (xoshiro256\*\*), seeded with `splitmix64(S * 0x9E3779B97F4A7C15 + k)` for
game `k` of a run with seed `S`. Threads take game numbers from a counter and write their
results by game number. Checked: 96 games of each of the four variants played with 1, 7 and 32
threads give the same CSV files apart from the column of the time; `replay SEED` gives the game
of the CSV again (used for all records and positions of section 5, and each replay had the
length the CSV gives).

The limit only stops a game. A game with a lower limit is the beginning of the same game with a
higher one, so what a limit would have done can be read from the run with the limit of 1,000,000.

Unit tests (group "random player"): the three steps in positions made for each; with the flag a
Crown prince never steps into the file of a Rook, in 400 draws, while without it it does; when
every move loses the royal the flag falls back to all moves; a record replays through the game
rules to the same end; the fourth-occurrence test of step 2.

## 5. The game-length experiment

Four variants from the initial position: each table, without and with `--avoid`.
`scripts/run_experiment.sh`, seed 20261228, 32 threads, move limit 1,000,000.

**Pilot.** 4,000 games per variant with a limit of 200,000:

| | games per second | median | 99th percentile | longest |
| --- | --- | --- | --- | --- |
| default | 235 | 1,500 | 3,594 | 5,260 |
| default, `--avoid` | 103 | 3,225 | 5,826 | 31,313 |
| enwiki | 229 | 1,353 | 3,063 | 4,391 |
| enwiki, `--avoid` | 104 | 2,708 | 5,050 | 60,709 |

From these speeds: 800,000 games per variant without the flag and 360,000 with it, for about an
hour each. The three pilot games that were longest ended as draws by repetition with one royal
on each side, so I set the limit of the main run to 1,000,000, far above them. The runs took
3,956 s, 3,757 s, 3,775 s and 3,682 s.

### Results

`data/summary.md` has the full output of the analysis (`scripts/analyze_games.py`); percentiles
are nearest-rank.

| | default | default, `--avoid` | enwiki | enwiki, `--avoid` |
| --- | --- | --- | --- | --- |
| games | 800,000 | 360,000 | 800,000 | 360,000 |
| plies in all | 1,290,379,467 | 1,172,353,785 | 1,158,332,382 | 1,011,713,580 |
| **length in plies: mean** | 1,613.0 | 3,256.5 | 1,447.9 | 2,810.3 |
| **median** | 1,520 | 3,244 | 1,376 | 2,757 |
| 10th percentile | 774 | 1,870 | 733 | 1,724 |
| 90th percentile | 2,577 | 4,561 | 2,256 | 3,904 |
| **99th percentile** | 3,611 | 5,937 | 3,127 | 5,208 |
| 99.9th percentile | 4,490 | 7,938 | 3,904 | 7,308 |
| **maximum** | 7,200 | 378,013 | 5,906 | 320,563 |
| maximum of the games that ended by capture | 7,200 | 111,754 | 5,906 | 41,307 |
| **end: all royals captured** | 800,000 | 359,824 | 800,000 | 359,911 |
| fourfold repetition, draw | 0 | 176 (0.049 %) | 0 | 89 (0.025 %) |
| repetition with perpetual check (loss, or mutual) | 0 | 0 | 0 | 0 |
| no legal move | 0 | 0 | 0 | 0 |
| move limit reached | 0 | 0 | 0 | 0 |
| **won by Sente** | 399,797 (49.97 %) | 179,892 (49.97 %) | 399,904 (49.99 %) | 180,353 (50.10 %) |
| won by Gote | 400,203 (50.03 %) | 179,932 (49.98 %) | 400,096 (50.01 %) | 179,558 (49.88 %) |
| **win in 1 played** | 800,000 | 359,824 | 800,000 | 359,911 |
| **win in 3 played** | 48,279 (6.0 % of the games) | 359,824 (every game that was decided) | 39,307 (4.9 %) | 359,911 (every game that was decided) |
| **mean legal moves per position** | 383 | 412 | 393 | 440 |
| capturing moves per game | 87.8 | 194.2 | 80.8 | 179.2 |
| pieces left at the end, of 354: mean | 264.5 | 156.9 | 271.8 | 172.2 |
| median | 270 | 150 | 277 | 171 |
| 10th percentile | 206 | 84 | 220 | 103 |
| fewest | 14 | 2 | 43 | 1 |

What the table says:

- **Without the flag every one of 1.6 million games ended by capture**, and none was longer than
  7,200 plies. A game ends when a royal is left where it can be taken, after about 85 captures,
  with three quarters of the pieces still on the board.
- **The flag doubles the length** (median 1,520 to 3,244 and 1,376 to 2,757). A player that
  does not leave its last royal to be taken loses only to a win in 3: in every decided game of
  the two flag variants the checker found a win in 3 and then played the win in 1. Such a game
  ends after about 190 captures, with fewer than half of the pieces left.
- **Neither side has an advantage**: Sente wins between 49.97 % and 50.10 % of the games. With
  800,000 games one standard deviation of this share is 0.06 %, with 360,000 it is 0.08 %.
- **No game ended by perpetual check or for want of a legal move**, and no win in 3 was of the
  kind "the opponent has no legal reply".
- Every win in 3 that was played was followed by the win in 1 two plies later: no game with a
  win in 3 ended otherwise (see reading E2).

### Histograms

Share of the games by length. `data/summary.md` has finer histograms with the numbers of games.

| plies | default | default, `--avoid` | enwiki | enwiki, `--avoid` |
| --- | --- | --- | --- | --- |
| 0 – 499 | 2.43 % | 0.17 % | 2.71 % | 0.03 % |
| 500 – 999 | 17.92 % | 1.41 % | 21.80 % | 1.10 % |
| 1,000 – 1,499 | 28.53 % | 3.66 % | 33.47 % | 4.72 % |
| 1,500 – 1,999 | 24.39 % | 6.94 % | 24.57 % | 11.60 % |
| 2,000 – 2,499 | 15.16 % | 11.71 % | 11.90 % | 20.19 % |
| 2,500 – 2,999 | 7.39 % | 16.77 % | 4.11 % | 23.81 % |
| 3,000 – 3,499 | 2.88 % | 19.29 % | 1.11 % | 19.13 % |
| 3,500 – 3,999 | 0.94 % | 17.24 % | 0.27 % | 10.94 % |
| 4,000 – 4,499 | 0.28 % | 11.78 % | 0.06 % | 5.07 % |
| 4,500 – 4,999 | 0.07 % | 6.21 % | 0.01 % | 2.01 % |
| 5,000 – 5,499 | 0.02 % | 2.79 % | 0.00 % | 0.75 % |
| 5,500 – 5,999 | 0.01 % | 1.13 % | 0.00 % | 0.31 % |
| 6,000 – 6,499 | 0.00 % | 0.49 % | 0 | 0.14 % |
| 6,500 – 6,999 | 0.00 % | 0.20 % | 0 | 0.07 % |
| 7,000 – 7,499 | 0.00 % | 0.09 % | 0 | 0.04 % |
| 7,500 – 7,999 | 0 | 0.04 % | 0 | 0.02 % |
| 8,000 – 9,999 | 0 | 0.04 % | 0 | 0.03 % |
| 10,000 and more | 0 | 0.06 % | 0 | 0.03 % |

The shortest games: 72 plies (default), 67 (enwiki), 114 (default with the flag), 231 (enwiki
with the flag). No game is over in a few plies as in Taikyoku shogi: a side has two royals, and
the Crown prince starts behind five ranks of its own pieces. 22 of the 800,000 default games
and 15 of the 800,000 enwiki games took 100 plies or fewer.

### The tail

| games longer than | default | enwiki | default, `--avoid`: decided / not decided | enwiki, `--avoid`: decided / not decided |
| --- | --- | --- | --- | --- |
| 4,000 plies | 2,987 (0.37 %) | 592 (0.07 %) | 81,832 (22.7 %) / 176 | 30,389 (8.4 %) / 89 |
| 5,000 | 208 (0.026 %) | 39 (0.005 %) | 17,150 (4.8 %) / 176 | 4,924 (1.4 %) / 89 |
| 6,000 | 18 (0.002 %) | 0 | 3,075 (0.85 %) / 176 | 1,114 (0.31 %) / 89 |
| 7,000 | 1 | 0 | 614 (0.17 %) / 176 | 368 (0.10 %) / 89 |
| 8,000 | 0 | 0 | 166 (0.046 %) / 176 | 128 (0.036 %) / 89 |
| 10,000 | 0 | 0 | 25 (0.007 %) / 176 | 32 (0.009 %) / 89 |
| 12,000 | 0 | 0 | 16 (0.004 %) / 174 | 22 (0.006 %) / 89 |
| 15,000 | 0 | 0 | 8 (0.002 %) / 168 | 11 (0.003 %) / 86 |
| 20,000 | 0 | 0 | 6 / 151 | 3 / 77 |
| 30,000 | 0 | 0 | 3 / 89 | 1 / 51 |
| 50,000 | 0 | 0 | 1 / 8 | 0 / 8 |
| 99.9th / 99.99th percentile of the decided games | 4,490 / 5,425 | 3,904 / 4,722 | 7,375 / 9,586 | 7,025 / 9,629 |

"Decided" is ended by capture of all royals. The games that were not decided are all draws by
fourfold repetition without perpetual check: 176 and 89 games, 10,802 to 378,013 plies long
(median 30,070) under the default table and 13,933 to 320,563 (median 32,514) under the option.
They are one kind of game. Play goes on until almost nothing is left, and then neither side can
win, because with the flag a royal does not step next to the other one. What was on the board
at the end:

| pieces at the end of the game | default, `--avoid` | enwiki, `--avoid` |
| --- | --- | --- |
| one royal each and nothing else | 155 | 79 |
| royals on both sides and 1 to 6 other pieces | 21 | 10 |

The lone royals are Crown princes and Drunk elephants that were promoted to Crown prince, in
every combination; an Emperor is never one of the two, since a lone Emperor captures an
unprotected royal wherever it stands. The three longest games are endings with an Emperor
against a protected royal: Emperor and Silver rabbit against Crown prince and Reclining dragon
(378,013 plies), Emperor against Crown prince and Neighboring king (320,563), and one with an
Emperor on each side and eight pieces in all (223,593). The final positions of all these games
are in `data/finals_default_avoid.tsv` and `data/finals_enwiki_avoid.tsv`.

**What is on the board when a game passes a given ply.** No game reached the limit of
1,000,000, so instead I looked at the positions after 3,000 to 50,000 plies of the long games
(`scripts/limit_positions.py`, full table in `data/summary.md`). For the flag variants:

| after | default, `--avoid`: games still running | pieces on the board: median (fewest – most) | later decided / later a draw | enwiki, `--avoid`: games still running | pieces: median (fewest – most) | later decided / later a draw |
| --- | --- | --- | --- | --- | --- | --- |
| 4,000 plies | 82,008 | 120 (61 – 219) | | 30,478 | 110 (56 – 213) | |
| 5,000 | 17,326 | 80 (29 – 153) | | 5,013 | 69 (18 – 160) | |
| 6,000 | 3,251 | 46 (12 – 151) | | 1,203 | 41 (10 – 110) | 1,114 / 89 |
| 8,000 | 342 | 13 (3 – 50) | 166 / 176 | 217 | 16 (2 – 44) | 128 / 89 |
| 10,000 | 201 | 7 (2 – 19) | 25 / 176 | 121 | 9 (2 – 26) | 32 / 89 |
| 15,000 | 176 | 4 (2 – 16) | 8 / 168 | 97 | 4 (2 – 20) | 11 / 86 |
| 20,000 | 157 | 3 (2 – 14) | 6 / 151 | 80 | 3 (2 – 18) | 3 / 77 |
| 30,000 | 92 | 2 (2 – 9) | 3 / 89 | 52 | 2 (2 – 14) | 1 / 51 |
| 50,000 | 9 | 2 (2 – 4) | 1 / 8 | 8 | 2 (2 – 8) | 0 / 8 |

(For 4,000 and 5,000 plies, and for 6,000 under the default table, 2,000 of the games still
running were looked at, taken at equal steps through the game numbers.) Without the flag a game
that is still running after 5,000 plies has a median of 102 pieces (default, 208 games) and 128
(enwiki, 39 games), and all of them were decided later.

So a random game runs out of pieces between 6,000 and 10,000 plies. Of the games that pass
10,000 plies, seven in eight under the default table and three in four under the option are the
draws just described, and the rest are endings with a handful of pieces that random moves take
thousands of plies to finish.

### The two promotion tables compared

| | default | enwiki | default, `--avoid` | enwiki, `--avoid` |
| --- | --- | --- | --- | --- |
| length: mean | 1,613.0 | 1,447.9 (−10.2 %) | 3,256.5 | 2,810.3 (−13.7 %) |
| median | 1,520 | 1,376 (−9.5 %) | 3,244 | 2,757 (−15.0 %) |
| 99th percentile | 3,611 | 3,127 (−13.4 %) | 5,937 | 5,208 (−12.3 %) |
| capturing moves per game | 87.8 | 80.8 | 194.2 | 179.2 |
| capturing moves per 1,000 plies | 54.4 | 55.8 | 59.6 | 63.8 |
| moves with `+` (promotion or conversion) per game | 41.2 | 13.1 | 86.7 | 26.4 |
| share of the capturing moves that have a `+` | 46.9 % | 16.2 % | 44.7 % | 14.7 % |
| mean legal moves per position | 383 | 393 | 412 | 440 |
| pieces left at the end: mean | 264.5 | 271.8 | 156.9 | 172.2 |
| of them promoted (`+XX`): mean | 19.3 | 6.6 | 26.9 | 8.7 |
| promoted pieces, share of the pieces left | 7.3 % | 2.4 % | 17.1 % | 5.1 % |
| mobility per piece left, royals aside | 26.4 | 28.6 | 22.0 | 26.2 |
| draws by repetition | 0 | 0 | 0.049 % | 0.025 % |

"Mobility" of a piece is the number of squares it reaches from `13m` on an empty board; the
table gives the mean over the pieces left at the end, royals aside.

What kinds the promoted pieces are, from the final positions of the first 4,000 games of every
variant (`scripts/final_material.py`; the full table is at the end of `data/summary.md`):

| pieces left at the end, mean per game | default | enwiki | default, `--avoid` | enwiki, `--avoid` |
| --- | --- | --- | --- | --- |
| promoted pieces | 19.0 | 6.6 | 26.8 | 8.7 |
| of them Gold generals | 12.7 | 2.5 | 19.1 | 4.0 |
| Gold generals, share of the promoted pieces | 66 % | 39 % | 71 % | 46 % |
| Gold generals of the initial position (4 at the start) | 3.8 | 3.9 | 2.7 | 3.1 |
| Gold generals of both origins, share of all pieces left | 6.2 % | 2.4 % | 13.9 % | 4.1 % |

Under the default table two thirds of the promoted pieces on the board at the end are Gold
generals. The promotions that make a piece stronger are the same few under both tables and
leave about the same number of pieces: Furious fiend 0.7 and 0.6 per game, Great elephant 0.5
and 0.5, Free dream-eater 0.5 and 0.5, Free king 0.4 and 0.4 without the flag.

What the option does:

1. **Games are shorter**, by 10 % without the flag and by 14 % with it, over the whole
   distribution and not only in the tail.
2. **The reason is the strength of the pieces, not the number of captures.** Under the default
   table 47 % of the captures change the capturing piece, and most of the kinds that promote
   there become a Gold general (49 of 88; 14 of 36 under the option), a piece that reaches 6
   squares. Under the option 16 % of the captures change the piece. So under the default table
   the pieces that are active early, the ones that capture, are the ones that are made weak;
   the armies lose strength faster than they lose pieces. Per piece left the mobility is 8 %
   higher under the option without the flag and 19 % higher with it, a side has more legal
   moves (393 against 383, 440 against 412), captures come a little faster per ply (55.8
   against 54.4 per 1,000 plies, 63.8 against 59.6), and the capture of the last royal comes
   after fewer of them (80.8 against 87.8, 179.2 against 194.2).
3. **More material is left at the end**: 7 pieces more without the flag (272 against 265), 15
   more with it (172 against 157), and it is stronger material. Only 2.4 % and 5.1 % of the
   pieces left are promoted ones, against 7.3 % and 17.1 %.
4. **Fewer dead draws**: with the flag, 0.025 % of the games against 0.049 %. Stronger pieces
   finish more endings before only the royals are left.
5. What does not change: the balance between Sente and Gote, the kinds of end, and the shape
   of the tail. The same move limit fits both tables (section 6).

### A side run: no mate checker

Not asked for, and small: 4,000 games per table with uniformly random moves and no mate checker
(`--no-mate`; `data/summary_nomate.md`). It shows what the mate checker does to the length.

| | default, plain random moves | enwiki, plain random moves |
| --- | --- | --- |
| mean / median | 3,619.6 / 3,539 | 3,231.8 / 3,077 |
| 10th / 90th / 99th percentile | 1,751 / 5,567 / 7,596 | 1,556 / 5,110 / 7,287 |
| maximum | 10,766 | 11,518 |
| end | all 4,000 by capture of all royals | all 4,000 by capture of all royals |
| pieces left at the end, median | 128 | 146 |
| longer than 10,000 plies | 3 games | 2 games |

Without the checker a game is as long as a game with the checker and the flag: a royal that can
be taken is usually not taken by a random move, and a player that never leaves it to be taken
gets the same reprieve. The option shortens these games by 11 % as well.

### Move records

`data/records/`, in the format that `tai-engine game` and the Lean `tai game` read (the starting
SFEN, then one move per line). `index.txt` lists them with their seeds.

| file | game | plies | end |
| --- | --- | --- | --- |
| `default_plain_shortest.txt` | 65821 | 72 | all royals captured |
| `default_plain_median.txt` | 70963 | 1,520 | all royals captured |
| `default_plain_longest.txt` | 460854 | 7,200 | all royals captured |
| `default_avoid_shortest.txt` | 137883 | 114 | all royals captured |
| `default_avoid_median.txt` | 162502 | 3,244 | all royals captured |
| `default_avoid_longest.txt` | 333891 | 378,013 | fourfold repetition, draw |
| `default_avoid_longest-by-capture.txt` | 61169 | 111,754 | all royals captured |
| `enwiki_plain_shortest.txt` | 103243 | 67 | all royals captured |
| `enwiki_plain_median.txt` | 136118 | 1,376 | all royals captured |
| `enwiki_plain_longest.txt` | 70950 | 5,906 | all royals captured |
| `enwiki_avoid_shortest.txt` | 346669 | 231 | all royals captured |
| `enwiki_avoid_median.txt` | 175106 | 2,757 | all royals captured |
| `enwiki_avoid_longest.txt` | 217249 | 320,563 | fourfold repetition, draw |
| `enwiki_avoid_longest-by-capture.txt` | 80509 | 41,307 | all royals captured |

Each record was made by replaying the seed of the CSV with the current binary, and has the
length the CSV gives. Lean replays the ten records of up to 7,200 plies to the same states and
final positions as the engine. Lean also replays two repetition draws of the pilot, of 31,313
and 55,318 plies, to the same output (section 1). The four records of more than 40,000 plies
were not given to Lean: it needs hours for one such game.

## 6. Suggested move limit

**10,000 plies, the same for both tables.**

1. **It cuts no game of the specified player.** Without the flag the longest of 1,600,000 games
   has 7,200 plies.
2. **With the flag it cuts almost no game that would be decided.** 25 of 360,000 games under
   the default table and 32 of 360,000 under the option are decided after ply 10,000 (0.007 %
   and 0.009 %). The 99.99th percentile of the decided games is 9,586 and 9,629.
3. **What it does cut is the dead tail.** With the flag 176 and 89 games are draws by repetition
   that the rules end only after 10,802 to 378,013 plies. Every one of them is cut by a limit of
   10,000 and is a draw either way. After 10,000 plies the games still running have a median of
   7 and 9 pieces.
4. **A random game has run out of pieces by then.** At about 60 captures per 1,000 plies most
   of the 354 pieces are gone after 6,000 plies: the games still running have a median of 46
   and 41 pieces then, 13 and 16 after 8,000 plies. I see no reason why stronger play should
   capture more slowly than random play.
5. **It costs little either way.** With the flag, the plies after ply 10,000 are 0.37 %
   (default) and 0.26 % (enwiki) of all plies of the run, although single games go on for up to
   378,013 plies.
6. **One value fits both tables.** The option shifts the whole distribution down by 10 to 15 %,
   and the tails beyond 8,000 plies are alike: 166 and 128 decided games in 360,000 beyond
   8,000, 25 and 32 beyond 10,000.

The alternatives:

| limit | games cut, without the flag (default / enwiki, of 800,000) | decided games cut, with the flag (default / enwiki, of 360,000) | when to prefer it |
| --- | --- | --- | --- |
| 6,000 | 18 / 0 | 3,075 (0.85 %) / 1,114 (0.31 %) | not recommended: it cuts games that are still being played, with a median of 46 and 41 pieces |
| 8,000 | 0 / 0 | 166 (0.046 %) / 128 (0.036 %) | if the cost per ply is high and a few cut games in 10,000 are acceptable |
| **10,000** | 0 / 0 | 25 (0.007 %) / 32 (0.009 %) | |
| 20,000 | 0 / 0 | 6 / 3 | if no decided game should be lost; it costs 0.16 % more plies with the flag under the default table, 0.10 % under the option |

What these numbers do not tell: how long games between trained players are. Here the limit is
3.1 and 3.6 times the median of the flag variants and 1.7 and 1.9 times their 99th percentile,
which is less room than in Taikyoku shogi, where the same 10,000 plies were 9.5 times the
median. The one step towards more careful play that I measured, the flag, doubled the length,
because it is the royals' carelessness that ends a random game early. I expect trained play to
be longer in plies than the games without the flag and shorter in material than the games with
it, but that is a guess. I would log the share of games that reach the limit during training
and look at the limit again if it goes above about 1 %.

A point outside the specification, for training only: a game with one royal on each side and
nothing else is the typical dead draw (155 of 176 and 79 of 89 draws). It could be ended at
once as a draw. At a limit of 10,000 that saves little, since most of these games reach bare
royals only after ply 10,000 (after 10,000 plies 6 games of the default table and 1 of the
option had only royals left). I did not build it.

## 7. Readings and ambiguities

None of these changes anything that `golden/` or the comparison with Lean checks: both programs
agree on every rule of the specification. Each point is what the engine does where the brief or
the specification leaves room; the alternative is given.

- **E1. A win in 3 that would repeat (brief, random player).** "It does not play a win in 3
  whose first move brings the position to its fourth occurrence." The brief does not say what
  it plays instead. The engine takes the next win in 3 of the move list whose first move does
  not do that, and goes to step 3 if there is none. Alternative: go to step 3 at once.
- **E2. Repetition later in a win in 3 (brief, mate checker).** The search ignores repetition,
  and the player tests only the first move. The reply of the opponent could bring the position
  to its fourth occurrence, and the game would end there before the capture. The engine does
  not test this. It did not happen in the experiment: all 807,321 games in which a win in 3 was
  played ended by capture two plies later.
- **E3. The flag and the mate checker (brief).** `--avoid` governs step 3 only. A win in 1 or
  in 3 is played with or without the flag. A win in 3 is safe in the sense of the flag by its
  definition (a reply that captures all our royals refutes it).
- **E4. A win in 3 without a reply (brief; specification section 6).** A move after which the
  opponent has no legal move is counted as a win in 3, as the brief defines it, although the
  game then ends after one ply: by section 6 the side to move without a legal move loses. Such
  a game is recorded with the end reason `no_legal_move`. There was none in the experiment.
- **E5. The move limit (specification section 6, W12).** The limit counts the plies of the game
  played, not the move number of an SFEN. It is tested after the other end conditions, so a
  game that ends by a rule on the very ply of the limit is recorded with that rule. A game
  stopped by the limit is recorded with end reason `move_limit` and winner `none`, and counts as
  a draw for training (`trainingValue`), as the brief says. The command `game`, which replays a
  given record and is compared with Lean, has no limit unless `--limit` is given; with it both
  programs report a draw by `move_limit`.
- **E6. The default limit of the engine.** `kDefaultMoveLimit` in `src/tools.h` is 10,000, my
  suggestion of section 6, until you decide the value. The experiment did not use it.
- **E7. "The first of the move list" (brief).** The move list is in the order of `golden/`:
  ASCII order of the canonical move strings, so `10r…` comes before `9r…`. Among several wins
  the player takes the first in this order. Alternative: a random one; the length of a game
  would change by at most the two plies of a win in 3.
- **E8. Check, for the perpetual-check rule (specification section 6).** As in the Lean model: a
  side is in check when one move of the opponent could capture all of its royals. With two
  royals on the board that is rare, since only a lion move or a line multi-step move takes two
  pieces. No game of the experiment ended by perpetual check.

From the report on v0.3 (`../docs/REPORT-v0.3.md`), for completeness: W17 (the sentence of 7.5 on pieces
that cannot promote is wider than 5.6; the engine, like the model, never converts a royal), and
the remarks R1 to R3. R3 matters for the engine in one way: under the option 17 of the 26
promoted-only kinds never occur, the Free bear among them, so there is no flying slide (5.4)
under the option. The reader refuses `+BB` there.

Not done: nothing of the brief was left out. Perft 4 is confirmed by Lean below a part of the
first moves only (section 1).

## 8. Notes

- **Data.** `engine/data/` holds the summaries (`summary.md`, `summary_nomate.md`), the final
  positions of the games that did not end by capture (`finals_*.tsv`), the move records
  (`records/`), the positions of the speed table and the log of the run. The CSV files with one
  line per game are in the same directory on this machine (`games_<table>_<plain|avoid>.csv`,
  284 MB in all, and the two of the side run) but are not committed (`.gitignore`), as in the
  Taikyoku repository. `engine/scripts/run_experiment.sh` writes them again: the same seed
  gives the same games, whatever the number of threads. Compressed with `xz` they are 65 MB;
  say so if you want them in the repository.
- **The binary of the experiment** was built from commit `828e5e6`. The later commits changed
  only commands that print (`replay --at`) and the scripts. The records and positions of
  section 5 were made with the current binary, and every replay had the length of its CSV line.
- **Piece tables** are generated by `scripts/gen_tables.py` from the JSON and the starting
  position; the test `tables_up_to_date` fails if `src/piece_data.inc` differs from what the
  script gives.
- **CMake and `build.sh`** build the same sources with the same flags. `ctest` was run with
  CMake 4.5.1.
- **Lean is slow on long games**: about 4 minutes for the five records of the default table
  (12,150 plies), and 6 and 19 minutes of processor time for the games of 31,313 and 55,318
  plies, because the model compares every position with all earlier ones of the game. The
  comparison of games is therefore smaller than the comparison of positions.
- **Commits** are by `jh85`, without trailers, and nothing was pushed.

## 9. What you must decide

1. **The move limit.** Suggested: 10,000 plies for both tables (section 6).
2. **W17** of `../docs/REPORT-v0.3.md`: the wording of the sentence in 7.5 ("A piece that cannot promote
   still converts"). Suggested: add "unless it is a royal". No behaviour depends on it.
3. **Readings E1 and E2**: whether the player should do something else when a win in 3 meets a
   repetition. Neither case decided a game in the experiment.
4. **Whether Lean should confirm the whole of perft 4.** `scripts/check_perft4.py --all` does
   it; it needs about 6 hours per table on this machine.
5. **Whether the CSV files should be committed** in compressed form (65 MB).
