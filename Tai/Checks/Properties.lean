/-
The properties listed in spec §9.3, and a few more.

Each theorem says in its doc comment how it is established:
* **general** — a proof for all boards/positions (in `Tai/Proofs`);
* **decide** — kernel evaluation over the finite data;
* **native_decide** — evaluation by compiled code (trusts the Lean compiler);
* **sampled** — native_decide over a stated finite set of positions.
-/
import Tai.Checks.Data
import Tai.Proofs.Emperor

namespace Tai.Check
open Tai Gen

/-! ## 9.3-1  Initial setup -/

/-- Rotation by 180 degrees. -/
def rot180 (s : Sq) : Sq := ⟨26 - s.file, 26 - s.rank⟩

/-- 9.3-1 (native_decide). Every rank of the SFEN has 25 squares (the parser
rejects anything else), each side has 177 pieces, and Gote's setup is Sente's
rotated by 180 degrees (same code, unpromoted, other side). -/
theorem p1_initial_setup :
    (parseSfen .std startposFile).toOption.isSome = true
    ∧ startBoard.count .std (fun p => p.side == .sente) = 177
    ∧ startBoard.count .std (fun p => p.side == .gote) = 177
    ∧ (allSquares .std).all (fun s =>
        startBoard (rot180 s) == (startBoard s).map fun p => { p with side := p.side.opp }) = true := by
  native_decide

/-- The array-backed start board is the list-backed one (native_decide). -/
theorem startBoard_freeze : startPositionFast.board.key .std = startPosition.board.key .std := by
  native_decide

/-! ## 9.3-2  Codes and notations -/

/-- 9.3-2 (native_decide). The 93 codes are distinct. Under the default table
there are 88 `+XX` notations; the 181 notations are distinct, and each parses
back to the piece it came from, so each determines exactly one piece (and
hence one kind). Under the English Wikipedia option there are 36 `+XX`
notations, with the same property. -/
theorem p2_notations :
    (Code.all.map (·.info.sfen)).eraseDups.length = 93
    ∧ ((allPieces .std .sente).filter (·.promoted)).length = 88
    ∧ ((allPieces .std .sente).map (·.bareNotation)).eraseDups.length = 181
    ∧ (allPieces .std .sente).all (fun p => Piece.ofBareNotation? p.bareNotation == some p) = true
    ∧ ((allPieces .enWiki .sente).filter (·.promoted)).length = 36
    ∧ ((allPieces .enWiki .sente).map (·.bareNotation)).eraseDups.length = 129
    ∧ (allPieces .enWiki .sente).all (fun p => Piece.ofBareNotation? p.bareNotation == some p) = true := by
  native_decide

/-- (native_decide) The piece a `+XX` stands for depends on the promotion table
in one case: `+OR` is a Bat under the default table and a Wizard stork under
the option. The table in force is an engine setting outside the SFEN (§4, v0.2). -/
theorem plus_or_depends_on_table :
    ((kindOfNotation? .std "+OR").map (·.info.name), (kindOfNotation? .enWiki "+OR").map (·.info.name))
      = (some "Bat", some "Wizard stork")
    ∧ ((allPieces .enWiki .sente).filter fun p => p.promoted && kindOfNotation? .std p.bareNotation != some (p.kind .enWiki)).map
        (·.bareNotation) = ["+OR"] := by
  native_decide

/-- (native_decide) How many notations stand for a Gold general, a Teaching
king and a Buddhist spirit: 50 (`GO` and 49 `+XX`), 1 and 1. A converted piece
(§5.6) is always `+DV` or `+DS`. -/
theorem notations_per_kind :
    ((allPieces .std .sente).filter fun p => (p.kind .std).info.name == "Gold general").length = 50
    ∧ ((allPieces .std .sente).filter fun p => (p.kind .std).info.name == "Teaching king").map (·.bareNotation) = ["+DV"]
    ∧ ((allPieces .std .sente).filter fun p => (p.kind .std).info.name == "Buddhist spirit").map (·.bareNotation) = ["+DS"] := by
  native_decide

/-! ## 9.3-3  Promotion -/

/-- 9.3-3a (general). Promotion stops after one step: after a move that
captured, the piece cannot promote, whether it promoted, converted or stayed
as it was. A piece promotes only by capturing, so it promotes at most once. -/
theorem p3_promotion_once (R : Rules) (p : Piece) {victims : List Piece} (h : victims ≠ []) :
    (outcome R p victims).canPromote R = false := outcome_cannot_promote R p h

/-- 9.3-3a (general). A promoted piece cannot promote. -/
theorem p3_promoted_cannot_promote (R : Rules) (p : Piece) : p.promote.canPromote R = false :=
  promote_once R p

/-- 9.3-3b (decide). The move of every promoted form is defined: each `+XX`
moves as a kind of the table (true by construction: a promotion is an index
into the kind table), and every one of the 119 kinds has at least one move. -/
theorem p3_every_kind_moves : ∀ k : Kind,
    let m := k.info.move
    (m.slides ≠ [] ∨ m.leaps ≠ [] ∨ m.fly ≠ [] ∨ m.hook ≠ [] ∨ m.line ≠ [] ∨ m.lion = true
      ∨ m.emperor = true) := by decide +kernel

/-- (native_decide) No promotion leaves the move unchanged, under either
table: a piece that promotes always moves differently afterwards. So "the
piece changes kind" (§7.5, the trailing `+`) and "the notation of the piece
changes" say the same. -/
theorem promotion_changes_the_move :
    (Code.all.all fun c =>
      (match c.info.promo with | some k => !sameMove k.info.move c.info.kind.info.move | none => true)
      && (match c.info.promoEn with | some k => !sameMove k.info.move c.info.kind.info.move | none => true)) = true := by
  native_decide

/-! ## 9.3-4  The landing sequences of §5.2 -/

/-- Non-empty proper prefixes of a sequence. -/
def prefixesOf (q : List Nat) : List (List Nat) := (List.range (q.length - 1)).map fun k => q.take (k + 1)

/-- 9.3-4 (decide). Both tables are closed under truncation: every non-empty
prefix of a listed sequence is listed. -/
theorem p4_prefix_closed :
    (line2.all fun q => (prefixesOf q).all line2.contains) = true
    ∧ (line3.all fun q => (prefixesOf q).all line3.contains) = true := by decide +kernel

/-- All landing sequences made of steps of 1 to `budget` squares, forwards or
backwards along the line, with total step length at most `budget`, never going
behind the start, and ending as soon as the start square is reached again. -/
def lineGenerate (budget : Nat) : List (List Nat) :=
  let rec go : Nat → Nat → Nat → List Nat → List (List Nat)
    | 0, _, _, _ => []
    | fuel + 1, pos, left, acc =>
      (List.range budget).flatMap fun i =>
        let step := i + 1
        if step ≤ left then
          let fwd := acc ++ [pos + step]
          let up := fwd :: go fuel (pos + step) (left - step) fwd
          let down :=
            if step ≤ pos ∧ acc ≠ [] then
              let back := acc ++ [pos - step]
              back :: (if pos - step = 0 then [] else go fuel (pos - step) (left - step) back)
            else []
          up ++ down
        else []
  go (budget + 1) 0 budget []

/-- (native_decide) A closed form for the two tables: `X&n` is every sequence
of steps along the line whose lengths add up to at most `n` squares, where a
landing at distance `k` from the previous one costs `k`. Nothing is missing
and nothing is extra under this reading. -/
theorem p4_closed_form :
    sameList (lineGenerate 2) line2 = true ∧ sameList (lineGenerate 3) line3 = true := by
  native_decide

/-- (decide) The most pieces one sequence can capture: 2 for `&2`, 3 for `&3`
(§5.2: "up to two pieces (`&2`) or three pieces (`&3`)"). -/
theorem p4_max_captures :
    (line2.map fun q => (q.filter (· ≠ 0)).eraseDups.length).foldl max 0 = 2
    ∧ (line3.map fun q => (q.filter (· ≠ 0)).eraseDups.length).foldl max 0 = 3 := by decide +kernel

/-- (decide) Every square a sequence lands on can also be reached as a first
and only landing: `1`, `2` (and `3`) are sequences. With the same fact for the
lion move (`lion_later_landing`), the clause of §5.5 rule 4 about "a later
landing, after it has captured another piece at an earlier landing" never
changes the answer of the Emperor's test. -/
theorem line_later_landing :
    (line2.all fun q => q.all fun k => k = 0 || line2.contains [k]) = true
    ∧ (line3.all fun q => q.all fun k => k = 0 || line3.contains [k]) = true := by decide +kernel

/-- (decide) The second step of a lion move ends on the start square or on a
square the Lion can also reach with a single step or leap. -/
theorem lion_later_landing :
    (adj8.all fun v => adj8.all fun w =>
      let e : Int × Int := (v.1 + w.1, v.2 + w.2)
      e = (0, 0) || adj8.contains e || ring2.contains e) = true := by decide +kernel

/-! ## 9.3-5  The Emperor's test terminates and does not depend on itself

`emperorPaths` is defined from `emperorMayCapture`, that from `attacked`, and
that from `rawPaths`; none of them is recursive and `rawPaths` has no case for
the Emperor's move. Lean accepts the definitions without a termination
argument, which is the proof that the test terminates. The two theorems below
say what the text of §5.5 says about it. -/

/-- 9.3-5 (general). A piece whose only move is the Emperor's has no path in
`rawPaths`: an Emperor is never an attacker in the test, whether or not it is
excluded by name. -/
theorem p5_emperor_has_no_raw_path (R : Rules) (b : Board) (s : Sq) (p : Piece)
    (h : p.move R = ⟨[], [], [], [], [], false, true⟩) : rawPaths R b s p = [] := by
  simp [rawPaths, h]

/-- (decide) Under both tables the pieces with the Emperor's move have no other move. -/
theorem p5_emperor_kinds : ∀ k : Kind,
    k.info.move.emperor = true → k.info.move = ⟨[], [], [], [], [], false, true⟩ := by decide +kernel

/-! ## 9.3-6  The test after the move against the test before the move -/

/-- 9.3-6 (general). There is no position in which the Emperor may capture
under §5.5 but not under Shogitter's rule. -/
theorem p6_after_at_least_as_strict {R : Rules} {b : Board} {s q : Sq} {p : Piece}
    (hs : b s = some p) (hq : q ≠ s) (h : emperorMayCapture R b s p q = true) :
    emperorMayCaptureBefore R b p q = true := emperor_after_implies_before hs hq h

/-! ## 9.3-7  Royals -/

/-- (native_decide) Each side starts with three potential royals: `EM`, `CP`, `DE`. -/
theorem start_potential_royals :
    startPosition.board.count .std (potRoyal .sente) = 3
    ∧ startPosition.board.count .std (potRoyal .gote) = 3 := by native_decide

/-- 9.3-7a (general, on top of `start_potential_royals`). In every position
reachable from the initial position by legal moves, each side has at most 3
royals. The same holds under the option. -/
theorem p7_at_most_three_royals {pos : Position} (h : Reachable .std startPosition pos) (sd : Side) :
    pos.board.royalCount .std sd ≤ 3 := by
  have := reachable_royals_le h sd
  cases sd
  · rw [start_potential_royals.1] at this; exact this
  · rw [start_potential_royals.2] at this; exact this

/-- 9.3-7b (general). "A game that ends by capture ends with exactly one side
at 0 royals": the side that makes a move has a royal after it if it had one
before. The game stops at the first position in which a side has no royal, so
that side is the one that did not move, and the mover has at least one. -/
theorem p7_capture_end_one_side_at_zero {R : Rules} {pos : Position} {m : GMove}
    (h : m ∈ legalMovesRaw R pos) (h1 : pos.board.royalCount R pos.turn ≠ 0) :
    (applyMove pos.board m).royalCount R pos.turn ≠ 0 := mover_royalCount_ne_zero h h1

/-! ## 9.3-8  Conversion and promotion -/

/-- 9.3-8 (general). The piece after a move is a function of the piece and of
the pieces it captured, in order (`outcome`), and it is one of three things:
the piece unchanged, the piece promoted, or `+DV` / `+DS`. The last case never
applies to a royal or to the Drunk elephant. -/
theorem p8_outcome (R : Rules) (p : Piece) (vs : List Piece) :
    outcome R p vs = p ∨ outcome R p vs = p.promoted' R
      ∨ (p.exempt R = false ∧ (outcome R p vs = ⟨p.side, codeDV, true⟩ ∨ outcome R p vs = ⟨p.side, codeDS, true⟩)) :=
  outcome_cases R p vs

/-- The same rule written a second time, sentence by sentence from §4 and
§5.6, with the codes spelled out. -/
def outcomeText (R : Rules) (p : Piece) (vs : List Piece) : Piece :=
  let c := p.code.info.sfen
  if vs.isEmpty then p                                           -- "a move that does not capture never promotes"
  else if (c == "EM" || c == "CP") && !p.promoted then p         -- royals stay as they are
  else if c == "DE" then { p with promoted := true }             -- `DE` promotes as on any capture; `+DE` stays
  else
    match (vs.filter fun v => v.code.info.sfen == "DV" || v.code.info.sfen == "DS").getLast? with
    | some v => ⟨p.side, v.code, true⟩                           -- the one captured last decides
    | none => if !p.promoted && (p.code.promo R).isSome then { p with promoted := true } else p

/-- Pieces that stand for every case of §5.6 as victims. -/
def victimPool (sd : Side) : List Piece :=
  ["PA", "DV", "+DV", "DS", "+DS", "EM", "CP", "DE"].filterMap fun n =>
    (Piece.ofBareNotation? n).map fun p => { p with side := sd }

/-- 9.3-8 (native_decide, exhaustive over the pieces). `outcome` equals the
second formulation for every piece of either table and every list of up to two
captured pieces, and for every list of three pieces drawn from the eight that
stand for the cases of §5.6. -/
theorem p8_outcome_matches_text :
    ([Rules.std, Rules.enWiki].all fun R =>
      let ps := allPieces R .sente
      let vs := allPieces R .gote
      ps.all fun p =>
        outcome R p [] == outcomeText R p []
        && (vs.all fun v => outcome R p [v] == outcomeText R p [v]
            && vs.all fun w => outcome R p [v, w] == outcomeText R p [v, w])
        && ((victimPool .gote).all fun u => (victimPool .gote).all fun v => (victimPool .gote).all fun w =>
            outcome R p [u, v, w] == outcomeText R p [u, v, w])) = true := by
  native_decide

/-- (native_decide) The cases the task names, under the default table.
A Lion that captures a Deva and then a Pawn becomes a Teaching king, not a
Furious fiend; Deva then Dark spirit gives a Buddhist spirit, the other order
a Teaching king; a Drunk elephant, a Crown prince and an Emperor that capture
a Deva become `+DE`, `CP`, `EM`; a Deva that captures a Dark spirit becomes a
Buddhist spirit; a promoted Pawn that captures a Deva becomes a Teaching king;
a Teaching king that captures a Deva stays a Teaching king, and one that
captures a Dark spirit becomes a Buddhist spirit. -/
theorem p8_named_cases :
    let pc (n : String) : Piece := (Piece.ofBareNotation? n).getD default
    let v (n : String) : Piece := { pc n with side := .gote }
    let out (n : String) (vs : List String) : String := (outcome .std (pc n) (vs.map v)).bareNotation
    [out "LI" ["DV", "PA"], out "LI" ["PA"], out "LI" ["DV", "DS"], out "LI" ["DS", "DV"],
     out "DE" ["DV"], out "CP" ["DV"], out "EM" ["DV"], out "+DE" ["DS"],
     out "DV" ["DS"], out "DV" ["PA"], out "DV" ["DV"], out "DS" ["DV"],
     out "+PA" ["DV"], out "+PA" ["PA"], out "+DV" ["DV"], out "+DV" ["+DV"], out "+DV" ["DS"], out "+DS" ["+DV"],
     out "DH" ["PA"], out "DH" ["+DS"]]
    = ["+DV", "+LI", "+DS", "+DV",
       "+DE", "CP", "EM", "+DE",
       "+DS", "+DV", "+DV", "+DV",
       "+DV", "+PA", "+DV", "+DV", "+DS", "+DV",
       "DH", "+DS"] := by
  native_decide

/-- (native_decide) The capturing moves that leave the piece as it was, so
that the move string has no `+` although the move captures. Under the default
table: the five kinds that cannot promote and every promoted piece, when they
capture none of the four pieces of §5.6; the three royals always; and `+DV`
capturing a Deva or Teaching king, `+DS` capturing a Dark spirit or Buddhist
spirit. The count is of (piece, victim) pairs over the 181 × 181 notations:
93 × 181 − 90 × 4 + 4. -/
theorem p8_capture_without_plus :
    let ps := allPieces .std .sente
    let vs := allPieces .std .gote
    let unchanged := ps.flatMap fun p => vs.filterMap fun v => if outcome .std p [v] == p then some (p, v) else none
    unchanged.length = 16477
    ∧ ((unchanged.filter fun e => (convTarget e.2).isSome && !e.1.royal).map fun e =>
        (e.1.bareNotation, e.2.bareNotation)) = [("+DV", "DV"), ("+DV", "+DV"), ("+DS", "DS"), ("+DS", "+DS")] := by
  native_decide

/-! ## 9.3-9  The move notation determines the result -/

/-- 9.3-9 (general). Two valid moves of one position with the same start square
and the same landing squares are equal: same captures, same piece afterwards,
same `+`. In particular a hook move gives the same result by whatever path. -/
theorem p9_notation_determines_result {R : Rules} {pos : Position} {m₁ m₂ : GMove}
    (h₁ : m₁ ∈ legalMovesRaw R pos) (h₂ : m₂ ∈ legalMovesRaw R pos)
    (hsrc : m₁.src = m₂.src) (hpath : m₁.path = m₂.path) : m₁ = m₂ :=
  notation_determines_move h₁ h₂ hsrc hpath

/-- (native_decide) The kinds in which two symbols name the same direction, or
the lion move stands beside slides or lines. By the theorem above the result
of a move string is the same whichever symbol produced it. -/
theorem kinds_with_two_symbols_on_one_direction :
    (Kind.all.filterMap fun k =>
      let m := k.info.move
      let leapDirs := m.leaps.filterMap fun v => Dir.all.find? fun d =>
        (List.range 25).any fun n => v == (d.vec.1 * ((n + 1 : Nat) : Int), d.vec.2 * ((n + 1 : Nat) : Int))
      let ds := m.slides.map (·.1) ++ m.fly ++ m.hook ++ m.line.map (·.1) ++ leapDirs
      if (ds.any fun d => ds.count d > 1) || (m.lion && (!m.slides.isEmpty || !m.line.isEmpty))
      then some k.info.name else none)
    = ["Great dragon", "Donkey", "Teaching king", "Buddhist spirit", "Furious fiend"] := by native_decide

/-- (native_decide) Square names: printing and parsing are inverse on all 625 squares. -/
theorem square_names_roundtrip :
    (allSquares .std).all (fun s => Sq.parse? s.name == some s) = true := by native_decide

/-! ## 9.3-10  Pieces without a move, and positions without a legal move -/

/-- Does the piece, alone on the board, have a move from `s`? -/
def mobileAlone (R : Rules) (p : Piece) (s : Sq) : Bool :=
  !(allPaths R (Board.empty.set s (some p)) s p).isEmpty

/-- (native_decide, exhaustive: 181 notations × 625 squares, Sente). The pieces
that have no move from some square of an empty board, with the number of such
squares and their ranks: nine notations, on Gote's back rank, and the Knight
on the last two ranks. `+ST` and `+IR` are promoted pieces: they can never
change again. Gote's pieces are the same, rotated (`stuck_gote`). -/
theorem p10_stuck_pieces :
    ((allPieces .std .sente).filterMap fun p =>
      let l := (allSquares .std).filter fun s => !mobileAlone .std p s
      if l.isEmpty then none else some (p.bareNotation, l.length, (l.map (·.rank)).eraseDups))
    = [("LA", 25, [1]), ("KN", 50, [1, 2]), ("RL", 25, [1]), ("WO", 25, [1]), ("ST", 25, [1]),
       ("+ST", 25, [1]), ("IR", 25, [1]), ("+IR", 25, [1]), ("PA", 25, [1])] := by native_decide

theorem stuck_gote :
    ((allPieces .std .gote).filterMap fun p =>
      let l := (allSquares .std).filter fun s => !mobileAlone .std p s
      if l.isEmpty then none else some (p.bareNotation, l.length, (l.map (·.rank)).eraseDups))
    = [("LA", 25, [25]), ("KN", 50, [24, 25]), ("RL", 25, [25]), ("WO", 25, [25]), ("ST", 25, [25]),
       ("+ST", 25, [25]), ("IR", 25, [25]), ("+IR", 25, [25]), ("PA", 25, [25])] := by native_decide

/-- 9.3-10 (general). A side that has an Emperor has a legal move whenever a
square of the board is empty. With 354 pieces at most on 625 squares there
always is one, so only a side whose Emperor has been captured can be without
a legal move. -/
theorem p10_emperor_has_move {R : Rules} {pos : Position} {s q : Sq} {p : Piece}
    (hs : s ∈ allSquares R) (hp : pos.board s = some p) (hside : p.side = pos.turn)
    (he : p.isEmperor R = true) (hq : q ∈ allSquares R) (hempty : pos.board q = none) :
    legalMovesRaw R pos ≠ [] := emperor_has_move hs hp hside he hq hempty

/-! ## 9.3-11  Check -/

/-- 9.3-11 (general). A side that loses by having its royals captured was in
check immediately before the capturing move. -/
theorem p11_loser_was_in_check {R : Rules} {pos : Position} {m : GMove} (h : m ∈ legalMovesRaw R pos)
    (h1 : pos.board.royalCount R pos.turn.opp ≠ 0)
    (h0 : (applyMove pos.board m).royalCount R pos.turn.opp = 0) :
    inCheck R pos.board pos.turn.opp = true := loser_was_in_check h h1 h0

/-- (general) §6: "Only pieces with the lion move or a line multi-step move can
capture more than one piece in a move." -/
theorem p11_multi_capture {R : Rules} {pos : Position} {m : GMove} (h : m ∈ legalMovesRaw R pos)
    {p : Piece} (hp : pos.board m.src = some p) (h2 : 2 ≤ m.captured.length) :
    (p.move R).lion = true ∨ (p.move R).line ≠ [] := by
  cases hl : (p.move R).lion with
  | true => exact Or.inl rfl
  | false =>
    by_cases hline : (p.move R).line = []
    · have := at_most_one_captured h hp hl hline
      omega
    · exact Or.inr hline

/-- (native_decide) The notations concerned, under the default table. -/
theorem p11_multi_capturers :
    ((allPieces .std .sente).filter fun p => (p.move .std).lion || !(p.move .std).line.isEmpty).map (·.bareNotation)
      = ["+DV", "+DS", "SE", "+WU", "+EB", "HF", "LI", "+LI", "LD"] := by native_decide

/-! ## 9.3-12  The initial position -/

/-- 9.3-12 (native_decide). The initial position has 304 legal moves for Sente,
all with different results; if Gote were to move, also 304. 271 of them are
moves of the Emperor to the 271 empty squares; no move captures; neither side
is in check. There are 307 valid move strings: the three that are not
canonical are the Lion dog's `13t13r13q`, `13t15r16q` and `13t11r10q` (landing
sequence `2 3`, the same move as `3`). -/
theorem p12_initial_position :
    (legalMoves .std startPositionFast).length = 304
    ∧ (legalMovesRaw .std startPositionFast).eraseDups.length = 307
    ∧ ((legalMovesRaw .std startPositionFast).filter fun m => !(legalMoves .std startPositionFast).contains m).map (·.toString)
        = ["13t13r13q", "13t15r16q", "13t11r10q"]
    ∧ (legalMoves .std ⟨startPositionFast.board, .gote⟩).length = 304
    ∧ ((legalMoves .std startPositionFast).filter fun m =>
        (startBoard m.src).map (·.bareNotation) == some "EM").length = 271
    ∧ ((allSquares .std).filter fun s => (startBoard s).isNone).length = 271
    ∧ ((legalMoves .std startPositionFast).filter fun m => !m.captured.isEmpty).length = 0
    ∧ inCheck .std startPositionFast.board .sente = false
    ∧ inCheck .std startPositionFast.board .gote = false := by native_decide

/-! ## Further properties -/

/-- (native_decide) §6 "Two Pawns on one file": the Pawn moves only straight
forward, no piece promotes to a Pawn under either table, and conversion gives
`+DV` or `+DS`. In the initial position no two Pawns of a side share a file. -/
theorem pawns_stay_on_file :
    ((Code.ofSfen? "PA").map fun c => c.info.kind.info.move) = some ⟨[(.F, 1)], [], [], [], [], false, false⟩
    ∧ (Code.all.all fun c => (c.info.promo.bind (·.info.sfen)) != some "PA" && (c.info.promoEn.bind (·.info.sfen)) != some "PA") = true
    ∧ ([Side.sente, Side.gote].all fun sd =>
        let files := ((startBoard.pieces .std).filter fun e => e.2.side == sd && e.2.code.info.sfen == "PA").map (·.1.file)
        files.eraseDups.length == files.length) = true := by native_decide

/-- (native_decide) §5.7 and §2: the handed pairs are mirror images of each
other: Left and Right general, Left and Right chariot. The Deva and the Dark
spirit are mirror images too. -/
theorem handed_pairs_mirror :
    ([("LE", "RI"), ("LC", "RH"), ("DV", "DS")].all fun (l, r) =>
      match kindOfNotation? .std l, kindOfNotation? .std r with
      | some a, some b => sameMove (mirrorMove a.info.move) b.info.move
      | _, _ => false) = true := by native_decide

end Tai.Check
