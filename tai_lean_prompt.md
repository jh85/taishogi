# Task: check the Tai shogi specification with Lean 4 (step 3)

## Context

I am building a rules engine and later an AlphaZero agent for Tai shogi (泰将棋), a 25×25 historical shogi variant, and I will estimate its state-space complexity. Step 2 produced a provisional specification. Your task is step 3: formalise it in Lean 4 and find contradictions, gaps and ambiguities before any engine code is written.

The same process was run for Taikyoku shogi. Its repository, https://github.com/jh85/taikyokushogi2 (public), contains the Lean project (`Taikyoku/`, `lakefile.toml`, `lean-toolchain`), the scripts, `golden/` and `REPORT.md`. Use it as the model for the layout, the level of rigour and the form of the report. The Tai shogi specification follows the same structure and notation as `taikyoku_spec_en.md`, so much of the model can be adapted. The rules differ, though, and nothing should be carried over without checking it against the Tai shogi text.

## Input files (in this directory)

- `tai_spec_en.md`: the specification. It is the authority.
- `tai_pieces.json`: the piece data (codes, names, counts, move strings, promotions, the English Wikipedia promotion option, the landing sequences of section 5.2, the initial position).
- `tai_startpos.sfen`: the initial position.

Do not change these three files. Propose changes in the report.

## What is different from Taikyoku shogi

- No promotion zone. A piece promotes when it captures, and promotion is compulsory (section 4).
- The Emperor (section 5.5): any empty square; a capture only if the Emperor could not be recaptured by an enemy piece other than the enemy Emperor, judged on the position after the capture.
- Conversion (section 5.6): a piece that captures a Deva, Teaching king, Dark spirit or Buddhist spirit becomes a Teaching king or Buddhist spirit, with exceptions for royals and the Drunk elephant.
- The line multi-step move `&2` / `&3` (section 5.2) replaces the Free eagle tables. There is no range capture and no `~3`.
- Royals are the Emperor `EM`, the Crown prince `CP` and `+DE`.
- A piece may be left on a square from which it cannot move.
- The move limit is not set yet. Leave it as a parameter.

## Work to do

1. **Lean project.** Lean 4 with the toolchain of `taikyokushogi2`, no external libraries. Generate the Lean data from the JSON and the `.sfen` with a script, as `scripts/gen_data.py` does there, and extract the tables of the specification with a second script so that document and data can be compared.
2. **Executable model.** Board, pieces, move generation for every move symbol of section 3, the Emperor's test, promotion and conversion, the end of the game, repetition with the check definition of section 6, canonical move strings and perft as defined in section 7.5, the SFEN reader of sections 7.1 and 7.3. Implement the default promotion table and the English Wikipedia option.
3. **Document against data.** Every code, name, kanji, count, move string and promotion in the tables of sections 3.1 and 3.2 against the JSON; the diagram of section 2 and the SFEN of section 7.4 against `tai_startpos.sfen`; every statement in the prose that can be computed (counts, lists of pieces, examples).
4. **Section 9.3.** For each property: proved in general, holds on all samples, or false with a counterexample. Say which.
5. **Section 9.1.** These points were filled in without a source. For each, say whether the text is precise enough to implement and whether it conflicts with anything else.
6. **Independent cross-check.** A second implementation in Python written from the text, compared with the Lean model on sampled positions: move strings, captured squares, promotion or conversion, resulting position, check. The specification says the initial position has 304 legal moves; confirm it and give perft 2 and 3 if they are within reach.
7. **Golden data** for the engine tests of the next step, in the form of `golden/` in `taikyokushogi2`: perft, sampled positions with their full move lists, hand-picked positions and a few games. The hand-picked positions should cover at least the Emperor examples of 5.5, an Emperor capturing the enemy Emperor, every landing sequence of 5.2, igui and pass, the hook move including the Peacock, the Free bear's flying slide, the two forms of the Great dragon (`GD` and `+KR`), conversion in each case of 5.6, a game-ending capture in the middle of a multi-landing move, and a piece with no move left.

## Points I want examined closely

- **Emperor.** Is the test well defined and terminating? Can two Emperors each capture the other? What does "check" mean when the attacker is an Emperor? Is the claim of 9.3 true that the test after the move is never more permissive than the test before the move? If you can find a position where the two tests differ in the other direction, that is a finding.
- **Conversion and promotion together.** A Lion that captures a Deva and then a Pawn; a Lion that captures a Deva and a Dark spirit in one move; a Drunk elephant, a Crown prince or an Emperor capturing a Deva; a Deva capturing a Dark spirit; an already promoted piece capturing a Deva. Is the kind of the moving piece after the move always determined, and is the `+` of the move string always determined?
- **Canonical moves.** `2 3` and `3` of a line multi-step move can give the same position, as can different lion paths. With "same move, whichever piece" (7.5), check that the canonical string is unique and that every valid string maps to exactly one listed move.
- **Two symbols on one direction**, as in `L* ; L!2 L!3` for the Great dragon: is the result always the same whichever symbol is used?
- **Stuck pieces and no legal move.** Which pieces can become stuck, and can a position with no legal move arise in play?
- **Repetition.** The perpetual-check clause with two or three royals, and with an Emperor among them.
- **SFEN.** Does every position reachable in play have exactly one board string, and does every `+XX` name exactly one piece?
- Anything the text leaves to the reader. When you have to choose a reading to build the model, record it in a table "readings the model had to choose" and go on. Do not stop to ask.

## Optional, only if time allows

Shogitter's reference engine is https://github.com/na2hiro/haitaka-variants (Rust, commit `4cb91f0`, feature `taishogi`). Section 8.2 of the specification lists every intended difference from it. If it builds on this machine, compare legal move lists on positions where none of those differences can apply. Report any other difference as a finding. Do not spend long on this.

## Deliverables

- The Lean project, building from clean with no `sorry`, no warnings and no added axioms. Say where `native_decide` is used.
- `scripts/` and `golden/` with a README for the golden format.
- `REPORT.md` in the form of the Taikyoku report: a summary; findings classified as contradictions (C), gaps (G), mismatches between document and data (M) and wording points (W), each with the section, a concrete example, the Lean theorem or golden record that shows it, the options and your recommendation; the status of each property of 9.3; the readings the model had to choose; what is not proved and what is trusted.

## Rules

- Work in a new git repository in this directory. Commit as `jh85 <1856754+jh85@users.noreply.github.com>`. Do not add `Co-authored-by` trailers. Do not push.
- Do not edit the three input files.
- Report a problem in the specification rather than working around it silently.
- At the end, print a short summary: the number of findings by class, the ones that must be decided before the engine is written, and the perft values.
