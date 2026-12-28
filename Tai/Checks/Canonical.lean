/-
Checks of the move list of spec §7.5:

  "Two moves are the same move when they lead to the same position (the board
  and the side to move). A move generator lists each move once, written with
  its canonical string: the fewest landings, and among those the string that
  comes first in ASCII order. A reader accepts every valid string for the
  move."

`legalMoves` groups the valid moves by `GMove.resultKey`. The checks here do
not trust that key: they compare the boards that the moves actually produce,
written as SFEN board fields (which is how §6 compares positions).

All checks are sampled (`native_decide` over the stated positions).
-/
import Tai.Checks.Emperor

namespace Tai.Check
open Tai

/-- The board after a move, as an SFEN board field. -/
def resultSfen (R : Rules) (pos : Position) (m : GMove) : String := (applyMove pos.board m).toSfen R

/-- §7.5 order: fewer landings, then the earlier string. -/
def notAfter (c v : GMove) : Bool :=
  c.path.length < v.path.length || (c.path.length == v.path.length && decide (c.toString ≤ v.toString))

/-- In one position:

1. no two listed moves lead to the same position;
2. every valid move leads to the position of a listed move, and that move is
   the one the canonical table assigns to it;
3. the listed move is canonical: no valid move with the same result has fewer
   landings, or as many and an earlier string;
4. entries with the same string have the same result (a hook move by two
   paths, a slide and a leap to one square). -/
def canonOk (R : Rules) (pos : Position) : Bool :=
  let valid := legalMovesRaw R pos
  let listed := legalMoves R pos
  let t := canonTable R valid
  let byResult : Std.HashMap String GMove :=
    listed.foldl (fun acc c => acc.insert (resultSfen R pos c) c) {}
  let (byString, consistent) := valid.foldl (fun (acc : Std.HashMap String GMove × Bool) v =>
    let s := v.toString
    match acc.1[s]? with
    | none => (acc.1.insert s v, acc.2)
    | some w => (acc.1, acc.2 && w == v)) ({}, true)
  consistent && byResult.size == listed.length
  && byString.fold (fun ok _ v =>
      ok && match byResult[resultSfen R pos v]? with
        | none => false
        | some c => canonicalIn R t v == some c && notAfter c v) true

/-- The reader, on the first `n` listed moves and the first `n` valid moves of
a position (all of them if `n = 0`): a canonical string parses back to its
move, a valid string is read as the listed move with the same result, and a
string with the wrong `+` is rejected. -/
def readerOk (R : Rules) (pos : Position) (n : Nat) : Bool :=
  let valid := (legalMovesRaw R pos).foldl (fun (acc : Std.HashMap String GMove) v => acc.insert v.toString v) {}
    |>.toList.map (·.2)
  let listed := legalMoves R pos
  let cut (l : List GMove) := if n == 0 then l else l.take n
  let flip (s : String) : String := if s.endsWith "+" then (s.dropEnd 1).toString else s ++ "+"
  (cut listed).all (fun c => readMove R pos c.toString == some c && (readMove R pos (flip c.toString)).isNone)
  && (cut valid).all fun v =>
      match readMove R pos v.toString with
      | none => false
      | some c => listed.contains c && resultSfen R pos c == resultSfen R pos v

theorem pools : specialPool.size = 56 ∧ (allPool .std).size = 362 ∧ emperorPool.size = 52 := by native_decide

/-- (sampled) 110 pseudo-random positions of the real board with pieces of all
181 notations: 80 with up to 60 pieces, 30 with up to 300. -/
theorem canon_random_positions :
    ((List.range 80).all fun i => canonOk .std (randomPosition .std i 60)) = true
    ∧ ((List.range 30).all fun i => canonOk .std (randomPosition .std (1000 + i) 300)) = true := by
  native_decide

/-- (sampled) Positions made of the special pieces only: 50 on the real board
with up to 40 pieces, and 4000 on a 9 × 9 board with up to 14 pieces, where
Lions, Lion dogs, Devas and Dark spirits stand next to each other all the time. -/
theorem canon_special_positions :
    ((List.range 50).all fun i => canonOk .std (randomPositionFrom specialPool .std i 40)) = true
    ∧ ((List.range 4000).all fun i => canonOk ⟨9, false⟩ (randomPositionFrom specialPool ⟨9, false⟩ i 14)) = true := by
  native_decide

/-- (sampled) 5000 positions of a 7 × 7 board with pieces of all notations,
and 1000 with the English Wikipedia promotion table. -/
theorem canon_small_board :
    ((List.range 5000).all fun i => canonOk ⟨7, false⟩ (randomPosition ⟨7, false⟩ i 14)) = true
    ∧ ((List.range 1000).all fun i => canonOk ⟨7, true⟩ (randomPosition ⟨7, true⟩ i 14)) = true := by
  native_decide

/-- (native_decide) The initial position and the example positions. -/
theorem canon_examples :
    canonOk .std startPositionFast = true
    ∧ ([posE1, posE2, posE3, posE4, posL1, posL2, posL3, posI1, posGD, posC1, posC2, posG1, posR1, posS1].all
        (canonOk .std)) = true := by
  native_decide

/-- (sampled) The reader. Every canonical string and every valid string of
some example positions and of 150 special-piece positions of the 9 × 9 board;
the first 6 canonical and 6 valid strings of 30 special-piece positions and 40
mixed positions of the real board, and 12 of each of the initial position.
(Each string is read by a fresh call of the reader, which generates all moves
of the position again, hence the small numbers.) -/
theorem reader_maps_every_valid_string_to_its_move :
    ([posL2, posL3, posI1, posGD, posC2, posG1].all (readerOk .std · 0)) = true
    ∧ ((List.range 150).all fun i => readerOk ⟨9, false⟩ (randomPositionFrom specialPool ⟨9, false⟩ i 8) 0) = true
    ∧ ((List.range 30).all fun i => readerOk .std (randomPositionFrom specialPool .std i 12) 6) = true
    ∧ ((List.range 40).all fun i => readerOk .std (randomPosition .std i 60) 6) = true
    ∧ readerOk .std startPositionFast 12 = true := by
  native_decide

/-- (native_decide) How many valid strings and how many moves the 50
special-piece positions of the real board have together: 102 511 strings,
87 536 moves. The difference is what §7.5 removes. -/
theorem canon_sizes :
    (((List.range 50).map fun i =>
        let pos := randomPositionFrom specialPool .std i 40
        (((legalMovesRaw .std pos).map (·.toString)).eraseDups.length, (legalMoves .std pos).length)).foldl
      (fun a e => (a.1 + e.1, a.2 + e.2)) (0, 0)) = (102511, 87536) := by
  native_decide

/-! ## SFEN (§7.1) -/

/-- (sampled) Writing a position and reading it back gives the same position:
200 positions with up to 120 pieces of all notations, 100 under the English
Wikipedia table, and the initial position. The writer is a function, so a
position has one SFEN board field; the reader takes a maximal run of digits
as one number and refuses a leading zero, so no other string is read as the
same rank. -/
theorem sfen_roundtrip :
    ([Rules.std, Rules.enWiki].all fun R =>
      (List.range (if R.enPromo then 100 else 200)).all fun i =>
        let pos := randomPosition R i 120
        match parseSfen R (pos.toSfen R 1) with
        | .ok sf => ((Board.ofList sf.pieces).freeze R).key R == pos.board.key R && sf.turn == pos.turn
        | .error _ => false) = true
    ∧ (match parseSfen .std (startPositionFast.toSfen .std 1) with
        | .ok sf => ((Board.ofList sf.pieces).freeze .std).key .std == startPositionFast.board.key .std
        | .error _ => false) = true := by
  native_decide

/-! ## Perft (§7.5: "Move counts (perft) count moves in this sense") -/

/-- (native_decide) Perft of the initial position at depths 1 and 2. Depth 3
(28 481 873) is computed by the executable (`tai count`, see
`golden/perft.txt`) and by the Python implementation, and is not part of the
build. -/
theorem perft_initial :
    perft .std startPositionFast 1 = 304 ∧ perft .std startPositionFast 2 = 92675 := by
  native_decide

/-- The number of sequences of `d` valid move strings (one per path, moves
with the same result not merged), for `d` = 1 and 2. -/
def perftByPath (R : Rules) (pos : Position) : Nat × Nat :=
  let first := (legalMovesRaw R pos).eraseDups
  (first.length, first.foldl (fun acc m => acc + ((legalMovesRaw R (pos.play R m)).eraseDups).length) 0)

/-- (native_decide) §7.5 and §8.2 "Counting moves" (reworded in v0.3). The
perft values stated in §7.5 are the model's at depths 1 and 2 (depth 3 is
compared by `scripts/make_golden.py`). Counted by path, as Shogitter's engine
counts, the initial position has 307 and 94 508; `scripts/compare_shogitter.py
--perft` gets the same two numbers from the engine's own perft command, and
304 and 92 675 different positions from its move lists. §8.2 now states the
five pairs in this order: the engine's perft command, the moves of this
specification, this specification by path, the positions behind the engine's
lists, the figures of the engine's documentation. "Both give 304 positions":
see also `shogitter_differences_initial_position`. The last line pins the
numbers that §8.2 quotes from the comparison of games to what
`scripts/compare_shogitter.py --games 12 --plies 500` prints. -/
theorem perft_stated_and_by_path :
    Doc.perftStated = [304, 92675, 28481873]
    ∧ perftByPath .std startPositionFast = (307, 94508)
    ∧ Doc.shogitterCounts = [(307, 94508), (304, 92675), (307, 94508), (304, 92675), (304, 92676)]
    ∧ Doc.shogitterBoth = 304
    ∧ Doc.shogitterGames = (5815, 12, 1441754) := by
  native_decide

end Tai.Check
