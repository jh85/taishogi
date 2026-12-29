# Tai shogi: specification checked in Lean 4 (step 3), engine core in C++ (step 4)

A Lean 4 model of the provisional specification of Tai shogi (泰将棋, 25 × 25) in `tai_spec_en.md` (v0.5), with the checks that compare the document, the piece data `tai_pieces.json` and the initial position `tai_startpos.sfen`, an independent implementation in Python, test data for an engine, and the engine core: a move generator for both promotion tables, a mate checker, a random player and the game-length experiment.

- **`engine/`** — step 4: the C++ engine. `engine/README.md` (build, commands, formats), `engine/REPORT.md` (correctness, speed, the experiment, the suggested move limit), `engine/data/` (results of the experiment).
- **`REPORT.md`** — the check of v0.5, which changes wording only.
- **`REPORT-v0.4.md`** — the follow-up to step 4, on v0.4 of the specification: the move limit as a rule (10,000 plies), the sentences added after the engine step, and the check of perft 4 by Lean.
- **`REPORT-v0.3.md`** — the third pass of step 3, on v0.3: how the revision settles the points of the second pass, and what is new in the reworded sentences.
- **`REPORT-v0.2.md`**, **`REPORT-v0.1.md`** — the second and the first pass: gaps, mismatches and wording points, the status of each property of section 9.3, the readings the model had to choose, and the comparison with Shogitter's engine.
- **`golden/`** — perft counts, positions with full move lists, games, SFEN strings, for the default promotion table and for the English Wikipedia option; the format, and which file belongs to which table, is in `golden/README.md`.
- **`Tai/`** — the model (`Basic`, `Pieces`, `Board`, `MoveGen`, `Game`), general proofs (`Proofs/`) and checks by evaluation (`Checks/`; `SecondPass.lean` to `FifthPass.lean` for the text added in v0.2 to v0.5). `Tai/Generated/` is written by `scripts/gen_data.py` from the three input files.
- **`scripts/`** — data generation, the Python cross-check, the golden data, the comparison with Shogitter's engine.

Lean 4.36.0 (`lean-toolchain`), no external libraries. The engine is C++20 with the standard library only.

```sh
lake build                                  # about 3 minutes
lake exe tai perft tai_startpos.sfen 2      # 304, 92675
python3 scripts/crosscheck.py               # Lean against Python
python3 scripts/make_golden.py              # regenerate golden/

cmake -S engine -B engine/build && cmake --build engine/build -j
ctest --test-dir engine/build               # unit tests and golden/ under both promotion tables
```

The three input files are not edited here; proposed changes are in the reports.
