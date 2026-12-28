# Tai Shogi provisional specification v0.2 — Lean 4 verification report (step 3, second pass)

2026-12-28. Checked: `tai_spec_en.md` v0.2 (with the decisions of §9.5), `tai_pieces.json` (`notes.version` 0.2), `tai_startpos.sfen` (unchanged).
Lean 4.36.0, no external libraries. The three input files were not changed. The first report is kept as `REPORT-v0.1.md`.

## 1. Summary

- **The revision settles all 18 findings of the first report.** For each one the sentence that settles it is quoted in §3, with the check that confirms it. The model needed no change: every decision of §9.5 is the reading it already had.
- **The revision introduced one small contradiction and no gap.** A new example in §7.5 says that "any capture by a piece that cannot promote" has no `+`. §5.6 makes such a piece convert when it captures a Deva, a Dark spirit or their converted forms, and then the move has a `+` (C1). The model follows §5.6 and the rule of §7.5 itself; only the example is wrong.
- **Findings in the revised text: 1 contradiction (C1), 0 gaps, 1 mismatch (M6), 8 wording points (W9–W16).** Three places are new sentences that do not say exactly what the model does: the example of C1, "whatever the opponent moves" in §6 (W9), and "The count of 304 moves therefore holds for both" in §8.2 (W10).
- **All twelve properties of §9.3 hold on the v0.2 data**, with the same status as before: eight proved in general, the others by evaluation.
- **Document against data**: every check agrees, including the one that failed in the first pass (the Shogitter move of the Furious fiend) and new checks of the numbers that v0.2 added to the text.
- **Cross-check**: the Lean model and the Python implementation agree on the same 1,200 sampled positions as before (1,124,726 moves, 160,496 other valid strings), with no mismatch.
- **Shogitter's engine**: the comparison gives the same result as in the first pass. One thing is new: the extra move in the engine's depth-2 count is explained (W10). The engine's own perft command gives 307 and 94,508, counted by path. These are exactly the numbers of sequences of valid move strings of this specification. The 92,676 of its documentation is not what the engine at commit `4cb91f0` computes.
- **`golden/`: no expected value changed.** No existing line of any file is different. 19 lines were added: one game and three SFEN strings for sentences that are new in v0.2 (§6).
- **Perft of the initial position**: 304, 92,675 and 28,481,873 at depths 1 to 3, as stated in §7.5 of v0.2.
- **Nothing blocks the engine.** The value of the move limit is still open (§9.1-8), as the specification says. C1 and W12 should be confirmed, because test data follows the model's side of them.
- The project builds from clean with no `sorry`, no warnings and no added axioms. The work is committed as `jh85`; nothing was pushed. `tai-shogi-step2-build.zip` is still in the directory, untracked.

## 2. Findings in the revised text

Numbers continue from the first report. Each finding names the Lean theorem or the golden record that shows its example. The new theorems are in `Tai/Checks/SecondPass.lean`.

### C. Contradictions

#### C1. §7.5: "any capture by a piece that cannot promote" has no `+` (against §5.6)

§7.5, new in v0.2: "A capture that leaves the piece as it was has no `+`: a Teaching king that captures a Deva, for example, or any capture by a piece that cannot promote."

§5.6: "This holds for every capturing piece, promoted or not, including the kinds that cannot promote, with the exceptions below."

The first half of the §7.5 sentence and the sentence before it ("exactly when the piece after the move is not the piece before it") are right. The second example is too wide.

- **Example** (`capture_by_piece_that_cannot_promote`, `conversion_cases`; golden position `conversion-cases`): a Sente Dragon horse on `7m` captures a Gote Dark spirit on `7l`. By §5.6 it becomes a Buddhist spirit. The move is `7m7l+`, and `7m7l` is not a move. By the example of §7.5 it would be `7m7l`. The same holds for the promoted Pawn on `10m` that captures a Deva: `10m10l+`.
- **Size**: 93 of the 181 notations cannot promote (the 5 kinds of §4 and the 88 promoted pieces). Of their 93 × 181 possible captures, 356 change the piece and carry a `+`.
- **The model** follows §5.6 and the rule of §7.5, as it did in the first pass. Shogitter's engine does the same: in the position added to `--cases` for this point, a Dragon horse that captures a Dark spirit and a Free king that captures a Deva move with `+` (`7m7l+`, `10m10l+`), and a Dragon king that captures a Pawn without (`16m16l`).
- **Suggested fix**: "… a Teaching king that captures a Deva, for example, or a Dragon king that captures a Pawn. A piece that cannot promote still converts (5.6), and that move has a `+`."

### G. Gaps

None.

### M. Document against data

| # | Where | Mismatch | Shown by | Suggested fix |
| --- | --- | --- | --- | --- |
| M6 | JSON `shogitter_move_text`, `notes.shogitter_move_text` | The note says the field is "present, in kinds and in promoted_only, only where this specification departs". In `kinds` the field is present in all 93 entries and is `null` in 88 of them. In `promoted_only` it is absent from 25 entries and present in one. A reader of the file has to handle both forms | `scripts/gen_data.py` (it stops on an unknown key; it now accepts the field as optional in `promoted_only`); `d11_ok` | Write `null` in the other 25 entries of `promoted_only`, or say in `notes` that the field is `null` in `kinds` and absent in `promoted_only` |

### W. Wording

| # | Where | Point | Shown by | Suggested fix |
| --- | --- | --- | --- | --- |
| W9 | §6 "Check", new paragraph | "A side whose only royal is unprotected is therefore in check for as long as the opponent has an Emperor, whatever the opponent moves." Two things are loose. "Unprotected" must mean rule 3 of §5.5 (the test with the Emperor off its start square), and a move of the opponent can change it. Sente Emperor `1y`, Sente Gold `13c`, Gote Crown prince `13a`, Gote Rook `13e`: Gote is in check. Sente plays `13c12c`; the Rook now protects `13a`, and Gote is not in check, though Sente still has its Emperor and Gote has not moved. That move does not "give check" in the repetition rule | `check_by_emperor_depends_on_protection` | "A side whose only royal the opponent's Emperor may capture under 5.5 is in check. While that lasts, every move of the opponent gives check, whatever piece it moves." |
| W10 | §8.2, "Counting moves" and the paragraph after it | (a) "In the initial position none of these points changes the list of legal moves … The count of 304 moves therefore holds for both" now follows "it lists 307 moves", which is one of "these points". (b) "Its documentation gives 92,676 for depth 2 … The one extra was not traced." It is traced now as far as the engine goes: the engine's perft command gives 307 and 94,508, by path. Counted by path, this specification gives the same two numbers. The engine does not compute 304 or 92,676 at this commit; its documentation takes them from a reference file that is not in the repository | `perft_stated_and_by_path`; `scripts/compare_shogitter.py --perft` | "Shogitter counts by path: 307 and 94,508 at depths 1 and 2 (its perft command), where this specification has 304 and 92,675 moves. Counted by path, this specification gives 307 and 94,508 too. The figures 304 and 92,676 in the engine's documentation are not reproduced by the engine at this commit." And in the next paragraph: "none of the points above about rules changes the set of positions reachable in one move: 304 for both" |
| W11 | §5.5, after rule 7 | "Because the board always has an empty square, a side with an Emperor always has a legal move." True in play (at most 354 pieces). A reader accepts positions that cannot arise in play (§7.3), and on a full board the sentence fails: 625 pieces, Sente with an Emperor, no legal move | `emperor_without_a_move_on_a_full_board`; general statement with its hypothesis: `p10_emperor_has_move` | "In play the board always has an empty square (at most 354 pieces), so …" |
| W12 | §6 "Move limit" with §7.1 | "The limit counts plies, that is moves by either side in total, from the start of the game" and "ignores the content of the third field and of the move number". Together: a game set up from an SFEN with move number 100 has played 0 plies. The text does not say this in one place, and an engine could as well count from the move number | golden game `move-limit-and-move-number` (added) | Add to §6: "A game set up from an SFEN starts there: the move number of the SFEN plays no part." Or decide the opposite |
| W13 | §7.1 | "A reader requires exactly four fields." The separator is not named. The model takes single spaces, so two spaces in a row give an empty field and five fields, which is refused. A reader that splits on any white space accepts the same line | `sfen_reader_fields` | "The fields are separated by single spaces" |
| W14 | §5.5 rule 4, parenthesis | "every square that a lion move or a line multi-step move reaches at a later landing, it also reaches as its only landing." One square is an exception: the piece's own starting square (`1 0`, igui and pass). It plays no part in the test, since the Emperor is never on the attacker's square | `later_landing_start_square`, `line_later_landing`, `lion_later_landing` | "every other square" |
| W15 | §5.6, sixth bullet | "`1 2 1` and `2 1` … can therefore give different results when the two squares hold a Deva and a Dark spirit." Exactly: when one holds a Deva or a Teaching king and the other a Dark spirit or a Buddhist spirit, and the moving piece is not a royal or a Drunk elephant. In no other case does the order matter | `order_of_capture_matters_exactly` (all 181 × 181 × 181 cases), `lion_dog_order_of_capture_matters` | "… hold one of Deva / Teaching king and one of Dark spirit / Buddhist spirit" |
| W16 | §7.3 | "A `+` on any of the 5 kinds that cannot promote (section 4) is an error." Under the option it is 57 kinds, which §4 now says. §7.3 does not point there | `d16_ok`, `p2_notations` | "(57 under the option, section 4)" |

## 3. How the revision settles the earlier findings

"Settled" means that v0.2 has a sentence that says what the model does. Where the new sentence says something else as well, the finding it leads to is named.

| # | Settled? | Sentence of v0.2 | Checked by |
| --- | --- | --- | --- |
| G1 | Yes | §6: "The piece that made the capture promotes or converts as after any other move." | `game_ends_inside_a_move`, `lion_captures_two_royals`; golden `last-royal`, game `last-royal-inside-a-move` |
| G2 | Yes | §5.5 rule 3: "The test applies also when the captured piece is the enemy's last royal, although the game would end with the capture." | `emperor_cannot_take_protected_last_royal`; golden `emperor-last-royal` |
| G3 | Yes, except the value | §6: "The limit counts plies, that is moves by either side in total, from the start of the game." "A game that ends by another rule on the move that reaches the limit ends by that rule." The order in "Order of the end conditions" is the order of `GameState.status` | `move_limit`; the five `move-limit` games. "the start of the game": W12 |
| G4 | Yes | §4: "A `+` on any of the 57 kinds that do not promote there is an error for a reader." "Conversion (5.6) applies to every piece exactly as under the default table." "The table in force is a setting of the engine. It is not recorded in the SFEN, so a position file must be read with the table it was written under." | `d16_ok` (57, 36, `+DV` and `+DS` among the 36, the three royals), `plus_or_depends_on_table`, `conversion_under_option`; `positions-enwiki-*` |
| G5 | Yes | §8.2: the paragraphs "Promotion on the last move of a game", "The `+` of a capture that does not change the kind" and "Counting moves" | `--cases` (same output as in the first pass). The last paragraph and the one after it: W10 |
| M1 | Yes | JSON, Furious fiend: `"shogitter_move_text": "lion ; F3 B3 L3 R3 FL3 FR3 BL3 BR3"` | `d11_ok`: the six rows of §8.2 equal the six strings of the JSON. The form of the field: M6 |
| M2 | Yes | `notes.board`: "square -> code for a Sente piece, gote:code for a Gote piece; only occupied squares are listed" | `s2_ok`, `j10_notes` |
| M3 | Yes (kept) | `notes.promoted_only`: "also_initial_kind is true for the Great dragon promoted from a Kirin (+KR): it has the name and kanji of the initial kind GD but a different move" | `great_dragons`, `d5_ok` |
| M4 | Yes | `notes.sfen`: "+ marks a promoted piece by the code it had before promotion; a converted piece is +DV or +DS whatever it was" | `p8_named_cases` |
| M5 | Yes | §3.1 and JSON: `DH` 龍馬, `DK` 龍王, `DE` 酔象 | `d3_ok`; `scripts/check_codes.py`: 91 of the 93 codes are now the same piece by kanji too. No old form is left in the document |
| W1 | Yes | §5.6: "A Deva that captures a Dark spirit or a Buddhist spirit becomes a Buddhist spirit, and a Dark spirit that captures a Deva or a Teaching king becomes a Teaching king." | `conversion_cases` (`22m21l+`), `p8_outcome_matches_text` |
| W2 | Yes | §7.5: "a generator writes it exactly when the piece after the move is not the piece before it". §5.6: "The kind does not change, and the move is written without `+` (7.5)." | `p8_capture_without_plus`, `conversion_cases` (`17m17l`). The example that follows in §7.5: C1 |
| W3 | Yes | §4: "It can still convert (5.6), and a converted piece can convert again." | `p8_named_cases`; game `conversion-in-play` |
| W4 | Yes | §5.5 rule 4: "Any move allowed by sections 3 and 5 that lands on the destination square at any landing." | `line_later_landing`, `lion_later_landing`. The parenthesis: W14 |
| W5 | Yes | §6: "A capture by the Emperor counts when rule 5.5 allows it." "… both sides can be in check at once." | `perpetual_check_by_emperor`, `emperor_captures_emperor`. The sentence between the two: W9 |
| W6 | Yes | §7.1: "Digits that follow each other are one number." | `sfen_reader`; `golden/sfen.txt` |
| W7 | Yes | §7.1: "A reader requires exactly four fields and ignores the content of the third field and of the move number." | `sfen_reader_fields`, `sfen_reader_lenient`; three lines added to `golden/sfen.txt`. The separator: W13 |
| W8 | Yes | §9.2: "The Lean check confirmed it by running the engine: the engine allows `1e1c` in the example of 5.5." | `--cases` |

The readings table of the first report had entries without a finding number. v0.2 states these too:

| Reading of the first report | Sentence of v0.2 |
| --- | --- |
| A string that goes on after the capture of the last royal is not valid | §6: "a string that goes on after that capture is not a valid move" |
| The Emperor cannot pass | §5.5 rule 7: "The Emperor's own square is not a destination: the Emperor cannot pass." |
| Order of capture | §5.6: "The order of capture is the order of the landings, and a piece is captured at the first landing on its square." |
| The starting position counts as an occurrence | §6: "The starting position of the game counts as an occurrence." |
| "Between the first and the fourth occurrence" | §6: "every move after the first occurrence, up to and including the move that produces the fourth" |
| Order of the end conditions | §6 "Order of the end conditions" |

## 4. Status of the properties in §9.3

Unchanged. The project was rebuilt on the v0.2 data, and every theorem of the first pass still holds as stated. §9.3 of v0.2 says "All twelve hold for v0.1"; they hold for v0.2 as well.

| # | Property | Status | Theorem |
| --- | --- | --- | --- |
| 1 | The initial setup | Holds (exhaustive) | `p1_initial_setup` |
| 2 | Codes unique, each `+XX` one piece | Holds (exhaustive, for each table) | `p2_notations`, `plus_or_depends_on_table` |
| 3 | Promotion stops after one step; every promoted form has a move | Proved in general; second part exhaustive | `p3_promotion_once`, `p3_promoted_cannot_promote`, `p3_every_kind_moves` |
| 4 | Landing sequences closed under truncation | Holds (kernel evaluation) | `p4_prefix_closed`, `p4_closed_form` |
| 5 | The Emperor's test terminates and does not depend on itself | By construction, and proved | `p5_emperor_has_no_raw_path` |
| 6 | The test after the move is at least as strict | Proved in general | `emperor_after_implies_before` |
| 7 | At most 3 royals; a capture ends the game with one side at 0 | Proved in general | `p7_at_most_three_royals`, `p7_capture_end_one_side_at_zero` |
| 8 | Conversion and promotion never together; the kind after a move is unique | Proved in general | `p8_outcome`, `p8_outcome_matches_text` |
| 9 | The notation determines the result | Proved in general | `p9_notation_determines_result` |
| 10 | Can a position with no legal move occur? | Yes: a game of 468 plies | `stalemate_reachable`; only without an Emperor: `p10_emperor_has_move` (W11 for positions that cannot arise in play) |
| 11 | The loser by capture was in check | Proved in general | `p11_loser_was_in_check` |
| 12 | 304 legal moves in the initial position | Holds | `p12_initial_position`, `perft_initial` |

The numbers that §9.3 of v0.2 states (twelve, eight, 468) are compared with the project in `stalemate_reachable`.

## 5. Checks that were run again

### Document against data

`scripts/gen_data.py` was changed in two ways: it accepts the new optional field in `promoted_only`, and it extracts the numbers that v0.2 added to the prose. All checks of the first pass were run on the regenerated data.

| Check | Result |
| --- | --- |
| J1–J9, S1, S2, D1–D8, D10, D12–D15 | Agree, as before. The kanji of `DH`, `DK`, `DE` are the same in §3.1 and the JSON (D3) |
| J10 | `notes` has the four keys of v0.1 and the four new ones: `version`, `board`, `promoted_only`, `kanji` |
| D11 | **Agrees now** (`d11_ok`): M1 is gone |
| D16 (new) | §4 "Under the option": 57 kinds do not promote, 36 notations `+XX`, `+DV` and `+DS` among them, the royals `EM`, `CP`, `+DE`. §9.5: 5, 5 and 8 findings, and the 18 rows of the table. The title says v0.2 and `notes.version` begins with 0.2 |
| §7.5 perft (new) | The three numbers stated are the model's (`perft_stated_and_by_path` for the text and depths 1 and 2; `golden/perft.txt` for depth 3) |
| §8.2 counts (new) | 307 moves by path and 304 positions in the initial position: `p12_initial_position`, `perft_stated_and_by_path`. 5,815 positions, 12 games, 1,441,754 moves: the output of `scripts/compare_shogitter.py`, run again; the three numbers of the text are pinned in `perft_stated_and_by_path` |
| §9.3 status (new) | Twelve, eight, 468: `stalemate_reachable` |

### Cross-check with the Python implementation

No rule changed, and the Python implementation reads no kanji, so the runs are the same as before and give the same counts.

| Run | Positions | Moves | Other valid strings | Mismatches |
| --- | --- | --- | --- | --- |
| Default table: 8 games of 400 plies, 300 random placements | 700 | 588,778 | 79,458 | 0 |
| English Wikipedia table: 4 games, 300 random placements | 500 | 535,948 | 81,038 | 0 |
| The direct Emperor test against the search (`--selfcheck 300`) | 300 | — | — | 0 |
| `golden/` (all files) | 725 positions, 21 games, 39 SFEN strings | 407,824 | 1,186 | 0 |
| Perft 3, below each of the 304 first moves | — | 28,481,873 | — | 0 |

### Comparison with Shogitter's engine

Run again with the engine built at `4cb91f0`. The Shogitter move of the Furious fiend is now read from the JSON, not typed into the script.

| | |
| --- | --- |
| Positions compared (12 games of up to 500 plies) | 5,815 |
| Engine moves compared | 1,441,754 |
| Positions where the engine's list equals the specification's | 1,280 |
| Differing moves by or against the six pieces of §8.2 | 44,895 |
| Emperor captures that only the engine allows | 49 |
| Differences left with the piece moves and the Emperor's test on Shogitter's side | **0** |

The 16 hand-made positions of the first pass (`--cases`) give output identical to it, line for line. A 17th was added for C1; the engine and the model agree on it.

New: `--perft`.

| | Depth 1 | Depth 2 |
| --- | --- | --- |
| Engine, its own perft command | 307 | 94,508 |
| Engine, different positions behind its move lists | 304 | 92,675 |
| Specification, valid move strings (by path) | 307 | 94,508 |
| Specification, moves in the sense of §7.5 | 304 | 92,675 |

So the two agree at depth 2 in both ways of counting, and no difference of §8.2 applies within two plies of the initial position. The engine's documentation (`docs/taishogi.md`) gives 304 and 92,676 for an "independent perft"; its verification script reads these from a file `taishogi-reference-perft.json` that is not in the repository, so that number could not be followed further.

## 6. `golden/`

`scripts/make_golden.py` was run again on the v0.2 data. Lean and Python agree on every file.

**No existing line changed.** `git diff` on `golden/` shows 19 added lines and no removed or modified line. `perft.txt`, `special.txt` and all 28 `positions-*.txt.gz` files are byte for byte what they were.

The added lines, and why:

`golden/games.txt`, one game (13 lines with the empty line before it). §6 of v0.2 says the limit counts "from the start of the game" and §7.1 says a reader ignores the move number (W12):

```text
game move-limit-and-move-number
title The limit counts the plies of the game; the move number of the starting SFEN plays no part
start cp24/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/24ro/25/12CP12 w - 100
limit 5
status ongoing
ply 1 1w2w 1w2w 0 ongoing
ply 2 13y13x 13y13x 0 ongoing
ply 3 2w1w 2w1w 0 ongoing
ply 4 13x13y 13x13y 0 ongoing
ply 5 1w2w 1w2w 0 draw move_limit
final cp24/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/23ro1/25/12CP12 b - 105
end
```

`golden/sfen.txt`, three strings (6 lines). §7.1 of v0.2: "A reader requires exactly four fields and ignores the content of the third field and of the move number." The file had a test for three fields and none for the rest:

```text
# five fields
reject 12cp12/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/12CP12 b - 1 x
# a third field other than `-`: ignored
accept 12cp12/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/12CP12 b 5e 1
# a move number that is not a number: ignored
accept 12cp12/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/25/12CP12 b - x
```

`golden/README.md` was brought up to v0.2: the readings of the first pass are now listed with the section of v0.2 that states each as a rule, and the three places that the model still reads (C1, W12, W13) are listed apart.

## 7. What is not proved, and what is trusted

As in the first report, with these changes.

- **`native_decide`** is used in 103 theorems, all in `Tai/Checks/`: 7 more than in the first pass (6 in `SecondPass.lean`, 1 in `Canonical.lean`). 11 theorems are decided by the kernel. The general theorems depend on `propext`, `Quot.sound` and, for some, `Classical.choice`; nothing else.
- **Sampled only**, as before: the three properties of the canonical move list, the agreement of the Emperor's test with its literal reading, the SFEN round trip.
- **Trusted**: `scripts/gen_data.py`. The sentences it extracts from the prose of v0.2 are found by pattern; if a sentence is reworded, the script stops and says which one it did not find.
- **Shogitter's engine** was run as built from its repository. What its documentation says about its perft was not reproduced (W10).

### Readings the model still has to choose

| Topic | Reading | Finding |
| --- | --- | --- |
| A piece that cannot promote captures one of the four pieces of §5.6 | It converts, and the move has a `+` | C1 |
| "Unprotected" in §6 | Rule 3 of §5.5; check is recomputed in every position | W9 |
| "the start of the game" for the move limit | The first position of the game record; an SFEN's move number plays no part | W12 |
| Separator of the SFEN fields | A single space | W13 |
| A move number that is not a number | Accepted ("ignores the content") | — |
| `!(x,y)`, `*` | As `notes.move_text` says; to the edge of the board | — |

## 8. What changed from the previous report

- **Findings**: the 18 of the first report are settled (§3). 10 are new, all in text that v0.2 added: C1, M6, W9–W16.
- **Model**: no change to any definition. Comments that called something a reading now cite the sentence of v0.2.
- **Checks added**: `Tai/Checks/SecondPass.lean` (C1, W9, W11, W14, W15, the SFEN fields, D16), `perft_stated_and_by_path`, and the numbers of §9.3 in `stalemate_reachable`. `d11_result` became `d11_ok`.
- **Scripts**: `gen_data.py` reads the new field and the new numbers; `compare_shogitter.py` takes the Furious fiend's Shogitter move from the JSON, has `--perft`, and has one more hand-made position; `make_golden.py` has one more game and three more SFEN strings.
- **Shogitter's count at depth 2**: explained as far as the engine goes (W10). The first report said the extra one was not traced.
- **Two corrections to the first report** (`REPORT-v0.1.md` is kept as it was written):
  - Its §7 gave 44,893 differing moves by the six pieces of §8.2. The run printed 2 more, which the script had put under moves against a piece with the lion move: 44,895. The result (no difference left after the switch) is not affected.
  - Its §10 gave 95 theorems by `native_decide`. The count was 96.

## 9. The project

```text
tai_spec_en.md, tai_pieces.json, tai_startpos.sfen   the input, v0.2 (unchanged)
REPORT.md, REPORT-v0.1.md                            this report, and the first one
Tai/Basic.lean, Pieces.lean, Board.lean              squares, pieces, promotion and conversion, SFEN
Tai/MoveGen.lean                                     moves of every symbol of §3, Emperor, canonical list
Tai/Game.lean, Start.lean                            end of the game, repetition, move strings, perft
Tai/Generated/                                       written by scripts (do not edit)
Tai/Proofs/                                          general proofs
Tai/Checks/Data.lean                                 document and data
Tai/Checks/Properties.lean                           §9.3
Tai/Checks/Examples.lean                             hand-picked positions
Tai/Checks/Emperor.lean, Canonical.lean              sampled checks, perft
Tai/Checks/Stalemate.lean                            the 468-ply game
Tai/Checks/SecondPass.lean                           the sentences that v0.2 added or changed
Main.lean                                            `lake exe tai`
scripts/                                             gen_data, crosscheck, make_golden, compare_shogitter,
                                                     find_stalemate_game, check_codes
golden/                                              test data; format in golden/README.md
```

```sh
python3 scripts/gen_data.py                 # regenerate Tai/Generated from the three input files
lake build                                  # everything, about 3 minutes from clean; no warnings
python3 scripts/crosscheck.py               # Lean against Python on sampled positions
python3 scripts/crosscheck.py --enwiki --seed 7 --games 4
python3 scripts/make_golden.py              # golden/, with perft 3
python3 scripts/compare_shogitter.py /path/to/haitaka_cli --games 12 --plies 500
python3 scripts/compare_shogitter.py /path/to/haitaka_cli --cases
python3 scripts/compare_shogitter.py /path/to/haitaka_cli --perft
```
