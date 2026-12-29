# Tai Shogi provisional specification v0.1 — Lean 4 verification report (step 3)

2026-12-28. Checked: `tai_spec_en.md` (v0.1, 2026-12-27), `tai_pieces.json`, `tai_startpos.sfen`.
Lean 4.36.0, no external libraries. The three input files were not changed.

## 1. Summary

- **The specification can be implemented as written.** The Lean model and a second implementation in Python, written from the text, agree on every position compared: 1,200 sampled positions with 1,124,726 moves and 160,496 other valid strings, and everything in `golden/`.
- **No contradiction was found.** One sentence of §5.6 contradicts another under one of its two readings (W1); the reading that does not is also what Shogitter's engine does.
- **All twelve properties of §9.3 hold.** Eight are proved in general (for every board size, both promotion tables, every position), among them the claim that the Emperor's test after the move is at least as strict as the test before the move. The others are finite facts about the data or the initial position, decided by evaluation. A position with no legal move can occur: an explicit game of 468 plies from the initial position reaches one.
- **Findings: 0 contradictions, 5 gaps, 5 document–data mismatches, 8 wording points.** The mismatches are all small; no code, name, kanji, count, move string or promotion in the tables differs from the JSON, and the diagram and the SFEN of the document are the `.sfen` file.
- **To decide before the engine is written** (details in §2 and §11):
  1. **G1** — whether a piece that captures the last royal in the middle of a multi-landing move promotes or converts. The text says yes; Shogitter does not promote it. It changes the `+` of the move and the final position, not the result of the game.
  2. **W2** — that a move has no `+` when a Teaching king captures a Deva or Teaching king, or a Buddhist spirit a Dark spirit or Buddhist spirit (the kind does not change). The text says so; Shogitter sets its promotion flag on these moves.
  3. **W1** — that a Deva that captures a Dark spirit becomes a Buddhist spirit (and a Dark spirit that captures a Deva a Teaching king).
  4. **G4** — what an SFEN means under the English Wikipedia promotion option (`+OR` is a different piece there, and the SFEN does not say which table is in force). Only if the option is to be implemented.
  5. **G3** — the unit of the move limit and its order against the other end conditions, when the limit is set.
- **Perft of the initial position**: 304, 92,675 and 28,481,873 at depths 1 to 3, in Lean and in Python, below every first move.
- **Shogitter's engine was built and compared** (optional item): with the differences of §8.2 switched to Shogitter's side, its move lists equal the model's on all 5,815 positions of 12 games (1,441,754 moves). Hand-made positions show two differences that §8.2 does not list (G1 and W2 above) and confirm, by running the engine, the Emperor rule that §9.2 says was only read from the code.
- **`golden/`** holds the perft counts, 680 sampled positions and 45 hand-picked ones with their full move lists, 20 games and 36 SFEN strings for the reader.
- The project builds from clean with no `sorry`, no warnings and no added axioms. The work is committed in a new git repository in this directory as `jh85`; nothing was pushed. `tai-shogi-step2-build.zip` was in the directory; it is not part of the task and was left untracked.

## 2. Findings

Each finding names the Lean theorem or the golden record that shows its example. Classes: C contradiction, G gap, M document–data mismatch, W wording.

### C. Contradictions

None.

### G. Gaps

#### G1. Does the piece promote when its move ends the game? (§4, §5.6, §6)

§6: "The game ends the moment the last royal is captured, and the rest of a multi-landing move is not played. The move is recorded with the landings actually made." §4: a piece promotes "after the move is finished … if it captured at least one piece at any landing". Read together, the move with the landings actually made is a finished move with a capture, so the piece promotes (or converts). The text does not say this in so many words, and Shogitter's engine does otherwise.

- **Example** (`game_ends_inside_a_move`; golden position `last-royal`, game `last-royal-inside-a-move`): Sente Lion dog `13m`, Gote Crown prince `13l` (Gote's only royal), Gote Pawn `13k`. In the model the move is `13m13l+` and the final position has `+LD` on `13l`. In Shogitter's engine the move is `13m13l` without promotion and the piece stays a Lion dog.
- Shogitter promotes when the capture is at a landing after which the move could not go on, and does not when it could: a Horned falcon that takes the last royal at landing 1 stays a Horned falcon, at landing 2 it becomes a Gold general; a Lion stays a Lion at its first step and becomes a Furious fiend by its leap (`scripts/compare_shogitter.py --cases`).
- **It affects** the `+` of the last move of a game and the last position of a record. It does not affect who wins, perft counts, or any position in which the game goes on.
- **Options**: (a) the piece promotes or converts as on any capture — the model; one rule, and the result does not depend on whether the table had a longer sequence; (b) Shogitter's behaviour.
- **Recommendation**: (a), stated in §6 ("the piece promotes or converts as after any move"), and one more row in §8.2. If (b) is chosen, `<plus>` and the board change on those of the 178 move lines of `golden/` with `<ends>` = 1 where a piece with a line or lion move captures at a landing that is not the end of its sequence.

#### G2. The Emperor and the last royal (§5.5 rule 2, §6)

The reason given for the test is that "the Emperor could … be recaptured". When the captured piece is the enemy's last royal the game ends with the capture and nothing can be recaptured. Rule 3 makes no exception, so the model applies the test: an Emperor cannot capture a protected Crown prince even when it is the last royal.

- **Example** (`emperor_cannot_take_protected_last_royal`; golden `emperor-last-royal`): Sente `EM 13y`; Gote `cp 13a`, `go 12a`. `13y13a` is not a move.
- Shogitter's engine agrees (`--cases`: "the Emperor and a protected last royal").
- **Recommendation**: keep, and add half a sentence to rule 3: "also when the captured piece is the last royal".

#### G3. The move limit: unit and order (§6 "Move limit", §9.1-8)

The limit is not set, and the text does not yet say what is counted or what happens when the limit and another end condition meet on the same move.

- **Model**: the limit is a parameter (`GameState.status R (limit : Option Nat)`, `tai --limit N game`). It counts plies (moves by either side) from the start of the game record. The other end conditions are looked at first: capture of the last royal, then the fourth occurrence, then no legal move, then the limit.
- **Example** (`move_limit`; golden games `move-limit`, `move-limit-and-repetition`, `move-limit-and-royal-capture`): with a limit of 12 and a fourth occurrence at ply 12, the result is that of the repetition rule.
- **Recommendation**: when the limit is set, say "N moves by either side in total" (or by each side) and "a game that ends by another rule on the last move ends by that rule".

#### G4. The English Wikipedia option and the SFEN (§4 "Option", §7.3)

§7.3 says a `+` on "any of the 5 kinds that cannot promote" is an error, and that a `+XX` is the piece that `XX` promotes to. Under the option 57 kinds do not promote, and the SFEN does not record which table a position was written under.

- `+OR` is a Bat under the default table and a Wizard stork under the option; it is the only notation that changes its meaning (`plus_or_depends_on_table`, `j8_option_differs`). The 35 other `+XX` of the option mean the same piece under both tables.
- **Model**: `Rules.enWiki`. A `+` on one of the 57 kinds is an error for the reader; conversion (§5.6) applies to every piece as under the default table, so a Pawn that captures a Deva still becomes `+DV` with a `+` (`conversion_under_option`); the royals are the same three notations (`j6`).
- **Not settled by the text**: whether a reader under the option refuses `+PA`; how a position file says which table it uses.
- **Recommendation**: state the three points above in §4, and name the table outside the SFEN (an engine option), not in it.

#### G5. §8.2 does not list every difference from Shogitter

Two more were found by running the engine on hand-made positions (§7 of this report): the promotion of G1, and the `+` of W2. A third point is not a difference of rules but matters for "compared … move by move (perft)": the engine lists one move per path and does not merge moves with the same result. In the initial position it lists 307 moves, which lead to 304 different positions (the three extra are the Lion dog's `2 3`, the same move as `3`: `p12_initial_position`).

- **Recommendation**: add the two rows, and a sentence that Shogitter's counts are by path unless positions are merged.

### M. Document against data

| # | Where | Mismatch | Shown by | Suggested fix |
| --- | --- | --- | --- | --- |
| M1 | §8.2, §9.4, JSON `notes.shogitter_move_text` | §9.4 and the JSON note say the Shogitter move is given wherever a move departs from Shogitter. §8.2 has six rows; the JSON has the field for five. The Furious fiend `+LI` is a promoted form and `promoted_only` has no such field | `d11_result` | Add `shogitter_move_text` to the Furious fiend entry of `promoted_only` |
| M2 | JSON `board` | A Gote piece is written `gote:LA`, a Sente piece `GB` with no prefix. `notes` does not describe the values | `s2_ok` | Describe it in `notes`, or write `sente:` too |
| M3 | §3.2, JSON `promoted_only` | The promoted form of the Kirin is "Great dragon (promoted form)" in the document and "Great dragon" in the JSON (with `also_initial_kind: true`). Two kinds with different moves share one name and one kanji | `d5_ok`, `j1_ok`, `great_dragons` | Leave; or use the document's name in the JSON |
| M4 | JSON `notes.sfen` | "+ marks a promoted or converted piece by its origin code". A converted piece is written `+DV` or `+DS` whatever it was (§3.2, §7.3), not by its origin | `p8_named_cases` | "by its origin code; a converted piece is `+DV` or `+DS`" |
| M5 | §7.2 | "91 of the 93 codes are the codes of the same pieces in `jh85/taikyokushogi2`": true by name. By kanji 88 are identical; `DH`, `DK` and `DE` are written 竜馬, 竜王, 醉象 here and 龍馬, 龍王, 酔象 there. `EM` and `HD` are not used there. No English name differs | `scripts/check_codes.py` | Leave, or use one form of the kanji across the projects |

Everything else agrees (§8 of this report).

### W. Wording

| # | Where | Point | Shown by | Suggested fix |
| --- | --- | --- | --- | --- |
| W1 | §5.6, last bullet | "A Deva that captures any other piece promotes to Teaching king." If "other" means other than a Deva, a Deva that captures a Dark spirit becomes a Teaching king, against the second bullet (every capturing piece becomes a Buddhist spirit). The model reads "other than the four pieces of this section": Deva × Dark spirit gives `+DS`, Dark spirit × Deva gives `+DV`. Shogitter's engine does the same | `conversion_cases` (`22m21l+`), `p8_named_cases`; `--cases` | "A Deva that captures a piece other than these four promotes to Teaching king …" |
| W2 | §7.5 "Trailing `+`" | "The moving piece changes kind." Four captures convert a piece into the kind it already is: `+DV` × `DV`, `+DV` × `+DV`, `+DS` × `DS`, `+DS` × `+DS`. By the text they have no `+`; Shogitter's engine sets its promotion flag on them | `p8_capture_without_plus`, `conversion_cases` (`17m17l`); `--cases` | Add the example to §7.5, and a row to §8.2 |
| W3 | §4 "One promotion only", §9.3 | "A promoted piece never reverts and never promotes again." It can still convert, and a converted piece can convert again: `+PA` × `DV` gives `+DV`, then × `DS` gives `+DS`, any number of times. "Promotion stops after one step" is true of promotion only | `p3_promotion_once`, `p8_named_cases` | "… never promotes again. It can still convert (5.6)." |
| W4 | §5.5 rule 4 | "this includes a later landing, after it has captured another piece at an earlier landing." The clause never changes the answer: every square that a lion move or a line move reaches at a later landing, it also reaches as its only landing | `lion_later_landing`, `line_later_landing` | Leave, or shorten to "at any landing" |
| W5 | §6 "Check" and "Repetition" | The definition of check is complete, but its consequences with an Emperor are worth a sentence. A side whose only royal is unprotected is in check for as long as the opponent has an Emperor, so every move of the opponent "gives check"; both sides can be in check at once | `perpetual_check_by_emperor`, `emperor_captures_emperor`; golden games `perpetual-check-by-emperor`, `mutual-check-by-emperors` | Add: "A capture by the Emperor counts when rule 5.5 allows it" |
| W6 | §7.1 "Board" | "A run of empty squares is a decimal number." It should say that two numbers cannot follow each other, so that digits that run together are one number: `cp1212` is one piece and 1,212 squares, not 12 + 12 | `sfen_reader`; `golden/sfen.txt` | "Digits that follow each other are one number" |
| W7 | §7.1 | "Third field: Always `-`" and "Move number: For information only" do not say what a reader does with other values. The model does not look at either field | `sfen_reader_lenient` | Say "a reader ignores both fields", or make another third field an error |
| W8 | §9.2 | "Shogitter's Emperor rule … was not confirmed by running the engine." It is confirmed now: the engine allows `1e1c` in the example of §5.5, and in 12 games all 49 Emperor captures that it allows and §5.5 does not are captures that the test before the move allows | `--cases`; §7 of this report | Update the sentence |

## 3. Status of the properties in §9.3

"General" means a proof for every board size, both promotion tables, every board or position and every legal move; no positions are enumerated. "Exhaustive" means evaluation over all of a finite set (the 93 codes, the 181 notations, the 625 squares).

| # | Property | Status | How |
| --- | --- | --- | --- |
| 1 | 25 squares in every rank, 177 pieces per side, Gote's setup is Sente's rotated by 180 degrees | **Holds** | Exhaustive: `p1_initial_setup` |
| 2 | The 93 codes are unique, and each `+XX` determines exactly one piece | **Holds** | Exhaustive: `p2_notations` (181 notations, each parses back to its piece; 129 under the option). `+OR` depends on the table (G4) |
| 3 | Promotion stops after one step, and the move of every promoted form is defined | **Proved in general**; the second part exhaustive | `p3_promotion_once`, `p3_promoted_cannot_promote`; `p3_every_kind_moves` (all 119 kinds). Conversion is not promotion and can repeat (W3) |
| 4 | The landing sequences of 5.2 are closed under truncation | **Holds** | Kernel evaluation: `p4_prefix_closed`. Also `p4_closed_form`: the two tables are exactly the sequences of steps along the line whose lengths add up to at most 2 and 3 |
| 5 | The Emperor's test terminates and does not depend on itself | **Holds by construction**, and proved | The test is three definitions without recursion (`attacked`, `emperorMayCapture`, `emperorPaths`); Lean accepts them with no termination argument. `p5_emperor_has_no_raw_path` (general): a piece with the Emperor's move has no move in the function the test uses |
| 6 | The test after the move is at least as strict as the test before it | **Proved in general** | `emperor_after_implies_before` (= `p6_after_at_least_as_strict`). The other direction fails, as §5.5 says: `emperor_example`; 54 of 3,081 sampled captures (`emperor_tests_differ`) |
| 7 | A side never has more than 3 royals, and a game that ends by capture ends with exactly one side at 0 royals | **Proved in general** | `p7_at_most_three_royals` (all positions reachable from the initial position); `p7_capture_end_one_side_at_zero` (the side that moves keeps a royal) |
| 8 | Conversion and promotion never apply together, and the kind after a move is determined uniquely | **Proved in general** | The piece after a move is a function of the piece and the pieces it captured, in order (`outcome`); `p8_outcome`: it is the piece unchanged, the piece promoted, or `+DV` / `+DS`. `p8_outcome_matches_text`: equal to a second formulation written from §4 and §5.6, exhaustively |
| 9 | The move notation determines the result uniquely, also for a hook move with two paths | **Proved in general** | `p9_notation_determines_result`: two valid moves with the same start square and landing squares are equal |
| 10 | Can a position with no legal move occur? | **Yes** | `stalemate_reachable`: replay of an explicit game of 468 plies; the same game is in `golden/games.txt`. Only a side without an Emperor can be in such a position: `p10_emperor_has_move` (general) |
| 11 | A side that loses by having its royals captured was in check immediately before | **Proved in general** | `p11_loser_was_in_check` |
| 12 | The initial position has 304 legal moves | **Holds** | `p12_initial_position`, `perft_initial`; Python; and Shogitter's engine (307 paths, 304 results) |

Notes.

- **Item 6.** The two tests ask the same question of two boards that differ in one square: the Emperor's start square, occupied before the move and empty after it. The proof is that taking a piece off the board never takes a move away from another piece (`rawPaths_mono`): no move of this game needs a piece to be present. This would fail for a game with a move that must jump exactly one piece; the flying slide and the jumps of §5.2 jump "any number" and "any piece", including none.
- **Item 7.** A royal is `EM`, `CP` or `+DE`, so its code is `EM`, `CP` or `DE`. Promotion keeps the code; conversion gives the code `DV` or `DS` and never applies to a piece with one of the three codes. So the number of pieces of a side with one of these codes cannot grow (`count_pot_le`), and it is 3 at the start.
- **Item 10.** `scripts/find_stalemate_game.py` builds the game. Both sides capture whenever they can; Sente keeps a Crown prince, an Iron general, a Knight and a Pawn, which walk to `1a`, `2a`, `1b`, `2b`; Gote is left with its Emperor. The play is cooperative; the result shows only that the rule "No legal move" can apply. In the final position Sente is also in check, so Shogitter (a loss only when not in check, §8.2) reports the game as still going with no move to play (`--cases`).
- **Item 11** uses the rule that a multi-landing move stops at the capture of the last royal: the capturing move is itself a legal move that captures all royals.

## 4. The points of §9.1

| # | Point | Precise enough to implement? | Conflicts? |
| --- | --- | --- | --- |
| 1 | Poisonous serpent: `F!2 BL!2 BR!2` as leaps | Yes. `!` is defined in §3, and the JSON string parses to three leaps (`j4_ok`) | None. In the initial position it has no move under either definition (`shogitter_differences_initial_position`) |
| 2 | Perpetual check, check with several royals | Yes. Both implementations give the same result on every game compared. Two readings were needed: the first position of a game record is its first occurrence, and the cycle is every move after the first occurrence | None. With an Emperor the rule has effects that the text does not mention (W5) |
| 3 | No legal move: the side to move loses | Yes | None. It can occur (§9.3 item 10), only for a side without an Emperor. Differs from Shogitter when the side is in check, as §8.2 says |
| 4 | Conversion: the piece captured last decides | Yes, with "last" = the order of the landings. A square is captured at the first landing on it | None. Shogitter's engine gives the same piece in every case tried. It makes `1 2 1` and `2 1` of §5.2 different moves when the two squares hold a Deva and a Dark spirit (`lion_dog_order_of_capture_matters`) |
| 5 | A converted piece is `+DV` or `+DS`; `+` marks promotion and conversion | Yes. Each of the 181 notations is one piece (`p2_notations`) | W2 (`+` when the kind does not change), G4 (the option) |
| 6 | `EM` and `HD` are new codes | Yes | None; neither is used in the Taikyoku data (M5) |
| 7 | Line multi-step move: `1 3`, `2 1`, jumping enemy pieces | Yes. The tables are complete under one closed description (`p4_closed_form`) | None |
| 8 | Move limit | Not yet: G3 | — |

## 5. The points examined closely

### Emperor (§5.5)

- **Well defined and terminating**: §9.3 item 5. The executable test equals the literal reading of rule 3 (play the capture, look at every valid move of the opponent) on 2,300 sampled positions (`emperor_test_agrees`).
- **Two Emperors**: an Emperor may capture the enemy Emperor exactly when no other enemy piece protects it. If both are unprotected the side to move captures (`emperor_captures_emperor`); in the initial position both are protected and no move captures anything (`p12_initial_position`).
- **Check by an Emperor**: follows from the definition, W5.
- **After against before**: §9.3 item 6. No position exists in which the capture is allowed after the move and not before it; this is a theorem, so no sampled count of "the other direction" is given.
- **Empty squares**: the Emperor may move to any empty square, attacked or not, and its own square is not one, so it cannot pass (`emperor_moves`). A side with an Emperor therefore always has a legal move.
- **Special attackers**: a recapture by a hook move round a corner, by the flying slide over pieces, by a landing that jumps pieces and by a leap all count; a slider behind another piece does not (`emperor_special_attackers`, `emperor_blocked_attacker`).

### Conversion and promotion together (§5.6)

The piece after a move is `outcome R p victims`: no capture, no change; a royal (and `DE`) promotes if it can and otherwise stays; any other piece becomes `+DV` or `+DS` if it captured one of the four pieces, by the one captured last; otherwise it promotes if it can.

| Case | Result | Theorem |
| --- | --- | --- |
| A Lion captures a Deva and then a Pawn | `+DV` (not a Furious fiend) | `conversion_with_two_captures` |
| A Lion captures a Deva and a Dark spirit | `+DS`; in the other order `+DV` | same |
| `DE`, `CP`, `EM` capture a Deva | `+DE`, `CP`, `EM` | `conversion_cases` |
| A Deva captures a Dark spirit | `+DS` (W1) | same |
| A promoted piece (`+PA`) captures a Deva | `+DV` | same |
| A Teaching king captures a Deva; a Dark spirit | `+DV` with no `+` (W2); `+DS` | same |

The `+` of the move is `after ≠ before`, so the kind after the move and the `+` are always determined (§9.3 items 8 and 9). 16,477 of the 181 × 181 (piece, captured piece) pairs leave the piece as it was (`p8_capture_without_plus`).

### Canonical moves (§7.5)

- `2 3` is the same move as `3`, and `1 2 1` the same as `2 1`, unless captures make them differ (`lion_dog_alone`, `lion_dog_all_sequences`, `lion_dog_order_of_capture_matters`). A Lion alone has 88 valid strings and 25 moves; a Lion dog 80 and 25.
- "Same move, whichever piece": one pass per position, and one igui for two pieces that capture the same piece and stay unchanged (`igui_and_pass`, `igui_by_either_piece`).
- **The canonical string is unique**: of the valid strings with the same result, the fewest landings and then ASCII order pick one, since two different strings are never equal.
- **Every valid string maps to exactly one listed move, no two listed moves lead to the same position, and every canonical string reads back to its move**: checked on sampled positions by comparing the boards that the moves produce, written as SFEN (`canon_random_positions`, `canon_special_positions`, `canon_small_board`, `canon_examples`, `reader_maps_every_valid_string_to_its_move`): 160 positions of the real board, 10,000 of small boards. No general proof.
- A string with the wrong `+`, and a string that goes on after the capture of the last royal, are not valid.

### Two symbols on one direction

Five kinds have them (`kinds_with_two_symbols_on_one_direction`): the Great dragon `GD` (`L*` and `L!2 L!3`), the Donkey (`F1` and `F!2`), the Teaching king (slides and `&3`), the Buddhist spirit (slides and the lion move), the Furious fiend (the lion move and `&3`). The same string can come from two symbols; by §9.3 item 9 its result is the same. Examples: `great_dragons`, golden `line-teaching-king`, `line-furious-fiend`, `lion-buddhist-spirit`.

### Pieces without a move, and no legal move

- Alone on the board, nine notations have no move from some square (`p10_stuck_pieces`, exhaustive over 181 notations and 625 squares): `PA`, `LA`, `ST`, `IR`, `WO`, `RL` on the last rank, `KN` on the last two ranks, and the promoted pieces `+ST` and `+IR` on the last rank. The last two can never change again except by conversion.
- **Can it arise in play?** Yes, §9.3 item 10.

### Repetition

- With two or three royals, check needs one move that captures all of them: a Lion dog in front of two or three royals in a line gives check, a Rook that attacks one of two does not (`check_with_several_royals`; golden `check-two-royals`, `check-one-of-two`, `check-three-royals`).
- With an Emperor: W5.
- Perpetual check, a draw without check, check on some moves only, the same position reached by different strings for a pass: golden games.

### SFEN

- **One board string per position**: the writer is a function, and the reader takes a maximal run of digits as one number and refuses a leading zero, so no other string reads as the same rank. Writing and reading back gives the same position on 300 sampled positions and the initial one (`sfen_roundtrip`). The injectivity of the reader is argued here, not proved.
- **Every `+XX` names exactly one piece**: §9.3 item 2, for a given promotion table (G4).

## 6. Readings the model had to choose

| Topic | Reading | Finding |
| --- | --- | --- |
| Promotion when the move ends the game | The piece promotes or converts as on any capture | G1 |
| A string that continues after the capture of the last royal | Not a valid string; the shorter one is | — (§6) |
| Emperor and the last royal | The test applies | G2 |
| Emperor's own square | Not a destination: no pass | — |
| "A move that captures the piece on the destination square" | Any valid path that lands on the square | W4 |
| Check by an Emperor | A capture that §5.5 allows | W5 |
| Order of capture | The order of the landings; a square is captured at the first landing on it | — |
| Deva × Dark spirit | Conversion: `+DS` | W1 |
| `+` | Written exactly when the piece after the move is not the piece before it | W2 |
| The option | `+` on a kind that does not promote under the option is an error; conversion as under the default table | G4 |
| "Great dragon" in the option table | The promoted form (`+KR`), as §4 says the two tables agree except for the Old rat | M3 |
| SFEN digits | A maximal run of digits is one number | W6 |
| SFEN fields | Exactly four fields; the third field and the move number are not looked at | W7 |
| First occurrence | The starting position of the game record counts as an occurrence | — |
| "Between the first and the fourth occurrence" | Every move after the first occurrence, up to the move that produces the fourth | — |
| Order of end conditions | No royals, then fourth occurrence, then no legal move, then the move limit. The second and third cannot both apply | G3 |
| Move limit | A parameter; counted in plies | G3 |
| `!(x,y)` | x to the right and y forward, as `notes.move_text` says | — |
| `*` | To the edge of the board | — |

## 7. Comparison with Shogitter's engine (optional item)

`na2hiro/haitaka-variants` at `4cb91f0` was built with `--features taishogi` (it builds in under a minute) and driven through its JSON interface by `scripts/compare_shogitter.py`.

**Games.** 12 pseudo-random games of up to 500 plies were played in both implementations at once, choosing moves that both allow. At every position the engine's move list was compared with the valid strings of the specification and with the same list after switching the points of §8.2 to Shogitter's side (the moves of `TS`, `PN`, `NK`, `GU`, `VR`, `+LI`, and the Emperor's test before the move).

| | |
| --- | --- |
| Positions compared | 5,815 |
| Engine moves compared | 1,441,754 |
| Positions where the engine's list equals the specification's | 1,280 |
| Differing moves by one of the six pieces of §8.2 | 44,893 |
| Emperor captures that only the engine allows | 49 |
| Differences left after the switch | **0** |

So on these positions the only differences are the ones §8.2 lists. No position of the games had a Lion capture to which the lion rules apply, so those rules were not exercised there; a hand-made position shows that the engine applies them.

**Hand-made positions** (`--cases`; 16 positions):

- Same as the model: Deva × Dark spirit and Deva × Pawn; the order of capture with a Lion dog; royals and the Drunk elephant capturing a Deva; the Emperor and a protected last royal; Emperor against Emperor; no pass for the Emperor; a move cannot go on after the capture of the last royal; a move goes on after a royal that is not the last.
- As §8.2 says: the Emperor's capture in the example of §5.5; a Lion cannot capture a protected Lion two squares away; a side with no legal move and in check does not lose (the engine reports the game as going on, with no move).
- **Not in §8.2**: the promotion flag when a converted piece captures a piece of its own kind (W2); no promotion when the last royal is captured at a landing from which the move could go on (G1).

**Counts.** The engine lists 307 moves in the initial position (one per path), which lead to 304 different positions; counting different positions after two plies from the engine's own lists gives 92,675, the model's perft 2. The engine's `docs/taishogi.md` states 304 and 92,676 for its independent perft; I did not find where the one extra comes from and did not pursue it.

The engine is not part of this repository and nothing was copied from it.

## 8. Document against data

`scripts/gen_data.py` writes three Lean files: the JSON as data (`Tai/Generated/Pieces.lean`), the `.sfen` file (`StartPos.lean`), and every table and list of the document as text (`SpecDoc.lean`). `Tai/Checks/Data.lean` compares them. Each check returns the list of problems it finds; the theorem states that the list is empty, or, for `d11`, the one entry it has.

| Check | What is compared | Result |
| --- | --- | --- |
| J1–J3 | The JSON by itself: 93 distinct codes, names, kanji, Shogitter ids; 26 promoted forms; `promotes_to`, `same_move_as`, `notation` and `written_as` are consistent with each other | Agree |
| J4, J5 | Every move string, parsed a second time in Lean, equals the structured move the script produced; shape of the moves | Agree |
| J6–J8 | Royals, the two converted pieces, the option table (36 codes; differs from the default table for the Old rat only) | Agree |
| J9, J10 | The landing sequences; `notes` | Agree |
| S1, S2 | `.sfen` = JSON `startpos` = JSON `board` | Agree (M2) |
| D1 | §2: 25 × 25, 177 and 354 pieces, 93 kinds, the Emperors' squares, the 8 ranks of a camp, 25 Pawns, the Go-betweens on files 18 and 8, the 9 empty ranks | Agree |
| D2 | §2 diagram, all 200 cells | Agree |
| D3, D4 | §3.1: every row (code, name, kanji, count, move, promotion) against the JSON; the order of the rows; the numbers in the headings; the counts add up to 177 and equal the initial position | Agree |
| D5 | §3.2: all 26 rows; 27 notations | Agree (M3) |
| D6 | §4: the 5 kinds that cannot promote, 49 to Gold general, 88 of 93, the option table and "the same result except the Old rat" | Agree |
| D7, D8 | §5.1–§5.5: the landing sequences; which pieces have a line move, the lion move, a hook move, the flying slide, the Emperor's move, and their directions | Agree |
| D10 | §7.4 SFEN = the `.sfen` file | Agree |
| D11 | §8.2 table against the JSON | M1 |
| D12 | §8.3: the 14 adopted moves written as move strings | Agree |
| D13 | §2: the 13 pairs of mirror squares with different kinds are exactly the list, in order | Agree |
| D14 | §5.7: the 9 handed kinds; no promoted form is handed | Agree |
| D15 | Other counts of the prose | Agree |
| — | §8.2: "in the initial position none of these points changes the list of legal moves" | Holds (`shogitter_differences_initial_position`) |
| — | §6: "only pieces with the lion move or a line multi-step move can capture more than one piece" | Proved (`p11_multi_capture`) |
| — | §6: "two Pawns of one side never stand on the same file" | The facts it rests on hold (`pawns_stay_on_file`); not proved for reachable positions |
| — | §5.2: "up to two pieces (`&2`) or three pieces (`&3`)" | `p4_max_captures` |

## 9. Cross-check and golden data

`scripts/crosscheck.py` is a second implementation, in Python, written from the text of the specification: it reads `tai_pieces.json` and the `.sfen` file directly, and shares no code and no generated data with the Lean model. Its Emperor test is a direct geometric test, not a search through moves (checked against the search on 300 positions: `--selfcheck`), and it finds the moves with the same result by comparing boards.

| Run | Positions | Moves | Other valid strings | Mismatches |
| --- | --- | --- | --- | --- |
| Default table: 8 games of 400 plies, 300 random placements | 700 | 588,778 | 79,458 | 0 |
| English Wikipedia table: 4 games, 300 random placements | 500 | 535,948 | 81,038 | 0 |
| `golden/` (all files) | 725 positions, 20 games, 36 SFEN strings | 407,824 | 1,186 | 0 |
| Perft 3, below each of the 304 first moves | — | 28,481,873 | — | 0 |

Compared for every move: the string, the `+`, the captured squares, whether it ends the game, the position after it; and for every position whether each side is in check.

`golden/` is described in `golden/README.md`. The hand-picked positions cover the list of the task: the Emperor examples of §5.5, an Emperor capturing the enemy Emperor, every landing sequence of §5.2, igui and pass, the hook move including the Peacock, the Free bear's flying slide, the two forms of the Great dragon, conversion in each case of §5.6, a game-ending capture in the middle of a multi-landing move, pieces with no move left.

## 10. What is not proved, and what is trusted

- **`native_decide`** is used in 95 theorems, all in `Tai/Checks/`: the comparisons of data and document (they compare strings), the sampled checks, the examples, the replay of the 468-ply game, perft. They trust the Lean compiler in addition to the kernel. `#print axioms` shows no other axiom anywhere: the general theorems depend on `propext`, `Quot.sound` and, for some, `Classical.choice`. Ten theorems are decided by the kernel (`decide +kernel`), among them the three facts about the data that the royal proofs use.
- **General proofs exist for**: §9.3 items 3, 5 (in part), 6, 7, 8, 9, 11, the Emperor's side always having a move, and "more than one capture needs the lion move or a line move". Item 7's bound of 3 rests on one evaluated fact, the three potential royals of the initial position.
- **Sampled only**: the three properties of the canonical move list (§5 above), the agreement of the Emperor's test with its literal reading, the SFEN round trip.
- **Argued, not proved**: that the board is never full (354 pieces at most, since no move adds a piece); that no two board strings read as the same position.
- **Trusted**: `scripts/gen_data.py`, which turns the JSON and the document into Lean data. Its reading of the move strings is checked by a second parser in Lean (`j4_ok`); its reading of the document is checked only in that every table then agrees with the JSON. The lists of pieces in checks D7 and D8 were typed by hand from §5.1–§5.4.
- **The model is one reading of the text.** The Python implementation is a second one by the same reader; the readings of §6 above were made the same way in both.
- **Not examined**: whether the rules are historically right (§8.3, §9.2), and the playing strength of anything.

## 11. Decisions needed

| # | Question | Model | Changes in `golden/` if decided otherwise |
| --- | --- | --- | --- |
| G1 | Promotion when a multi-landing move ends the game | Promotes | `<plus>` and final board of such moves |
| W2 | `+` when a converted piece captures a piece of its own kind | No `+` | The `+` of those moves |
| W1 | Deva × Dark spirit, Dark spirit × Deva | Conversion | The piece after those moves |
| G4 | SFEN and the option | Per table | `positions-enwiki-*` |
| G3 | Move limit | Parameter, plies, last in order | The `move-limit` games |
| G2 | Emperor and the last royal | Test applies | `emperor-last-royal` |

G2 and W1 already agree with Shogitter; G1 and W2 do not.

## 12. The project

```text
tai_spec_en.md, tai_pieces.json, tai_startpos.sfen   the input (unchanged)
Tai/Basic.lean, Pieces.lean, Board.lean              squares, pieces, promotion and conversion, SFEN
Tai/MoveGen.lean                                     moves of every symbol of §3, Emperor, canonical list
Tai/Game.lean, Start.lean                            end of the game, repetition, move strings, perft
Tai/Generated/                                       written by scripts (do not edit)
Tai/Proofs/Lists.lean, Generators.lean               what the generators return
Tai/Proofs/Theorems.lean                             notation, royals, check, promotion
Tai/Proofs/Emperor.lean                              the test after the move implies the test before it
Tai/Checks/Data.lean                                 document and data (§8 above)
Tai/Checks/Properties.lean                           §9.3
Tai/Checks/Examples.lean                             hand-picked positions
Tai/Checks/Emperor.lean, Canonical.lean              sampled checks, perft 1 and 2
Tai/Checks/Stalemate.lean                            the 468-ply game
Main.lean                                            `lake exe tai` (prints what golden/ is made of)
scripts/gen_data.py                                  JSON, .sfen and document to Lean data
scripts/crosscheck.py                                the second implementation, and the comparison
scripts/make_golden.py                               golden/
scripts/find_stalemate_game.py                       the 468-ply game (Generated/StalemateGame.lean)
scripts/compare_shogitter.py                         comparison with Shogitter's engine
scripts/check_codes.py                               §7.2 against the Taikyoku data
golden/                                              test data; format in golden/README.md
```

```sh
lake build                                  # everything, about 3 minutes from clean; no warnings
python3 scripts/gen_data.py                 # regenerate Tai/Generated from the three input files
python3 scripts/crosscheck.py               # Lean against Python on sampled positions
python3 scripts/crosscheck.py --enwiki
python3 scripts/make_golden.py              # golden/, with perft 3
lake exe tai perft tai_startpos.sfen 2
```

The promotion table is the field `enPromo` of `Rules` (`Rules.std`, `Rules.enWiki`; `tai --enwiki`), and the board size is a field too, which the sampled checks use for small boards. The move limit is the argument `limit` of `GameState.status` (`tai --limit N`).
