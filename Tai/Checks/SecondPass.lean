/-
Checks added for version 0.2 of the specification: the sentences that the
revision added or changed, each against the model. REPORT.md names the
theorems.
-/
import Tai.Checks.Examples
import Tai.Checks.Properties

namespace Tai.Check
open Tai Tai.Gen

/-! ## §7.5 "Trailing `+`": "any capture by a piece that cannot promote" -/

/-- (native_decide) §7.5 (v0.2) gives "any capture by a piece that cannot
promote" as an example of a capture without `+`. §5.6 says that conversion
"holds for every capturing piece, promoted or not, including the kinds that
cannot promote". In `posC1` a Dragon horse (cannot promote) captures a Dark
spirit and a promoted Pawn (cannot promote again) captures a Deva: both
change kind, and only the string with `+` is a move.

Over all notations: 93 of the 181 cannot promote (5 kinds and the 88 promoted
pieces). Of their 93 × 181 captures, 356 change the piece and are written
with `+`: 90 pieces that are not royals × the 4 pieces of §5.6, less the 4
captures of §5.6's last bullet. -/
theorem capture_by_piece_that_cannot_promote :
    res posC1 "7m7l+" "7l" = (true, some "+DS") ∧ isLegal posC1 "7m7l" = false
    ∧ res posC1 "10m10l+" "10l" = (true, some "+DV") ∧ isLegal posC1 "10m10l" = false
    ∧ (let ps := (allPieces .std .sente).filter fun p => !p.canPromote .std
       let vs := allPieces .std .gote
       (ps.length, (ps.flatMap fun p => vs.filter fun v => outcome .std p [v] != p).length)) = (93, 356) := by
  native_decide

/-! ## §6 "Check": "in check for as long as the opponent has an Emperor, whatever the opponent moves" -/

/-- Gote's only royal `cp 13a`; a Gote Rook on `13e`; a Sente Gold on `13c`
between them; Sente's Emperor far away. -/
def posV1 : Position := P .sente [("1y", "EM"), ("13c", "GO"), ("13a", "cp"), ("13e", "ro")]
/-- The same with Sente's Emperor itself on `13c` and no Gold. -/
def posV2 : Position := P .sente [("13c", "EM"), ("13a", "cp"), ("13e", "ro")]

/-- (native_decide) "A side whose only royal is unprotected is in check for as
long as the opponent has an Emperor, whatever the opponent moves" (§6, v0.2)
needs "unprotected" to be read as rule 3 of §5.5, and protection can change
with the opponent's own move.

`posV1`: the Rook's line to `13a` is closed by the Gold, the Emperor may
capture the Crown prince, Gote is in check. Sente moves the Gold aside
(`13c12c`): the Rook now protects `13a`, and Gote is no longer in check,
although Sente still has its Emperor and Gote has not moved. So that move of
Sente does not give check.

`posV2`: no Gote piece has a move to `13a` (the Emperor stands in the Rook's
line), yet the Emperor may not capture, because the test is made with the
Emperor off its start square: Gote is not in check. -/
theorem check_by_emperor_depends_on_protection :
    inCheck .std posV1.board .gote = true ∧ isLegal posV1 "1y13a" = true
    ∧ isLegal posV1 "13c12c" = true
    ∧ inCheck .std (after posV1 "13c12c").board .gote = false
    ∧ (after posV1 "13c12c").board.royalCount .std .sente = 1
    ∧ tokenAt (after posV1 "13c12c") "1y" = some "EM"
    ∧ inCheck .std posV2.board .gote = false ∧ isLegal posV2 "13c13a" = false := by native_decide

/-! ## §5.5 "Because the board always has an empty square, a side with an Emperor always has a legal move" -/

/-- All 625 squares occupied: Sente's Emperor on `13y`, Gote's Crown prince on
`25a` and Gold on `24a` (they protect each other), Sente Poisonous serpents on
`25b` and `24b`, Sente Pawns on the 620 other squares. -/
def posFull : Position :=
  P .sente ((List.range 25).flatMap fun r => (List.range 25).map fun f =>
    let name := s!"{f + 1}{Char.ofNat (97 + r)}"
    (name,
      if name == "13y" then "EM" else if name == "25a" then "cp" else if name == "24a" then "go"
      else if name == "25b" || name == "24b" then "PN" else "PA"))

/-- (native_decide) The sentence holds for positions that arise in play (at
most 354 pieces). A reader accepts positions that cannot arise in play (§7.3),
and on a full board a side with an Emperor can be without a legal move:
`posFull` is read back from its SFEN, Sente has an Emperor, no legal move, and
loses by "No legal move". -/
theorem emperor_without_a_move_on_a_full_board :
    (posFull.board.pieces .std).length = 625
    ∧ sfenOk (posFull.toSfen .std 1) = true
    ∧ tokenAt posFull "13y" = some "EM"
    ∧ (legalMovesRaw .std posFull).length = 0
    ∧ statusAfter posFull none [] = some (.won .gote .noLegalMove)
    ∧ inCheck .std posFull.board .sente = false := by native_decide

/-! ## §5.5 rule 4: "every square that a lion move or a line multi-step move reaches at a later landing" -/

/-- (decide) The piece's own starting square is the one exception: `1 0`
reaches it at the second landing and no sequence reaches it at its only
landing (`line_later_landing` and `lion_later_landing` exclude it). It plays
no part in the Emperor's test, since the Emperor is never on the attacker's
square. -/
theorem later_landing_start_square :
    line3.contains [1, 0] = true ∧ line3.contains [0] = false
    ∧ line2.contains [1, 0] = true ∧ line2.contains [0] = false := by decide +kernel

/-! ## §5.6: "`1 2 1` and `2 1` … can give different results when the two squares hold a Deva and a Dark spirit" -/

/-- (native_decide, exhaustive over 181 × 181 × 181 notations) Capturing two
pieces in one order or the other gives a different piece exactly when the
mover is not exempt (§5.6 "Exceptions") and the two captured pieces are one
of Deva / Teaching king and one of Dark spirit / Buddhist spirit. So the
sentence holds, and "a Deva and a Dark spirit" includes their converted
forms. -/
theorem order_of_capture_matters_exactly :
    ((allPieces .std .sente).all fun p => (allPieces .std .gote).all fun a => (allPieces .std .gote).all fun b =>
      (outcome .std p [a, b] != outcome .std p [b, a])
        == (!p.exempt .std && (convTarget a).isSome && (convTarget b).isSome && convTarget a != convTarget b)) = true := by
  native_decide

/-! ## §7.1: "A reader requires exactly four fields and ignores the content of the third field and of the move number" -/

/-- (native_decide) Five fields and three fields are refused; any third field
and any move number are accepted, also one that is not a number. The fields
are taken to be separated by single spaces (the text does not say), so two
spaces in a row make an empty field and the line has five fields. -/
theorem sfen_reader_fields :
    sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/12CP12 b - 1 x") = false
    ∧ sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/12CP12 b -") = false
    ∧ sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/12CP12 b 5e 1") = true
    ∧ sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/12CP12 b - x") = true
    ∧ sfenOk ("12cp12/" ++ emptyRanks 23 ++ "/12CP12 b  - 1") = false := by native_decide

/-! ## §4 "Under the option", §9.5: counts -/

/-- D16. The statements that v0.2 added to §4 and §9.5, against the data. -/
def d16 : List String :=
  let en := allPieces .enWiki .sente
  note (Doc.optionCounts.1 == (Code.all.filter (·.info.promoEn.isNone)).length && Doc.optionCounts.1 == 57)
    "4: kinds that do not promote under the option"
  ++ note (Doc.optionCounts.2.1 == (en.filter (·.promoted)).length && Doc.optionCounts.2.1 == 36)
    "4: notations +XX under the option"
  ++ note (Doc.optionCounts.2.2 == ["+DV", "+DS"]
      && Doc.optionCounts.2.2.all fun n => ((en.filter (·.promoted)).map (·.bareNotation)).contains n)
    "4: +DV and +DS are notations under the option"
  ++ note (((en.filter (·.royal)).map (·.bareNotation)) == Doc.optionRoyals) "4: royals under the option"
  ++ note (Doc.counts95 == ((Doc.rows95.filter (·.1.startsWith "G")).length,
      (Doc.rows95.filter (·.1.startsWith "M")).length, (Doc.rows95.filter (·.1.startsWith "W")).length))
    "9.5: the numbers of findings stated and the rows of the table"
  ++ note (Doc.rows95.map (·.1) == ["G1", "G2", "G3", "G4", "G5", "M1", "M2", "M3", "M4", "M5",
      "W1", "W2", "W3", "W4", "W5", "W6", "W7", "W8"]) "9.5: the findings listed"
  ++ note (Doc.version == "v0.2" && ((notesRaw.lookup "version").map (·.startsWith "0.2")) == some true)
    "version of the document and of the JSON"

theorem d16_ok : d16 = [] := by native_decide

end Tai.Check
