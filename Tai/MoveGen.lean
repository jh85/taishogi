/-
Move generation (spec §3 "Move notation", §4, §5).

A move is fixed by its start square and the squares it lands on, in order:
that is what the move notation of §7.5 records. The generators therefore
return *paths* (lists of landing squares) and nothing else; `mkMove` derives
everything else from the path: the squares captured (every enemy piece on a
landing square, spec §3), and the piece after the move (promotion and
conversion, spec §4 and §5.6). So that the notation determines the result
(spec §9.3) holds by construction: see `Proofs/Theorems.lean`.
-/
import Std.Data.HashMap
import Std.Data.HashSet
import Tai.Board

namespace Tai

/-- A generated move.

* `src`, `path`, `promote` are exactly what the move notation of spec §7.5
  records: the start square, the squares landed on in order (one square for
  every move type except the lion move and the line multi-step move), and the
  trailing `+`.
* `captured`: the squares of the captured pieces, in the order of capture.
* `after`: the piece that stands on the last square of `path` after the move. -/
structure GMove where
  src : Sq
  path : List Sq
  captured : List Sq
  after : Piece
  promote : Bool
  deriving DecidableEq, Repr, Inhabited

/-- The square the piece ends on. -/
def GMove.dest (m : GMove) : Sq := m.path.getLastD m.src

section Generators

variable (R : Rules) (b : Board) (sd : Side) (s : Sq)

/-- §3: a destination must be on the board and must not hold a friendly piece. -/
def landable (q : Sq) : Bool :=
  onBoard R q && (match b q with
    | some r => decide (r.side ≠ sd)
    | none => true)

/-- `[q]` if `q` holds an enemy piece, else `[]`. -/
def capAt (q : Sq) : List Sq :=
  match b q with
  | some r => if r.side ≠ sd then [q] else []
  | none => []

/-- §3 `F3`, `F*`: slide from `o` in board direction `d`, squares `i, i+1, …`,
at most `fuel` of them. Stops at the edge, in front of a friendly piece, and on
the first enemy piece (capturing it). `o` is the square of the moving piece,
except for the second leg of a hook move. -/
def slideGo (o : Sq) (d : Int × Int) : Nat → Nat → List (List Sq)
  | 0, _ => []
  | fuel + 1, i =>
    let q := o.add d i
    if onBoard R q then
      match b q with
      | none => [q] :: slideGo o d fuel (i + 1)
      | some r => if r.side = sd then [] else [[q]]
    else []

/-- §3 `F!2`, `!(1,2)`: leap to `s + v` over anything in between. -/
def leapGo (v : Int × Int) : List (List Sq) :=
  let q := s.add v
  if landable R b sd q then [[q]] else []

/-- §5.4 `F~`: flying slide. Any square along the line that is empty or holds
an enemy piece can be landed on; pieces of either side are jumped over without
being captured. -/
def flyGo (d : Int × Int) : Nat → Nat → List (List Sq)
  | 0, _ => []
  | fuel + 1, i =>
    let q := s.add d i
    if onBoard R q then
      match b q with
      | none => [q] :: flyGo d fuel (i + 1)
      | some r => if r.side = sd then flyGo d fuel (i + 1) else [q] :: flyGo d fuel (i + 1)
    else []

/-- §5.3 `F^`: hook move. Slide in direction `d`; on every empty square reached
the piece may stop, or turn 90 degrees to either side and slide on. It stops
where it captures. The corner is always at least one square from the start. -/
def hookGo (d : Int × Int) : Nat → Nat → List (List Sq)
  | 0, _ => []
  | fuel + 1, i =>
    let q := s.add d i
    if onBoard R q then
      match b q with
      | none =>
        [q] ::
          (slideGo R b sd q (-d.2, d.1) R.size 1
            ++ slideGo R b sd q (d.2, -d.1) R.size 1
            ++ hookGo d fuel (i + 1))
      | some r => if r.side = sd then [] else [[q]]
    else []

/-- The 8 adjacent offsets. -/
def adj8 : List (Int × Int) :=
  [(-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1)]

/-- The 16 offsets "two squares away" (§5.1). -/
def ring2 : List (Int × Int) :=
  [(-2, -2), (-1, -2), (0, -2), (1, -2), (2, -2), (-2, -1), (2, -1), (-2, 0), (2, 0),
   (-2, 1), (2, 1), (-2, 2), (-1, 2), (0, 2), (1, 2), (2, 2)]

/-- §5.1 lion move.
* one step to an adjacent square;
* a leap to one of the 16 squares two away, over anything;
* two steps, each to an adjacent square, capturing on either; the second step
  may return to the start (igui if the first step captured, a pass otherwise). -/
def lionGo : List (List Sq) :=
  adj8.flatMap (fun v =>
    let q := s.add v
    if landable R b sd q then [[q]] else [])
  ++ ring2.flatMap (fun v =>
    let q := s.add v
    if landable R b sd q then [[q]] else [])
  ++ adj8.flatMap (fun v =>
    let q1 := s.add v
    if landable R b sd q1 then
      adj8.flatMap (fun w =>
        let q2 := q1.add w
        if q2 = s then [[q1, q2]]
        else if landable R b sd q2 then [[q1, q2]]
        else [])
    else [])

/-- §5.2 line multi-step move: the landing sequences `seqs` along board
direction `d`. A number `n` in a sequence is the square `s + n·d`; 0 is the
start square. A sequence is playable if every landing square other than the
start is on the board and does not hold a friendly piece. Squares between two
landings are jumped and play no part. -/
def lineGo (d : Int × Int) (seqs : List (List Nat)) : List (List Sq) :=
  seqs.flatMap fun sq =>
    let path := sq.map fun (n : Nat) => s.add d (n : Int)
    if sq ≠ [] ∧ path.all (fun q => q = s || landable R b sd q) then [path] else []

end Generators

/-- §5.2: the table of landing sequences of `X&2` and `X&3`. -/
def lineSeqs (n : Nat) : List (List Nat) :=
  if n = 2 then Gen.line2 else if n = 3 then Gen.line3 else []

/-- The paths of all moves of the piece `p` standing on `s`, except the
Emperor's move (§5.5), which is defined below in terms of this function.
Promotion is not considered here, nor the rule that ends a multi-landing move
at the capture of the last royal. -/
def rawPaths (R : Rules) (b : Board) (s : Sq) (p : Piece) : List (List Sq) :=
  let ms := p.move R
  let sd := p.side
  let n := R.size
  ms.slides.flatMap (fun e => slideGo R b sd s (sd.delta e.1.vec) (min e.2 n) 1)
  ++ ms.leaps.flatMap (fun v => leapGo R b sd s (sd.delta v))
  ++ ms.fly.flatMap (fun d => flyGo R b sd s (sd.delta d.vec) n 1)
  ++ ms.hook.flatMap (fun d => hookGo R b sd s (sd.delta d.vec) n 1)
  ++ (if ms.lion then lionGo R b sd s else [])
  ++ ms.line.flatMap (fun e => lineGo R b sd s (sd.delta e.1.vec) (lineSeqs e.2))

/-! ## The Emperor (spec §5.5)

"The capture is legal if and only if, in that position [the Emperor removed
from its start square, the captured piece removed, the Emperor on the
destination], no enemy piece other than the enemy Emperor has a move that
captures the piece on the destination square." A move that captures the piece
on `q` is a move that lands on `q` at any landing (rule 4).

`attacked` uses `rawPaths`, which does not contain the Emperor's move, and
`emperorPaths` is not recursive: the test cannot refer to itself. -/

/-- Some piece of side `att` other than an Emperor has a move that lands on `q`. -/
def attacked (R : Rules) (b : Board) (att : Side) (q : Sq) : Bool :=
  (b.pieces R).any fun e =>
    decide (e.2.side = att) && !e.2.isEmperor R && (rawPaths R b e.1 e.2).any (·.contains q)

/-- §5.5 rule 3: the position in which the capture on `q` by the Emperor `p`
from `s` is tested. -/
def emperorTestBoard (b : Board) (s q : Sq) (p : Piece) : Board := (b.set s none).set q (some p)

/-- §5.5 rules 2–5. -/
def emperorMayCapture (R : Rules) (b : Board) (s : Sq) (p : Piece) (q : Sq) : Bool :=
  !attacked R (emperorTestBoard b s q p) p.side.opp q

/-- Shogitter's test (§5.5, last paragraph; §8.2): the same question on the
position before the move, with the Emperor still on its start square. The
piece on `q` is replaced by an Emperor of the capturing side, so that "can an
enemy piece move to `q`" is asked of a square its own pieces may enter. Not
used by the model; `Checks/Emperor.lean` compares it with the rule of §5.5. -/
def emperorMayCaptureBefore (R : Rules) (b : Board) (p : Piece) (q : Sq) : Bool :=
  !attacked R (b.set q (some p)) p.side.opp q

/-- §5.5: every empty square; every enemy piece that passes the test. The
start square is not a destination (the Emperor cannot pass). -/
def emperorPaths (R : Rules) (b : Board) (s : Sq) (p : Piece) : List (List Sq) :=
  (allSquares R).filterMap fun q =>
    if q = s then none else
    match b q with
    | none => some [q]
    | some r =>
      if r.side = p.side then none
      else if emperorMayCapture R b s p q then some [q] else none

/-- The paths of all moves of the piece `p` on `s`. -/
def allPaths (R : Rules) (b : Board) (s : Sq) (p : Piece) : List (List Sq) :=
  rawPaths R b s p ++ (if p.isEmperor R then emperorPaths R b s p else [])

/-! ## From a path to a move (spec §3, §4, §5.6) -/

/-- Remove repeated squares, keeping the first occurrence of each. -/
def dedup : List Sq → List Sq
  | [] => []
  | x :: xs => x :: (dedup xs).filter (fun y => decide (y ≠ x))

/-- §3: "the piece … captures if [the destination] holds an enemy piece", at
every landing (§5.1, §5.2). The squares are listed once each, in the order of
the first landing on them. -/
def capsOf (b : Board) (sd : Side) (path : List Sq) : List Sq :=
  dedup (path.flatMap (capAt b sd))

/-- The move of the piece `p` from `s` along `path`. -/
def mkMove (R : Rules) (b : Board) (s : Sq) (p : Piece) (path : List Sq) : GMove :=
  let caps := capsOf b p.side path
  let after := outcome R p (caps.filterMap b.get)
  ⟨s, path, caps, after, decide (after ≠ p)⟩

/-! ## Game end inside a multi-landing move (spec §6)

"The game ends the moment the last royal is captured, and the rest of a
multi-landing move is not played." A path one of whose proper prefixes already
captures every royal of the opponent is therefore not a move; the prefix is. -/

/-- The non-empty proper prefixes of a path. -/
def properPrefixes (path : List Sq) : List (List Sq) :=
  (List.range (path.length - 1)).map fun k => path.take (k + 1)

/-- `oppRoyals` are the squares of the opponent's royals. -/
def cutShort (b : Board) (sd : Side) (oppRoyals : List Sq) (path : List Sq) : Bool :=
  !oppRoyals.isEmpty &&
    (properPrefixes path).any fun pre => oppRoyals.all fun r => (pre.flatMap (capAt b sd)).contains r

/-- All moves of the piece `p` on `s`. -/
def pieceMoves (R : Rules) (b : Board) (oppRoyals : List Sq) (s : Sq) (p : Piece) : List GMove :=
  ((allPaths R b s p).filter fun path => !cutShort b p.side oppRoyals path).map (mkMove R b s p)

/-- Every valid move of the side to move, one entry for every way of making it:
each entry is a valid move string of §7.5 (start square, landing squares, `+`).
The same entry can occur more than once (a hook move by two paths, a slide and
a leap to the same square), and different entries can lead to the same position
(route variants of a lion move or of a line multi-step move). `legalMoves`
below lists each move once. -/
def legalMovesRaw (R : Rules) (pos : Position) : List GMove :=
  let oppRoyals := pos.board.royalSquares R pos.turn.opp
  (allSquares R).flatMap fun s =>
    match pos.board s with
    | some p => if p.side = pos.turn then pieceMoves R pos.board oppRoyals s p else []
    | none => []

/-! ## Move strings (spec §7.5) -/

/-- `<from><landing squares…>` with a trailing `+` if the piece changes kind. -/
def GMove.toString (m : GMove) : String :=
  m.src.name ++ String.join (m.path.map Sq.name) ++ (if m.promote then "+" else "")

/-! ## One move per resulting position (spec §7.5)

"Two moves are the same move when they lead to the same position (the board
and the side to move). A move generator lists each move once, written with its
canonical string: the fewest landings, and among those the string that comes
first in ASCII order."

Two valid moves of one position lead to the same board exactly when they have
the same `resultKey` (argued below, and checked on samples against the boards
themselves in `Checks/Canonical.lean`):

* a move that ends on its start square with its piece unchanged alters the
  board only by its captures, so its key is the set of captured squares. Two
  different pieces can make such a move with the same result: any two passes,
  or two Lions that capture the same neighbour and step back.
* any other move empties its start square or changes the piece on it, so the
  start square, the end square, the piece after the move and the set of
  captured squares are all visible in the resulting board. The piece after the
  move is part of the key because of §5.6: `1 2 1` and `2 1` of a line
  multi-step move capture the same pieces and end on the same square, but in a
  different order, and "the one captured last decides". -/

def insertSorted (x : Nat) : List Nat → List Nat
  | [] => [x]
  | y :: ys => if x < y then x :: y :: ys else if x = y then y :: ys else y :: insertSorted x ys

def GMove.resultKey (R : Rules) (m : GMove) : List Nat :=
  let caps := m.captured.foldl (fun acc q => insertSorted (Board.idx R q) acc) []
  if m.dest = m.src && !m.promote then 0 :: caps
  else (1 + m.after.code.val * 2 + (if m.after.promoted then 1 else 0))
    :: Board.idx R m.src :: Board.idx R m.dest :: caps

/-- For every result key, the best move seen so far with its number of landings
and its string. -/
abbrev CanonTable := Std.HashMap (List Nat) (Nat × String × GMove)

/-- §7.5: fewer landings first, then the earlier string in ASCII order. -/
def canonTable (R : Rules) (ms : List GMove) : CanonTable :=
  ms.foldl (fun t m =>
    let k := m.resultKey R
    let len := m.path.length
    let str := m.toString
    match t[k]? with
    | none => t.insert k (len, str, m)
    | some (l, st, _) =>
      if len < l || (len == l && decide (str < st)) then t.insert k (len, str, m) else t) {}

/-- The canonical move with the same result as `m`. -/
def canonicalIn (R : Rules) (t : CanonTable) (m : GMove) : Option GMove :=
  (t[m.resultKey R]?).map (·.2.2)

/-- Keep the first move of every result key. -/
def keepFirst (R : Rules) : Std.HashSet (List Nat) → List GMove → List GMove
  | _, [] => []
  | seen, m :: ms =>
    let k := m.resultKey R
    if seen.contains k then keepFirst R seen ms else m :: keepFirst R (seen.insert k) ms

/-- The legal moves of the side to move, each once, as its canonical
representative (spec §6: no rule restricts a move because of check; there is
no separate pass move). -/
def legalMoves (R : Rules) (pos : Position) : List GMove :=
  let all := legalMovesRaw R pos
  let t := canonTable R all
  keepFirst R {} (all.filter fun m => canonicalIn R t m == some m)

theorem keepFirst_subset {R : Rules} {m : GMove} :
    ∀ (l : List GMove) (seen : Std.HashSet (List Nat)), m ∈ keepFirst R seen l → m ∈ l := by
  intro l
  induction l with
  | nil => intro seen h; simp [keepFirst] at h
  | cons a as ih =>
    intro seen h
    simp only [keepFirst] at h
    split at h
    · exact List.mem_cons_of_mem _ (ih _ h)
    · rcases List.mem_cons.mp h with rfl | h
      · exact List.mem_cons_self
      · exact List.mem_cons_of_mem _ (ih _ h)

/-- Every listed move is a valid move, so everything proved about
`legalMovesRaw` holds for the moves of `legalMoves`. -/
theorem legalMoves_subset {R : Rules} {pos : Position} {m : GMove} (h : m ∈ legalMoves R pos) :
    m ∈ legalMovesRaw R pos := by
  unfold legalMoves at h
  exact (List.mem_filter.mp (keepFirst_subset _ _ h)).1

end Tai
