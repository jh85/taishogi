/-
Checks added for version 0.3 of the specification: the sentences that the
revision changed after the second pass (§9.6), each against the model.
REPORT.md names the theorems. `scripts/gen_data.py` requires the reworded
sentences word for word and stops if one is missing (`Doc.sentencesV03`).
-/
import Tai.Checks.SecondPass

namespace Tai.Check
open Tai Tai.Gen

/-- A Sente piece and a Gote piece from their notations. -/
def pc (s : String) : Piece := (Piece.ofBareNotation? s).getD default
def pcG (s : String) : Piece := { pc s with side := .gote }

/-! ## C1: §7.5, the examples of the trailing `+` -/

/-- (native_decide) §7.5 (v0.3): "a Teaching king that captures a Deva, for
example, or a Dragon king that captures a Pawn" have no `+`; "a Dragon horse
that captures a Dark spirit becomes a Buddhist spirit", with `+`. Under both
promotion tables.

"A piece that cannot promote still converts (5.6)" is to be read with the
exceptions of §5.6. Of the 93 notations that cannot promote (5 kinds and 88
promoted pieces by default; 57 and 36 under the option), four stay as they are
when they capture a Dark spirit: the three royals `EM`, `CP`, `+DE`, which
never convert, and the Buddhist spirit `+DS` itself. Two of the five kinds
"that cannot promote" of §4 are royals. -/
theorem plus_examples_of_7_5 :
    ([Rules.std, Rules.enWiki].all fun R =>
      (Doc.plusExamples75.all fun (p, v, a) => outcome R (pc p) [pcG v] == pc a)
      && (((allPieces R .sente).filter fun p => !p.canPromote R).length == 93)
      && (((allPieces R .sente).filter fun p => !p.canPromote R && outcome R p [pcG "DS"] == p).map
            (·.bareNotation) == ["EM", "+DS", "CP", "+DE"])
      && (((allPieces R .sente).filter fun p => !p.canPromote R && outcome R p [pcG "DV"] == p).map
            (·.bareNotation) == ["+DV", "EM", "CP", "+DE"])) = true
    ∧ Doc.plusExamples75.map (fun (p, _, a) => p == a) = [true, true, false] := by native_decide

/-! ## W15: §5.6, when the order of capture matters -/

/-- Pairs of different landing sequences of `&3` that land on the same set of
squares and end on the same square. -/
def sameSquaresSameEnd : List (List Nat × List Nat) :=
  line3.flatMap fun a => line3.filterMap fun b =>
    if a ≠ b ∧ a.getLast? = b.getLast? ∧ sameSet a b then some (a, b) else none

/-- (native_decide) §5.6 (v0.3): "This happens exactly when one of the two
squares holds a Deva or a Teaching king, the other a Dark spirit or a Buddhist
spirit, and the moving piece is not a royal or a Drunk elephant. In no other
case does the order of capture matter."

* The outcome of two captures depends on their order exactly in that case,
  under both tables (`order_of_capture_matters_exactly` is the default table).
* `1 2 1` and `2 1` are the only two sequences of §5.2 that land on the same
  squares in a different order and end on the same square (`&2` has no such
  pair), and a lion move that captures on two squares ends on the second of
  them, so two lion moves with the captures in the other order end on
  different squares.
* The clause on the moving piece is true and never applies: no royal and no
  Drunk elephant has a lion move or a line multi-step move. The pieces with
  `&3` are `LD`, `+WU`, `+DV` and `+LI`. -/
theorem order_of_capture_v03 :
    ([Rules.std, Rules.enWiki].all fun R =>
      ((allPieces R .sente).all fun p => (allPieces R .gote).all fun a => (allPieces R .gote).all fun b =>
        (outcome R p [a, b] != outcome R p [b, a])
          == (!p.exempt R && (convTarget a).isSome && (convTarget b).isSome && convTarget a != convTarget b))
      && ((allPieces R .sente).all fun p => !p.exempt R || ((p.move R).line.isEmpty && !(p.move R).lion))
      && ((allPieces R .sente).filter fun p => p.exempt R).map (·.bareNotation) == ["EM", "CP", "DE", "+DE"]) = true
    ∧ sameSquaresSameEnd = [([1, 2, 1], [2, 1]), ([2, 1], [1, 2, 1])]
    ∧ (line2.flatMap fun a => line2.filter fun b => a ≠ b ∧ a.getLast? = b.getLast? ∧ sameSet a b) = [] := by
  refine ⟨by native_decide, by native_decide, by native_decide⟩

/-- (native_decide) The pieces with a `&3` line, by notation, in table order. -/
theorem pieces_with_line3 :
    ((allPieces .std .sente).filter fun p => (p.move .std).line.any (·.2 == 3)).map (·.bareNotation)
      = ["+DV", "+WU", "+LI", "LD"] := by native_decide

/-! ## W9: §6 "Check", reworded -/

/-- (native_decide) §6 (v0.3): "Check is determined anew in every position: a
move of either side can give the royal a protector or take one away."
`posV1` (see `check_by_emperor_depends_on_protection`): Gote is in check by
the Emperor; Sente's own move `13c12c` opens the Rook's line and gives the
Crown prince a protector, so Gote is not in check; Gote's move `13e1e` takes
the protector away, and Gote is in check again, by a move of its own. -/
theorem check_is_determined_anew :
    inCheck .std posV1.board .gote = true
    ∧ inCheck .std (after posV1 "13c12c").board .gote = false
    ∧ isLegal (after posV1 "13c12c") "13e1e" = true
    ∧ inCheck .std (after (after posV1 "13c12c") "13e1e").board .gote = true := by native_decide

/-! ## W11, W16, M6, §9.6: numbers of the text against the data -/

/-- D17. The statements that v0.3 added, against the data. -/
def d17 : List String :=
  note (Doc.inPlay55 == ((startBoard.pieces .std).length, (allSquares .std).length) && Doc.inPlay55 == (354, 625))
    "5.5: at most 354 pieces on 625 squares"
  ++ note (Doc.noPlus73 == ((Code.all.filter (·.info.promo.isNone)).length,
      (Code.all.filter (·.info.promoEn.isNone)).length) && Doc.noPlus73 == (5, 57))
    "7.3: kinds on which + is an error"
  ++ note ((Kind.all.filter (·.info.shogitterMoveText.isSome)).length == 6
      && (Kind.all.all fun k => k.info.shogitterMoveText != some k.info.moveText))
    "JSON: shogitter_move_text is given exactly where the move departs"
  ++ note (Doc.counts96 == (Doc.rows95.length,
      (Doc.rows96.filter (·.1.startsWith "C")).length, (Doc.rows96.filter (·.1.startsWith "M")).length,
      (Doc.rows96.filter (·.1.startsWith "W")).length) && Doc.counts96 == (18, 1, 1, 8))
    "9.6: the numbers of findings stated and the rows of the tables"
  ++ note (Doc.rows96.map (·.1) == ["C1", "M6", "W9", "W10", "W11", "W12", "W13", "W14", "W15", "W16"])
    "9.6: the findings listed"
  ++ note (Doc.version == "v0.3" && ((notesRaw.lookup "version").map (·.startsWith "0.3")) == some true)
    "version of the document and of the JSON"
  ++ note (Doc.sentencesV03 == 6) "the reworded sentences are in the text"

theorem d17_ok : d17 = [] := by native_decide

end Tai.Check
