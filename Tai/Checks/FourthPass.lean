/-
Checks added for version 0.4 of the specification: the move limit as a rule
(§6), and the sentences that the revision added or changed after the engine
step (§9.7). REPORT.md names the theorems. `scripts/gen_data.py` requires the
reworded sentences of §5.5, §6 and §7.5 word for word and stops if one is
missing.
-/
import Tai.Checks.ThirdPass

namespace Tai.Check
open Tai Tai.Gen

/-! ## L1: §6 "Move limit" -/

/-- A game state in the position `pos` with `n` plies behind it, none of which
left the position `pos` to the side to move: every ply of the history carries
the key of the empty board. Only the number of plies matters for the limit. -/
def stateAfterPlies (pos : Position) (n : Nat) : GameState :=
  ⟨pos, List.replicate n ⟨Board.empty.key .std, pos.turn, false⟩⟩

/-- (native_decide) §6 (v0.4): "A game that reaches the move limit is a draw.
… The limit is 10,000 plies."

* The limit of the model is the number of the JSON key `move_limit_plies`, and
  `GameState.status` uses it when no limit is given.
* With 9,999 plies played the game goes on; with 10,000 it is a draw by the
  move limit, under both promotion tables; without a limit it goes on.
* The other end conditions come first (§6 "Order of the end conditions"): in
  `posFull`, where the side to move has no legal move, and in a position in
  which a side has no royal, the result after 10,000 plies is the loss, not
  the draw. -/
theorem move_limit_of_the_rule :
    moveLimit = 10000 ∧ ruleLimit = some 10000
    ∧ ([Rules.std, Rules.enWiki].all fun R =>
        (stateAfterPlies posR2 9999).status R == .ongoing
        && (stateAfterPlies posR2 10000).status R == .draw .moveLimit
        && (stateAfterPlies posR2 10001).status R == .draw .moveLimit
        && (stateAfterPlies posR2 10000).status R ruleLimit == .draw .moveLimit
        && (stateAfterPlies posR2 10000).status R none == .ongoing) = true
    ∧ (stateAfterPlies posFull 10000).status .std = .won .gote .noLegalMove
    ∧ (stateAfterPlies (P .gote [("13y", "CP"), ("1w", "ro")]) 10000).status .std
        = .won .sente .royalsCaptured := by
  native_decide

/-! ## W17: §7.5, "A piece that cannot promote still converts unless it is a royal" -/

/-- (native_decide) §7.5 (v0.4): "A piece that cannot promote still converts
unless it is a royal (5.6), and that move has a `+`". Under both tables, for
every piece that cannot promote:

* a royal (`EM`, `CP`, `+DE`) stays as it is when it captures a Deva, a
  Teaching king, a Dark spirit or a Buddhist spirit;
* every other piece becomes the Teaching king or the Buddhist spirit;
* the move then has a `+` (the piece after the move is not the piece before
  it) unless the piece already was what it becomes: a Teaching king that
  captures a Deva or a Teaching king, a Buddhist spirit that captures a Dark
  spirit or a Buddhist spirit. The sentence before this one in §7.5 gives the
  first of these as its example of a capture without `+`.

The Drunk elephant is not a piece that cannot promote, under either table. -/
theorem conversion_sentence_v04 :
    ([Rules.std, Rules.enWiki].all fun R =>
      ((allPieces R .sente).filter fun p => !p.canPromote R).all fun p =>
        ["DV", "+DV", "DS", "+DS"].all fun v =>
          let target : Piece := ⟨.sente, ((convTarget (pcG v)).getD default), true⟩
          let o := outcome R p [pcG v]
          (if p.royal then o == p else o == target)
          && ((o != p) == (!p.royal && p != target))) = true
    ∧ ([Rules.std, Rules.enWiki].all fun R =>
        ((allPieces R .sente).filter fun p => !p.canPromote R && p.royal).map (·.bareNotation)
          == ["EM", "CP", "+DE"]
        && (pc "DE").canPromote R) = true := by
  native_decide

/-! ## R3: §4, the promoted forms under the option -/

/-- The promoted forms of §3.2 (kinds 93 to 118) that a piece can have under
the table in force, by name. -/
def formsUnder (R : Rules) : List String :=
  (((allPieces R .sente).map (·.kind R)).filter (fun k => k.val ≥ 93)).eraseDups.map (·.info.name)

/-- (native_decide) §4 "Under the option" (v0.4): "Of the 26 promoted forms of
3.2, 17 never occur: only the Teaching king, … and Wizard stork remain. The
Free bear is not among them, so no piece has the flying slide (5.4) under the
option." Under the default table all 26 occur. The Wizard stork is written
`+CC` and, under the option only, `+OR`; the Mountain witch is written `+BM`
only, since the Old monkey does not promote there. -/
theorem promoted_forms_under_the_option :
    Doc.optionForms.1 = (Kind.all.filter fun k => k.val ≥ 93).length
    ∧ Doc.optionForms.1 = 26 ∧ Doc.optionForms.2.1 = 17
    ∧ (formsUnder .std).length = 26
    ∧ sameList (formsUnder .enWiki) Doc.optionForms.2.2 = true
    ∧ (formsUnder .enWiki).length + Doc.optionForms.2.1 = 26
    ∧ (formsUnder .enWiki).contains "Free bear" = false
    ∧ ((allPieces .enWiki .sente).filter fun p => !(p.move .enWiki).fly.isEmpty) = []
    ∧ ((allPieces .std .sente).filter fun p => !(p.move .std).fly.isEmpty).map (·.bareNotation) = ["+BB"]
    ∧ (((allPieces .enWiki .sente).filter fun p => (p.kind .enWiki).info.name == "Wizard stork").map
        (·.bareNotation)) = ["+CC", "+OR"]
    ∧ (((allPieces .enWiki .sente).filter fun p => (p.kind .enWiki).info.name == "Mountain witch").map
        (·.bareNotation)) = ["+BM"] := by
  native_decide

/-! ## Numbers of the text against the data -/

/-- D18. The statements that v0.4 added, against the data. -/
def d18 : List String :=
  note (Doc.moveLimitStated == [moveLimitPlies, moveLimitPlies, moveLimitPlies, moveLimitPlies]
      && Doc.moveLimit97 == moveLimitPlies && moveLimitPlies == 10000)
    "the move limit in 6, the introduction, 8.1, 9.1 and 9.7 against move_limit_plies"
  ++ note (Doc.perft4Stated.1 - Doc.perft4Stated.2.1 == Doc.perft4Stated.2.2.1
      && Doc.perft4Stated == (8756798986, 8756794560, 4426, 25))
    "7.5: perft at depth 4 and the difference of the two tables"
  ++ note (Doc.perftStated == [304, 92675, 28481873]) "7.5: perft at depths 1 to 3"
  ++ note (Doc.status93 == (12, 8, 468)) "9.3: the status sentence"
  ++ note (Doc.inPlay55 == (354, 625)) "5.5: at most 354 pieces on 625 squares"
  ++ note (Doc.rows97.map (·.1) == ["L1", "W17", "P4", "R1", "R2", "R3"]) "9.7: the points listed"
  ++ note (Doc.version == "v0.4" && ((notesRaw.lookup "version").map (·.startsWith "0.4")) == some true)
    "version of the document and of the JSON"
  ++ note ((notesRaw.lookup "move_limit").isSome) "JSON: notes.move_limit"

theorem d18_ok : d18 = [] := by native_decide

end Tai.Check
