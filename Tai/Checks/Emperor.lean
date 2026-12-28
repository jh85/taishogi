/-
The Emperor's test (§5.5) on positions: the executable definitions against a
second formulation, the two tests against each other, and the statements of
§8.2 about the initial position.

The general fact (the test after the move implies the test before the move) is
`emperor_after_implies_before` in `Tai/Proofs/Emperor.lean`. Everything here is
sampled, by `native_decide` over the stated positions.
-/
import Tai.Checks.Examples

namespace Tai.Check
open Tai Gen

/-- Emperors of both sides and pieces of every kind of move. -/
def emperorPool : Array Piece :=
  (["EM", "EM", "CP", "+DE", "LI", "+LI", "LD", "+DV", "+DS", "HF", "SE", "HM", "TE", "PE", "+BB", "GD", "RO", "BI",
    "GO", "PA", "KN", "LA", "DV", "DS", "FK", "DK",
    "em", "em", "cp", "+de", "li", "+li", "ld", "+dv", "+ds", "hf", "se", "hm", "te", "pe", "+bb", "gd", "ro", "bi",
    "go", "pa", "kn", "la", "dv", "ds", "fk", "dk"].filterMap (tokenPiece? .std)).toArray

/-- §5.5 rule 3, read literally: play the capture, and look at every valid move
of the opponent in the resulting position; the capture is legal iff none of
them, made by a piece other than an Emperor, captures the piece on `q`. -/
def emperorMayCaptureLiteral (R : Rules) (pos : Position) (s : Sq) (p : Piece) (q : Sq) : Bool :=
  let b' := emperorTestBoard pos.board s q p
  !(legalMovesRaw R ⟨b', p.side.opp⟩).any fun m =>
    m.captured.contains q && (match b' m.src with | some a => !a.isEmperor R | none => false)

/-- For every Emperor of the side to move and every enemy piece:
(does the model's test agree with the literal one, is after ⇒ before respected). -/
def emperorAgree (R : Rules) (pos : Position) : Bool :=
  (pos.board.pieces R).all fun (s, p) =>
    !(p.side == pos.turn && p.isEmperor R) ||
      (pos.board.pieces R).all fun (q, v) =>
        v.side == p.side ||
          (emperorMayCapture R pos.board s p q == emperorMayCaptureLiteral R pos s p q
            && (!emperorMayCapture R pos.board s p q || emperorMayCaptureBefore R pos.board p q))

def addPair (a e : Nat × Nat) : Nat × Nat := (a.1 + e.1, a.2 + e.2)

/-- Over the Emperors of the side to move and the enemy pieces: (the number of
captures that Shogitter's test allows and §5.5 does not, the number of
captures that Shogitter's test allows). -/
def emperorDiffer (R : Rules) (pos : Position) : Nat × Nat :=
  ((pos.board.pieces R).map fun ((s, p) : Sq × Piece) =>
    if p.side == pos.turn && p.isEmperor R then
      (((pos.board.pieces R).filter fun ((q, v) : Sq × Piece) =>
          v.side != p.side && emperorMayCaptureBefore R pos.board p q && !emperorMayCapture R pos.board s p q).length,
       ((pos.board.pieces R).filter fun ((q, v) : Sq × Piece) =>
          v.side != p.side && emperorMayCaptureBefore R pos.board p q).length)
    else (0, 0)).foldl addPair (0, 0)

/-- (sampled) 300 positions of the 25 × 25 board with up to 60 pieces and 2000
positions of a 9 × 9 board with up to 16 pieces: the model's test equals the
literal reading of rule 3, and a capture allowed after the move is allowed
before it. -/
theorem emperor_test_agrees :
    ((List.range 300).all fun i => emperorAgree .std (randomPositionFrom emperorPool .std i 60)) = true
    ∧ ((List.range 2000).all fun i => emperorAgree ⟨9, false⟩ (randomPositionFrom emperorPool ⟨9, false⟩ i 16)) = true := by
  native_decide

/-- (sampled) In the same positions Shogitter's test allows 3081 and 2328
captures, of which the test of §5.5 refuses 54 and 62: the Emperor stood on
the line of an enemy piece through the square, as in the example of §5.5. -/
theorem emperor_tests_differ :
    ((List.range 300).map fun i => emperorDiffer .std (randomPositionFrom emperorPool .std i 60)).foldl addPair (0, 0)
      = (54, 3081)
    ∧ ((List.range 2000).map fun i => emperorDiffer ⟨9, false⟩ (randomPositionFrom emperorPool ⟨9, false⟩ i 16)).foldl
        addPair (0, 0) = (62, 2328) := by
  native_decide

/-! ## §8.2 on the initial position -/

/-- `rawPaths` for an arbitrary move table entry. -/
def pathsWith (R : Rules) (b : Board) (s : Sq) (sd : Side) (ms : MoveSpec) : List (List Sq) :=
  let n := R.size
  ms.slides.flatMap (fun e => slideGo R b sd s (sd.delta e.1.vec) (min e.2 n) 1)
  ++ ms.leaps.flatMap (fun v => leapGo R b sd s (sd.delta v))
  ++ ms.fly.flatMap (fun d => flyGo R b sd s (sd.delta d.vec) n 1)
  ++ ms.hook.flatMap (fun d => hookGo R b sd s (sd.delta d.vec) n 1)
  ++ (if ms.lion then lionGo R b sd s else [])
  ++ ms.line.flatMap (fun e => lineGo R b sd s (sd.delta e.1.vec) (lineSeqs e.2))

theorem rawPaths_eq_pathsWith (R : Rules) (b : Board) (s : Sq) (p : Piece) :
    rawPaths R b s p = pathsWith R b s p.side (p.move R) := rfl

/-- (native_decide) §8.2: "In the initial position none of these points changes
the list of legal moves: the six pieces above have the same legal moves under
both definitions there, and the Emperor has no capture." The five initial
kinds with a Shogitter move in the JSON have no move at all in the initial
position under either definition, for both sides; the sixth, the Furious
fiend, is not on the board; no legal move captures; and the Emperor has no
capture under Shogitter's test either. (12 pieces: one `TS`, `NK`, `GU`,
`VR` and two `PN` on each side.) -/
theorem shogitter_differences_initial_position :
    ((startBoard.pieces .std).all fun (s, p) =>
      match (p.kind .std).info.shogitterMove with
      | none => true
      | some sm => (rawPaths .std startBoard s p).isEmpty && (pathsWith .std startBoard s p.side sm).isEmpty) = true
    ∧ ((startBoard.pieces .std).filter fun e => (e.2.kind .std).info.shogitterMove.isSome).length = 12
    ∧ ((startBoard.pieces .std).filter fun e => e.2.bareNotation == "+LI").length = 0
    ∧ ((legalMovesRaw .std startPositionFast).all (·.captured.isEmpty)) = true
    ∧ ((startBoard.pieces .std).all fun (_, p) =>
        !p.isEmperor .std || (startBoard.pieces .std).all fun (q, v) =>
          v.side == p.side || !emperorMayCaptureBefore .std startBoard p q) = true := by
  native_decide

end Tai.Check
