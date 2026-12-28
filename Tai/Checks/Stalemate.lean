/-
Spec §9.3: "Whether a position with no legal move can actually occur."

Yes. `Gen.stalemateGame` is a game of 468 plies from the initial position,
built by `scripts/find_stalemate_game.py`. The model replays it here: every
string is a legal move of the position it is played in, the game is not over
before the last move, and in the final position Sente is to move and has no
legal move.

The play is cooperative. The result shows only that the rule "No legal move:
the side to move loses" of §6 can apply.
-/
import Tai.Checks.Canonical
import Tai.Generated.StalemateGame

namespace Tai.Check
open Tai

/-- The game, replayed from the initial position. -/
def stalemateEnd : Option GameState :=
  (GameState.start startPositionFast).playStrings .std none Gen.stalemateGame

/-- (native_decide) The game is legal, has 468 plies, and ends in a position
where Sente is to move, has a Crown prince, an Iron general, a Knight and a
Pawn in the corner, and no legal move; Gote has its Emperor only. Sente is in
check there (the Emperor could capture the unprotected Crown prince), so
Shogitter's rule (§8.2: a loss only when the side is not in check) differs
from §6 in this position. No position occurs twice in the game. -/
theorem stalemate_reachable :
    Gen.stalemateGame.length = 468 ∧ Doc.status93 = (12, 8, 468)
    ∧ (stalemateEnd.map fun st => st.status .std none) = some (.won .gote .noLegalMove)
    ∧ (stalemateEnd.map fun st => st.pos.toSfen .std 469)
        = some "23IRCP/23PAKN/25/25/25/25/25/25/25/25/25/25/12em12/25/25/25/25/25/25/25/25/25/25/25/25 b - 469"
    ∧ (stalemateEnd.map fun st => (legalMovesRaw .std st.pos).length) = some 0
    ∧ (stalemateEnd.map fun st => inCheck .std st.pos.board .sente) = some true
    ∧ (stalemateEnd.map fun st => (st.history.map fun pl => (pl.mover, pl.key)).eraseDups.length) = some 468 := by
  native_decide

/-- (native_decide) Both sides have one royal in the final position: the game
did not end by capture. -/
theorem stalemate_final_position_royals :
    (stalemateEnd.map fun st => st.pos.board.royalCount .std .sente) = some 1
    ∧ (stalemateEnd.map fun st => st.pos.board.royalCount .std .gote) = some 1 := by
  native_decide

end Tai.Check
