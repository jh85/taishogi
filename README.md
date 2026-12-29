# Tai Shogi (泰将棋): specification, Lean model, golden data, C++ engine core

Tai shogi is one of the large historical shogi variants: a 25×25 board, 177 pieces a side,
93 kinds of piece in the initial position. There are no drops. A piece promotes when it
captures, and promotion is compulsory. This repository holds

- a **rules specification** with machine-readable piece data and the initial position,
- a **Lean 4 model** of the specification that checks it for contradictions and gaps,
- **golden test data** for move generators, printed by the Lean model and confirmed by an
  independent Python implementation (perft 4: by the Lean model and the C++ engine),
- a **C++ engine core**: legal move generator, game-state tracking, a 3-ply mate checker, a
  random player, and an experiment that measures game length.

It follows the form of [jh85/taikyokushogi2](https://github.com/jh85/taikyokushogi2), which does
the same for Taikyoku shogi.

## The rules are a reconstruction

No authoritative rule set of Tai shogi exists. It is an Edo-period game without a surviving
playing tradition, and the sources disagree on piece moves, on promotion and on the Emperor.
Every rule in [`tai_spec_en.md`](tai_spec_en.md) is therefore a choice. Section 1 of the
specification names the sources and the policy of adoption, section 8 lists the decisions and
the readings that were not adopted, and section 9 lists the open points and what each check
found. The specification is provisional (v0.5).

## Two promotion tables

The sources give two very different promotion tables, and the specification has both
(section 4):

- the **default** table, that of Shogitter's engine: 88 of the 93 kinds promote, 49 of them to
  a Gold general;
- the **English Wikipedia** table, an option: 36 kinds promote.

The table is a setting of the program. It is not written in an SFEN, so a position or a game
record belongs to the table it was made under.

| | default table | English Wikipedia table |
| --- | --- | --- |
| C++ engine | `tai-engine COMMAND ...` | `tai-engine --promotion enwiki COMMAND ...` |
| Lean program | `tai COMMAND ...` | `tai --enwiki COMMAND ...` |
| Python cross-check | `scripts/crosscheck.py` | `scripts/crosscheck.py --enwiki` |
| golden data | files without `enwiki` in the name | files with `enwiki` in the name |

## Where to start

1. [`tai_spec_en.md`](tai_spec_en.md): the rules. Sections 4 to 7 (promotion, special pieces,
   end of the game, SFEN and move notation) matter most for an implementation.
2. [`golden/README.md`](golden/README.md): the test data and its format.
3. [`engine/README.md`](engine/README.md): the C++ engine, its commands and formats.
4. The reports, listed below.

## Layout

| path | content |
| --- | --- |
| `tai_spec_en.md` | the specification |
| `tai_pieces.json` | piece data: codes, moves, both promotion tables, the special rules, the move limit. Read its `notes` first |
| `tai_startpos.sfen` | the initial position |
| `Tai.lean`, `Tai/`, `Main.lean` | the Lean 4 model: executable rules, theorems (`Proofs/`), checks of document and data (`Checks/`), generated data (`Generated/`), and the command-line program |
| `lakefile.toml`, `lean-toolchain`, `lake-manifest.json` | Lean project files (Lean 4.36.0, no dependencies) |
| `scripts/` | `gen_data.py` (JSON and specification to Lean data), `crosscheck.py` (the rules a second time, in Python, compared with Lean), `make_golden.py` (writes `golden/`), `compare_shogitter.py` (comparison with Shogitter's engine, which is not part of this repository) |
| `golden/` | test data for a move generator; format in [`golden/README.md`](golden/README.md) |
| `engine/` | the C++ engine core; see [`engine/README.md`](engine/README.md) |
| `engine/data/` | results of the experiment (`summary.md`), move records of a few games (`records/`), the tables of the perft 4 check |
| `REPORT*.md`, `engine/REPORT.md` | the reports, listed below |
| `tai_*_prompt*.md`, `tai_engine_followup.md`, `tai_v05_note.md` | the task descriptions that the work followed, kept for the record |

## Build and check

### Lean model

Needs [elan](https://github.com/leanprover/elan); the toolchain in `lean-toolchain` is
installed on first use.

```sh
lake build              # the model with all proofs and checks; a failed check is a build error
lake build tai          # the command-line program .lake/build/bin/tai
```

A clean build takes about three minutes. The program prints legal moves, alternative move
strings, game replays and perft counts in the format of `golden/`:

```sh
.lake/build/bin/tai golden FILE         # legal moves of every SFEN line
.lake/build/bin/tai strings FILE        # every other valid move string with its canonical string
.lake/build/bin/tai game FILE           # replay games
.lake/build/bin/tai perft tai_startpos.sfen 2    # 304 and 92675, with the count below every first move
```

The Lean program is a reference and is slow: depth 2 takes a few seconds, depth 3 about a quarter
of an hour. The engine counts depth 4 in 15 seconds on 16 cores.

Compare the Lean model with the independent Python implementation (Python 3, standard library):

```sh
python3 scripts/crosscheck.py             # after `lake build tai`
python3 scripts/crosscheck.py --enwiki
```

### C++ engine

C++20 and CMake, no other dependencies.

```sh
cmake -S engine -B engine/build -DCMAKE_BUILD_TYPE=Release
cmake --build engine/build -j
ctest --test-dir engine/build     # unit tests, the golden data under both tables, "tables are up to date"
```

Without CMake, `engine/build.sh` compiles the same sources into `engine/build/`.

Check the engine against `golden/` by hand, under each table:

```sh
for f in special games games-limit sfen perft; do engine/build/tai-engine verify golden/$f.txt; done
gzip -dc golden/positions-games-*.txt.gz golden/positions-random-*.txt.gz | engine/build/tai-engine verify -
engine/build/tai-engine verify golden/perft.txt 4

for f in special games games-limit sfen perft; do engine/build/tai-engine --promotion enwiki verify golden/$f-enwiki.txt; done
gzip -dc golden/positions-enwiki-*.txt.gz | engine/build/tai-engine --promotion enwiki verify -
engine/build/tai-engine --promotion enwiki verify golden/perft-enwiki.txt 4
```

Every command ends with the line `mismatches: 0`. Commands of the program, the comparison with
Lean and the experiment are described in [`engine/README.md`](engine/README.md).

## Main results

**Perft** of the initial position (moves counted in the sense of section 7.5 of the
specification):

| depth | default table | English Wikipedia table | confirmed by |
| --- | --- | --- | --- |
| 1 | 304 | 304 | Lean, Python, engine |
| 2 | 92,675 | 92,675 | Lean, Python, engine |
| 3 | 28,481,873 | 28,481,873 | Lean, Python, engine |
| 4 | 8,756,798,986 | 8,756,794,560 | Lean and engine, below every first move |

Depth 4 is the first depth at which the tables differ. The difference of 4,426 lies below 25
first moves of the Emperor.

**Move limit.** A game that reaches 10,000 plies is a draw (section 6), under both tables. The
number comes from an experiment of 2,320,000 games of a random player that takes a win in 1 or
in 3 when it sees one:

| | default | default, `--avoid` | English Wikipedia | English Wikipedia, `--avoid` |
| --- | --- | --- | --- | --- |
| games | 800,000 | 360,000 | 800,000 | 360,000 |
| median length in plies | 1,520 | 3,244 | 1,376 | 2,757 |
| 99th percentile | 3,611 | 5,937 | 3,127 | 5,208 |
| longest game | 7,200 | 378,013 | 5,906 | 320,563 |
| draws by repetition | 0 | 176 | 0 | 89 |

With `--avoid` the player does not make a move that lets the opponent win at once. The limit
cuts none of the games without the flag. With the flag it cuts 25 and 32 decided games of
360,000, and the games that ended as draws by repetition. Details:
[`engine/REPORT.md`](engine/REPORT.md) and `engine/data/summary.md`.

**The Lean check.** The twelve properties of section 9.3 hold, eight of them proved in general.
Five passes over the specification (v0.1 to v0.5) found gaps and mismatches between text and
data that later versions settled; the last pass found no contradiction and no gap.

## Reports

| report | content |
| --- | --- |
| [`REPORT.md`](REPORT.md) | the check of v0.5, which changes wording only: settled, with one finding on a sentence about the move limit, decided by a change of the engine |
| [`REPORT-v0.4.md`](REPORT-v0.4.md) | v0.4: the move limit as a rule, the numbers of section 9.7 against the data, perft 4 confirmed by Lean below every first move |
| [`REPORT-v0.3.md`](REPORT-v0.3.md) | the third pass, on v0.3: how the revision settles the points of the second pass, and what is new in the reworded sentences |
| [`REPORT-v0.2.md`](REPORT-v0.2.md) | the second pass, on v0.2: the findings of the first pass against the revised text |
| [`REPORT-v0.1.md`](REPORT-v0.1.md) | the first pass, on v0.1: gaps, mismatches between document and data, the status of each property of section 9.3, the readings the model had to choose, the comparison with Shogitter's engine |
| [`engine/REPORT.md`](engine/REPORT.md) | the C++ engine, written on v0.3: agreement with the golden data and with Lean, speed, the mate checker, the game-length experiment, the suggested move limit |

## Data that is not in the repository

The raw per-game CSV files of the experiment (`engine/data/games_*.csv`, 284 MB) are not in the
repository. Their statistics are in `engine/data/summary.md`. The games are determined by their
seeds, so `engine/scripts/run_experiment.sh` produces the files again; one game can be replayed
from the `seed` and `limit` columns of its line with
`engine/build/tai-engine [--promotion enwiki] replay SEED --limit LIMIT [--avoid]`. The Lean outputs of
the perft 4 check (5 MB) are not in the repository either; `engine/scripts/check_perft4.py`
makes them again (see [`engine/README.md`](engine/README.md)).

## License

MIT, see [LICENSE](LICENSE).

## NOTICE

The piece moves and the default promotion table follow Shogitter's engine, and
`tai_pieces.json` carries its piece identifiers and, where the specification departs from it,
its move strings:

- [haitaka-variants](https://github.com/na2hiro/haitaka-variants), MIT License, Copyright (c) 2025 Hans Geuns-Meyer

No code or data file of that engine is in this repository. The specification lists all sources
that were read and what was taken from each (section 1, "Sources").
