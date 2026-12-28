/-
The initial position (spec §2, §7.4), read from `tai_startpos.sfen`.
-/
import Tai.Game
import Tai.Generated.StartPos

namespace Tai

/-- The occupied squares of the initial position; empty if the file did not parse
(`Checks/Data.lean` proves that it parses and has 354 pieces). -/
def startPieces : List (Sq × Piece) :=
  match parseSfen .std Gen.startposFile with
  | .ok sf => sf.pieces
  | .error _ => []

/-- The initial position: Sente to move. -/
def startPosition : Position := ⟨Board.ofList startPieces, .sente⟩

/-- The same position with an array-backed board, for fast evaluation. -/
def startPositionFast : Position := ⟨startPosition.board.freeze .std, .sente⟩

end Tai
