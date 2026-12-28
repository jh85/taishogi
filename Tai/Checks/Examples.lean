/-
Hand-picked positions: the examples of the specification and the cases the
review was asked to look at. All theorems are `native_decide` evaluations on
the stated positions. The same positions are in `golden/special.txt` with
their complete move lists.

Squares: files 25 … 1 from Sente's left to right, ranks `a` … `y` from Gote's
side to Sente's. Sente's forward is towards rank `a`, and Sente's left is the
higher file number. Upper case is Sente, lower case Gote.
-/
import Tai.Checks.Properties

namespace Tai.Check
open Tai

/-- A position from (square, token) pairs; the empty board if one is bad
(every theorem below would then fail). -/
def P (turn : Side) (l : List (String × String)) : Position :=
  (mkPosition turn l).getD ⟨Board.empty, .sente⟩

/-- A Crown prince for each side, out of the way. -/
def K : List (String × String) := [("25y", "CP"), ("25a", "cp")]

/-- (is the string a legal move, what stands on `sq` after it) -/
def res (pos : Position) (s sq : String) : Bool × Option String := (isLegal pos s, tokenAt (after pos s) sq)

/-- The status after a list of move strings; `none` if one of them is not a
legal move or the game was over before it. -/
def statusAfter (pos : Position) (limit : Option Nat) (l : List String) : Option Status :=
  ((GameState.start pos).playStrings .std limit l).map (·.status .std limit)

def emperorOf (sd : Side) : Piece := (tokenPiece? .std (if sd == .sente then "EM" else "em")).getD default

/-! ## The Emperor (§5.5) -/

/-- The example of §5.5: Sente's Emperor on `1e`, a Gote Pawn on `1c`, a Gote Rook on `1g`. -/
def posE1 : Position := P .sente [("1e", "EM"), ("1c", "pa"), ("1g", "ro"), ("25a", "cp")]
/-- The same with the Rook on `2g`. -/
def posE1b : Position := P .sente [("1e", "EM"), ("1c", "pa"), ("2g", "ro"), ("25a", "cp")]

/-- §5.5: "The Emperor cannot capture the Pawn, because after the capture the
Rook attacks `1c` along the file. With the Rook on `2g` instead, the capture
is legal." Under Shogitter's test, on the position before the move, the first
capture is allowed (§5.5, §8.2). The Emperor may capture the Rook and the
unprotected Crown prince, cannot stay where it is, and has 623 moves: the 621
empty squares and these two captures. -/
theorem emperor_example :
    isLegal posE1 "1e1c" = false
    ∧ isLegal posE1b "1e1c" = true
    ∧ emperorMayCaptureBefore .std posE1.board (emperorOf .sente) ⟨1, 3⟩ = true
    ∧ isLegal posE1 "1e1g" = true
    ∧ isLegal posE1 "1e25a" = true
    ∧ isLegal posE1 "1e1e" = false
    ∧ (legalMoves .std posE1).length = 623 := by native_decide

/-- Two Emperors, nothing else: each can capture the other. -/
def posE2 : Position := P .sente [("13y", "EM"), ("13a", "em")]

/-- With both Emperors unprotected, the side to move captures and wins; both
sides are in check at the same time. -/
theorem emperor_captures_emperor :
    isLegal posE2 "13y13a" = true
    ∧ statusAfter posE2 none ["13y13a"] = some (.won .sente .royalsCaptured)
    ∧ isLegal ⟨posE2.board, .gote⟩ "13a13y" = true
    ∧ inCheck .std posE2.board .sente = true ∧ inCheck .std posE2.board .gote = true := by native_decide

/-- Gote's Emperor on `13a` protected by a Gold general on `12a`; a Gote Pawn
on `5e` that nothing but the Emperor could protect. -/
def posE3 : Position := P .sente [("13y", "EM"), ("13a", "em"), ("12a", "go"), ("5e", "pa")]

/-- Rule 5: the protected Emperor cannot be captured; the Gold general, which
only the enemy Emperor protects, can; so can the Pawn. Gote is not in check;
Sente is, because Gote's Emperor could capture Sente's unprotected Emperor. -/
theorem emperor_protection :
    isLegal posE3 "13y13a" = false ∧ isLegal posE3 "13y12a" = true ∧ isLegal posE3 "13y5e" = true
    ∧ inCheck .std posE3.board .gote = false ∧ inCheck .std posE3.board .sente = true := by native_decide

/-- Rule 4 with special moves. The Emperor would be recaptured by a hook move
round a corner (`hm`), by a flying slide over pieces (`+bb`), by the single
landing `3` of a Lion dog that jumps two pieces (`ld`), by a leap (`kn`). -/
def posE4 : Position := P .sente
  [("13y", "EM"), ("25a", "cp"),
   ("5e", "pa"), ("9i", "hm"),                    -- hook mover: 9i → 5i → 5e
   ("20e", "pa"), ("17b", "+bb"), ("18c", "go"), ("19d", "go"),   -- free bear over two pieces
   ("12e", "pa"), ("12b", "ld"), ("12c", "go"), ("12d", "go"),    -- lion dog, landing 3
   ("3m", "pa"), ("4k", "kn")]                    -- knight

theorem emperor_special_attackers :
    isLegal posE4 "13y5e" = false ∧ isLegal posE4 "13y20e" = false ∧ isLegal posE4 "13y12e" = false
    ∧ isLegal posE4 "13y3m" = false := by native_decide

/-- A Rook behind its own Pawn does not protect the piece in front of the
Pawn; without the Pawn in between it does. -/
theorem emperor_blocked_attacker :
    isLegal (P .sente [("13y", "EM"), ("25a", "cp"), ("22m", "pa"), ("22j", "ro"), ("22k", "pa")]) "13y22m" = true
    ∧ isLegal (P .sente [("13y", "EM"), ("25a", "cp"), ("22m", "pa"), ("22j", "ro")]) "13y22m" = false := by
  native_decide

/-- Rule 1 and rule 6: the Emperor may move to an attacked empty square, and
never captures a friendly piece. -/
theorem emperor_moves :
    let pos := P .sente [("13y", "EM"), ("12y", "GO"), ("1a", "ro"), ("25a", "cp")]
    isLegal pos "13y1m" = true ∧ isLegal pos "13y12y" = false ∧ isLegal pos "13y13y" = false := by native_decide

/-- The Emperor's test applies also when the captured piece is the last enemy
royal, although the game would end with the capture and no recapture could
follow (REPORT.md, G2). A Crown prince protects like any other piece. -/
theorem emperor_cannot_take_protected_last_royal :
    let pos := P .sente [("13y", "EM"), ("13a", "cp"), ("12a", "go")]
    isLegal pos "13y13a" = false ∧ isLegal pos "13y12a" = false
    ∧ isLegal (P .sente [("13y", "EM"), ("13a", "cp")]) "13y13a" = true := by native_decide

/-! ## Line multi-step move (§5.2) -/

/-- A Lion dog on an otherwise empty board. -/
def posL1 : Position := P .sente ([("13m", "LD")] ++ K)

/-- 80 valid strings (10 sequences in 8 directions), 25 moves: 24 destinations
and one pass. -/
theorem lion_dog_alone :
    countsFrom posL1 "13m" = (80, 25)
    ∧ canonicalString posL1 "13m13l13k13l" = some "13m13l"
    ∧ canonicalString posL1 "13m13k13l" = some "13m13l"
    ∧ canonicalString posL1 "13m13l13k13j" = some "13m13j"
    ∧ canonicalString posL1 "13m14m13m" = some "13m12l13m" := by native_decide

/-- Three Gote Pawns in front of the Lion dog. -/
def posL2 : Position :=
  P .sente ([("13m", "LD"), ("13l", "pa"), ("13k", "pa"), ("13j", "pa")] ++ K)

/-- The ten sequences forward, in the order of the table of §5.2
(`1`, `1 0`, `1 2`, `1 2 1`, `1 2 3`, `1 3`, `2`, `2 1`, `2 3`, `3`), each
with its canonical string. All are valid; nine are different moves: `1 2 1`
is the same move as `2 1`. Every one promotes the Lion dog. -/
theorem lion_dog_all_sequences :
    ["13m13l+", "13m13l13m+", "13m13l13k+", "13m13l13k13l+", "13m13l13k13j+", "13m13l13j+",
     "13m13k+", "13m13k13l+", "13m13k13j+", "13m13j+"].map (canonicalString posL2)
    = [some "13m13l+", some "13m13l13m+", some "13m13l13k+", some "13m13k13l+", some "13m13l13k13j+",
       some "13m13l13j+", some "13m13k+", some "13m13k13l+", some "13m13k13j+", some "13m13j+"]
    ∧ tokenAt (after posL2 "13m13l13k13j+") "13j" = some "+LD"
    ∧ (legalMoves .std (after posL2 "13m13l13k13j+")).length > 0
    ∧ isLegal posL2 "13m13l13k13j" = false := by native_decide

/-- A Deva on the first square and a Dark spirit on the second. -/
def posL3 : Position :=
  P .sente ([("13m", "LD"), ("13l", "dv"), ("13k", "ds"), ("13j", "pa")] ++ K)

/-- Here `1 2 1` and `2 1` are different moves: the piece captured last
decides (§5.6), so the first leaves a Buddhist spirit on `13l` and the second
a Teaching king. Both strings are canonical. -/
theorem lion_dog_order_of_capture_matters :
    res posL3 "13m13l13k13l+" "13l" = (true, some "+DS")
    ∧ res posL3 "13m13k13l+" "13l" = (true, some "+DV")
    ∧ canonicalString posL3 "13m13l13k13l+" = some "13m13l13k13l+"
    ∧ canonicalString posL3 "13m13k13l+" = some "13m13k13l+"
    ∧ res posL3 "13m13l13k13j+" "13j" = (true, some "+DS")
    ∧ res posL3 "13m13l13j+" "13j" = (true, some "+DV")
    ∧ res posL3 "13m13j+" "13j" = (true, some "+LD") := by native_decide

/-- Jumping: a friendly piece on the first square and an enemy piece on the
second. The Lion dog cannot land on `13l`, so every sequence that starts with
`1` is out; it can jump to `13k` and `13j`. The Horned falcon (`&2` forward)
jumps its own Pawn; the Soaring eagle has `&2` diagonally forward only. -/
theorem line_jumps :
    let pos := P .sente ([("13m", "LD"), ("13l", "PA"), ("13k", "pa"), ("5m", "HF"), ("5l", "PA"), ("9m", "SE"), ("9l", "PA")] ++ K)
    isLegal pos "13m13l" = false ∧ isLegal pos "13m13k+" = true ∧ isLegal pos "13m13j" = true
    ∧ isLegal pos "13m13k13j+" = true ∧ isLegal pos "13m13k13l+" = false
    ∧ isLegal pos "5m5k" = true ∧ isLegal pos "5m5j" = false ∧ isLegal pos "5m5l" = false
    ∧ isLegal pos "9m9k" = false ∧ isLegal pos "9m8l9m" = true ∧ isLegal pos "9m7k" = true
    ∧ isLegal pos "9m8l7k" = true ∧ canonicalString pos "9m8l7k" = some "9m7k" := by native_decide

/-! ## Lion move, igui and pass (§5.1, §7.5) -/

/-- A Lion with a Gote Pawn in front of it, and a Lion dog elsewhere. -/
def posI1 : Position := P .sente ([("13m", "LI"), ("13l", "pa"), ("5e", "LD")] ++ K)

/-- Igui: the Lion captures on `13l` and is back on `13m`, promoted. The
position has 15 valid strings that pass (7 of the Lion, 8 of the Lion dog) and
one pass among its legal moves, written with the string that comes first in
ASCII order. A Lion alone on the board has 88 valid strings and 25 moves. -/
theorem igui_and_pass :
    res posI1 "13m13l13m+" "13m" = (true, some "+LI")
    ∧ tokenAt (after posI1 "13m13l13m+") "13l" = none
    ∧ isLegal posI1 "13m13l13m" = false
    ∧ ((legalMovesRaw .std posI1).filter fun m => m.captured.isEmpty && m.dest == m.src).length = 15
    ∧ ((legalMoves .std posI1).filter fun m => m.captured.isEmpty && m.dest == m.src).map (·.toString) = ["13m12l13m"]
    ∧ canonicalString posI1 "5e5d5e" = some "13m12l13m"
    ∧ (after posI1 "5e5d5e").board.key .std = posI1.board.key .std
    ∧ countsFrom (P .sente ([("13m", "LI")] ++ K)) "13m" = (88, 25) := by native_decide

/-- §7.5 "Same move, whichever piece": two Furious fiends that can both
capture the Pawn on `12l` and return. The two igui are one move. -/
theorem igui_by_either_piece :
    let pos := P .sente ([("13m", "+LI"), ("11m", "+LI"), ("12l", "pa")] ++ K)
    canonicalString pos "13m12l13m" = some "11m12l11m"
    ∧ ((legalMoves .std pos).filter fun m => m.captured == [⟨12, 12⟩] && m.dest == m.src).map (·.toString)
        = ["11m12l11m"] := by native_decide

/-- The lion move has no landing after a leap: `13m13k13l` is not a move of a Lion. -/
theorem lion_leap_is_one_landing :
    let pos := P .sente ([("13m", "LI"), ("13l", "pa"), ("13k", "pa")] ++ K)
    isLegal pos "13m13k13l+" = false ∧ isLegal pos "13m13k+" = true ∧ isLegal pos "13m13l13k+" = true := by
  native_decide

/-! ## Hook move (§5.3) -/

/-- On an empty board a Hook mover reaches every square: 623 moves here (all
squares but its own and that of the friendly Crown prince), by 1198 paths. -/
theorem hook_mover_alone :
    let pos := P .sente ([("13m", "HM")] ++ K)
    countsFrom pos "13m" = (623, 623)
    ∧ ((legalMovesRaw .std pos).filter (·.src == ⟨13, 13⟩)).length = 1198 := by native_decide

/-- It does not jump, stops where it captures, and turns on empty squares only. -/
theorem hook_mover_blocked :
    let pos := P .sente ([("13m", "HM"), ("13k", "pa"), ("12m", "PA"), ("14m", "pa")] ++ K)
    isLegal pos "13m13k+" = true ∧ isLegal pos "13m13j" = false ∧ isLegal pos "13m14m+" = true
    ∧ isLegal pos "13m15m" = false ∧ isLegal pos "13m14k" = false ∧ isLegal pos "13m12k" = false
    ∧ isLegal pos "13m14n" = true ∧ countsFrom pos "13m" = (326, 326) := by native_decide

/-- The Peacock: it starts diagonally forward and may turn diagonally backward
(`13m15m`, `13m11m`: two squares sideways by way of `14l`, `12l`); `13m13k`
by either diagonal; `BL2 BR2` as ordinary slides; nothing straight backward. -/
theorem peacock :
    let pos := P .sente ([("13m", "PE")] ++ K)
    countsFrom pos "13m" = (226, 226)
    ∧ isLegal pos "13m15m" = true ∧ isLegal pos "13m11m" = true ∧ isLegal pos "13m13k" = true
    ∧ isLegal pos "13m1a" = true ∧ isLegal pos "13m15o" = true ∧ isLegal pos "13m11o" = true
    ∧ isLegal pos "13m10p" = false ∧ isLegal pos "13m13o" = false ∧ isLegal pos "13m12m" = false := by
  native_decide

/-- The Peacock cannot turn on a square where it captures, nor pass a piece. -/
theorem peacock_blocked :
    let pos := P .sente ([("13m", "PE"), ("14l", "pa"), ("11k", "PA")] ++ K)
    isLegal pos "13m14l+" = true ∧ isLegal pos "13m15m" = false ∧ isLegal pos "13m15k" = false
    ∧ isLegal pos "13m12l" = true ∧ isLegal pos "13m11m" = true ∧ isLegal pos "13m11k" = false
    ∧ isLegal pos "13m10j" = false := by native_decide

/-- Tengu and Capricorn: 315 and 311 moves from `13m` (the Tengu's four
orthogonal steps are the difference). -/
theorem tengu_capricorn :
    countsFrom (P .sente ([("13m", "TE")] ++ K)) "13m" = (315, 315)
    ∧ countsFrom (P .sente ([("13m", "CA")] ++ K)) "13m" = (311, 311)
    ∧ isLegal (P .sente ([("13m", "TE")] ++ K)) "13m13l" = true
    ∧ isLegal (P .sente ([("13m", "CA")] ++ K)) "13m13l" = false := by native_decide

/-! ## Flying slide (§5.4) -/

/-- A Free bear with a friendly Pawn on `14l`, Gote Pawns on `15k`, `16j` and
`12l`, and a friendly Pawn on `11k`. Diagonally forward it lands on every
empty square and on every enemy piece, over anything; not on friendly pieces.
It is a promoted piece: its captures have no `+`. -/
theorem free_bear :
    let pos := P .sente ([("13m", "+BB"), ("14l", "PA"), ("15k", "pa"), ("16j", "pa"), ("12l", "pa"), ("11k", "PA")] ++ K)
    isLegal pos "13m14l" = false ∧ isLegal pos "13m15k" = true ∧ isLegal pos "13m16j" = true
    ∧ isLegal pos "13m17i" = true ∧ isLegal pos "13m25a" = true ∧ isLegal pos "13m24b" = true
    ∧ isLegal pos "13m12l" = true ∧ isLegal pos "13m11k" = false ∧ isLegal pos "13m10j" = true
    ∧ isLegal pos "13m1a" = true ∧ isLegal pos "13m15k+" = false
    ∧ tokenAt (after pos "13m16j") "15k" = some "pa" := by native_decide

/-! ## The two Great dragons (§3.1 `GD`, §3.2, §8.3) -/

/-- `GD` on `13m` with a friendly Pawn on `14m`; `+KR` on `10m` with Gote
Pawns on `9m` and `8m`. -/
def posGD : Position :=
  P .sente ([("13m", "GD"), ("14m", "PA"), ("10m", "+KR"), ("9m", "pa"), ("8m", "pa")] ++ K)

/-- The initial kind leaps to the second and third square sideways over the
Pawn, and has no diagonal forward move; the promoted Kirin has no leap (it
cannot pass `9m`) and moves diagonally forward. The slide and the leap of `GD`
to `11m` are one string and one move. Both are written out in the SFEN. -/
theorem great_dragons :
    isLegal posGD "13m14m" = false ∧ isLegal posGD "13m15m" = true ∧ isLegal posGD "13m16m" = true
    ∧ isLegal posGD "13m17m" = false ∧ isLegal posGD "13m14l" = false
    ∧ isLegal posGD "13m11m" = true ∧ isLegal posGD "13m10m" = false
    ∧ ((legalMovesRaw .std posGD).filter (·.src == ⟨13, 13⟩)).length = 15 ∧ countsFrom posGD "13m" = (14, 14)
    ∧ isLegal posGD "10m9m" = true ∧ isLegal posGD "10m8m" = false ∧ isLegal posGD "10m11l" = true
    ∧ isLegal posGD "10m7j" = true ∧ isLegal posGD "10m6i" = false
    ∧ posGD.toSfen .std 1
        = "cp24/25/25/25/25/25/25/25/25/25/25/25/11PAGD2+KRpapa7/25/25/25/25/25/25/25/25/25/25/25/CP24 b - 1" := by
  native_decide

/-- `GD` with Gote Pawns on the four squares to its right: it captures the
first by sliding and the second and third by leaping, and promotes. -/
theorem great_dragon_leaps_capture :
    let pos := P .sente ([("13m", "GD"), ("12m", "pa"), ("11m", "pa"), ("10m", "pa"), ("9m", "pa")] ++ K)
    isLegal pos "13m12m+" = true ∧ isLegal pos "13m11m+" = true ∧ isLegal pos "13m10m+" = true
    ∧ isLegal pos "13m9m+" = false ∧ tokenAt (after pos "13m10m+") "11m" = some "pa" := by native_decide

/-! ## Conversion (§5.6) -/

/-- One capture of each kind. -/
def posC1 : Position := P .sente
  ([("13m", "PA"), ("13l", "dv"),        -- a piece that can promote captures a Deva
    ("10m", "+PA"), ("10l", "dv"),       -- a promoted piece captures a Deva
    ("7m", "DH"), ("7l", "ds"),          -- a piece that cannot promote captures a Dark spirit
    ("4m", "DE"), ("4l", "dv"),          -- Drunk elephant
    ("20m", "+DE"), ("20l", "ds"),       -- Crown prince from a Drunk elephant
    ("24y", "EM"), ("24x", "+dv"),       -- Emperor (and the Crown prince on 25y) captures a Teaching king
    ("17m", "+DV"), ("17l", "dv"),       -- Teaching king captures a Deva
    ("16m", "+DV"), ("16l", "ds"),       -- Teaching king captures a Dark spirit
    ("22m", "DV"), ("21l", "ds"),        -- Deva captures a Dark spirit
    ("19m", "DS"), ("18l", "pa")]        -- Dark spirit captures a Pawn
   ++ K)

theorem conversion_cases :
    res posC1 "13m13l+" "13l" = (true, some "+DV") ∧ isLegal posC1 "13m13l" = false
    ∧ res posC1 "10m10l+" "10l" = (true, some "+DV")
    ∧ res posC1 "7m7l+" "7l" = (true, some "+DS")
    ∧ res posC1 "4m4l+" "4l" = (true, some "+DE")
    ∧ res posC1 "20m20l" "20l" = (true, some "+DE") ∧ isLegal posC1 "20m20l+" = false
    ∧ res posC1 "24y24x" "24x" = (true, some "EM")
    ∧ res posC1 "25y24x" "24x" = (true, some "CP")
    ∧ res posC1 "17m17l" "17l" = (true, some "+DV") ∧ isLegal posC1 "17m17l+" = false
    ∧ res posC1 "16m16l+" "16l" = (true, some "+DS")
    ∧ res posC1 "22m21l+" "21l" = (true, some "+DS")
    ∧ res posC1 "19m18l+" "18l" = (true, some "+DS") := by native_decide

/-- A Lion next to a Deva, a Dark spirit, a Buddhist spirit and a Pawn. -/
def posC2 : Position :=
  P .sente ([("13m", "LI"), ("13l", "dv"), ("13k", "pa"), ("12l", "ds"), ("14l", "+ds")] ++ K)

/-- Two captures in one move. Deva then Pawn: a Teaching king, not a Furious
fiend. Deva then Dark spirit: a Buddhist spirit; the other order: a Teaching
king (two different moves that end on different squares here). Igui of the
Deva: a Teaching king on the start square. A Pawn alone: the ordinary
promotion. -/
theorem conversion_with_two_captures :
    res posC2 "13m13l13k+" "13k" = (true, some "+DV")
    ∧ res posC2 "13m13l13m+" "13m" = (true, some "+DV")
    ∧ res posC2 "13m13l12l+" "12l" = (true, some "+DS")
    ∧ res posC2 "13m12l13l+" "13l" = (true, some "+DV")
    ∧ res posC2 "13m14l13l+" "13l" = (true, some "+DV")
    ∧ res posC2 "13m13l14l+" "14l" = (true, some "+DS")
    ∧ res posC2 "13m13k+" "13k" = (true, some "+LI")
    ∧ countsFrom posC2 "13m" = (88, 49) := by native_decide

/-- Under the English Wikipedia option a Pawn does not promote, but it still
converts: the `+` then marks a conversion only. -/
theorem conversion_under_option :
    let pos : Position := (mkPositionR .enWiki .sente ([("13m", "PA"), ("13l", "dv"), ("10m", "PA"), ("10l", "pa")] ++ K)).getD
      ⟨Board.empty, .sente⟩
    ((movesOfString .enWiki pos "13m13l+").map fun m => m.after.sfenToken) = ["+DV"]
    ∧ (movesOfString .enWiki pos "13m13l").length = 0
    ∧ ((movesOfString .enWiki pos "10m10l").map fun m => m.after.sfenToken) = ["PA"]
    ∧ (movesOfString .enWiki pos "10m10l+").length = 0 := by native_decide

/-! ## The end of the game inside a move (§6) -/

/-- A Lion dog in front of Gote's only royal, with a Pawn behind it. -/
def posG1 : Position := P .sente [("13m", "LD"), ("13l", "cp"), ("13k", "pa"), ("25y", "CP")]

/-- The move stops at the capture of the last royal: `13m13l+` is a move, and
no string that goes on from `13l` is (`1 2`, `1 0`, `1 2 1`, `1 2 3`, `1 3`).
`13m13k13l+`, which captures the Pawn first, is a move. Gote was in check. -/
theorem game_ends_inside_a_move :
    isLegal posG1 "13m13l+" = true ∧ isLegal posG1 "13m13l" = false
    ∧ isLegal posG1 "13m13l13k+" = false ∧ isLegal posG1 "13m13l13m+" = false
    ∧ isLegal posG1 "13m13l13k13l+" = false ∧ isLegal posG1 "13m13l13k13j+" = false
    ∧ isLegal posG1 "13m13l13j+" = false
    ∧ isLegal posG1 "13m13k13l+" = true ∧ isLegal posG1 "13m13k+" = true
    ∧ statusAfter posG1 none ["13m13l+"] = some (.won .sente .royalsCaptured)
    ∧ (after posG1 "13m13l+").toSfen .std 2
        = "25/25/25/25/25/25/25/25/25/25/12pa12/12+LD12/25/25/25/25/25/25/25/25/25/25/25/25/CP24 w - 2"
    ∧ inCheck .std posG1.board .gote = true := by native_decide

/-- The same with a second Gote royal elsewhere: the move goes on. -/
theorem game_goes_on_with_a_second_royal :
    let pos := P .sente [("13m", "LD"), ("13l", "cp"), ("13k", "pa"), ("25y", "CP"), ("1a", "em")]
    isLegal pos "13m13l13k+" = true ∧ isLegal pos "13m13l13m+" = true
    ∧ inCheck .std pos.board .gote = false
    ∧ statusAfter pos none ["13m13l13k+"] = some .ongoing := by native_decide

/-- A Lion that captures both Gote royals in one move, the second at the last landing. -/
theorem lion_captures_two_royals :
    let pos := P .sente [("13m", "LI"), ("13l", "cp"), ("12k", "em"), ("25y", "CP")]
    inCheck .std pos.board .gote = true ∧ isLegal pos "13m13l12k+" = true
    ∧ statusAfter pos none ["13m13l12k+"] = some (.won .sente .royalsCaptured)
    ∧ statusAfter pos none ["13m13l+"] = some .ongoing := by native_decide

/-! ## Check with several royals (§6) -/

/-- With two royals, check means that one move captures both. A Lion dog
captures the pieces at distance 1 and 3 with the sequence `1 3`; with a third
royal behind it there is no check; three royals in a row are in check. A Rook
that attacks one of two royals does not give check. -/
theorem check_with_several_royals :
    inCheck .std (P .sente [("13y", "CP"), ("13w", "+DE"), ("13v", "ld"), ("25a", "cp")]).board .sente = true
    ∧ inCheck .std (P .sente [("13y", "CP"), ("13w", "+DE"), ("13u", "EM"), ("13v", "ld"), ("25a", "cp")]).board .sente = false
    ∧ inCheck .std (P .sente [("13y", "CP"), ("13x", "+DE"), ("13w", "EM"), ("13v", "ld"), ("25a", "cp")]).board .sente = true
    ∧ inCheck .std (P .sente [("13y", "CP"), ("13x", "+DE"), ("13p", "ro"), ("25a", "cp")]).board .sente = false
    ∧ inCheck .std (P .sente [("13y", "CP"), ("13p", "ro"), ("25a", "cp")]).board .sente = true := by native_decide

/-! ## Repetition (§6) -/

/-- Gote's Rook checks Sente's only royal on every move of a four-ply cycle. -/
def posR1 : Position := P .gote [("13y", "CP"), ("1x", "ro"), ("25a", "cp")]
def cycleR1 : List String := ["1x1y", "13y13x", "1y1x", "13x13y"]

/-- Fourth occurrence after 12 plies: the side that gave check with every move
loses. After 8 plies (third occurrence) the game goes on. -/
theorem perpetual_check :
    statusAfter posR1 none (cycleR1 ++ cycleR1 ++ cycleR1) = some (.won .sente .perpetualCheck)
    ∧ statusAfter posR1 none (cycleR1 ++ cycleR1) = some .ongoing
    ∧ statusAfter posR1 none (cycleR1 ++ cycleR1 ++ cycleR1.take 3) = some .ongoing := by native_decide

/-- The same cycle without check: a draw. -/
def posR2 : Position := P .gote [("13y", "CP"), ("1w", "ro"), ("25a", "cp")]
def cycleR2 : List String := ["1w2w", "13y13x", "2w1w", "13x13y"]

theorem repetition_draw :
    statusAfter posR2 none (cycleR2 ++ cycleR2 ++ cycleR2) = some (.draw .repetition)
    ∧ statusAfter posR2 none (cycleR2 ++ cycleR2) = some .ongoing := by native_decide

/-- Check by an Emperor. Gote's Emperor could capture Sente's unprotected
Crown prince wherever it stands, so every move of Gote, here of a Gold
general, "gives check"; Gote loses at the fourth occurrence. With an
unprotected Emperor as the only royal of each side, both sides give check
with every move, and the game is a draw. -/
theorem perpetual_check_by_emperor :
    let pos := P .gote [("13y", "CP"), ("1a", "em"), ("5e", "go")]
    let cyc := ["5e5f", "13y13x", "5f5e", "13x13y"]
    let pos2 := P .gote [("13y", "EM"), ("1a", "em")]
    let cyc2 := ["1a2a", "13y13x", "2a1a", "13x13y"]
    inCheck .std pos.board .sente = true
    ∧ statusAfter pos none (cyc ++ cyc ++ cyc) = some (.won .sente .perpetualCheck)
    ∧ statusAfter pos2 none (cyc2 ++ cyc2 ++ cyc2) = some (.draw .repetition) := by native_decide

/-- The move limit is a parameter of `status`. With a limit of 5 the game is a
draw after 5 plies and no sixth move can be played; a limit equal to the ply
of a fourth occurrence gives the repetition result (REPORT.md, G3). -/
theorem move_limit :
    statusAfter posR2 (some 5) (cycleR2 ++ ["1w2w"]) = some (.draw .moveLimit)
    ∧ statusAfter posR2 (some 5) cycleR2 = some .ongoing
    ∧ statusAfter posR2 (some 5) (cycleR2 ++ cycleR2) = none
    ∧ statusAfter posR1 (some 12) (cycleR1 ++ cycleR1 ++ cycleR1) = some (.won .sente .perpetualCheck) := by
  native_decide

/-! ## Pieces without a move, positions without a legal move (§6) -/

/-- A Pawn and a Lance on the last rank and a Knight on the second-last have
no move. -/
theorem pieces_without_a_move :
    let pos := P .sente ([("13a", "PA"), ("12a", "LA"), ("11b", "KN")] ++ K)
    movesFrom pos "13a" = [] ∧ movesFrom pos "12a" = [] ∧ movesFrom pos "11b" = []
    ∧ statusAfter pos none [] = some .ongoing := by native_decide

/-- Sente to move with Crown prince `1a`, Iron general `2a`, Knight `1b`, Pawn
`2b`: no legal move. Gote has an Emperor here, so Sente is also in check. -/
def posS1 : Position := P .sente [("1a", "CP"), ("2a", "IR"), ("1b", "KN"), ("2b", "PA"), ("13m", "em")]
/-- The same against a Crown prince and a Lion dog that attacks nothing royal:
no legal move and not in check. -/
def posS2 : Position := P .sente [("1a", "CP"), ("2a", "IR"), ("1b", "KN"), ("2b", "PA"), ("13m", "cp"), ("2c", "ld")]

/-- §6 "No legal move: the side to move loses", in check or not. (Shogitter
gives the loss only when the side is not in check, §8.2.) -/
theorem no_legal_move :
    (legalMoves .std posS1).length = 0 ∧ statusAfter posS1 none [] = some (.won .gote .noLegalMove)
    ∧ inCheck .std posS1.board .sente = true
    ∧ (legalMoves .std posS2).length = 0 ∧ statusAfter posS2 none [] = some (.won .gote .noLegalMove)
    ∧ inCheck .std posS2.board .sente = false := by native_decide

/-! ## SFEN reader (§7.1, §7.3) -/

def sfenOk (s : String) : Bool := (loadSfen .std s).toOption.isSome

def emptyRanks (n : Nat) : String := String.intercalate "/" (List.replicate n "25")

/-- What the reader accepts and rejects. -/
theorem sfen_reader :
    -- the initial position, and its own output
    sfenOk Gen.startposFile = true
    ∧ ((loadSfen .std Gen.startposFile).toOption.map (·.toSfen .std 1)) = some Gen.startposFile
    -- a minimal position
    ∧ sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/12CP12 b - 1") = true
    -- §7.3: a `+` on a kind that cannot promote
    ∧ sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/12+CP12 b - 1") = false
    ∧ sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/11+DH+DE12 b - 1") = false
    ∧ sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/11DH+DE12 b - 1") = true
    -- §7.3: a side without a royal
    ∧ sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/12DE12 b - 1") = false
    ∧ sfenOk ("12go12/" ++ emptyRanks 23 ++ "/12CP12 b - 1") = false
    -- §7.3: a leading zero
    ∧ sfenOk ("012cp12/" ++ emptyRanks 23 ++ "/12CP12 b - 1") = false
    -- §7.1: a rank that does not add up to 25; 24 or 26 ranks; a number over 25
    ∧ sfenOk ("12cp11/" ++ emptyRanks 23 ++ "/12CP12 b - 1") = false
    ∧ sfenOk ("12cp13/" ++ emptyRanks 23 ++ "/12CP12 b - 1") = false
    ∧ sfenOk ("12cp12/" ++ emptyRanks 22 ++ "/12CP12 b - 1") = false
    ∧ sfenOk ("12cp12/" ++ emptyRanks 24 ++ "/12CP12 b - 1") = false
    -- digits run together are one number: `1212` is not 12 and 12
    ∧ sfenOk ("cp1212/" ++ emptyRanks 23 ++ "/12CP12 b - 1") = false
    -- an unknown code, a code in mixed case, a bad side to move
    ∧ sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/12KI12 b - 1") = false
    ∧ sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/12Cp12 b - 1") = false
    ∧ sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/12CP12 x - 1") = false := by native_decide

/-- What the text does not settle and the model accepts (REPORT.md, readings):
a third field other than `-`, any move number, a missing move number. -/
theorem sfen_reader_lenient :
    sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/12CP12 b 5e 1") = true
    ∧ sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/12CP12 w - 999") = true := by native_decide

end Tai.Check
