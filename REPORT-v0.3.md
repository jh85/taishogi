# Tai Shogi provisional specification v0.3 — Lean 4 verification report (step 3, third pass)

2026-12-28. Checked: `tai_spec_en.md` v0.3 (with the decisions of §9.6), `tai_pieces.json` (`notes.version` 0.3), `tai_startpos.sfen` (unchanged).
Lean 4.36.0, no external libraries. The three input files were not changed. The earlier reports are kept as `REPORT-v0.1.md` and `REPORT-v0.2.md`. This report is short: it covers only what v0.3 changed. The engine of step 4 has its own report, `engine/REPORT.md`.

## 1. Summary

- **All ten points of the second pass are settled**: C1, M6 and W9 to W16. §2 gives the sentence that settles each one and the check that confirms it.
- **No rule was changed, and the model needed no change.** C1 and W12 are decided as the model already read them.
- **One new sentence is wider than the rule it points to** (W17, §3): "A piece that cannot promote still converts (5.6)" in §7.5. Two of the five kinds that cannot promote are royals, and royals never convert. The model follows §5.6. Three smaller remarks are in §3; none of them changes a result.
- **`golden/`: no expected value changed.** After regeneration from v0.3 every file that existed is byte for byte the same (`git status` shows none of them as modified). The files added for the English Wikipedia option (Part 1 of step 4) are new files; `golden/README.md` lists them.
- **`scripts/gen_data.py`** was adjusted to the reworded sentences. It now requires six sentences of v0.3 word for word and stops if one is missing.
- The project builds from clean with no `sorry`, no warnings and no added axioms. The cross-check with the Python implementation was run again: no mismatch (§5).

## 2. How v0.3 settles the points of the second pass

The new theorems are in `Tai/Checks/ThirdPass.lean`. "Document check" means a comparison of the text with the data, made by `gen_data.py` and the theorem `d17_ok`.

| # | Settled by (v0.3) | Confirmed by |
| --- | --- | --- |
| C1 | §7.5: "A capture that leaves the piece as it was has no `+`: a Teaching king that captures a Deva, for example, or a Dragon king that captures a Pawn. A piece that cannot promote still converts (5.6), and that move has a `+`: a Dragon horse that captures a Dark spirit becomes a Buddhist spirit." | `plus_examples_of_7_5`: the three examples, under both promotion tables. See W17 for the second sentence |
| M6 | `tai_pieces.json`: every entry of `promoted_only` now has the key `shogitter_move_text`, `null` where there is no departure. `notes`: "in kinds and in promoted_only: the move string of the Shogitter reference engine where this specification departs from it, null elsewhere" | `gen_data.py` requires the key in both places; `d17_ok`: six entries have a Shogitter move, each different from `move_text` |
| W9 | §6: "A side whose only royal the opponent's Emperor may capture under 5.5 is in check. While that lasts, every move of the opponent gives check, whatever piece it moves. Check is determined anew in every position: a move of either side can give the royal a protector or take one away." | `check_is_determined_anew`: a position in which a move of the checking side ends the check and a move of the other side restores it |
| W10 | §8.2: "Its perft command gives 307 and 94,508 at depths 1 and 2, where this specification has 304 and 92,675 moves. Counted by path, this specification gives 307 and 94,508 too, and the different positions behind Shogitter's move lists number 304 and 92,675. The figures 304 and 92,676 in the engine's documentation come from a reference file that is not in its repository, and the engine at this commit does not reproduce them." And: "Both give 304 positions." | `perft_stated_and_by_path` (the five pairs of numbers of the paragraph against the model); `shogitter_differences_initial_position` |
| W11 | §5.5: "In play the board always has an empty square (at most 354 pieces on 625 squares), so a side with an Emperor always has a legal move." | Document check of 354 and 625; `emperor_without_a_move_on_a_full_board` (second pass) for the case outside play. See remark R2 |
| W12 | §6: "A game set up from an SFEN starts there: the move number of the SFEN plays no part." | Game `move-limit-and-move-number` of `golden/games.txt`: with a limit of 5 and a starting SFEN whose move number is 100, the game is a draw after its fifth ply |
| W13 | §7.1: "The fields are separated by single spaces. A reader requires exactly four fields and ignores the content of the third field and of the move number." | `sfen_reader_fields` (second pass): two spaces in a row give five fields, which is an error |
| W14 | §5.5 rule 4: "every other square that a lion move or a line multi-step move reaches at a later landing, it also reaches as its only landing. The one exception is the piece's own start square, and the Emperor is never there." | `later_landing_start_square` (second pass) |
| W15 | §5.6: "This happens exactly when one of the two squares holds a Deva or a Teaching king, the other a Dark spirit or a Buddhist spirit, and the moving piece is not a royal or a Drunk elephant. In no other case does the order of capture matter." | `order_of_capture_v03`, under both tables. See remark R1 |
| W16 | §7.3: "Under the English Wikipedia option it is 57 kinds (section 4)." | Document check of 5 and 57 against the data; SFEN tests of `golden/sfen-enwiki.txt` |

The six sentences that `gen_data.py` now requires word for word: §5.5 rule 4, §5.6 on the order of capture, §6 on the move limit and the SFEN, §6 on check, §7.1 on the separator, §7.5 with its examples.

## 3. The changed sentences, read critically

### W17. §7.5: "A piece that cannot promote still converts (5.6)" is wider than §5.6

§7.5, new in v0.3: "A piece that cannot promote still converts (5.6), and that move has a `+`: a Dragon horse that captures a Dark spirit becomes a Buddhist spirit."

§5.6 has exceptions: the Emperor, the Crown prince and the promoted Drunk elephant never convert. §4 lists five kinds that cannot promote; two of them, the Emperor and the Crown prince, are royals. Taken by itself the new sentence says that they convert. The reference "(5.6)" points to the rule that says they do not, and the example is right.

- **Example** (`plus_examples_of_7_5`; golden position `enwiki-royals-do-not-convert`; `conversion-cases` has the same for the default table): a Crown prince on `2y` captures a Deva on `2x`. The move is `2y2x`, without `+`, and the piece stays a Crown prince.
- **Size**: of the 93 notations that cannot promote, four are unchanged when they capture a Dark spirit (`EM`, `CP`, `+DE` and `+DS` itself) and four when they capture a Deva (`EM`, `CP`, `+DE`, `+DV`).
- **The model** follows §5.6, as before. No expected value depends on the wording.
- **Suggested fix**: "A piece that cannot promote still converts (5.6) unless it is a royal, and that move has a `+`".

### Remarks

- **R1. §5.6, "and the moving piece is not a royal or a Drunk elephant".** The clause is true and never applies: no royal and no Drunk elephant has a lion move or a line multi-step move, so none of them captures two pieces in one move (`order_of_capture_v03`; the pieces with `&3` are listed in `pieces_with_line3`). The sentence can stay as it is.
- **R2. §5.5, "In play".** The sentence is true for a game from the initial position. §6 now speaks of "a game set up from an SFEN", and a reader accepts a full board (§7.3 does not forbid it). On a full board a side with an Emperor can be without a legal move; then it has lost by the rule of §6. The model and the engine do not assume that a side with an Emperor has a move. To make the sentence exact: "In a game from the initial position …".
- **R3. §5.4 and the option.** "Only the Free bear `+BB` has it." The Blind bear does not promote under the English Wikipedia table, so under the option no piece has a flying slide. In all, 17 of the 26 kinds that exist only as promoted pieces do not occur under the option. This follows from §4 and needs no change; a note in §4 or §5.4 would save a reader the search.

## 4. `golden/`

`scripts/make_golden.py` was run on the v0.3 inputs. Every expected value of the existing files is unchanged, and so is every other line of them: `special.txt` (45 positions, 11,228 moves), `sfen.txt` (39 strings), `games.txt` (21 games), `perft.txt` (304, 92,675 and 28,481,873), `positions-games-*` (350 positions, 98,448 moves), `positions-random-*` (280 positions, 250,261 moves), `positions-enwiki-0[12]` (50 positions, 47,887 moves). There is no changed line to list.

For the option the directory now also holds `special-enwiki.txt`, `sfen-enwiki.txt`, `games-enwiki.txt`, `perft-enwiki.txt` and `positions-enwiki-games-*`, made in the same way (Lean output, compared line by line with the Python implementation). `golden/README.md` says which files belong to which table.

## 5. Checks that were run again

| Check | Result |
| --- | --- |
| `lake build` from clean | 96 jobs, no warnings, no `sorry`, no added axioms |
| Document against data (`d1` to `d17`) | every check agrees |
| Cross-check with Python, default table (`scripts/crosscheck.py`) | 700 positions, 588,778 moves, 79,458 other valid strings: no mismatch |
| Cross-check with Python, option (`--enwiki --seed 7 --games 4`) | 500 positions, 535,948 moves, 81,038 other valid strings: no mismatch |
| Python against its own brute-force Emperor test (`--selfcheck 300`) | no mismatch |
| Perft of the initial position, Lean and Python, both tables | 304, 92,675, 28,481,873 at depths 1 to 3 |

The twelve properties of §9.3 were not touched by the revision: no rule changed, and their theorems build unchanged on the v0.3 data. §9.3 still says "hold for v0.1 and for v0.2"; they hold for v0.3 as well.

## 6. Proposed changes to the input files

None is needed for the engine. In order of weight:

1. §7.5: add "unless it is a royal" (W17).
2. §5.5: "In a game from the initial position the board always has an empty square" (R2).
3. §9.3: "hold for v0.1, v0.2 and v0.3".
4. §4 or §5.4: a note that no piece has a flying slide under the option (R3).
