# Task: Tai shogi engine core (step 4): move generator, mate checker, random player, game length

Thank you for the second report. I revised the specification from it, and the next step is the engine. The three input files in this directory are to be replaced by the new versions that I am sending with this message:

- `tai_spec_en.md` v0.3 (2026-12-28)
- `tai_pieces.json` (`notes.version` 0.3)
- `tai_startpos.sfen` (unchanged)

The model for this step is `engine/` in https://github.com/jh85/taikyokushogi2: its layout, its command line, its tests, its `README.md` and its `REPORT.md`. Read them first. The rules differ, and nothing should be carried over without checking it against the Tai shogi text.

## Part 0: bring the Lean project to v0.3

No rule was changed. Section 9.6 of the specification lists how each finding of the second pass was settled. C1 and W12 are decided as the model reads them: a piece that cannot promote still converts and its move has a `+`, and the move limit counts the plies of the game, whatever the move number of a starting SFEN.

1. Keep the second report as `REPORT-v0.2.md`. Replace the three input files, regenerate the Lean data and rebuild. `gen_data.py` finds sentences by pattern, and I reworded several, so expect to adjust it.
2. Confirm that C1, M6 and W9 to W16 are settled, each with the sentence that does it, and read the changed sentences as critically as before. Write this as a short `REPORT.md` for v0.3. If a new sentence does not say what the model does, say so plainly, record your reading and go on.
3. Regenerate `golden/`. I expect no expected value to change. List every changed line if one does.

## Part 1: the promotion table is a runtime option, everywhere

The default promotion table is Shogitter's (88 kinds promote). The English Wikipedia table (36 kinds promote) is the option of section 4. I want the option implemented and tested at the same level as the default, in the engine and in everything built on it.

- One setting, chosen at run time, for example `--promotion default|enwiki`, with `default` when nothing is given. It is part of the rules object that a position or a game is created with. It is not stored in the SFEN (section 4). Do not make it a global variable: tests and threads must be able to use both tables in one process.
- I expect the cost to be negligible, because the table is read only when a move captures and when an SFEN is read, and only `+OR` moves differently under the two tables. Measure it: move generation and perft 3 with the setting against a build with the default table fixed at compile time. If the runtime setting costs more than about 2 %, or complicates the code noticeably, use a compile-time parameter instead (a template parameter, so that one binary still holds both tables), and say in the report what you measured and what you chose.
- It governs: which kinds promote on a capture and to what; which `+XX` notations a reader accepts (a `+` on one of the 57 kinds that do not promote under the option is an error); the meaning of `+OR` (Bat by default, Wizard stork under the option). Conversion (5.6), the royals and every other rule are the same under both tables.
- Every command of the engine takes the setting: move lists, move strings, games, perft, verification against `golden/`, the mate checker, position sampling, self-play.
- `golden/` has only 50 random placements for the option (`positions-enwiki-*`). Extend it with the Lean model and the Python cross-check, as the existing files were made: positions from games played under the option, hand-picked positions for what the option changes (a capture by a kind that does not promote there, the same piece converting, `+OR`, `+KR`), a few games, and SFEN strings to accept and reject. Say in `golden/README.md` which files belong to which table.
- Perft under the option: tell me from which depth the counts of the initial position can differ from the default and why, and give the first depth where they do if it is within reach.

## Part 2: the engine

C++20, standard library only, in `engine/` of this repository, built with CMake and with a plain `build.sh`, tests under `ctest`.

1. **Piece tables** generated from `tai_pieces.json` and `tai_startpos.sfen` by a script, with a `--check` mode that fails when the generated file is out of date. Both promotion tables come from the JSON.
2. **Position and SFEN**: reader and writer of sections 7.1 to 7.4, for either table.
3. **Legal moves** in the sense of section 7.5: moves that give the same position are one move, written with its canonical string. Every other valid string must be accepted and mapped to its move. All move symbols of section 3, the Emperor's test on the position after the move (5.5), promotion and conversion, a game-ending capture inside a multi-landing move (6).
4. **Game state**: the end conditions in the order of section 6, check, fourfold repetition with the perpetual-check clause, the move limit as a parameter.
5. **Repetition must be exact.** A hash may select candidates, but an earlier position counts as an occurrence only after the side to move and the whole board were compared. A hash-only test is not acceptable: the engine will play tens of millions of training games.
6. **Agreement with Lean.** The commands that list moves, move strings, games and perft print exactly what `lake exe tai` prints, so the two can be compared byte by byte. Verify against all of `golden/`, and compare with the Lean executable on several thousand positions sampled from random games under each table. Give perft 4 of the initial position with the engine, and confirm it with Lean below as many first moves as time allows.
7. **Speed**: legal moves per second on the initial position and on midgame positions, one thread; time of perft 3.

## Part 3: mate checker

Definitions for the side to move, as in the Taikyoku engine:

- **Win in 1**: a legal move that captures all of the opponent's remaining royals.
- **Win in 3**: a legal move `m` that is not a win in 1, such that the opponent has no legal reply, or every legal reply is followed by a win in 1 for us. A reply that captures all of our royals refutes `m`.

The search looks at positions and ignores repetition. Check it against a brute-force search over full move lists on many small random placements, under both tables, and on hand-made positions that include: an Emperor capturing an unprotected Emperor; a royal that is protected, so that the enemy Emperor may not capture it; two and three royals captured in one move by a lion move or a line multi-step move; a reply that captures all of our royals; a win in 3 because the opponent has no legal reply.

## Part 4: random player and the game-length experiment

- **Player**: a win in 1 if there is one; otherwise a win in 3 if there is one; otherwise a legal move drawn uniformly from the moves in the sense of 7.5. It does not play a win in 3 whose first move brings the position to its fourth occurrence. Among several winning moves it takes the first of the move list.
- **Flag `--avoid`**, off by default: the random choice is uniform over the moves after which the opponent has no win in 1, and over all moves if there is none.
- A game is a function of its seed, the promotion table, the limit and the flags. The number of threads must not change the games.
- **Experiment**: random player against random player from the initial position, four variants: each promotion table, with and without the flag. Run a pilot first, report the speed, then choose a number of games per variant that this machine finishes in about an hour per variant. Use a limit far above the lengths you see in the pilot, so that few games reach it.
- **Report per variant**: mean, median, 10th, 90th and 99th percentile and maximum of the game length; the end reasons (royals captured, each outcome of repetition, no legal move, limit reached); wins by side; how often a win in 1 and a win in 3 were played; the mean number of legal moves per position; a histogram. For the games that reach the limit, say what is left on the board. Keep the move records of the shortest, a median and the longest game of each variant.
- **Compare the two tables.** Under the default table most pieces become a Gold general when they capture, and under the option they keep their moves. I want to know what that does to the game length and to the material left at the end.
- A game stopped by the limit is recorded with end reason `move_limit` and no winner. For training it will count as a draw.
- **Suggest a value for the move limit of the rules**, one for both tables if the data allows it, with your reasons. I will decide it.

## Deliverables

- `engine/` with `README.md` (build, commands, formats) and `REPORT.md` in the form of the Taikyoku step 3 report: summary, correctness, speed, mate checker, random player, the experiment, the suggested move limit, readings and ambiguities, notes.
- The extended `golden/` and its README, and the short v0.3 `REPORT.md` of Part 0.
- The raw results of the experiment as CSV, one line per game, with the game seed, and the summary in Markdown.

## Rules

- Do not edit the three input files. Propose changes in the report.
- If the engine and the Lean model disagree, or the text can be read in two ways, do not choose silently: find out which side follows the specification, record it as a reading or a finding, and go on. Do not stop to ask.
- Commit as `jh85 <1856754+jh85@users.noreply.github.com>`, with no `Co-authored-by` trailers. Do not push.
- At the end, print a short summary: what agrees with what and on how much data, the speed, the game lengths of the four variants, the suggested move limit, and anything I must decide.
