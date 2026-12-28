/-
Helpers for the consistency checks: a parser for the move strings of spec §3
("Move notation"), written in Lean independently of the one in
`scripts/gen_data.py`, set comparison, and lookups by notation.
-/
import Tai.Start
import Tai.Generated.SpecDoc

namespace Tai.Check
open Tai

/-- Same elements, order and multiplicity ignored. -/
def sameSet [BEq α] (a b : List α) : Bool := a.all b.contains && b.all a.contains

/-- Same elements and the same number of them. -/
def sameList [BEq α] (a b : List α) : Bool := sameSet a b && a.length == b.length

def note (ok : Bool) (msg : String) : List String := if ok then [] else [msg]

def parseDir (cs : List Char) : Option Dir := Dir.all.find? fun d => d.name.toList == cs

def allDigits (cs : List Char) : Bool := !cs.isEmpty && cs.all Char.isDigit

def emptyMove : MoveSpec := ⟨[], [], [], [], [], false, false⟩

/-- One token of a move string (spec §3 "Move notation"). -/
def parseToken (acc : MoveSpec) (tok : String) : Option MoveSpec :=
  let cs := tok.toList
  if tok == ";" then some acc
  else if tok == "lion" then some { acc with lion := true }
  else if tok == "emperor" then some { acc with emperor := true }
  else match cs with
  | '!' :: '(' :: rest =>
    -- `!(x,y)`: leap x to the right and y forward
    let inner := rest.takeWhile (· ≠ ')')
    let xs := inner.takeWhile (· ≠ ',')
    let ys := (inner.dropWhile (· ≠ ',')).drop 1
    match (String.ofList xs).toInt?, (String.ofList ys).toInt? with
    | some x, some y => some { acc with leaps := acc.leaps ++ [(x, y)] }
    | _, _ => none
  | _ =>
    let ds := cs.takeWhile Char.isUpper
    let rest := cs.dropWhile Char.isUpper
    match parseDir ds with
    | none => none
    | some d =>
      match rest with
      | ['*'] => some { acc with slides := acc.slides ++ [(d, Gen.unlimitedDistance)] }
      | ['~'] => some { acc with fly := acc.fly ++ [d] }
      | ['^'] => some { acc with hook := acc.hook ++ [d] }
      | ['&', '2'] => some { acc with line := acc.line ++ [(d, 2)] }
      | ['&', '3'] => some { acc with line := acc.line ++ [(d, 3)] }
      | '!' :: n =>
        if allDigits n then
          let k : Int := digitsToNat n
          some { acc with leaps := acc.leaps ++ [(d.vec.1 * k, d.vec.2 * k)] }
        else none
      | n => if allDigits n then some { acc with slides := acc.slides ++ [(d, digitsToNat n)] } else none

/-- Parse a move string of the tables. `*` is recorded as `Gen.unlimitedDistance`. -/
def parseMoveText (s : String) : Option MoveSpec :=
  let toks := ((splitOnChar ' ' s.toList).map String.ofList).filter (· ≠ "")
  if toks.isEmpty then none else toks.foldlM parseToken emptyMove

/-- Equality of structured moves up to the order of the entries. -/
def sameMove (a b : MoveSpec) : Bool :=
  sameList a.slides b.slides && sameList a.leaps b.leaps && sameList a.fly b.fly
  && sameList a.hook b.hook && sameList a.line b.line
  && a.lion == b.lion && a.emperor == b.emperor

/-- The kind a notation `XX` / `+XX` moves as under the table in force; `none`
if the notation is not well-formed. -/
def kindOfNotation? (R : Rules) (s : String) : Option Kind :=
  (Piece.ofBareNotation? s).bind fun p => if p.wellFormed R then some (p.kind R) else none

/-- Squares of the initial position as a board. -/
def startBoard : Board := startPositionFast.board

/-- Rank number of a rank letter (`a` = 1, …, `y` = 25). -/
def rankOfLetter (s : String) : Nat :=
  match s.toList with
  | [c] => c.toNat - 96
  | _ => 0

/-- Left-right mirror image of a structured move. -/
def mirrorDir : Dir → Dir
  | .L => .R | .R => .L | .FL => .FR | .FR => .FL | .BL => .BR | .BR => .BL | d => d

def mirrorMove (m : MoveSpec) : MoveSpec :=
  { m with slides := m.slides.map fun e => (mirrorDir e.1, e.2), leaps := m.leaps.map fun v => (-v.1, v.2),
           fly := m.fly.map mirrorDir, hook := m.hook.map mirrorDir,
           line := m.line.map fun e => (mirrorDir e.1, e.2) }

def symmetric (m : MoveSpec) : Bool := sameMove (mirrorMove m) m

end Tai.Check

namespace Tai.Check
open Tai

/-! ## Building positions for the examples -/

/-- A piece from an SFEN token: `EM`, `em`, `+LI`, … -/
def tokenPiece? (R : Rules) (tok : String) : Option Piece :=
  let cs := tok.toList
  let (prom, body) := match cs with
    | '+' :: rest => (true, rest)
    | _ => (false, cs)
  let sd : Side := if body.all Char.isUpper then .sente else .gote
  (Code.ofSfen? (String.ofList (body.map Char.toUpper))).bind fun c =>
    let p : Piece := ⟨sd, c, prom⟩
    if p.wellFormed R then some p else none

/-- A position from (square, token) pairs; `none` if a square or a token is bad. -/
def mkPositionR (R : Rules) (turn : Side) (l : List (String × String)) : Option Position :=
  (l.mapM fun (sq, tok) => do
    let s ← Sq.parse? sq
    let p ← tokenPiece? R tok
    pure (s, p)).map fun ps => ⟨(Board.ofList ps).freeze R, turn⟩

def mkPosition (turn : Side) (l : List (String × String)) : Option Position := mkPositionR .std turn l

/-- Is the move string a legal move (denoting exactly one move)? -/
def isLegal (pos : Position) (s : String) : Bool := (movesOfString .std pos s).length == 1

/-- The position after a move string; the position itself if the string is not a legal move. -/
def after (pos : Position) (s : String) : Position :=
  match movesOfString .std pos s with
  | [m] => pos.play .std m
  | _ => pos

def tokenAt (pos : Position) (sq : String) : Option String :=
  (Sq.parse? sq).bind fun s => (pos.board s).map (·.sfenToken)

/-- The canonical string of the move a string denotes (§7.5). -/
def canonicalString (pos : Position) (s : String) : Option String :=
  (readMove .std pos s).map (·.toString)

/-- The canonical strings of the legal moves of the piece on `sq`, sorted. -/
def movesFrom (pos : Position) (sq : String) : List String :=
  match Sq.parse? sq with
  | none => []
  | some s => (((legalMoves .std pos).filter (·.src == s)).map (·.toString)).toArray.qsort (· < ·) |>.toList

/-- Number of valid strings and of legal moves of the piece on `sq`. -/
def countsFrom (pos : Position) (sq : String) : Nat × Nat :=
  match Sq.parse? sq with
  | none => (0, 0)
  | some s => ((((legalMovesRaw .std pos).filter (·.src == s)).map (·.toString)).eraseDups.length,
      ((legalMoves .std pos).filter (·.src == s)).length)

/-- Pseudo-random numbers (a linear congruential generator). -/
def lcg (x : Nat) : Nat := (x * 1103515245 + 12345) % 2147483648

/-- A pseudo-random position with pieces drawn from `pool`. -/
def randomPositionFrom (pool : Array Piece) (R : Rules) (seed n : Nat) : Position := Id.run do
  let mut x := lcg (seed + 1)
  let mut ps : List (Sq × Piece) := []
  for _ in [0:n] do
    x := lcg x
    let p := pool[(x / 65536) % pool.size]!
    x := lcg x
    let f := (x / 65536) % R.size
    x := lcg x
    let r := (x / 65536) % R.size
    let s : Sq := ⟨f + 1, r + 1⟩
    if !(ps.any fun e => e.1 == s) then
      ps := (s, p) :: ps
  x := lcg x
  pure ⟨(Board.ofList ps).freeze R, if x / 65536 % 2 == 0 then .sente else .gote⟩

/-- Every well-formed piece of both sides. -/
def allPool (R : Rules) : Array Piece := (allPieces R .sente ++ allPieces R .gote).toArray

def randomPosition (R : Rules) (seed n : Nat) : Position := randomPositionFrom (allPool R) R seed n

/-- The pieces with special moves, of both sides: lion move, line multi-step
move, hook move, flying slide, the two Great dragons, the pieces of §5.6, the
royals with the Drunk elephant, and some pieces that can be left without a move. -/
def specialPool : Array Piece :=
  (["LI", "+LI", "+DS", "+EB", "LD", "+WU", "+DV", "HF", "SE", "HM", "+PN", "TE", "+OK", "CA", "PE", "+BB",
    "GD", "+KR", "DV", "DS", "DE", "+DE", "CP", "EM", "PA", "KN", "LA", "IR",
    "li", "+li", "+ds", "+eb", "ld", "+wu", "+dv", "hf", "se", "hm", "+pn", "te", "+ok", "ca", "pe", "+bb",
    "gd", "+kr", "dv", "ds", "de", "+de", "cp", "em", "pa", "kn", "la", "ir"].filterMap (tokenPiece? .std)).toArray

end Tai.Check
