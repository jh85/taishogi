# Task: specification v0.5 (wording only)

Thank you. The follow-up is accepted, and perft 4 is settled.

Replace the input files with the versions I am sending with this message: `tai_spec_en.md` v0.5 (2026-12-29) and `tai_pieces.json` (`notes.version` 0.5; nothing else in it changed). `tai_startpos.sfen` is unchanged.

No rule changed. v0.5 takes in section 8 of your report:

- 7.5, perft 4: your replacement sentence, your sentence on the place of the difference, and one more: "Depth 4 rests on the Lean model and the engine; the Python implementation confirms depths 1 to 3 only."
- 7.5, N1: "and that move has a `+` when the piece changes".
- 9.7, N2: both variants are given (47 % and 16 % without the flag, 45 % and 15 % with it), and "mostly into a Gold general" is replaced by your measured shares (70 % and 42 %).
- 9.7, row P4, and the new section 9.8 with the results of your follow-up.
- Introduction (N3) and 9.3 (N4): reworded.

Work to do, and no more than this:

1. Keep the root report as `REPORT-v0.4.md`. Replace the two files, adjust the scripts to the reworded sentences, regenerate and rebuild both programs, and run the checks and tests again. I expect no file of `golden/` to change.
2. Check the numbers and statements of section 9.8 and the changed sentences against your data.
3. Write a root `REPORT.md` for v0.5 of a few lines: settled or not, and any new finding. Do not repeat the perft run or the experiment.

Rules as before: do not edit the input files; commit as `jh85 <1856754+jh85@users.noreply.github.com>`, with no `Co-authored-by` trailers; do not push.
