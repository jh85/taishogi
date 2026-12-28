# Tai shogi specification, checked in Lean 4 (step 3)

A Lean 4 model of the provisional specification of Tai shogi (泰将棋, 25 × 25) in `tai_spec_en.md`, with the checks that compare the document, the piece data `tai_pieces.json` and the initial position `tai_startpos.sfen`, an independent implementation in Python, and test data for an engine.

- **`REPORT.md`** — what was found: gaps, mismatches and wording points of the specification, the status of each property of its section 9.3, the readings the model had to choose, and the comparison with Shogitter's engine.
- **`golden/`** — perft counts, positions with full move lists, games, SFEN strings; the format is in `golden/README.md`.
- **`Tai/`** — the model (`Basic`, `Pieces`, `Board`, `MoveGen`, `Game`), general proofs (`Proofs/`) and checks by evaluation (`Checks/`). `Tai/Generated/` is written by `scripts/gen_data.py` from the three input files.
- **`scripts/`** — data generation, the Python cross-check, the golden data, the comparison with Shogitter's engine.

Lean 4.36.0 (`lean-toolchain`), no external libraries.

```sh
lake build                                  # about 3 minutes
lake exe tai perft tai_startpos.sfen 2      # 304, 92675
python3 scripts/crosscheck.py               # Lean against Python
python3 scripts/make_golden.py              # regenerate golden/
```

The three input files are not edited here; proposed changes are in the report.
