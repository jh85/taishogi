/-
Checks added for version 0.5 of the specification, which changes wording only:
the sentence of §7.5 on the `+` of a piece that cannot promote, and the numbers
of §9.8. REPORT.md names the theorems. `scripts/gen_data.py` requires the
reworded sentences of §7.5, §9.3, §9.7 and of the introduction word for word
and stops if one is missing.
-/
import Tai.Checks.FourthPass

namespace Tai.Check
open Tai Tai.Gen

/-! ## N1: §7.5, "and that move has a `+` when the piece changes" -/

/-- (native_decide) §7.5 (v0.5): "A piece that cannot promote still converts
unless it is a royal (5.6), and that move has a `+` when the piece changes".
Among the pieces that cannot promote and are not royals, a capture of one of
the four pieces of §5.6 leaves the piece as it was in exactly the four cases
that row N1 of §9.8 names: a Teaching king that captures a Deva or a Teaching
king, and a Buddhist spirit that captures a Dark spirit or a Buddhist spirit.
Under both promotion tables. With `conversion_sentence_v04` (the piece changes
exactly when it is not yet what it becomes) the sentence is exact. -/
theorem plus_when_the_piece_changes :
    ([Rules.std, Rules.enWiki].all fun R =>
      sameList
        (((allPieces R .sente).filter fun p => !p.canPromote R && !p.royal).flatMap fun p =>
          (["DV", "+DV", "DS", "+DS"].filter fun v => outcome R p [pcG v] == p).map fun v =>
            (p.bareNotation, v))
        [("+DV", "DV"), ("+DV", "+DV"), ("+DS", "DS"), ("+DS", "+DS")]) = true := by
  native_decide

/-! ## Numbers of the text against the data -/

/-- D19. The statements that v0.5 added, against the data and against the
other places of the text. The counts of depth 4 themselves are not computed
here: they are in `golden/perft.txt` and `golden/perft-enwiki.txt`, from the
executable (REPORT-v0.4.md, §6). -/
def d19 : List String :=
  note (Doc.version == "v0.5" && ((notesRaw.lookup "version").map (·.startsWith "0.5")) == some true)
    "version of the document and of the JSON"
  ++ note (Doc.perft98 == (Doc.perftStated.getD 0 0, Doc.perft4Stated.1, Doc.perft4Stated.2.1,
        Doc.perftStated.getD 1 0)
      && Doc.perft98 == (304, 8756798986, 8756794560, 92675))
    "9.8: first moves, perft at depth 4, beginnings of two moves, against 7.5"
  ++ note (Doc.moveLimit98 == moveLimitPlies) "9.8: the move limit against move_limit_plies"
  ++ note (Doc.rows98.map (·.1) == ["P4", "N1", "N2", "N3", "N4"]) "9.8: the points listed"
  ++ note (Doc.rows97.map (·.1) == ["L1", "W17", "P4", "R1", "R2", "R3"]) "9.7: the points listed"
  ++ note (Doc.shares97.length == 6) "9.7: the six shares"

theorem d19_ok : d19 = [] := by native_decide

end Tai.Check
