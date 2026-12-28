/-
Tai shogi — basic types: sides, squares, directions, board geometry, and the
record types that the generated data files fill in.

Spec references are to `tai_spec_en.md` (provisional specification v0.3; no rule has changed since v0.1).
-/
namespace Tai

/-! ## Sides (spec §2, §7.1) -/

inductive Side where
  | sente | gote
  deriving DecidableEq, Repr, Inhabited

def Side.opp : Side → Side
  | .sente => .gote
  | .gote => .sente

@[simp] theorem Side.opp_opp (s : Side) : s.opp.opp = s := by cases s <;> rfl
theorem Side.opp_ne (s : Side) : s.opp ≠ s := by cases s <;> decide

/-! ## Squares and geometry (spec §2)

A square is `(file, rank)`, both 1-based, exactly as the spec writes them:
files are numbered 1..25 from Sente's right, ranks 1..25 from the top
(`a` = 1 is Gote's back rank, `y` = 25 is Sente's back rank). Coordinates are
integers so that off-board squares can be computed and rejected by `onBoard`.

`Rules` carries the two parameters of the model: the board size, so that the
same definitions can be run on small boards for exhaustive checks, and the
promotion table in force (spec §4: the default table, or the English Wikipedia
option). The real game is `Rules.std` (25 × 25, default table). -/

structure Sq where
  file : Int
  rank : Int
  deriving DecidableEq, Repr, Inhabited, Hashable

structure Rules where
  /-- number of files = number of ranks -/
  size : Nat
  /-- spec §4 "Option": only the 36 kinds of the English Wikipedia table promote -/
  enPromo : Bool
  deriving DecidableEq, Repr

/-- The real game: 25 × 25, default promotion table (spec §2, §4). -/
def Rules.std : Rules := ⟨25, false⟩

/-- The real board with the English Wikipedia promotion table (spec §4 "Option"). -/
def Rules.enWiki : Rules := ⟨25, true⟩

def onBoard (R : Rules) (s : Sq) : Bool :=
  decide (1 ≤ s.file) && decide (s.file ≤ R.size) && decide (1 ≤ s.rank) && decide (s.rank ≤ R.size)

/-- All squares of the board, rank by rank from rank 1 (`a`), each rank from file 1. -/
def allSquares (R : Rules) : List Sq :=
  (List.range R.size).flatMap fun (r : Nat) => (List.range R.size).map fun (f : Nat) => (⟨(f : Int) + 1, (r : Int) + 1⟩ : Sq)

/-- `s + k·d`. -/
def Sq.add (s : Sq) (d : Int × Int) (k : Int := 1) : Sq :=
  ⟨s.file + k * d.1, s.rank + k * d.2⟩

/-! ## Directions (spec §3 "Move notation")

Directions are as seen by the piece's owner. A direction or leap is a vector
`(right, forward)` in the owner's frame; `Side.delta` turns it into a
`(file, rank)` board delta. For Sente, right is decreasing file and forward is
decreasing rank; Gote is rotated by 180 degrees. -/

inductive Dir where
  | F | B | L | R | FL | FR | BL | BR
  deriving DecidableEq, Repr, Inhabited

def Dir.all : List Dir := [.F, .B, .L, .R, .FL, .FR, .BL, .BR]

/-- Owner-frame vector `(right, forward)`. -/
def Dir.vec : Dir → Int × Int
  | .F => (0, 1) | .B => (0, -1) | .L => (-1, 0) | .R => (1, 0)
  | .FL => (-1, 1) | .FR => (1, 1) | .BL => (-1, -1) | .BR => (1, -1)

def Dir.name : Dir → String
  | .F => "F" | .B => "B" | .L => "L" | .R => "R"
  | .FL => "FL" | .FR => "FR" | .BL => "BL" | .BR => "BR"

/-- Board delta `(Δfile, Δrank)` of an owner-frame vector `(right, forward)`. -/
def Side.delta (sd : Side) (v : Int × Int) : Int × Int :=
  match sd with
  | .sente => (-v.1, -v.2)
  | .gote => (v.1, v.2)

/-! ## Piece-kind records (filled by `Tai/Generated/Pieces.lean`) -/

/-- Structured move of a piece kind: one field for every symbol of spec §3
"Move notation". The JSON gives moves as strings only; `scripts/gen_data.py`
parses them into this form, and `Checks/Data.lean` parses them again in Lean
and compares. -/
structure MoveSpec where
  /-- `F3` / `F*`: direction and maximal distance; `*` is `Gen.unlimitedDistance`. -/
  slides : List (Dir × Nat)
  /-- `F!2`, `!(1,2)`: leap vectors `(right, forward)`. -/
  leaps : List (Int × Int)
  /-- `F~`: flying slide (§5.4). -/
  fly : List Dir
  /-- `F^`: hook move (§5.3). -/
  hook : List Dir
  /-- `F&2`, `F&3`: line multi-step move (§5.2), direction and 2 or 3. -/
  line : List (Dir × Nat)
  /-- `lion` (§5.1). -/
  lion : Bool
  /-- `emperor` (§5.5). -/
  emperor : Bool
  deriving DecidableEq, Repr, Inhabited

/-- One kind: an entry of `kinds` (an initial kind) or of `promoted_only`
(a promoted form) of `tai_pieces.json`, strings kept verbatim. -/
structure KindInfo where
  name : String
  kanji : String
  /-- two-letter SFEN code; `none` for the 26 promoted forms -/
  sfen : Option String
  /-- pieces per side in the initial position; 0 for a promoted form -/
  count : Nat
  /-- `move_text` -/
  moveText : String
  /-- `royal` of the JSON entry (initial kinds only) -/
  royalRaw : Bool
  /-- `promotes_to.name` -/
  promoName : Option String
  /-- `promotes_to.kanji` -/
  promoKanji : Option String
  /-- `promotes_to.same_move_as`: the promoted piece moves as this initial kind -/
  promoSameMoveAs : Option String
  /-- `promotes_to.notation` -/
  promoNotation : Option String
  /-- `written_as` (promoted forms only) -/
  writtenAs : List String
  /-- `also_initial_kind` (promoted forms only) -/
  alsoInitial : Bool
  shogitterId : Option String
  /-- `shogitter_move_text`: Shogitter's move where this specification departs from it -/
  shogitterMoveText : Option String
  /-- the same, parsed -/
  shogitterMove : Option MoveSpec
  move : MoveSpec
  deriving Repr, Inhabited

/-- One initial kind (a two-letter SFEN code), with references resolved to
indices into the kind table. `K` is the index type of the kind table. -/
structure CodeInfo (K : Type) where
  sfen : String
  /-- the kind this code stands for when unpromoted -/
  kind : K
  /-- the kind after promotion under the default table; `none` if the piece cannot promote -/
  promo : Option K
  /-- the kind after promotion under the English Wikipedia option -/
  promoEn : Option K
  count : Nat
  /-- `XX` is listed in JSON `special.royals` -/
  royal : Bool
  /-- `+XX` is listed in JSON `special.royals` -/
  royalPromoted : Bool
  deriving Repr, Inhabited

end Tai
