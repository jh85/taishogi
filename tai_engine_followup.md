# Task: decisions after step 4, specification v0.4, and the full check of perft 4

Thank you for the report. The engine is accepted as it is. Below are my decisions on the five points of your section 9, and a small amount of follow-up work.

## Decisions

1. **Move limit: 10,000 plies, for both promotion tables.** It is now a rule of the specification (section 6), no longer a provisional default of the engine.
2. **W17: adopted.** Section 7.5 now reads "A piece that cannot promote still converts unless it is a royal (5.6)".
3. **Readings E1 and E2: accepted as they are**, and E3 to E8 as well. The player takes the next win in 3 that does not bring a fourth occurrence, and a repetition caused by the opponent's reply is not tested.
4. **Perft 4: yes, confirm all of it with Lean**, under both tables. See below.
5. **CSV files: do not commit them**, as in the Taikyoku repository. Keep the seeds, the summaries and the scripts that reproduce them.

## New input files

Replace the input files with the versions I am sending with this message:

- `tai_spec_en.md` v0.4 (2026-12-28)
- `tai_pieces.json` (`notes.version` 0.4)
- `tai_startpos.sfen` (unchanged)

What changed against v0.3:

- Section 6 and sections 8.1 and 9.1: the move limit is 10,000 plies.
- Section 7.5: W17, and a new paragraph with perft 4 under both tables as you reported it.
- Section 4, list under the option: a new bullet for your remark R3 (17 of the 26 promoted forms never occur under the option, the Free bear among them, so there is no flying slide).
- Section 5.5: your remark R2. The sentence now begins "In a game from the initial position", and the next sentence names the full board set up from an SFEN as the exception.
- Section 9.3: "hold for v0.1, v0.2 and v0.3".
- R1 needs no change, as you say: the clause in 5.6 stays.
- Section 9.7 (new): the results of the engine step and the decisions.
- JSON: a new top-level key `move_limit_plies` (10000) and `notes.move_limit`. Your scripts stop on an unknown key, so expect to adjust `gen_data.py` and `gen_tables.py`.

## Work to do

1. Keep the root report as `REPORT-v0.3.md`. Replace the input files, regenerate the Lean data and the engine tables, rebuild both, and run all checks and tests again. I expect no expected value in `golden/` to change.
2. Read the new and changed sentences as critically as before: "Move limit" in section 6, the new bullet in section 4, the two sentences on the empty square in 5.5 and "No legal move" in section 6, the two paragraphs on perft and the sentence on conversion in 7.5, and section 9.7. Check every number of 9.7 against your data. Say plainly if a sentence does not say what the model and the engine do.
3. The limit as a rule: the engine's default is the rule's value, and the Lean model's default should be the same. `game` keeps replaying a record without a limit unless one is given, so that the existing files of `golden/` stay as they are. Add one game per table that ends by the rule's limit if that can be done at a reasonable size; if not, say why.
4. Run `check_perft4.py --all` under both tables when the machine is free. When it is done, put depth 4 with the count below every first move into `golden/perft.txt` and `golden/perft-enwiki.txt`, and give me the sentence that should replace "The other first moves are still to be checked by Lean" in section 7.5.
5. Write a short root `REPORT.md` for v0.4: what is settled, any new finding, the result of the perft check, and anything I must decide.

## Rules

- Do not edit the three input files. Propose changes in the report.
- When you have to choose a reading, record it and go on. Do not stop to ask.
- Commit as `jh85 <1856754+jh85@users.noreply.github.com>`, with no `Co-authored-by` trailers. Do not push.
- At the end, print a short summary.
