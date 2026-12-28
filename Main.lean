/-
Command-line front end of the model. It prints the text that `golden/` is made
of (the format is described in `golden/README.md`); `scripts/crosscheck.py`
and `scripts/make_golden.py` compare it with an independent implementation.

  tai [OPTIONS] golden FILE        for every SFEN line of FILE: the legal moves in
                                   canonical form, with captures, the `+` mark and
                                   the result
  tai [OPTIONS] strings FILE       for every SFEN line of FILE: every valid move
                                   string that is not canonical, with its canonical
                                   string
  tai [OPTIONS] game FILE          replay games: a block is an SFEN line followed by
                                   one move string per line; blocks are separated by
                                   blank lines
  tai [OPTIONS] perft FILE DEPTH   perft of the SFEN on the first line of FILE, for
                                   depths 1..DEPTH, and the count below every first
                                   move
  tai [OPTIONS] count FILE DEPTH   for every SFEN line of FILE: perft at DEPTH

Options:
  --enwiki     the English Wikipedia promotion table (spec §4 "Option")
  --limit N    a move limit for `game`, in plies; `--limit rule` is the limit of
               spec §6 (10,000 plies). Default: no limit, so that a record can
               be replayed whatever its length
-/
import Tai.Game

open Tai

def sortStrings (xs : List String) : List String := (xs.toArray.qsort (· < ·)).toList

def b01 (b : Bool) : String := if b then "1" else "0"

def capturesField (m : GMove) : String :=
  if m.captured.isEmpty then "-" else ",".intercalate (sortStrings (m.captured.map Sq.name).eraseDups)

/-- The move number of an SFEN line (its fourth field); 1 if it is not a number. -/
def moveNumber (ln : String) : Nat := (((ln.splitOn " ").filter (· ≠ "")).getD 3 "1").toNat?.getD 1

def sortMoves (ms : List GMove) : List GMove :=
  ((ms.map fun m => (m.toString, m)).toArray.qsort (fun a b => a.1 < b.1)).toList.map (·.2)

def statusString : Status → String
  | .ongoing => "ongoing"
  | .draw .repetition => "draw repetition"
  | .draw .moveLimit => "draw move_limit"
  | .won w why =>
    (match w with | .sente => "sente_wins " | .gote => "gote_wins ") ++
    (match why with
      | .royalsCaptured => "royals_captured"
      | .noLegalMove => "no_legal_move"
      | .perpetualCheck => "perpetual_check")

def goldenBlock (R : Rules) (ln : String) : List String :=
  match loadSfen R ln with
  | .error e => [s!"sfen {ln}", s!"error {e}"]
  | .ok pos =>
    let n := moveNumber ln
    let ms := sortMoves (legalMoves R pos)
    let lines := ms.map fun m =>
      let next := pos.play R m
      let over := next.board.royalCount R next.turn == 0
      s!"{m.toString} {b01 m.promote} {capturesField m} {b01 over} {next.toSfen R (n + 1)}"
    [s!"sfen {ln}",
     s!"check {b01 (inCheck R pos.board .sente)} {b01 (inCheck R pos.board .gote)}",
     s!"moves {ms.length}"] ++ lines

def stringsBlock (R : Rules) (ln : String) : List String :=
  match loadSfen R ln with
  | .error e => [s!"sfen {ln}", s!"error {e}"]
  | .ok pos =>
    let valid := legalMovesRaw R pos
    let t := canonTable R valid
    let pairs := valid.filterMap fun v =>
      match canonicalIn R t v with
      | some c => if c.toString == v.toString then none else some s!"alias {v.toString} {c.toString}"
      | none => some s!"alias {v.toString} ?"
    let pairs := (sortStrings pairs).eraseDups
    [s!"sfen {ln}", s!"aliases {pairs.length}"] ++ pairs

/-- Replay one game block; returns the output lines. -/
def gameBlock (R : Rules) (limit : Option Nat) (lines : List String) : List String :=
  match lines with
  | [] => []
  | sfen :: moves =>
    match loadSfen R sfen with
    | .error e => [s!"start {sfen}", s!"error {e}"]
    | .ok pos => Id.run do
      let n0 := moveNumber sfen
      let mut st := GameState.start pos
      let mut out := #[s!"start {sfen}", s!"status {statusString (st.status R limit)}"]
      let mut k := 0
      let mut stopped := false
      for s in moves do
        if stopped then break
        k := k + 1
        if st.status R limit ≠ .ongoing then
          out := out.push s!"ply {k} {s} game_over"
          stopped := true
        else
          match readMove R st.pos s with
          | none =>
            out := out.push s!"ply {k} {s} illegal"
            stopped := true
          | some m =>
            st := st.play R m
            let gave := match st.history with
              | pl :: _ => pl.gaveCheck
              | [] => false
            out := out.push s!"ply {k} {s} {m.toString} {b01 gave} {statusString (st.status R limit)}"
      out := out.push s!"final {st.pos.toSfen R (n0 + st.history.length)}"
      pure out.toList

def splitBlocks (lines : List String) : List (List String) :=
  let (acc, cur) := lines.foldl (fun (acc, cur) ln =>
    if ln.trimAscii.isEmpty then (if cur.isEmpty then acc else acc ++ [cur], []) else (acc, cur ++ [ln])) ([], [])
  if cur.isEmpty then acc else acc ++ [cur]

/-- Take the options off the front of the argument list. -/
partial def options (R : Rules) (limit : Option Nat) : List String → Rules × Option Nat × List String
  | "--enwiki" :: rest => options { R with enPromo := true } limit rest
  | "--limit" :: "rule" :: rest => options R ruleLimit rest
  | "--limit" :: n :: rest => options R n.toNat? rest
  | rest => (R, limit, rest)

def usage : String :=
  "usage: tai [--enwiki] [--limit N|rule] (golden|strings|game) FILE | tai [--enwiki] (perft|count) FILE DEPTH"

def main (args : List String) : IO UInt32 := do
  let out ← IO.getStdout
  let (R, limit, args) := options .std none args
  match args with
  | [cmd, path] =>
    let lines := (← IO.FS.lines path).toList
    if cmd == "golden" || cmd == "strings" then
      for ln in lines do
        if ln.trimAscii.isEmpty then continue
        for l in (if cmd == "golden" then goldenBlock R ln else stringsBlock R ln) do
          out.putStrLn l
      out.flush
      return 0
    else if cmd == "game" then
      for blk in splitBlocks lines do
        for l in gameBlock R limit blk do
          out.putStrLn l
        out.putStrLn ""
      out.flush
      return 0
    else
      IO.eprintln s!"unknown command {cmd}"
      return 1
  | ["count", path, depth] =>
    match depth.toNat? with
    | some d =>
      for ln in (← IO.FS.lines path).toList do
        if ln.trimAscii.isEmpty then continue
        match loadSfen R ln with
        | .error e => out.putStrLn s!"error {e}"
        | .ok pos => out.putStrLn s!"count {d} {perft R pos d}"
        out.flush
      return 0
    | none =>
      IO.eprintln usage
      return 1
  | ["perft", path, depth] =>
    let lines := (← IO.FS.lines path).toList
    match lines.head?, depth.toNat? with
    | some ln, some d =>
      match loadSfen R ln with
      | .error e =>
        IO.eprintln s!"error {e}"
        return 1
      | .ok pos =>
        out.putStrLn s!"sfen {ln}"
        for i in [1:d] do
          out.putStrLn s!"perft {i} {perft R pos i}"
          out.flush
        if d ≥ 1 then
          let mut total := 0
          let mut div : Array String := #[]
          for m in sortMoves (legalMoves R pos) do
            let c := perft R (pos.play R m) (d - 1)
            total := total + c
            div := div.push s!"divide {d} {m.toString} {c}"
          out.putStrLn s!"perft {d} {total}"
          for l in div do
            out.putStrLn l
        out.flush
        return 0
    | _, _ =>
      IO.eprintln usage
      return 1
  | _ =>
    IO.eprintln usage
    return 1
