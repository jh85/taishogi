# Task: second pass of the Lean 4 check, on the Tai shogi specification v0.2

Thank you for the report. I revised the specification from it. The three input files in this directory are to be replaced by the new versions that I am sending with this message:

- `tai_spec_en.md` v0.2 (2026-12-28)
- `tai_pieces.json` (`notes.version` 0.2)
- `tai_startpos.sfen` (unchanged)

## What changed

No rule was changed. Section 9.5 of the specification lists how each finding of your report was settled. In every case where your report named the reading that the model had chosen, I adopted that reading:

- G1: a piece that captures the last royal inside a multi-landing move promotes or converts as after any move.
- G2: the Emperor's test applies also when the captured piece is the last royal.
- G3: the move limit counts plies in total and comes last among the end conditions. Its value is still not set.
- G4: the promotion table in force is an engine setting outside the SFEN; under the English Wikipedia table a `+` on a kind that does not promote there is an error, and conversion applies as by default.
- G5: section 8.2 now lists the promotion on the last move, the `+` of a capture that does not change the kind, and counting by path.
- W1 to W8: the text was reworded as you suggested. W2 is decided as "no `+`".
- M1, M2, M4: fixed in the JSON. M3: the JSON keeps the name and `notes` explains it. M5: the kanji of `DH`, `DK`, `DE` are now 龍馬, 龍王, 酔象.

## Work to do

1. Keep the first report as `REPORT-v0.1.md`. Replace the three input files, regenerate the Lean data, and rebuild.
2. For every finding of the first report, say whether v0.2 settles it, and quote the sentence that does. Say so plainly if a new sentence does not say what the model does.
3. Read the new and changed text as critically as the old: the list under "Option" in section 4; rules 3, 4 and 7 of section 5.5; the bullets of section 5.6; "End of the game", "Move limit", "Order of the end conditions", "Check" and "Repetition" in section 6; sections 7.1 and 7.5; section 8.2; section 9.5. Report any contradiction, gap or ambiguity that the revision introduced, in the same classes as before.
4. Re-run the document-against-data checks, the properties of section 9.3, the cross-check with the Python implementation and the comparison with Shogitter's engine.
5. Regenerate `golden/`. I expect no expected value to change, because the readings are the ones the data already follows. If anything changes, list every changed line and the reason.
6. Write the second-pass `REPORT.md` in the form of the Taikyoku second-pass report: summary, findings in the revised text, how the revision settles the earlier findings, status of the properties, what is not proved, what changed from the previous report.

## Rules

- Do not edit the three input files. Propose changes in the report.
- When you have to choose a reading, record it and go on. Do not stop to ask.
- Commit as `jh85 <1856754+jh85@users.noreply.github.com>`, with no `Co-authored-by` trailers. Do not push.
- At the end, print a short summary: findings by class, anything that must be decided before the engine is written, and the perft values.
