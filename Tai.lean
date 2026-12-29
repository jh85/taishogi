/-
Tai shogi: a Lean 4 model of the provisional specification (v0.5)
(`tai_spec_en.md`, with `tai_pieces.json` and `tai_startpos.sfen`).

* `Basic`, `Pieces`, `Board`, `MoveGen`, `Game`, `Start` — the executable model
* `Generated/*` — data produced by `scripts/gen_data.py`
-/
import Tai.Basic
import Tai.Generated.Pieces
import Tai.Generated.StartPos
import Tai.Generated.SpecDoc
import Tai.Pieces
import Tai.Board
import Tai.MoveGen
import Tai.Game
import Tai.Start
import Tai.Proofs.Lists
import Tai.Proofs.Generators
import Tai.Proofs.Theorems
import Tai.Proofs.Emperor
import Tai.Checks.Util
import Tai.Checks.Data
import Tai.Checks.Properties
import Tai.Checks.Examples
import Tai.Checks.Emperor
import Tai.Checks.Canonical
import Tai.Checks.Stalemate
import Tai.Checks.SecondPass
import Tai.Checks.ThirdPass
import Tai.Checks.FourthPass
import Tai.Checks.FifthPass
