/-
Pieces: kinds, codes, promotion, conversion, royals (spec §3, §4, §5.6, §6).
-/
import Tai.Basic
import Tai.Generated.Pieces

namespace Tai
open Gen

/-- A piece kind: an index into the kind table (93 initial kinds, then the 26
promoted forms of spec §3.2). A kind determines how a piece moves. -/
abbrev Kind := Fin 119

/-- An initial kind: one of the 93 two-letter SFEN codes. -/
abbrev Code := Fin 93

def Kind.info (k : Kind) : KindInfo := kindTable[k]
def Code.info (c : Code) : CodeInfo Kind := codeTable[c]

def Kind.all : List Kind := List.finRange 119
def Code.all : List Code := List.finRange 93

def Code.ofSfen? (s : String) : Option Code := Code.all.find? fun c => c.info.sfen == s

/-- The promotion of a code under the table in force (spec §4). -/
def Code.promo (R : Rules) (c : Code) : Option Kind :=
  if R.enPromo then c.info.promoEn else c.info.promo

/-- A piece on the board. Following spec §3.2 and §7.3, a piece is identified by
its owner, a code, and whether it carries `+`: `+PA` (a Gold general promoted
from a Pawn) and `GO` are different pieces. A converted piece (§5.6) is `+DV`
or `+DS` whatever it was before. -/
structure Piece where
  side : Side
  code : Code
  promoted : Bool
  deriving DecidableEq, Repr, Inhabited

namespace Piece

/-- `+XX` is only meaningful if `XX` can promote (spec §7.3). -/
def wellFormed (R : Rules) (p : Piece) : Bool := !p.promoted || (p.code.promo R).isSome

/-- The kind that determines the piece's move (spec §3 "Promotes to"). -/
def kind (R : Rules) (p : Piece) : Kind :=
  if p.promoted then (p.code.promo R).getD p.code.info.kind else p.code.info.kind

def move (R : Rules) (p : Piece) : MoveSpec := (p.kind R).info.move

/-- Royal (spec §6), by notation as in JSON `special.royals`: `EM`, `CP`, `+DE`. -/
def royal (p : Piece) : Bool := if p.promoted then p.code.info.royalPromoted else p.code.info.royal

/-- Spec §4: only an unpromoted piece whose code has a promotion can promote. -/
def canPromote (R : Rules) (p : Piece) : Bool := !p.promoted && (p.code.promo R).isSome

def promote (p : Piece) : Piece := { p with promoted := true }

/-- The piece has the Emperor's move (spec §5.5). -/
def isEmperor (R : Rules) (p : Piece) : Bool := (p.move R).emperor

/-- SFEN token: `+` if promoted, then the code, lower case for Gote (spec §7.1). -/
def sfenToken (p : Piece) : String :=
  let c := p.code.info.sfen
  (if p.promoted then "+" else "") ++ (match p.side with | .sente => c | .gote => c.toLower)

/-- Notation without the side: `XX` or `+XX`, as used in the spec's lists. -/
def bareNotation (p : Piece) : String :=
  (if p.promoted then "+" else "") ++ p.code.info.sfen

end Piece

/-! ## Promotion and conversion at the end of a move (spec §4, §5.6)

`outcome R p victims` is the piece that stands on the destination square after
a move of `p` that captured `victims`, in the order of capture.

* no capture: the piece is unchanged (§4 "a move that does not capture never
  promotes");
* §5.6 "Exceptions": a royal (`EM`, `CP`, `+DE`) stays as it is, and the Drunk
  elephant promotes to Crown prince "as on any capture". The Drunk elephant is
  recognised as the piece whose promotion is a royal;
* otherwise, if a Deva, Teaching king, Dark spirit or Buddhist spirit was
  captured, the last of them decides: the piece becomes `+DV` or `+DS`
  ("conversion replaces promotion on that move");
* otherwise the piece promotes if it can (§4 "Compulsory"). -/

/-- §5.6: what a captured piece turns its captor into. The Deva is `DV` and the
Teaching king `+DV`, so the test is on the code; the same for `DS` and `+DS`. -/
def convTarget (v : Piece) : Option Code :=
  if v.code = codeDV then some codeDV
  else if v.code = codeDS then some codeDS
  else none

/-- §5.6 "Exceptions": royals, and the piece that promotes to a royal. -/
def Piece.exempt (R : Rules) (p : Piece) : Bool := p.royal || (p.canPromote R && p.promote.royal)

/-- §4 "Compulsory". -/
def Piece.promoted' (R : Rules) (p : Piece) : Piece := if p.canPromote R then p.promote else p

def outcome (R : Rules) (p : Piece) (victims : List Piece) : Piece :=
  if victims.isEmpty then p
  else if p.exempt R then p.promoted' R
  else match victims.reverse.findSome? convTarget with
    | some c => ⟨p.side, c, true⟩
    | none => p.promoted' R

/-- All well-formed pieces of one side: the 93 `XX` and the `+XX` of every code
that promotes under the table in force. -/
def allPieces (R : Rules) (sd : Side) : List Piece :=
  Code.all.flatMap fun c =>
    [⟨sd, c, false⟩] ++ (if (c.promo R).isSome then [⟨sd, c, true⟩] else [])

/-- Parse `XX` / `+XX` (upper case) into a Sente piece. -/
def Piece.ofBareNotation? (s : String) : Option Piece :=
  match s.toList with
  | '+' :: cs => (Code.ofSfen? (String.ofList cs)).map fun c => ⟨.sente, c, true⟩
  | cs => (Code.ofSfen? (String.ofList cs)).map fun c => ⟨.sente, c, false⟩

end Tai
