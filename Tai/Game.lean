/-
Playing moves, check, game end and repetition (spec §6), move strings (§7.5),
the SFEN reader (§7.1, §7.3) and perft (§7.5).
-/
import Tai.MoveGen

namespace Tai

/-- The board after a move: the piece leaves `src`, the captured pieces are
removed, and the piece as it is after the move stands on `dest`. `dest` may
equal `src` (a lion move or a line multi-step move returning to the start). -/
def applyMove (b : Board) (m : GMove) : Board :=
  ⟨fun q =>
    if q = m.dest then some m.after
    else if q = m.src then none
    else if q ∈ m.captured then none
    else b q⟩

/-- Play a move. The board is re-packed into an array to keep lookups fast. -/
def Position.play (R : Rules) (pos : Position) (m : GMove) : Position :=
  ⟨(applyMove pos.board m).freeze R, pos.turn.opp⟩

/-- Spec §6: "A side is in check when the opponent could capture all of that
side's royals with its next single move." The opponent's moves are its legal
moves: an Emperor gives check only by a capture that §5.5 allows. -/
def inCheck (R : Rules) (b : Board) (x : Side) : Bool :=
  let rs := b.royalSquares R x
  !rs.isEmpty && (legalMovesRaw R ⟨b, x.opp⟩).any fun m => rs.all fun r => m.captured.contains r

/-! ## Move strings (spec §7.5) -/

/-- Split a move string into square names: each is a run of digits followed by
one lower-case letter. Returns the names and whether a trailing `+` was present. -/
def splitMoveString (s : String) : Option (List String × Bool) :=
  let cs := s.toList
  let (cs, promo) := if cs.getLast? = some '+' then (cs.dropLast, true) else (cs, false)
  let rec go : Nat → List Char → List String → Option (List String)
    | 0, _, _ => none
    | _, [], acc => some acc.reverse
    | fuel + 1, cs, acc =>
      let ds := cs.takeWhile Char.isDigit
      let r1 := cs.dropWhile Char.isDigit
      match r1 with
      | l :: r2 => if ds.isEmpty || !l.isLower then none else go fuel r2 (String.ofList (ds ++ [l]) :: acc)
      | [] => none
  (go (cs.length + 1) cs []).map fun names => (names, promo)

/-- Parse a move string into `(src, path, promote)`. -/
def parseMoveString (s : String) : Option (Sq × List Sq × Bool) := do
  let (names, promo) ← splitMoveString s
  let sqs ← names.mapM Sq.parse?
  match sqs with
  | src :: p :: path => some (src, p :: path, promo)
  | _ => none

/-- The moves that a move string denotes in a position (spec §7.5: "A reader
accepts every valid string for the move", and "rejects a string whose `+` does
not match"). The string is looked up among all valid strings, and the answer
is the canonical representative of its move, the one `legalMoves` lists. The
result has one element for a valid string and none for an invalid one. -/
def movesOfString (R : Rules) (pos : Position) (s : String) : List GMove :=
  match parseMoveString s with
  | none => []
  | some (src, path, promo) =>
    let all := legalMovesRaw R pos
    let t := canonTable R all
    ((all.filter fun m => m.src = src && m.path = path && m.promote = promo).filterMap
      (canonicalIn R t)).eraseDups

/-- The move a string denotes, if it denotes exactly one. -/
def readMove (R : Rules) (pos : Position) (s : String) : Option GMove :=
  match movesOfString R pos s with
  | [m] => some m
  | _ => none

/-! ## Game end and repetition (spec §6) -/

inductive Reason where
  /-- all royals of the loser were captured -/
  | royalsCaptured
  /-- the loser was to move and had no legal move -/
  | noLegalMove
  /-- fourth occurrence, every move of the loser in the cycle gave check -/
  | perpetualCheck
  deriving DecidableEq, Repr

inductive DrawReason where
  /-- fourth occurrence of a position; neither side gave check with every move
  in between, or both did -/
  | repetition
  /-- the move limit was reached -/
  | moveLimit
  deriving DecidableEq, Repr

inductive Status where
  | ongoing
  | won (winner : Side) (why : Reason)
  | draw (why : DrawReason)
  deriving DecidableEq, Repr

/-- One move of the game record: the position it was played from (board key and
side to move), and whether it gave check. Spec §6: "A move gives check if the
opponent is in check after it." -/
structure Ply where
  key : List (Option Piece)
  mover : Side
  gaveCheck : Bool

structure GameState where
  pos : Position
  /-- the moves played so far, newest first -/
  history : List Ply

def GameState.start (pos : Position) : GameState := ⟨pos, []⟩

/-- Number of earlier occurrences of the current position in the game. -/
def GameState.earlierOccurrences (R : Rules) (st : GameState) : Nat :=
  let k := st.pos.board.key R
  st.history.countP fun pl => pl.mover = st.pos.turn && pl.key == k

/-- The plies played since the first occurrence of the current position
(oldest last), if the current position has occurred before. -/
def GameState.cycle (R : Rules) (st : GameState) : List Ply :=
  let k := st.pos.board.key R
  let flags := st.history.map fun pl => pl.mover = st.pos.turn && pl.key == k
  -- index (from the newest ply) of the oldest matching ply
  match (List.range st.history.length).reverse.find? (fun i => flags.getD i false) with
  | some i => st.history.take (i + 1)
  | none => []

/-- The move limit of §6 (v0.4): 10,000 plies, under both promotion tables. The
number is the key `move_limit_plies` of `tai_pieces.json`. -/
def moveLimit : Nat := Gen.moveLimitPlies

/-- The limit of the rules, as an argument of `GameState.status`. -/
def ruleLimit : Option Nat := some moveLimit

/-- Status of the game in the current position (the side to move has not moved
yet). `limit` is the move limit of §6: `some n` ends the game as a draw once
`n` plies have been played, `none` is no limit. The default is the limit of the
rules, `ruleLimit` (10,000 plies since v0.4; earlier versions left the value
open). `none` and other values are for replaying a record past the limit and
for the examples.

1. A side without royals has lost (§6 "End of the game").
2. Fourth occurrence of the position (§6 "Repetition"): a draw, unless every
   move of exactly one side since the first occurrence gave check; then that
   side loses. If both sides gave check with every move, it is a draw.
3. No legal move: the side to move loses.
4. The move limit: a draw.

2 and 3 cannot both apply: a position without a legal move ends the game the
first time it occurs. This is the order of §6 "Order of the end conditions" (v0.2). -/
def GameState.status (R : Rules) (limit : Option Nat := ruleLimit) (st : GameState) : Status :=
  let b := st.pos.board
  let x := st.pos.turn
  if b.royalCount R x = 0 then .won x.opp .royalsCaptured
  else if b.royalCount R x.opp = 0 then .won x .royalsCaptured
  else if st.earlierOccurrences R ≥ 3 then
    let cyc := st.cycle R
    let allCheck (sd : Side) : Bool := (cyc.filter fun pl => pl.mover = sd).all (·.gaveCheck)
    match allCheck .sente, allCheck .gote with
    | true, true => .draw .repetition
    | true, false => .won .gote .perpetualCheck
    | false, true => .won .sente .perpetualCheck
    | false, false => .draw .repetition
  else if (legalMovesRaw R st.pos).isEmpty then .won x.opp .noLegalMove
  else match limit with
    | some n => if st.history.length ≥ n then .draw .moveLimit else .ongoing
    | none => .ongoing

/-- Play one move (not checked for legality here) and record it. -/
def GameState.play (R : Rules) (st : GameState) (m : GMove) : GameState :=
  let next := st.pos.play R m
  let pl : Ply := ⟨st.pos.board.key R, st.pos.turn, inCheck R next.board next.turn⟩
  ⟨next, pl :: st.history⟩

/-- Play a move given as a string; `none` if it is not a legal move or if the
game is already over. -/
def GameState.playString (R : Rules) (limit : Option Nat) (st : GameState) (s : String) : Option GameState :=
  if st.status R limit ≠ .ongoing then none else
  match movesOfString R st.pos s with
  | [m] => some (st.play R m)
  | _ => none

def GameState.playStrings (R : Rules) (limit : Option Nat) (st : GameState) : List String → Option GameState
  | [] => some st
  | s :: rest => (st.playString R limit s).bind fun st' => st'.playStrings R limit rest

/-- Load a position from an SFEN, with the errors of §7.3:

* a `+` on a kind that cannot promote, and a leading zero in an empty-square
  count (both rejected by the parser);
* a side without a royal.

Other positions that cannot arise in play are accepted, as §7.3 says. The
third field and the move number are not looked at. -/
def loadSfen (R : Rules) (s : String) : Except String Position := do
  let sf ← parseSfen R s
  let pos : Position := ⟨(Board.ofList sf.pieces).freeze R, sf.turn⟩
  if pos.board.royalCount R .sente = 0 then throw "Sente has no royal (§7.3)"
  else if pos.board.royalCount R .gote = 0 then throw "Gote has no royal (§7.3)"
  else pure pos

/-- The SFEN of a position; `n` is the move number. -/
def Position.toSfen (R : Rules) (pos : Position) (n : Nat) : String :=
  pos.board.toSfen R ++ (match pos.turn with | .sente => " b" | .gote => " w") ++ " - " ++ toString n

/-! ## Perft (spec §7.5)

"perft(p, 0) = 1. For d ≥ 1, perft(p, d) is 0 if either side has no royal, and
otherwise the sum of perft over the positions after each legal move. A position
without a legal move counts 0. Repetition and the move limit are ignored." -/

def perft (R : Rules) (pos : Position) : Nat → Nat
  | 0 => 1
  | d + 1 =>
    if pos.board.royalCount R .sente = 0 || pos.board.royalCount R .gote = 0 then 0
    else if d = 0 then (legalMoves R pos).length
    else (legalMoves R pos).foldl (fun acc m => acc + perft R (pos.play R m) d) 0

end Tai
