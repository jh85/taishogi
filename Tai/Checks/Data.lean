/-
Consistency of the data files with each other and with the document.

Every check is a function returning the list of problems it finds, and a
theorem stating what that list is: empty, or the one mismatch that REPORT.md
records. The theorems are proved by `native_decide` (they compare strings,
which the kernel cannot evaluate in reasonable time); run `#eval` on a check to
see what it reports.

Numbering: J = inside `tai_pieces.json`, S = `tai_startpos.sfen`,
D = document (`tai_spec_en.md`) against the data.
-/
import Tai.Checks.Util

namespace Tai.Check
open Tai Gen

def initialKinds : List Kind := Kind.all.filter (·.info.sfen.isSome)
def promotedForms : List Kind := Kind.all.filter (·.info.sfen.isNone)

/-! ## J: the JSON by itself -/

/-- J1. 93 initial kinds with distinct two-letter codes and distinct names;
26 promoted forms with distinct names; the one name that both groups share is
the Great dragon, and `also_initial_kind` marks exactly that entry. -/
def j1 : List String :=
  let codes := initialKinds.filterMap (·.info.sfen)
  let names := initialKinds.map (·.info.name)
  let pnames := promotedForms.map (·.info.name)
  note (codes.length == 93 && codes.eraseDups.length == 93) "codes are not 93 distinct strings"
  ++ note (codes.all fun c => c.length == 2 && c.all Char.isUpper) "a code is not two upper-case letters"
  ++ note (names.eraseDups.length == 93) "names of the initial kinds are not unique"
  ++ note (promotedForms.length == 26 && pnames.eraseDups.length == 26) "promoted forms are not 26 with distinct names"
  ++ note ((pnames.filter names.contains) == ["Great dragon"]) "names shared by an initial kind and a promoted form"
  ++ note ((promotedForms.filter (·.info.alsoInitial)).map (·.info.name) == ["Great dragon"]) "also_initial_kind"
  ++ note ((initialKinds.map (·.info.kanji)).eraseDups.length == 93) "kanji of the initial kinds are not unique"
  ++ note ((initialKinds.filter (·.info.shogitterId.isNone)).isEmpty
      && (initialKinds.filterMap (·.info.shogitterId)).eraseDups.length == 93) "shogitter ids are not 93 distinct strings"

theorem j1_ok : j1 = [] := by native_decide

/-- J2. The resolved code table agrees with the raw strings: code `c` points at
the kind whose `sfen` is `c`; the count is the kind's count; `promo` is the
initial kind named by `same_move_as`, or else the promoted form that is written
as `+c`; name and kanji of that kind are those of `promotes_to`; `notation` is
`+c`. -/
def j2 : List String :=
  Code.all.flatMap fun c =>
    let i := c.info
    let k := i.kind.info
    note (k.sfen == some i.sfen) s!"{i.sfen}: kind index does not carry this code"
    ++ note (k.count == i.count) s!"{i.sfen}: count differs"
    ++ note (k.promoNotation == (if i.promo.isSome then some ("+" ++ i.sfen) else none))
        s!"{i.sfen}: promotes_to.notation is not `+` and the code"
    ++ note (k.promoName.isSome == i.promo.isSome) s!"{i.sfen}: promo index without promotes_to, or the reverse"
    ++ (match i.promo with
        | none => note (k.promoSameMoveAs.isNone && k.promoKanji.isNone) s!"{i.sfen}: promotion fields without promotion"
        | some pk =>
          note (some pk.info.name == k.promoName) s!"{i.sfen}: promoted kind has another name"
          ++ note (some pk.info.kanji == k.promoKanji) s!"{i.sfen}: promoted kind has another kanji"
          ++ (match k.promoSameMoveAs with
              | some x => note (pk.info.sfen == some x) s!"{i.sfen}: promo index is not the kind named by same_move_as"
              | none => note (pk.info.sfen.isNone && pk.info.writtenAs.contains ("+" ++ i.sfen))
                  s!"{i.sfen}: promo index is not the promoted form written as +{i.sfen}"))

theorem j2_ok : j2 = [] := by native_decide

/-- J3. `written_as` of the promoted forms is the inverse of the promotions:
form `k` lists exactly the notations `+c` of the codes `c` that promote to it.
Promoted forms have count 0 and no promotion of their own. -/
def j3 : List String :=
  promotedForms.flatMap fun k =>
    let origins := (Code.all.filter fun c => c.info.promo == some k).map fun c => "+" ++ c.info.sfen
    note (sameList origins k.info.writtenAs) s!"{k.info.name}: written_as is not the inverse of promotes_to"
    ++ note (!origins.isEmpty) s!"{k.info.name}: nothing promotes to it"
    ++ note (k.info.count == 0 && k.info.promoName.isNone) s!"{k.info.name}: count or promotion on a promoted form"

theorem j3_ok : j3 = [] := by native_decide

/-- J4. Every move string parses (in Lean, by `parseMoveText`) and says the
same as the structured move that `scripts/gen_data.py` produced from it; the
same for the Shogitter move strings. -/
def j4 : List String :=
  Kind.all.flatMap fun k =>
    (match parseMoveText k.info.moveText with
      | none => [s!"{k.info.name}: move_text does not parse: {k.info.moveText}"]
      | some m => note (sameMove m k.info.move) s!"{k.info.name}: structured move differs from move_text")
    ++ (match k.info.shogitterMoveText, k.info.shogitterMove with
      | none, none => []
      | some t, some sm =>
        (match parseMoveText t with
          | none => [s!"{k.info.name}: shogitter_move_text does not parse"]
          | some m => note (sameMove m sm) s!"{k.info.name}: structured Shogitter move differs")
      | _, _ => [s!"{k.info.name}: shogitter move present in one form only"])

theorem j4_ok : j4 = [] := by native_decide

/-- J5. Shape of the moves: slide distances are 1 to 5 or unlimited; no
direction twice among the slides, flying slides, hook moves or lines; no leap
twice; a line is `&2` or `&3`; every kind has a move; the Emperor's move stands
alone. -/
def j5 : List String :=
  Kind.all.flatMap fun k =>
    let m := k.info.move
    note (m.slides.all fun e => e.2 == unlimitedDistance || (1 ≤ e.2 && e.2 ≤ 5)) s!"{k.info.name}: odd slide distance"
    ++ note ((m.slides.map (·.1)).eraseDups.length == m.slides.length) s!"{k.info.name}: slide direction twice"
    ++ note (m.leaps.eraseDups.length == m.leaps.length) s!"{k.info.name}: leap twice"
    ++ note (m.fly.eraseDups.length == m.fly.length && m.hook.eraseDups.length == m.hook.length
        && (m.line.map (·.1)).eraseDups.length == m.line.length) s!"{k.info.name}: direction twice"
    ++ note (m.line.all fun e => e.2 == 2 || e.2 == 3) s!"{k.info.name}: line that is neither &2 nor &3"
    ++ note (!(m.slides.isEmpty && m.leaps.isEmpty && m.fly.isEmpty && m.hook.isEmpty && m.line.isEmpty
        && !m.lion && !m.emperor)) s!"{k.info.name}: no move"
    ++ note (!m.emperor || (m.slides.isEmpty && m.leaps.isEmpty && m.fly.isEmpty && m.hook.isEmpty
        && m.line.isEmpty && !m.lion)) s!"{k.info.name}: emperor move with another move"

theorem j5_ok : j5 = [] := by native_decide

/-- J6. `special.royals` and the `royal` flags of the kinds: the royal
notations are `EM`, `CP` and `+DE`; the flag is set on the initial kinds `EM`
and `CP` exactly; `+DE` moves as the kind `CP`; `special.converted_pieces`
names `+DV` and `+DS`, and the two code constants point at `DV` and `DS`. -/
def j6 : List String :=
  note (royalsRaw == ["EM", "CP", "+DE"]) "special.royals"
  ++ note (((allPieces .std .sente).filter (·.royal)).map (·.bareNotation) == ["EM", "CP", "+DE"])
      "royal notations resolved differently"
  ++ note (((allPieces .enWiki .sente).filter (·.royal)).map (·.bareNotation) == ["EM", "CP", "+DE"])
      "royal notations under the option"
  ++ note ((initialKinds.filter (·.info.royalRaw)).filterMap (·.info.sfen) == ["EM", "CP"]) "royal flags of the kinds"
  ++ note (kindOfNotation? .std "+DE" == kindOfNotation? .std "CP" && (kindOfNotation? .std "CP").isSome) "+DE is not a Crown prince"
  ++ note (convertedRaw == [("DS_or_+DS_captured", "+DS"), ("DV_or_+DV_captured", "+DV")]) "special.converted_pieces"
  ++ note ((Code.info codeDV).sfen == "DV" && (Code.info codeDS).sfen == "DS") "code constants of §5.6"
  ++ note (((kindOfNotation? .std "+DV").map (·.info.name)) == some "Teaching king"
      && ((kindOfNotation? .std "+DS").map (·.info.name)) == some "Buddhist spirit") "+DV / +DS"

theorem j6_ok : j6 = [] := by native_decide

/-- J7. `promotion_option_en_wikipedia`: 36 distinct known codes; the resolved
`promoEn` carries the name and kanji given; codes that are not listed have no
`promoEn`. -/
def j7 : List String :=
  note (optionRaw.length == 36 && (optionRaw.map (·.1)).eraseDups.length == 36) "the option does not list 36 distinct codes"
  ++ (optionRaw.flatMap fun (c, kanji, name) =>
    match Code.ofSfen? c with
    | none => [s!"option: unknown code {c}"]
    | some code =>
      match code.info.promoEn with
      | none => [s!"option: {c} not resolved"]
      | some k => note (k.info.name == name && k.info.kanji == kanji) s!"option: {c} resolved to another kind")
  ++ (Code.all.flatMap fun c =>
    note (c.info.promoEn.isSome == (optionRaw.map (·.1)).contains c.info.sfen) s!"option: {c.info.sfen} listed/resolved mismatch")

theorem j7_ok : j7 = [] := by native_decide

/-- J8. The option against the default table: where the option promotes a
kind, it promotes it to the same kind as the default table, with these
exceptions (code, default, option). -/
def optionDiffers : List (String × String × String) :=
  Code.all.filterMap fun c =>
    match c.info.promoEn with
    | none => none
    | some k => if c.info.promo == some k then none
        else some (c.info.sfen, (c.info.promo.map (·.info.name)).getD "—", k.info.name)

theorem j8_option_differs : optionDiffers = [("OR", "Bat", "Wizard stork")] := by native_decide

/-- J9. The landing sequences: no empty sequence, the first landing is not the
start square, 0 only as the last entry, no repeated sequence, entries at most
`n`, consecutive entries differ. -/
def lineTableOk (n : Nat) (t : List (List Nat)) : Bool :=
  t.all (fun q => !q.isEmpty && q.dropLast.all (· ≠ 0) && q.all (· ≤ n)
    && (q.zip (q.drop 1)).all (fun e => e.1 ≠ e.2) && q.head? ≠ some 0)
  && t.eraseDups.length == t.length

theorem j9_line_tables : lineTableOk 2 line2 = true ∧ lineTableOk 3 line3 = true := by decide +kernel

/-- J10. `notes` has the four keys the script read. -/
theorem j10_notes : notesRaw.map (·.1) = ["directions", "move_text", "sfen", "shogitter_move_text"] := by
  native_decide

/-! ## S: the initial position -/

/-- S1. The `.sfen` file and JSON `startpos` are the same string, and it parses. -/
theorem s1_startpos : startposFile = startposJson ∧ (parseSfen .std startposFile).toOption.isSome = true := by
  native_decide

/-- S2. JSON `board` describes the same position: every entry is a square of
the board, equal to what the SFEN puts there, and the number of entries is the
number of pieces. A Gote piece is written `gote:XX` and a Sente piece `XX`
with no prefix; `notes` does not describe the values (REPORT.md, M2). -/
def s2 : List String :=
  note (boardRaw.length == (startBoard.pieces .std).length) "board: number of entries differs from the number of pieces"
  ++ (boardRaw.flatMap fun (sq, v) =>
    match Sq.parse? sq with
    | none => [s!"board: bad square {sq}"]
    | some s =>
      match startBoard s with
      | none => [s!"board: {sq} is empty in the SFEN"]
      | some p =>
        note (v == (match p.side with | .sente => "" | .gote => "gote:") ++ p.bareNotation)
          s!"board: {sq} is {v} in the JSON and {p.sfenToken} in the SFEN")

theorem s2_ok : s2 = [] := by native_decide

/-! ## D: the document against the data -/

def sq (f r : Nat) : Sq := ⟨f, r⟩

def codeAt (f r : Nat) : Option String := (startBoard (sq f r)).map (·.bareNotation)

def sideAt (f r : Nat) : Option Side := (startBoard (sq f r)).map (·.side)

/-- D1. §2: the numbers and squares of the prose. -/
def d1 : List String :=
  let senteSquares := (startBoard.pieces .std).filter (·.2.side == .sente)
  let ranksOf (sd : Side) := (((startBoard.pieces .std).filter (·.2.side == sd)).map (·.1.rank)).eraseDups
  note (Rules.std.size == 25) "board is not 25 by 25"
  ++ note (startBoard.count .std (·.side == .sente) == 177 && startBoard.count .std (·.side == .gote) == 177)
      "a side does not have 177 pieces"
  ++ note ((startBoard.pieces .std).length == 354) "not 354 pieces in all"
  ++ note ((senteSquares.map (·.2.code)).eraseDups.length == 93) "not 93 kinds in the initial setup"
  ++ note ((startBoard.pieces .std).all (!·.2.promoted)) "a promoted piece in the initial setup"
  ++ note (codeAt 13 25 == some "EM" && sideAt 13 25 == some .sente) "Sente's Emperor is not on 13y"
  ++ note (codeAt 13 1 == some "EM" && sideAt 13 1 == some .gote) "Gote's Emperor is not on 13a"
  ++ note (sameSet (ranksOf .sente) [18, 19, 20, 21, 22, 23, 24, 25] && (ranksOf .sente).length == 8) "Sente's camp is not the 8 ranks r to y"
  ++ note (sameSet (ranksOf .gote) [1, 2, 3, 4, 5, 6, 7, 8]) "Gote's camp is not the 8 ranks a to h"
  ++ note ((List.range 25).all fun f => codeAt (f + 1) 19 == some "PA") "rank s is not 25 Pawns"
  ++ note (((List.range 25).filter fun f => (codeAt (f + 1) 18).isSome).map (· + 1) == [8, 18]
      && codeAt 8 18 == some "GB" && codeAt 18 18 == some "GB") "rank r is not two Go-betweens on files 18 and 8"
  ++ note ((allSquares .std).all fun s => !(9 ≤ s.rank && s.rank ≤ 17) || (startBoard s).isNone) "the 9 ranks i to q are not empty"
  ++ note ((allSquares .std).all fun s => !(20 ≤ s.rank) || (startBoard s).isSome) "the 6 ranks t to y are not full"

theorem d1_ok : d1 = [] := by native_decide

/-- D2. §2: the diagram of Sente's 8 ranks against the position. -/
def d2 : List String :=
  note (Doc.diagramFiles == (List.range 25).map (25 - ·)) "diagram: the files are not 25 down to 1"
  ++ note (Doc.diagram.map (·.1) == ["r", "s", "t", "u", "v", "w", "x", "y"]) "diagram: the ranks are not r to y"
  ++ (Doc.diagram.flatMap fun (rank, cells) =>
    note (cells.length == 25) s!"diagram: rank {rank} does not have 25 cells"
    ++ ((cells.zip Doc.diagramFiles).flatMap fun (cell, f) =>
      let expected := (codeAt f (rankOfLetter rank)).getD ""
      note (cell == expected && (cell == "" || sideAt f (rankOfLetter rank) == some .sente))
        s!"diagram: {f}{rank} shows '{cell}', the position has '{expected}'"))

theorem d2_ok : d2 = [] := by native_decide

/-- The promotion a row of §3.1 should show for code `c`: the name of the
promoted piece, and the code in `(=XX)` if it moves as an initial kind. -/
def promoCells (c : Code) : Option String × Option String :=
  match c.info.promo with
  | none => (none, none)
  | some k => (some k.info.name, k.info.sfen)

/-- D3. §3.1: every row against the JSON (code, name, kanji, count, move,
promotion), every code once, in the order of the JSON. -/
def d3 : List String :=
  note (Doc.rows31.map (·.code) == Code.all.map (·.info.sfen)) "3.1: the rows are not the 93 codes in the order of the JSON"
  ++ (Doc.rows31.flatMap fun row =>
    match Code.ofSfen? row.code with
    | none => [s!"3.1: unknown code {row.code}"]
    | some c =>
      let k := c.info.kind.info
      note (row.name == k.name) s!"3.1 {row.code}: name '{row.name}' / '{k.name}'"
      ++ note (row.kanji == k.kanji) s!"3.1 {row.code}: kanji"
      ++ note (row.count == k.count) s!"3.1 {row.code}: count {row.count} / {k.count}"
      ++ note (row.move == k.moveText) s!"3.1 {row.code}: move '{row.move}' / '{k.moveText}'"
      ++ note ((row.promoName, row.promoSame) == promoCells c) s!"3.1 {row.code}: promotion")

theorem d3_ok : d3 = [] := by native_decide

/-- The kinds in the order §3.1 describes: from Sente's back rank forward, and
within a rank the kinds that appear there for the first time, from file 25. -/
def firstAppearances : List (String × String) :=
  let ranks := [25, 24, 23, 22, 21, 20, 19, 18]
  let cells := ranks.flatMap fun r => (List.range 25).filterMap fun i =>
    (codeAt (25 - i) r).map fun c => (rankName r, c)
  cells.foldl (fun acc e => if acc.any (·.2 == e.2) then acc else acc ++ [e]) []

/-- D4. §3.1: the tables are in that order, the counts add up to 177, and each
heading states the number of rows under it. -/
def d4 : List String :=
  note (Doc.rows31.map (fun r => (r.rank, r.code)) == firstAppearances) "3.1: rows are not in order of first appearance"
  ++ note ((Doc.rows31.map (·.count)).sum == 177) "3.1: the counts do not add up to 177"
  ++ (Doc.rankHeadings.flatMap fun (rank, n) =>
    note ((Doc.rows31.filter (·.rank == rank)).length == n) s!"3.1: heading of rank {rank} states {n} kinds")
  ++ note ((Doc.rankHeadings.map (·.2)).sum == 93) "3.1: the headings do not add up to 93"
  ++ (Doc.rows31.flatMap fun row =>
    note (startBoard.count .std (fun p => p.side == .sente && p.code.info.sfen == row.code) == row.count)
      s!"3.1 {row.code}: count differs from the initial position")

theorem d4_ok : d4 = [] := by native_decide

/-- D5. §3.2: every row against JSON `promoted_only` (name, kanji, written as,
move), in the same order. The document adds "(promoted form)" to the name that
an initial kind also carries. -/
def d5 : List String :=
  note (Doc.rows32Stated == Doc.rows32.length && Doc.rows32.length == promotedForms.length) "3.2: number of rows"
  ++ ((Doc.rows32.zip promotedForms).flatMap fun ((name, kanji, written, move), k) =>
    let i := k.info
    note (name == (if i.alsoInitial then i.name ++ " (promoted form)" else i.name)) s!"3.2 {name}: name / '{i.name}'"
    ++ note (kanji == i.kanji) s!"3.2 {name}: kanji"
    ++ note (written == i.writtenAs) s!"3.2 {name}: written as"
    ++ note (move == i.moveText) s!"3.2 {name}: move")
  ++ note ((Doc.rows32.flatMap (·.2.2.1)).length == 27) "3.2: the rows do not carry 27 notations"

theorem d5_ok : d5 = [] := by native_decide

/-- D6. §4: the kinds that cannot promote; the number that promote to Gold
general; the option table (36 rows: code, name, promoted name) against the
JSON; "the same result for these 36 kinds except the Old rat". -/
def d6 : List String :=
  let none' := (Code.all.filter (·.info.promo.isNone)).map (·.info.sfen)
  note (Doc.cannotPromote.1 == none'.length && sameList Doc.cannotPromote.2 none') "4: the kinds that cannot promote"
  ++ note ((Code.all.filter (·.info.promo.isSome)).length == 88) "4: not 88 kinds promote"
  ++ note ((Code.all.filter fun c => (c.info.promo.bind (·.info.sfen)) == some "GO").length == Doc.goldPromotionsStated)
      "4: number of kinds that promote to Gold general"
  ++ note (Doc.optionRows.length == 36) "4: the option table does not have 36 rows"
  ++ note (Doc.optionRows.map (·.1) == optionRaw.map (·.1)) "4: the option table lists other codes than the JSON, or in another order"
  ++ (Doc.optionRows.flatMap fun (c, name, promo) =>
    match Code.ofSfen? c with
    | none => [s!"4 option: unknown code {c}"]
    | some code =>
      note (name == code.info.kind.info.name) s!"4 option {c}: name '{name}'"
      ++ note (some promo == code.info.promoEn.map (·.info.name)) s!"4 option {c}: promotes to '{promo}'")
  ++ note (optionDiffers == [("OR", "Bat", "Wizard stork")]) "4 option: differences from the default table"
  ++ note ((Code.ofSfen? "KR").bind (·.info.promoEn) == (Code.ofSfen? "KR").bind (·.info.promo)
      && (kindOfNotation? .enWiki "+KR").map (·.info.moveText) == some "F2 B2 L* R* FL3 FR3 BL3 BR3")
      "4 option: the Great dragon from a Kirin is not the +KR form"

theorem d6_ok : d6 = [] := by native_decide

/-- All notations `XX` and `+XX` of the default table whose move satisfies `f`. -/
def notationsWith (f : MoveSpec → Bool) : List String :=
  ((allPieces .std .sente).filter fun p => f (p.move .std)).map (·.bareNotation)

def dirsOf (l : List (Dir × Nat)) (n : Nat) : List Dir := (l.filter (·.2 == n)).map (·.1)

def slideDirs (m : MoveSpec) : List Dir := dirsOf m.slides unlimitedDistance

/-- D7. §5.2: both tables of landing sequences equal the JSON's, in order; the
table of pieces and lines (transcribed by hand) is exactly the set of notations
with a line multi-step move. -/
def d7 : List String :=
  let lineOf (n : String) := (kindOfNotation? .std n).map (·.info.move)
  let expect (n : String) (l3 l2 slides : List Dir) (lion : Bool) : List String :=
    match lineOf n with
    | none => [s!"5.2: {n} not found"]
    | some m =>
      note (sameList (dirsOf m.line 3) l3 && sameList (dirsOf m.line 2) l2 && sameList (slideDirs m) slides
        && m.slides.length == slides.length && m.lion == lion && m.leaps.isEmpty && m.fly.isEmpty && m.hook.isEmpty)
        s!"5.2: {n} is not as the table of pieces says"
  note (Doc.line2 == line2) "5.2: sequences of X&2 differ from special.line2"
  ++ note (Doc.line3 == line3) "5.2: sequences of X&3 differ from special.line3"
  ++ note (sameList (notationsWith fun m => !m.line.isEmpty) ["LD", "+WU", "+DV", "+LI", "HF", "SE"])
      "5.2: the pieces with a line multi-step move"
  ++ expect "LD" Dir.all [] [] false
  ++ expect "+WU" Dir.all [] [] false
  ++ expect "+DV" Dir.all [] Dir.all false
  ++ expect "+LI" Dir.all [] [] true
  ++ expect "HF" [] [.F] [.B, .L, .R, .FL, .FR, .BL, .BR] false
  ++ expect "SE" [] [.FL, .FR] [.F, .B, .L, .R, .BL, .BR] false

theorem d7_ok : d7 = [] := by native_decide

/-- D8. §5.1, §5.3, §5.4 (transcribed by hand): the pieces with the lion move,
the hook move and the flying slide, and their directions. -/
def d8 : List String :=
  let hookOf (n : String) := ((kindOfNotation? .std n).map (·.info.move.hook)).getD []
  note (sameList (notationsWith (·.lion)) ["LI", "+EB", "+LI", "+DS"]) "5.1: the pieces with the lion move"
  ++ note ((kindOfNotation? .std "+DS").map (fun k => sameList (slideDirs k.info.move) Dir.all && k.info.move.slides.length == 8)
      == some true) "5.1: the Buddhist spirit does not add slides in all 8 directions"
  ++ note (sameList (notationsWith fun m => !m.hook.isEmpty) ["HM", "+PN", "TE", "+OK", "CA", "PE"]) "5.3: the pieces with a hook move"
  ++ note (sameList (hookOf "HM") [.F, .B, .L, .R] && sameList (hookOf "+PN") [.F, .B, .L, .R]) "5.3: Hook mover"
  ++ note (sameList (hookOf "TE") [.FL, .FR, .BL, .BR] && sameList (hookOf "+OK") [.FL, .FR, .BL, .BR]
      && sameList (hookOf "CA") [.FL, .FR, .BL, .BR]) "5.3: Tengu, Capricorn"
  ++ note (sameList (hookOf "PE") [.FL, .FR]) "5.3: Peacock"
  ++ note ((kindOfNotation? .std "PE").map (fun k => sameList k.info.move.slides [(.BL, 2), (.BR, 2)]) == some true) "5.3: Peacock's BL2 BR2"
  ++ note ((kindOfNotation? .std "TE").map (fun k => sameList k.info.move.slides [(.F, 1), (.B, 1), (.L, 1), (.R, 1)]) == some true)
      "5.3: the Tengu's orthogonal step"
  ++ note (sameList (notationsWith fun m => !m.fly.isEmpty) ["+BB"]) "5.4: the pieces with a flying slide"
  ++ note ((kindOfNotation? .std "+BB").map (fun k => sameList k.info.move.fly [.FL, .FR]) == some true) "5.4: Free bear"
  ++ note (sameList (notationsWith (·.emperor)) ["EM"]) "5.5: the pieces with the Emperor's move"

theorem d8_ok : d8 = [] := by native_decide

/-- D10. §7.4: the SFEN printed in the document is the `.sfen` file. -/
theorem d10_sfen : Doc.sfen74 = startposFile := by native_decide

/-- D11. §8.2: the table of moves that differ from Shogitter, against the JSON.
The list returned is what the JSON does not carry. -/
def d11 : List String :=
  (Doc.rows82.flatMap fun (n, name, mine, theirs) =>
    match kindOfNotation? .std n with
    | none => [s!"8.2: unknown notation {n}"]
    | some k =>
      note (k.info.name == name) s!"8.2 {n}: name"
      ++ note (k.info.moveText == mine) s!"8.2 {n}: the move of this specification"
      ++ (match k.info.shogitterMoveText with
          | none => [s!"8.2 {n}: the JSON has no shogitter_move_text for this piece"]
          | some t => note (t == theirs) s!"8.2 {n}: Shogitter's move differs from the JSON")
      ++ note (parseMoveText theirs).isSome s!"8.2 {n}: Shogitter's move does not parse")
  ++ (Kind.all.flatMap fun k =>
    note (k.info.shogitterMoveText.isNone || (Doc.rows82.any fun r => r.2.1 == k.info.name))
      s!"8.2: {k.info.name} has a shogitter_move_text and no row")

/-- §8.2 has six rows and the JSON five Shogitter moves: the Furious fiend
`+LI` is a promoted form, and `promoted_only` has no field for it (REPORT.md, M1). -/
theorem d11_result : d11 = ["8.2 +LI: the JSON has no shogitter_move_text for this piece"] := by native_decide

/-- D12. §8.3: where the "Adopted" cell is a move string, it is the move of
the piece named in the first cell. -/
def d12 : List String :=
  Doc.rows83.flatMap fun (cell, n?, move?, _) =>
    match n?, move? with
    | some n, some mv =>
      (match kindOfNotation? .std n with
        | none => [s!"8.3: unknown notation in '{cell}'"]
        | some k => note (k.info.moveText == mv) s!"8.3 {n}: adopted move differs from the data")
    | _, _ => []

theorem d12_ok : d12 = [] ∧ (Doc.rows83.filter fun r => r.2.1.isSome && r.2.2.1.isSome).length = 14 := by
  native_decide

/-- The pairs of mirror-image squares of Sente's camp that hold different
kinds: (name, square, name, square), the left one first. -/
def mirrorDifferences : List (String × String × String × String) :=
  [25, 24, 23, 22, 21, 20, 19, 18].flatMap fun r => (List.range 12).filterMap fun i =>
    let f := 25 - i
    match startBoard (sq f r), startBoard (sq (26 - f) r) with
    | some p, some q =>
      if p.code == q.code then none
      else some (p.code.info.kind.info.name, (sq f r).name, q.code.info.kind.info.name, (sq (26 - f) r).name)
    | none, none => none
    | _, _ => some ("?", (sq f r).name, "?", (sq (26 - f) r).name)

/-- D13. §2 "Not mirror-symmetric": the list is exactly the set of such pairs,
in the same order (back rank first, each rank from the left). -/
theorem d13_mirror : Doc.asymmetricPairs = mirrorDifferences := by native_decide

/-- D14. §5.7: the initial kinds whose move is not left-right symmetric are the
nine listed; no promoted form is asymmetric. -/
def d14 : List String :=
  note (sameList ((initialKinds.filter fun k => !symmetric k.info.move).filterMap (·.info.sfen)) Doc.handed.1)
    "5.7: the handed initial kinds"
  ++ note (Doc.handed.2 == "none" && promotedForms.all fun k => symmetric k.info.move) "5.7: a promoted form is not symmetric"

theorem d14_ok : d14 = [] := by native_decide

/-- D15. Statements of the prose that are plain counts. -/
def d15 : List String :=
  -- §1 "Adoption policy" 4 and §4
  note ((Code.all.filter (·.info.promo.isSome)).length == 88 && Code.all.length == 93) "88 of the 93 kinds promote"
  ++ note ((Code.all.filter (·.info.promoEn.isSome)).length == 36) "36 kinds promote under the option"
  -- §2 "Piece kinds", §3.2
  ++ note (promotedForms.length == 26) "26 further forms"
  -- §6 "Royals": each side starts with two royals
  ++ note (startBoard.royalCount .std .sente == 2 && startBoard.royalCount .std .gote == 2) "each side starts with two royals"
  -- §7.3: a `+` on any of the 5 kinds that cannot promote is an error
  ++ note (((allPieces .std .sente).filter (·.promoted)).length == 88) "88 notations +XX"
  -- §8.2: five initial kinds and one promoted form move differently
  ++ note ((Doc.rows82.filter fun r => !r.1.startsWith "+").length == 5 && (Doc.rows82.filter fun r => r.1.startsWith "+").length == 1)
      "8.2: five initial kinds and one promoted form"
  -- §9.3 lists twelve properties
  ++ note (Doc.properties93.length == 12) "9.3: number of properties"

theorem d15_ok : d15 = [] := by native_decide

end Tai.Check
