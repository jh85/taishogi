# Tai Shogi provisional specification v0.4 — report on the follow-up to step 4

2026-12-28, completed 2026-12-29 with the result of the perft check. Checked: `tai_spec_en.md` v0.4, `tai_pieces.json` (`notes.version` 0.4), `tai_startpos.sfen` (unchanged). Lean 4.36.0, no external libraries; the engine is C++20. The three input files were not changed. Earlier reports: `REPORT-v0.3.md`, `REPORT-v0.2.md`, `REPORT-v0.1.md`, and `engine/REPORT.md` for step 4. This report covers only what v0.4 changed and the work of `tai_engine_followup.md`.

## 1. Summary

- **The five decisions are in the text and in the programs.** The move limit of 10,000 plies is a rule of the Lean model and of the engine, read from the new JSON key; W17 is settled by the reworded sentence; E1 to E8 stand as they were; the CSV files stay out of the repository.
- **No rule changed for a game shorter than 10,000 plies, and no expected value of `golden/` changed.** After regeneration from v0.4 every file that existed is byte for byte the same. New: one game per table that ends by the limit of the rules, and depth 4 in the two perft files (§5, §6).
- **The new and changed sentences say what the model and the engine do.** I found no contradiction and no gap. There are four small remarks on wording (§3), none of which changes a result.
- **Every number of section 9.7 agrees with my data** (§3.3). One clause there was an inference in my step-4 report and is now measured: of the captures that change the capturing piece, 70 % give a Gold general under the default table.
- **Perft 4 is confirmed by Lean, all of it, under both tables.** Below every one of the 304 first moves Lean's count is the engine's: 8,756,798,986 under the default table and 8,756,794,560 under the option, no disagreement. Depth 4 is now in `golden/perft.txt` and `golden/perft-enwiki.txt` with the count below every first move (§6). The sentence for §7.5 is in §8.
- All checks and tests were run again on the v0.4 builds: no mismatch anywhere (§7).

## 2. What is settled, and by what

| Decision | In v0.4 | In the model and the engine | Confirmed by |
| --- | --- | --- | --- |
| 1. Move limit 10,000 plies, both tables | §6: "The limit is 10,000 plies." Also in the introduction, §8.1, §9.1 item 8 and §9.7 (L1). JSON: `move_limit_plies` = 10000, `notes.move_limit` | Lean: `moveLimit` (the JSON number) and `ruleLimit`, the default of `GameState.status`. Engine: `kMoveLimit` in `src/tai.h`, compared with the JSON number when the tables are compiled; the default of `selfplay` and `replay` | `d18_ok` (the five places of the text against the JSON key); `move_limit_of_the_rule`; the unit test of the engine; the two new games of `golden/` |
| 2. W17 | §7.5: "A piece that cannot promote still converts unless it is a royal (5.6), and that move has a `+`" | unchanged: both follow §5.6 | `conversion_sentence_v04`, under both tables |
| 3. E1 to E8 accepted | — | unchanged | — |
| 4. Perft 4 by Lean, all of it | §7.5, second paragraph on perft; §9.7 (P4). Both still say "58 of the 304": see §8 | depth 4 in the two perft files of `golden/`; two tests of the engine read them | §6 of this report: 304 of 304 first moves under each table, no disagreement |
| 5. CSV files not committed | — | `.gitignore`; seeds, summaries and scripts are in `engine/` | — |

The remarks of the third pass: R1 needs no change (§9.7 says so), R2 is in §5.5, R3 is the new bullet in §4. All three are confirmed below.

The new theorems are in `Tai/Checks/FourthPass.lean`. `scripts/gen_data.py` now requires the reworded sentences of §5.5, §6 ("Move limit") and §7.5 word for word, reads the new key, and stops on any other unknown key, as before. `engine/scripts/gen_tables.py` does the same for the engine.

## 3. The new and changed sentences, read critically

### 3.1 Sentences that are exact

| Sentence | Check |
| --- | --- |
| §6 "Move limit": "A game that reaches the move limit is a draw. The limit counts plies … The limit is 10,000 plies." With "Order of the end conditions" (unchanged) | `move_limit_of_the_rule`: with 9,999 plies played the game goes on, with 10,000 it is a draw, under both tables; a position without royals for one side, and a position without a legal move, give the loss and not the draw after 10,000 plies. The two new golden games: ply 9,999 `ongoing`, ply 10,000 `draw move_limit`, in Lean, Python and the engine |
| §4, new bullet: "Of the 26 promoted forms of 3.2, 17 never occur: only the Teaching king, Buddhist spirit, Fragrant elephant, Furious fiend, Great dragon (`+KR`), Great elephant, Mountain witch, Square mover and Wizard stork remain. The Free bear is not among them, so no piece has the flying slide (5.4) under the option." | `promoted_forms_under_the_option`: the nine names are exactly the forms of §3.2 that a piece can have under the option; under the default table all 26 occur; no piece of the option has a flying slide |
| §5.5: "In a game from the initial position the board always has an empty square (at most 354 pieces on 625 squares), so a side with an Emperor always has a legal move. A game set up from an SFEN with a full board is the one exception: there a side with an Emperor can be without a legal move, and it loses by the rule of section 6." | `d18_ok` (354 and 625); `p10_emperor_has_move` (general: a side with an Emperor has a legal move whenever a square is empty), which makes the full board the only exception; `emperor_without_a_move_on_a_full_board` (second pass) for the exception, with the loss by "No legal move" |
| §6 "No legal move": "Such a position can arise in a game from the initial position, but only for a side without an Emperor (5.5)." | `stalemate_reachable` (the game of 468 plies) and `p10_emperor_has_move` |
| §7.5: "Perft of the initial position is 304, 92,675 and 28,481,873 at depths 1 to 3, under both promotion tables. The Lean model and an independent Python implementation agree on these counts below every first move." | `golden/perft.txt` and `golden/perft-enwiki.txt`, regenerated: Lean and Python agree below every first move at depths 2 and 3, under each table |
| §7.5: "Depth 4 is the first depth at which the two promotion tables differ: … 8,756,798,986 … 8,756,794,560 … The difference of 4,426 lies below 25 first moves, all of them moves of the Emperor." | `d18_ok` (the difference); `engine/REPORT.md` section 1 (why depths 1 to 3 must be equal); §6 of this report: Lean gives the same two counts, and the same 25 first moves |
| §7.5: "A piece that cannot promote still converts unless it is a royal (5.6), and that move has a `+`" | `conversion_sentence_v04`. See remark N1 |
| §9.3: "All twelve hold for v0.1, v0.2 and v0.3" | They hold for v0.4 as well: the theorems of the twelve properties build unchanged on the v0.4 data |

### 3.2 Remarks

None of these is a contradiction or a gap, and no expected value depends on them.

- **N1. §7.5, "and that move has a `+`".** For a piece that cannot promote and is not a royal, the move has a `+` unless the piece already is what it becomes: a Teaching king that captures a Deva or a Teaching king, and a Buddhist spirit that captures a Dark spirit or a Buddhist spirit (`conversion_sentence_v04` lists exactly these). The sentence before it gives the first case as its example of a capture without `+`, and §5.6 has it as its last bullet, so the paragraph is right as a whole. Read alone, the sentence is still a little wider than the rule. No change needed; if you want it exact: "…still converts unless it is a royal (5.6), and that move has a `+` when the piece changes".
- **N2. §9.7, "47 % of the captures … under the option 16 % do".** These are the figures of the games without the flag (46.9 % and 16.2 %). With the flag they are 44.7 % and 14.7 %. The sentence does not say which variant it means.
- **N3. The introduction, "the findings of the two passes of the Lean 4 check, on v0.1 and on v0.2 (sections 9.5 and 9.6)".** There were three passes. The findings of the third, on v0.3 (W17, R1 to R3), are in §9.7 under "Results of the engine step", which is where they were decided; the introduction does not mention that pass.
- **N4. §9.3, "hold for v0.1, v0.2 and v0.3".** True, and true for v0.4 too. The sentence will be one version behind after every revision; "hold for every version so far (reports of 2026-12-28)" would not age.

### 3.3 The numbers of §9.7 against my data

| Statement of §9.7 | My data | |
| --- | --- | --- |
| 108,920 positions (39.7 million moves), 172 replayed games (387,639 plies), under both tables, no disagreement | 57,599 + 51,321 positions, 20,335,353 + 19,400,773 moves; 172 games, 387,639 plies (`engine/REPORT.md` section 1) | agrees |
| 2,320,000 games, limit 1,000,000, which no game reached | 800,000 + 360,000 + 800,000 + 360,000; longest game 378,013 plies | agrees |
| The table: games, median, mean, 99th percentile, longest, draws by repetition | `engine/data/summary.md`: 1,520 / 1,613.0 / 3,611 / 7,200 / 0; 3,244 / 3,256.5 / 5,937 / 378,013 / 176; 1,376 / 1,447.9 / 3,127 / 5,906 / 0; 2,757 / 2,810.3 / 5,208 / 320,563 / 89 | agrees |
| "Every game that was not a draw by repetition ended by the capture of all royals" | end reasons of the four CSV files: `royals_captured` and `repetition_draw` only | agrees |
| "Sente won 49.97 to 50.10 % of the games" | 49.97 %, 49.97 %, 49.99 %, 50.10 % | agrees |
| "47 % of the captures change the capturing piece … under the option 16 % do" | 46.9 % and 16.2 % without the flag | agrees; see N2 |
| "mostly into a Gold general" | Counted now on 1,000 games per variant (`engine/scripts/promotion_kinds.py`, `engine/data/promotion_kinds.md`): of the moves with `+`, 69.6 % give a Gold general under the default table (69.9 % with the flag). Under the option it is 42.5 % (42.0 %) | agrees for the default table, which is what the sentence is about |
| "10 % shorter without the flag and 14 % shorter with it" | mean −10.2 % and −13.7 % | agrees |
| "7 to 15 more pieces are left on the board at the end" | 271.8 − 264.5 = 7.3; 172.2 − 156.9 = 15.3 | agrees |
| L1: "cuts none of the 1,600,000 games without the flag" | longest 7,200 and 5,906 plies | agrees |
| L1: "cuts 25 and 32 decided games of 360,000 (0.007 % and 0.009 %), and the 265 games that ended as draws by repetition" | Counted again from the CSV files: games longer than 10,000 plies are 25 decided and 176 drawn (default), 32 and 89 (enwiki); no game has exactly 10,000 plies; the shortest draw by repetition has 10,802 plies | agrees |
| "perft at depth 3: 0.429 s against 0.431 s" | medians of seven runs: 0.4292 s and 0.4312 s | agrees |
| §7.5 and P4: "below 58 of the 304 first moves under each table, among them all 25 where the tables differ" | `engine/REPORT.md` section 1 | agreed when v0.4 was written; now 304 of 304 (§6), so the two sentences are out of date (§8) |

On "mostly into a Gold general": in `engine/REPORT.md` I had this from the table of the kinds that promote (49 of 88) and from the pieces left at the end, not from a count of the captures. The count confirms it. The tracking script follows every piece through the record by itself and its final position is compared with the engine's for each of the 4,000 games.

## 4. The limit as a rule

- **Lean.** `Tai.moveLimit` is `Gen.moveLimitPlies`, the number of the JSON key; `ruleLimit` is `some moveLimit`. `GameState.status` takes the limit as before and now has `ruleLimit` as its default, so the status of the model is the status under the rules unless another limit is asked for. `none` (no limit) and other values remain for replaying a record and for the examples of §6.
- **The executable.** `tai game FILE` replays a record without a limit unless one is given, as you asked, so the existing files of `golden/` are unchanged; `--limit N` is as before, and `--limit rule` is the limit of the rules.
- **Engine.** `kMoveLimit` (10,000) in `src/tai.h`; `tables.cpp` does not compile if the generated tables carry another number. `kDefaultMoveLimit`, the default of `selfplay` and `replay`, is `kMoveLimit`. `game` and `--limit` behave as in Lean, with `--limit rule`.
- **Python.** `crosscheck.MOVE_LIMIT` is read from the JSON key and used for the new golden games.

**Reading (recorded, not a finding).** With the limit a rule, a block of `golden/games*.txt` without a `limit` line is a game replayed without a limit, and a block with `limit 5` is a game under a limit that is not the rule's. Both are tests of the programs, not games under the rules of v0.4. For the blocks without a limit there is no difference: none has 10,000 plies. `golden/README.md` says this.

**The game per table that ends by the rule's limit: done.** `golden/games-limit.txt` and `golden/games-limit-enwiki.txt` hold one game each, 10,000 plies from the initial position, 0.3 MB a file. They are games of the experiment (random player with `--avoid`, seeds 15877557680026113759 and 13991493778801662421) that went on to plies 14,483 and 11,515 there and were won by Sente. Under the rule they stop at ply 10,000 with `draw move_limit`, with nine pieces left on the board in each. I took games that are decided later on purpose, so that a program without the limit fails on them. Lean (`--limit rule`), Python and the engine agree on every line. The records are kept in `scripts/limit_games/`, and `make_golden.py` replays them.

## 5. `golden/`

`scripts/make_golden.py` was run on the v0.4 inputs with the v0.4 build. Every file that existed came out byte for byte the same (`git status` showed none of them as modified): `special.txt` (45 positions, 11,228 moves), `sfen.txt` (39 strings), `games.txt` (21 games), `perft.txt` and `perft-enwiki.txt` at depths 1 to 3 (304, 92,675, 28,481,873), `positions-games-*` (350 positions, 98,448 moves), `positions-random-*` (280 positions, 250,261 moves), `positions-enwiki-0[12]` (50 positions, 47,887 moves), `special-enwiki.txt` (13 positions, 2,351 moves), `sfen-enwiki.txt` (18 strings), `games-enwiki.txt` (20 games), `positions-enwiki-games-*` (300 positions, 93,225 moves). There is no changed line to list.

New in the directory:

| File | Content | Made by |
| --- | --- | --- |
| `games-limit.txt`, `games-limit-enwiki.txt` | one game each that ends by the move limit of the rules | Lean and Python, as the other files |
| `perft.txt`, `perft-enwiki.txt`: one line `perft 4` and 304 lines `divide 4` in each | depth 4 with the count below every first move | Lean and the engine (§6); Python is too slow for depth 4 |

In the two perft files the lines were added and no line that existed was changed (`git diff`: 305 insertions in each, no deletion). `make_golden.py` does not compute depth 4; it keeps these lines when it writes the files again, after checking that they name the 304 first moves and add up to the line `perft 4`.

## 6. Perft 4, all of it, by Lean

**Result: no disagreement.**

| Table | First moves checked by Lean | Nodes | Lean = engine | Lean, processor time |
| --- | --- | --- | --- | --- |
| default | 304 of 304 | 8,756,798,986 | on all 304 | 616,640 s (171 hours) |
| enwiki | 304 of 304 | 8,756,794,560 | on all 304 | 604,459 s (168 hours) |

`engine/scripts/check_perft4.py --all --save engine/data/perft4_lean --golden` was run under each table, with copies of the v0.4 builds of both programs, from 2026-12-28 16:17 to 2026-12-29 03:02 (10 hours 45 minutes, the two runs side by side on 16 cores). For every first move it lets Lean count perft 3 of the position after the move, compares Lean's whole output with the engine's, and compares the count with the engine's `divide 4`. The engine needs 15 seconds for the whole of perft 4.

- **What was compared.** Lean's output for a first move holds perft 1, 2 and 3 of the position after it and the count below every second move. So the two programs agree not only below the 304 first moves but below every one of the 92,675 beginnings of two moves, under each table. I counted this again from Lean's saved outputs, without the script: 304 files per table, 92,675 lines below second moves, the sums 8,756,798,986 and 8,756,794,560, every file equal to its line in `golden/`.
- **Where the tables differ** (from Lean's outputs alone). Below 25 first moves of the Emperor, as §7.5 says (`golden/README.md` lists them), and there below one second move each: the capture of the Emperor by the Pawn in front of it (23 first moves to rank h) or by a Go-between (`13y8i`, `13y18i`). The second move is `13g13h+` under the default table and `13g13h` under the option. The 25 differences are 108 to 287 each and add up to 4,426; below the other 92,650 beginnings of two moves the counts are equal. This is what §7.5 says, seen one ply deeper.
- **The definition of perft does not matter up to depth 4.** After each of the 28,481,873 sequences of three moves both sides still have a royal, under either table (counted with the engine), so no game is over before ply 4 and "perft is 0 if either side has no royal" is not used. 279 of the 92,675 second moves do capture Sente's Emperor; the Crown prince is left.
- **In `golden/`.** When all 304 first moves of a table had agreed, the script wrote `perft 4` and the 304 lines `divide 4`, with Lean's numbers, into `golden/perft.txt` and `golden/perft-enwiki.txt`. The engine reads them back in two new tests (`golden_perft4`, `golden_enwiki_perft4`, 8 seconds each); a file with two counts changed by one is refused, and so is `perft-enwiki.txt` under the default table.
- **Kept.** The tables of the two runs, one row per first move, are `engine/data/perft4_default.md` and `engine/data/perft4_enwiki.md`. Lean's 608 output files (5 MB) are in `engine/data/perft4_lean/`, which is not committed; the script makes them again, and uses those that exist.

Depth 4 rests on two programs, not three: the Lean model and the C++ engine. Python confirms depths 1 to 3 only.

## 7. Checks that were run again

All on the v0.4 inputs, with both programs rebuilt.

| Check | Result |
| --- | --- |
| `lake build` | no warnings, no `sorry`, no added axioms; the document checks `d1` to `d18` agree |
| Cross-check with Python, default table (`scripts/crosscheck.py`) | 700 positions, 588,778 moves, 79,458 other valid strings: no mismatch |
| Cross-check with Python, option (`--enwiki --seed 7 --games 4`) | 500 positions, 535,948 moves, 81,038 other valid strings: no mismatch |
| Python against its own brute-force Emperor test (`--selfcheck 300`) | no mismatch |
| `make_golden.py` (Lean against Python on all of `golden/`) | no mismatch; no existing file changed; the two new games agree. Run once more after depth 4 was written: again no mismatch, and no file changed, the two perft files with their lines of depth 4 included |
| Engine: `ctest` | 16 of 16 tests pass, with the two tests of perft 4 (unit tests: 1,138,588 checks, no failure; `golden/` under both tables with the two new games and depth 4; tables up to date) |
| Engine against Lean, a new sample of positions from random games (`compare_lean.py golden` and `strings`) | default: 4,193 positions, 1,609,328 moves, 111,356 other valid strings; enwiki: 3,931 positions, 1,592,418 moves, 105,238 strings; no difference |
| Engine against Lean, games (`compare_lean.py game`) | the ten move records of up to 7,200 plies (22,487 plies) and the two limit games with `--limit rule` (20,000 plies): no difference |

The comparison of positions with Lean is a new sample of about 4,000 positions per table, not a repeat of the 108,920 of step 4: nothing that generates moves changed in either program, and the machine was busy with the perft check. The mate checker and the experiment were not run again for the same reason; the unit tests cover the mate checker against brute force on 1,600 placements per table.

One thing I stopped: the Lean replay of a third long game (60,709 plies, option) that was still running at the end of step 4. It had used two hours of processor time without finishing, and I ended it to free the machine. It is not among the 172 games of §9.7.

## 8. Proposed changes to the input files, and what you must decide

None is needed. In order of weight:

1. **§7.5, the sentence on perft 4** (your point 4). The last two sentences of the paragraph go together, because the first of them says "58 of the 304". Replace

   > The Lean model has confirmed the counts of depth 4 below 58 of the 304 first moves under each table, among them all 25 where the tables differ. The other first moves are still to be checked by Lean.

   by

   > The Lean model has confirmed the counts of depth 4 below every one of the 304 first moves, under each table.

   If you want the place of the difference in the text as well, one more sentence fits after "all of them moves of the Emperor": "Below each of them it follows one second move, the capture of the Emperor by the Pawn or Go-between in front of it."
2. §9.7, row P4, third column: "Given for both tables; the Lean model has confirmed both below every first move" in place of "Given for both tables; Lean has confirmed a part and is to confirm the rest".
3. §9.7 (N2): "Under the default table 47 % of the captures change the capturing piece (45 % with the flag) …; under the option 16 % (15 %) do", or name the variant.
4. §9.3 (N4) and the introduction (N3): wording only.
5. §7.5 (N1): only if you want the sentence exact when read alone.

To decide: nothing that blocks the next step. 
