# Tai Shogi engine core (C++)

A legal move generator, game-state tracking, a 3-ply mate checker, a random player and the
game-length experiment, for both promotion tables of the specification. C++20, standard library
only. Results and open points: [REPORT.md](REPORT.md).

The rules are those of `../tai_spec_en.md` v0.5 and `../tai_pieces.json` v0.5. The specification
and the data files are not changed by anything here. [REPORT.md](REPORT.md) is the report of
step 4, written on v0.3; what v0.4 changed (the move limit became a rule) is in
[`../docs/REPORT-v0.4.md`](../docs/REPORT-v0.4.md). v0.5 changes wording only.

**The move limit** of the rules is 10,000 plies (spec section 6). The engine reads it from
`move_limit_plies` of the JSON: `gen_tables.py` puts the number into `src/piece_data.inc`, and
`kMoveLimit` (`src/tai.h`) is defined from there; the number is written nowhere else in the sources. `selfplay` and
`replay` use it when no `--limit` is given. `game` replays a given record without a limit unless
`--limit N` or `--limit rule` is given, so that a record can be replayed whatever its length.

## Build

```sh
cmake -S engine -B engine/build -DCMAKE_BUILD_TYPE=Release
cmake --build engine/build -j
ctest --test-dir engine/build          # unit tests, golden/ under both tables, "tables are up to date"
```

Without CMake: `engine/build.sh` compiles the same sources with the same flags into `engine/build/`.

Tested with g++ 15.2 on Linux. The tests `golden_positions` and `golden_enwiki_positions` need `sh`
and `gzip`; the generator of the piece tables and the scripts need Python 3 (standard library only).

`-DTAI_FIXED_TABLE=ON` (or `EXTRA_FLAGS=-DTAI_FIXED_TABLE engine/build.sh engine/build-fixed`) builds
a variant with the default promotion table fixed at compile time. It exists only for the
measurement in REPORT.md section 2 and cannot play under the option.

## Piece tables

`src/piece_data.inc` is generated from `../tai_pieces.json` and `../tai_startpos.sfen`:

```sh
python3 engine/scripts/gen_tables.py            # write src/piece_data.inc
python3 engine/scripts/gen_tables.py --check    # fail if the file is not what the JSON gives
```

The file holds the 119 kinds with their moves, the 93 codes with what they promote to under each
table, and the initial position. Both promotion tables come from the JSON; nothing about a piece
is written by hand in the C++ sources. The generated file is kept in the source tree so that the
build does not need Python. `cmake --build engine/build --target tables` regenerates it.

## The promotion table

```
tai-engine [--promotion default|enwiki] COMMAND ...
```

`default` is the table of the specification (88 kinds promote), `enwiki` the English Wikipedia
table (36 kinds promote; spec section 4, "Option"). Without the option the table is `default`;
`--enwiki` is short for `--promotion enwiki`. Every command takes it. The table is not written in
an SFEN, so a position file must be read with the table it was written under.

In the code the table is part of the rules object a position is created with
(`rulesFor(PromotionTable)`, `Position(const Rules&)`). There is no global setting: one process,
and several threads at once, can use both tables.

The table decides which kinds promote and to what, which `+XX` a reader accepts (`+` on a kind
that does not promote under the table in force is an error), and what `+OR` is (a Bat by default,
a Wizard stork under the option). Conversion (5.6), the royals and all other rules are the same.

## Command line

```
tai-engine golden FILE              legal moves of every SFEN line (format: ../golden/README.md)
tai-engine strings FILE             every other valid move string with its canonical string
tai-engine game FILE                replay games: an SFEN line, one move per line, blank line between games
tai-engine perft FILE DEPTH [T]     perft of the first SFEN line, with the count below every first move; T threads
tai-engine count FILE DEPTH         perft at DEPTH of every SFEN line
tai-engine verify FILE|- [DEPTH [T]]
                                    compare a file of ../golden/ with the engine (perft lines up to DEPTH,
                                    default 3, counted on T threads)
tai-engine mate FILE [--slow]       win in 1 / win in 3 of every SFEN line (--slow: also by brute force)
tai-engine bench [FILE]             speed on the initial position and on FILE's positions ("name<TAB>SFEN" or SFEN)
tai-engine genpos [options]         SFENs sampled from games, or random placements
tai-engine selfplay [options]       the game-length experiment, CSV output
tai-engine replay GAME_SEED [--avoid] [--no-mate] [--limit L] [--at N,...]
                                    one game of the experiment with all its moves
```

`FILE` may be `-` for standard input. `--limit N` before the command is the move limit in plies;
`game` has no limit unless it is given.

`golden`, `strings`, `game`, `perft` and `count` print exactly what the Lean executable prints for
the same command (`.lake/build/bin/tai`, with `--enwiki` for the option and `--limit N` for a
limit), so the two can be compared with `cmp`.

Check against `golden/` (which file belongs to which table: `../golden/README.md`):

```sh
for f in special games sfen perft; do engine/build/tai-engine verify golden/$f.txt; done
gzip -dc golden/positions-games-*.txt.gz golden/positions-random-*.txt.gz | engine/build/tai-engine verify -
for f in special games sfen perft; do engine/build/tai-engine --promotion enwiki verify golden/$f-enwiki.txt; done
gzip -dc golden/positions-enwiki-*.txt.gz | engine/build/tai-engine --promotion enwiki verify -
engine/build/tai-engine verify golden/perft.txt 4                             # with depth 4: 8 s on 16 cores
engine/build/tai-engine --promotion enwiki verify golden/perft-enwiki.txt 4
```

Compare with Lean (after `lake build tai`):

```sh
engine/build/tai-engine genpos --games 60 --every 11 --max-plies 3000 --seed 201 > positions.sfen
python3 engine/scripts/compare_lean.py golden positions.sfen
python3 engine/scripts/compare_lean.py strings positions.sfen
python3 engine/scripts/compare_lean.py --promotion enwiki golden positions-enwiki.sfen
python3 engine/scripts/compare_lean.py [--promotion enwiki] [--limit N|rule] game games.txt
python3 engine/scripts/check_perft4.py [--promotion enwiki]    # perft 3 after 58 first moves; Lean needs 13 minutes of one idle core for each
python3 engine/scripts/check_perft4.py [--promotion enwiki] --all --save engine/data/perft4_lean --golden
                                                               # after all 304: the whole of perft 4
```

`check_perft4.py` prints a Markdown table; the runs over all 304 first moves (2026-12-29, no
disagreement under either table) are kept as `engine/data/perft4_default.md` and
`engine/data/perft4_enwiki.md`. `--save DIR` keeps Lean's
output for every first move, so that an interrupted run goes on where it stopped; `--golden`
writes the lines of depth 4 into `golden/perft.txt` or `golden/perft-enwiki.txt` when everything
agrees.

`genpos` options: `--games G`, `--every K` (every K-th position of a game), `--max-plies M`,
`--seed S`, `--mode random|capture|player|avoid|placement`. `random` plays uniformly random moves;
`capture` prefers a capturing move three times in ten; `player` and `avoid` use the random player
without and with its flag; `placement` writes random placements instead of positions from games
(`--pieces K`, `--area A` for the squares with file and rank index below A, `--emperor P` for the
share of Emperors in percent). The positions are those of the table given with `--promotion`.

## The random player and the experiment

The player (`chooseMove` in `src/player.cpp`):

1. If there is a win in 1, it plays the first one of the move list.
2. Otherwise, if there is a win in 3, it plays the first one of the move list whose first move
   does not bring the position to its fourth occurrence.
3. Otherwise it plays a legal move drawn uniformly from the moves in the sense of spec 7.5.
   With `--avoid`: uniformly from the moves after which the opponent has no win in 1, and from
   all moves if there is no such move.

A game is a function of its seed, the promotion table, the limit and the flags. The seed of game
number `k` of a run with seed `S` is `splitmix64(S * 0x9E3779B97F4A7C15 + k)`; it is the `seed`
column of the CSV, and `replay` takes it. The number of threads does not change the games.

```sh
engine/scripts/run_experiment.sh [GAMES_PLAIN] [GAMES_AVOID] [LIMIT] [SEED] [THREADS]
                                 # defaults: 800000 360000 1000000 20261228 all cores
engine/scripts/summarize_experiment.sh [LIMIT]
```

The first script plays the four variants (each table, without and with `--avoid`) and writes
`engine/data/games_<table>_<plain|avoid>.csv` and `finals_<table>_<plain|avoid>.tsv`. The second
writes `engine/data/summary.md` (`scripts/analyze_games.py`, `scripts/limit_positions.py`,
`scripts/final_material.py`) and `engine/data/records/`. `scripts/promotion_kinds.py NAME=CSV ...`
counts what the capturing pieces become (`engine/data/promotion_kinds.md` for the first 1,000
games of each variant, `engine/data/promotion_kinds_10000.md` for the first 10,000). The CSV files are not in the repository
(284 MB); the same seed gives the same games again, whatever the number of threads. With the
defaults a variant takes about an hour on 32 threads.

The side run without a mate checker (`engine/data/summary_nomate.md`):

```sh
for t in default enwiki; do
  engine/build/tai-engine --promotion $t selfplay --games 4000 --seed 20261228 --limit 1000000 --no-mate \
      --csv engine/data/games_${t}_nomate.csv --finals engine/data/finals_${t}_nomate.tsv
done
python3 engine/scripts/analyze_games.py default_nomate=engine/data/games_default_nomate.csv \
    enwiki_nomate=engine/data/games_enwiki_nomate.csv > engine/data/summary_nomate.md
```

`selfplay` options: `--games N`, `--first K` (number of the first game), `--seed S`, `--threads T`,
`--limit L` (move limit in plies; default: the limit of the rules, 10,000), `--avoid`,
`--no-mate` (plain random moves, no mate checker), `--csv FILE` (default: standard output),
`--finals FILE`.

### Formats

`games_*.csv`, one line per game, in the order of the game numbers:

| column | content |
| --- | --- |
| `game` | number of the game in the run, from `--first` |
| `seed` | the seed of the game (for `replay`) |
| `promotion` | `default` or `enwiki` |
| `avoid`, `no_mate` | the flags, `0` or `1` |
| `limit` | the move limit of the run |
| `plies` | length of the game |
| `end_reason` | `royals_captured`, `repetition_draw`, `mutual_perpetual_check_draw`, `perpetual_check_loss`, `no_legal_move`, `move_limit` |
| `winner` | `sente`, `gote`, `draw`, or `none` for a game stopped by the limit |
| `win_in_1`, `win_in_3` | moves the player chose as a win in 1 and as a win in 3 |
| `mean_legal_moves` | mean number of legal moves over the positions of the game |
| `captures`, `promotions` | moves played that captured; moves played with a `+` (promotion or conversion) |
| `pieces_sente`, `pieces_gote` | pieces on the board at the end |
| `promoted_sente`, `promoted_gote` | of them, pieces written `+XX` |
| `royals_sente`, `royals_gote` | of them, royals |
| `mobility_sente`, `mobility_gote` | sum over the pieces left, royals aside, of the number of squares the piece reaches from `13m` on an empty board |
| `seconds` | time of the game on its thread (the only column that is not a function of the seed) |

A game stopped by the move limit is recorded with end reason `move_limit` and winner `none`.
For training it is a draw: `trainingValue(record)` in `src/tools.h` returns +1, -1 or 0 for
Sente, and 0 for such a game. The records keep the two apart.

`finals_*.tsv`: for every game that did not end by capture of all royals, a line
`game<TAB>seed<TAB>end_reason<TAB>final SFEN`.

`records/*.txt` and the output of `replay`: the starting SFEN, then one move per line, which is
what `tai-engine game FILE` and the Lean `tai game FILE` read. `replay SEED --at N,M` prints only
the positions after `N` and `M` plies instead.

## Source files

| file | content |
| --- | --- |
| `src/tai.h` | the interface: pieces, rules object, position, moves, game, mate checker |
| `src/piece_data.inc` | generated piece tables |
| `src/tables.cpp` | move tables of the kinds for both sides, the two rules objects |
| `src/position.cpp` | position, make and unmake, SFEN reader and writer, move strings |
| `src/movegen_impl.h`, `src/movegen.cpp` | move generation, canonical moves (7.5), the Emperor (5.5), attacks and check, perft |
| `src/game.cpp` | end of the game in the order of section 6, exact repetition |
| `src/mate.cpp` | win in 1, win in 3, and the brute-force version for the tests |
| `src/player.cpp` | the random player, one game |
| `src/blocks.cpp` | the text of `golden`, `strings`, `game`, `perft`, `count`; `verify` |
| `src/selfplay.cpp`, `src/main.cpp` | the other commands, the command line |
| `tests/test_engine.cpp` | unit tests |
