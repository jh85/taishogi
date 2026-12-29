# Tai Shogi provisional specification v0.5 — report

2026-12-29. Checked: `tai_spec_en.md` v0.5, `tai_pieces.json` (`notes.version` 0.5), `tai_startpos.sfen` (unchanged). The three input files were not changed. Earlier reports: `REPORT-v0.4.md` to `REPORT-v0.1.md`, and `engine/REPORT.md`.

**After this report** (2026-12-29): F1 was decided by changing the engine, not the sentence. The engine now takes the move limit from the generated table file: `scripts/gen_tables.py` puts `move_limit_plies` into `engine/src/piece_data.inc`, `kMoveLimit` is defined from that number in `tables.cpp`, and the number is written nowhere else in the engine's sources. A copy of the engine built with 9,000 in the generated file ends the same game after 9,000 plies. §9.8 of v0.5 is true as it stands, and the specification stays at v0.5. `ctest`: 16 of 16.

## Result

**Settled.** v0.5 changes wording only, and both programs confirm it: no rule, no table and no expected value changed. I found no contradiction and no gap. One sentence says a little more than the engine does (F1 below); it changes no result.

- **Input files.** In `tai_pieces.json` the one changed line is `notes.version`. In the specification the changed sentences are those your note lists, with the title and the date, and no other.
- **`golden/`.** Regenerated with Lean and Python on v0.5: no file changed (`git status` shows none as modified), the two perft files with their lines of depth 4 included.
- **The changed sentences against the model and the data.**

| Sentence | Check | |
| --- | --- | --- |
| §7.5: "and that move has a `+` when the piece changes" | new theorem `plus_when_the_piece_changes` (`Tai/Checks/FifthPass.lean`): among the pieces that cannot promote and are not royals, the captures of §5.6 that leave the piece as it was are exactly the four that row N1 of §9.8 names, under both tables | exact now |
| §7.5: "Below each of them it follows one second move, the capture of the Emperor by the Pawn or Go-between in front of it." | Lean's saved outputs of the perft run: 25 first moves, one second move below each, from the square one rank ahead on the same file; the piece there is a Pawn 23 times and a Go-between twice (`13y8i`, `13y18i`); the 25 differences add up to 4,426, and the other 92,650 beginnings of two moves have equal counts | agrees |
| §7.5: "…below every one of the 304 first moves, under each table. Depth 4 rests on the Lean model and the engine; the Python implementation confirms depths 1 to 3 only." | `REPORT-v0.4.md` §6; `golden/README.md` | agrees |
| §9.7: 47 % and 16 % without the flag, 45 % and 15 % with it | `engine/data/summary.md`, all 2,320,000 games: 46.9 %, 16.2 %, 44.7 %, 14.7 % | agrees |
| §9.7: "70 % give a Gold general under the default table and 42 % under the option" | Counted again on the first 10,000 games of each variant instead of 1,000 (`engine/data/promotion_kinds_10000.md`): 69.6 % and 70.0 % under the default table (without and with the flag), 42.1 % and 42.3 % under the option | agrees, for both variants; see the note below |
| §9.8, first paragraph | `REPORT-v0.4.md` §1, §3.3, §4, §5 | agrees, but see F1 |
| §9.8, "Perft at depth 4": 304, 8,756,798,986, 8,756,794,560, 92,675 | `d19_ok` (the numbers against §7.5); `golden/perft.txt`, `golden/perft-enwiki.txt` | agrees |
| §9.8: "No game is over within the first three plies under either table" | In v0.4 I had counted this with a program that was not kept. It is now a unit test of the engine (`the first three plies`): after each of the 28,481,873 sequences of three moves both sides have a royal, under each table | agrees |
| §9.8, rows P4 and N1 to N4 | the changed sentences of §7.5, §9.7, §9.3 and the introduction, which `scripts/gen_data.py` now requires word for word | agrees |
| §9.3: "hold for every version that was checked, v0.1 to v0.4" | The theorems of the twelve properties build unchanged on the v0.5 data, so they hold for v0.5 as well | agrees |

## Finding

- **F1. §9.8, "both of which read it from `move_limit_plies` in `tai_pieces.json`".** True of the Lean model: `Tai.moveLimit` is the number that `gen_data.py` takes from the key. Not literally true of the engine: `kMoveLimit = 10000` is written in `engine/src/tai.h`, and the build fails if the key holds another number (`static_assert` in `tables.cpp` against the generated table). The effect is the same, since no engine can be built that disagrees with the key, but the engine checks the number and does not read it. The loose wording is mine: the summary of `REPORT-v0.4.md` said "read from the new JSON key", while its §2 and §4 describe the comparison. Exact would be: "…of the engine: the Lean model takes it from `move_limit_plies` in `tai_pieces.json`, and the engine does not build unless its constant equals that number." If you would rather keep the sentence, I can make the engine take the constant from the generated file; that is a change of two files and no change of behaviour.
- **Note on §9.7, "70 % … and 42 % under the option" (not a finding).** The sentence does not say which variant it means, and it need not: both variants round to 70 % and to 42 %. I counted again because the figure of `REPORT-v0.4.md` for the option without the flag, 42.5 % on 1,000 games, sat on the edge between 42 and 43 (42.498 %). On 10,000 games it is 42.1 %. This count plays existing games of the experiment again from their seeds; the experiment was not repeated.

## Checks run again on v0.5

| Check | Result |
| --- | --- |
| `lake build` | no warnings, no `sorry`, no added axioms; `d1` to `d19` agree |
| Python cross-check (`scripts/crosscheck.py`) | default: 700 positions, 588,778 moves, 79,458 other valid strings; option: 500 positions, 535,948 moves, 81,038 strings; `--selfcheck 300`; no mismatch |
| `make_golden.py` (Lean against Python on all of `golden/`) | no mismatch; no file changed |
| Engine: `ctest` | 16 of 16 tests pass, perft 4 under both tables among them (unit tests: 1,138,596 checks, no failure) |
| Engine against Lean, a new sample (`compare_lean.py`) | default: 14,804 positions, 6,023,795 moves, 409,496 other valid strings; option: 14,786 positions, 6,573,216 moves, 436,522 strings; the two limit games with `--limit rule`; no difference |

Not repeated, as you asked: the perft run and the experiment. The mate-checker comparison was not repeated either.

## To decide

Nothing blocks the next step. F1 is wording; say if you want the sentence changed or the engine.
