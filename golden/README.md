# Golden data for a Tai Shogi move generator

Test data for the engine, for the rules of `tai_spec_en.md` v0.5 and `tai_pieces.json` (v0.5). The data was made for v0.1 under the readings of the first report; v0.2 and v0.3 state those readings as rules (sections 9.5 and 9.6 of the specification), and no expected value changed. One game and three SFEN strings were added for sentences that were new in v0.2. For step 4 (the engine), files for the English Wikipedia promotion table were added; the files of the default table are byte for byte what they were. v0.4 sets the move limit of the rules at 10,000 plies: for it, one game per table that ends by this limit was added (`games-limit.txt`, `games-limit-enwiki.txt`), and depth 4 was added to the two perft files. No line that existed was changed. v0.5 changes wording only, and nothing here changed with it.

**Two promotion tables.** The specification has a default promotion table (88 kinds promote) and an option, the table of the English Wikipedia (36 kinds promote; section 4, "Option"). The table is a setting of the program and is not written in an SFEN, so every file here belongs to one table and must be used with that table only. The files with `enwiki` in their name belong to the option, all others to the default table.

Every expected value was printed by the Lean model (`lake exe tai`) and compared, line by line, with an independent Python implementation of the rules (`scripts/crosscheck.py`). A file is written only if the two agree on all of it. The one exception is depth 4 of the two perft files, which is too large for Python: there the Lean model was compared with the C++ engine (see "`perft.txt`"). `scripts/make_golden.py` regenerates the directory; its output is deterministic.

## Files

Default promotion table:

| File | Content |
| --- | --- |
| `perft.txt` | Perft of the initial position, Sente to move, depths 1 to 4, with the count below every first move at depths 2, 3 and 4 |
| `special.txt` | 45 hand-picked positions, one or more for every special rule, with all legal moves (11,228), all other valid move strings (1,186), and 131 strings that must be refused |
| `positions-games-NN.txt.gz` | 350 positions from 15 pseudo-random games of 40, 120, 300 and 700 plies, with all legal moves |
| `positions-random-NN.txt.gz` | 280 positions of randomly placed pieces, with all legal moves |
| `games.txt` | 21 games for the end of the game: repetition with each outcome, royal capture, a move cut short, no legal move, conversion in play, the move limit |
| `games-limit.txt` | One game of 10,000 plies from the initial position that ends as a draw by the move limit of the rules (spec 6) |
| `sfen.txt` | 39 SFEN strings that a reader must accept or reject |

English Wikipedia promotion table (the option):

| File | Content |
| --- | --- |
| `perft-enwiki.txt` | Perft of the initial position under the option, depths 1 to 4, in the form of `perft.txt`. At depths 1 to 3 the counts are those of the default table; at depth 4 they differ below 25 first moves (see "`perft.txt`") |
| `special-enwiki.txt` | 13 hand-picked positions for what the option changes, with all legal moves (2,351), all other valid move strings (315), and 44 strings that must be refused |
| `positions-enwiki-games-NN.txt.gz` | 300 positions from 12 pseudo-random games of 40, 120, 300 and 700 plies played under the option, with all legal moves (93,225) |
| `positions-enwiki-NN.txt.gz` (`01`, `02`) | 50 positions of randomly placed pieces, with all legal moves (47,887) |
| `games-enwiki.txt` | 20 games: 8 for what the option changes, 9 games of `games.txt` that promote nothing and end in the same way, and 3 pseudo-random games of 150 to 300 plies from the initial position with many captures |
| `games-limit-enwiki.txt` | One game of 10,000 plies played under the option that ends as a draw by the move limit of the rules |
| `sfen-enwiki.txt` | 18 SFEN strings that a reader must accept or reject under the option |

The `.gz` files are plain text compressed with gzip, 25 positions to a file: 5.4 MB in all, 251 MB when unpacked (the board after every move is written out). Read them as a stream, for example `gzip -dc golden/positions-games-*.txt.gz | ./your_test`. Note that the pattern `positions-enwiki-*` matches both groups of the option, and that `positions-*` mixes the two tables.

With the engine of this repository (`engine/README.md`):

```sh
tai-engine verify golden/special.txt                                             # default table
gzip -dc golden/positions-games-*.txt.gz golden/positions-random-*.txt.gz | tai-engine verify -
tai-engine --promotion enwiki verify golden/special-enwiki.txt                   # the option
gzip -dc golden/positions-enwiki-*.txt.gz | tai-engine --promotion enwiki verify -
```

## Conventions

- Text, ASCII, one record per line, fields separated by single spaces. Lines that start with `#` and empty lines carry no data.
- Squares, SFEN and move strings are those of spec section 7. An SFEN has four fields: board, side to move (`b` Sente, `w` Gote), `-`, move number.
- **A move** is a move in the sense of spec 7.5: moves that lead to the same position are one move, and it is written with its canonical string (fewest landings, then first in ASCII order). ASCII order compares the strings byte by byte, so `10r10q10r` comes before `9r9q9r`.
- Two things follow from 7.5 that are easy to miss. A pass (a move that returns to its starting square without capturing) is the same move whichever piece makes it, so a position has at most one pass among its legal moves. And two pieces that capture the same piece and return to their own squares, unchanged in kind, make the same move. The positions `lion-igui-pass` and `lion-two-fiends` in `special.txt` show both.
- Flags are `0` or `1`.

## Position blocks: `special.txt`, `positions-*.txt.gz`

```text
position <id>
title <text>                                    special.txt only
sfen <SFEN>
check <sente> <gote>
moves <n>
<move> <plus> <captured> <ends> <SFEN after>    n lines
aliases <n>                                     special.txt only
alias <string> <move>                           n lines
rejects <n>                                     special.txt only
reject <string>                                 n lines
end
```

- `check`: whether Sente, and whether Gote, is in check in this position (spec 6: the opponent could capture all of that side's royals with one move). Both can be `1` at once, for example when each side's only royal is an unprotected Emperor.
- The move lines are **all** legal moves of the side to move, each once, sorted in ASCII order of the move string. `moves 0` means that the side to move has no legal move and loses.
- `<plus>`: the moving piece changes kind, by promotion or by conversion (the string ends in `+`).
- `<captured>`: the squares of the captured pieces, separated by commas, sorted in ASCII order of the square names, or `-` if the move captures nothing. Pieces that are jumped are not captured and are not listed.
- `<ends>`: `1` if the move captures the opponent's last royal, which ends the game.
- `<SFEN after>`: the position after the move, with the other side to move and the move number raised by one. **When `<ends>` is `1` this is not a valid SFEN**: a side has no royal, which spec 7.3 makes an error for a reader. Compare it as text, or compare the board only.
- `alias`: a valid move string that is not canonical, followed by the canonical string of the move it denotes. `aliases` lists every such string of the position. A reader of moves must accept each of them and take it for that move.
- `reject`: a string that is not a move in this position. These are examples chosen by hand, not a complete list. Many of them are a legal move with the wrong `+`.

Position ids: `gameGG-plyNNNN` is the position before ply `NNNN` of game `GG`; `enwiki-gameGG-plyNNNN` is the same for a game played under the option. `random-all-PPP-KK` is a placement of up to `PPP` pieces drawn from all 181 notations (93 unpromoted, 88 promoted) for either side on random squares, plus one royal each (`EM`, `CP` or `+DE`). `random-special-PPP-KK` is the same with pieces drawn from the special pieces only (lion move, line multi-step move, hook move, flying slide, the two Great dragons, Deva and Dark spirit, the royals, and pieces that can be left without a move). `enwiki-…` are placements under the English Wikipedia promotion table, where only 36 kinds have a `+XX` notation.

Together the 630 positions of the default table contain every one of the 181 notations for both sides. Of their 348,709 moves, 8,002 promote or convert, 19,177 capture and 140 end the game. The positions from games stay close to the initial position (the games are short for this board and nearly all their moves are quiet); the captures, promotions and game ends are mostly in the random placements.

### What `special.txt` covers

| Rule | Positions |
| --- | --- |
| The initial position | `initial` |
| Emperor: the example of 5.5, and the same with the Rook moved | `emperor-example`, `emperor-example-2g` |
| Emperor captures the enemy Emperor; protection by the Emperor alone does not count | `emperor-takes-emperor`, `emperor-protected` |
| Emperor: recapture by a hook move, a flying slide, a jumping line move, a leap; a blocked attacker | `emperor-special-attackers`, `emperor-blocked-attacker` |
| Emperor and the last royal; empty and friendly squares; Gote's Emperor | `emperor-last-royal`, `emperor-own-pieces`, `emperor-gote` |
| Every landing sequence of 5.2, with and without captures | `line-open`, `line-captures`, `line-deva-dark-spirit` |
| Jumps; `&2` of the Horned falcon and the Soaring eagle; Gote's side | `line-jumps`, `line-gote` |
| Line move beside slides (Teaching king) and beside the lion move (Furious fiend) | `line-teaching-king`, `line-furious-fiend` |
| Lion move, igui, pass, "same move, whichever piece" (5.1, 7.5) | `lion-open`, `lion-igui-pass`, `lion-two-fiends`, `lion-blocked` |
| The other pieces with the lion move | `lion-buddhist-spirit`, `lion-eastern-barbarian` |
| Hook move, including the Peacock (5.3) | `hook-open`, `hook-blocked`, `hook-peacock`, `hook-peacock-blocked`, `hook-diagonal`, `hook-promoted` |
| Flying slide of the Free bear (5.4) | `fly-free-bear`, `fly-gote` |
| The two forms of the Great dragon, `GD` and `+KR` | `great-dragons`, `great-dragon-leaps` |
| Conversion in each case of 5.6 | `conversion-cases`, `conversion-two-captures`, `conversion-gote`, `line-deva-dark-spirit` |
| A game-ending capture in the middle of a multi-landing move (6) | `last-royal`, `last-royal-of-two`, `lion-two-royals` |
| Check with two and three royals (6) | `check-two-royals`, `check-one-of-two`, `check-three-royals` |
| A piece with no move left; no legal move (4, 6) | `no-move-pieces`, `no-legal-move`, `no-legal-move-no-check` |

Unless a position needs something else, a Sente Crown prince stands on `25y` and a Gote Crown prince on `25a`.

### What `special-enwiki.txt` covers

Use these positions with the option only. Under the default table most of their expected lines are wrong, which is the point of them: `tai-engine verify golden/special-enwiki.txt` without `--promotion enwiki` reports 16 mismatches.

| What the option changes | Positions |
| --- | --- |
| The initial position: the same 304 moves | `enwiki-initial` |
| A capture by a kind that does not promote under the option: no `+`, the piece stays what it is | `enwiki-pawn-captures`, `enwiki-kinds-that-do-not-promote` |
| A capture by a kind that promotes under both tables | `enwiki-kinds-that-promote` |
| `+OR` is a Wizard stork (a Bat by default); `+KR` is a Great dragon under both tables | `enwiki-old-rat`, `enwiki-kirin` |
| Conversion (5.6) applies to the kinds that do not promote, and the move has a `+`; the royals do not convert | `enwiki-conversion`, `enwiki-royals-do-not-convert`, `enwiki-eagle-two-captures` |
| "Same move, whichever piece" (7.5) for two pieces that by default would each promote | `enwiki-two-eagles-igui` |
| The last royal captured inside a multi-landing move, by a piece that does not promote and by one that does | `enwiki-last-royal-no-promotion`, `enwiki-last-royal-promotion` |
| Promoted pieces do not change when they capture | `enwiki-promoted-pieces` |

The Free bear, the only piece with a flying slide, does not exist under the option (the Blind bear does not promote there), so no position of the option has one; `+BB` is refused in `sfen-enwiki.txt`.

## `games.txt`

```text
game <id>
title <text>
start <SFEN>
limit <n>                                       only for a game with a move limit
status <status>
ply <k> <string> <move> <gave check> <status>
ply <k> <string> illegal
ply <k> <string> game_over
final <SFEN>
end
```

- `status` after `start` is the state of the game before the first move. The game history starts there: the starting position is its first occurrence.
- `ply`: `<string>` is the move as it is written in the game; `<move>` is the canonical string of the same move (they differ when the game uses another valid string). `<gave check>` says whether the opponent is in check after the move. `<status>` is the state of the game after it.
- `illegal`: the string is not a move in the position reached. `game_over`: the game had already ended. Either line is the last ply of its game.
- `final`: the last position. After a royal capture it has a side without a royal and is not a valid SFEN (see above).
- `limit <n>`: the game is played with a move limit of `n` plies (`lake exe tai --limit n game FILE`). The limit of the rules is 10,000 plies (spec 6, since v0.4). Both programs keep the limit as a parameter of `game`: the small limits of `games.txt` test the rule on short games, and `--limit rule` is the limit of the rules.
- **A block without a `limit` line is replayed without a limit.** None of these games has 10,000 plies, so every line of them is the same under the limit of the rules; a reader that always applies the limit of the rules passes them unchanged.

`<status>` is one of

```text
ongoing
draw repetition                 draw move_limit
sente_wins royals_captured      gote_wins royals_captured
sente_wins no_legal_move        gote_wins no_legal_move
sente_wins perpetual_check      gote_wins perpetual_check
```

Rules applied (spec 6), in this order: a side without royals has lost. Otherwise, when the position (board field of the SFEN and side to move) occurs for the fourth time, the game is a draw, unless exactly one side gave check with every one of its moves between the first and the fourth occurrence, in which case that side loses; if both did, it is a draw. Otherwise, a side to move without a legal move loses. Otherwise, if a limit is given and that many plies have been played, the game is a draw.

| Game | Shows |
| --- | --- |
| `repetition-draw`, `repetition-from-initial` | Fourfold repetition without check: draw |
| `perpetual-check-by-gote`, `perpetual-check-by-sente` | One side checks with every move: that side loses |
| `check-on-some-moves` | A side checks with only some of its moves: draw |
| `perpetual-check-by-emperor` | A side whose Emperor could capture the opponent's only royal gives check with every move, whatever it moves |
| `mutual-check-by-emperors` | Both sides give check with every move: draw |
| `repetition-with-aliases` | The same pass written with different valid strings counts as the same move and the same position |
| `royal-capture`, `emperor-takes-emperor`, `two-royals-in-one-move`, `one-royal-left` | End of the game by capture, and a game that continues after one of two royals is lost |
| `last-royal-inside-a-move`, `last-royal-move-too-long` | A multi-landing move stops at the capture of the last royal: `13m13l+` is the move, `13m13l13k+` is not a move |
| `conversion-in-play` | Conversion to Teaching king, a converted piece captured and its captor converted in turn, a Lion that captures a Teaching king and a Pawn |
| `no-legal-move` | 468 plies from the initial position to a position without a legal move |
| `move-limit`, `move-limit-then-move` | A draw at the limit; no move after it |
| `move-limit-and-repetition`, `move-limit-and-royal-capture` | The other end conditions are looked at first |
| `move-limit-and-move-number` | The limit counts the plies of the game, whatever the move number of the starting SFEN (added for v0.2) |

`games-limit.txt` and `games-limit-enwiki.txt` hold one game each, `move-limit-of-the-rules`, with the line `limit 10000`: a game of the engine's random player with its flag `--avoid` from the initial position (seeds 15877557680026113759 and 13991493778801662421 of `engine/README.md`) that is still going on after 10,000 plies. Ply 9,999 is `ongoing`, ply 10,000 is `draw move_limit`. Without the limit the first game is won by Sente at ply 14,483 and the second by Sente at ply 11,515, so a program that does not apply the limit fails on the last ply line. Nine pieces are left on the board at the end of each. Each file is 0.3 MB.

`games-enwiki.txt`, for the option:

| Game | Shows |
| --- | --- |
| `enwiki-captures-without-promotion`, `enwiki-lance-takes-the-royal` | Captures by kinds that do not promote under the option: no `+`, also when the capture ends the game |
| `enwiki-plus-is-not-a-move`, `enwiki-missing-plus-is-not-a-move` | The string of the other table is not a move: `13m13l+` for a Pawn, `13m13e` for a Rook |
| `enwiki-conversion-in-play` | A Pawn and a Lance convert to Teaching king |
| `enwiki-old-rat-in-play` | An Old rat becomes a Wizard stork and moves as one |
| `enwiki-eagle-ends-the-game` | A move that would go on after the capture of the last royal is not a move |
| `enwiki-move-limit-with-captures` | The move limit after captures |
| `enwiki-repetition-draw` … `enwiki-move-limit-and-repetition` (9 games) | Games of `games.txt` without promotion: every line is the same under the option |
| `enwiki-random-game-1` to `-3` | 150, 300 and 268 plies from the initial position with many captures; the third ends by capture of the last royal |

## `perft.txt`

```text
sfen <SFEN>
perft <depth> <count>
divide <depth> <move> <count>
```

`perft <d> <n>`: the initial position has `n` sequences of `d` legal moves. `divide <d> <move> <n>`: `n` of the sequences of length `d` begin with `<move>`; these lines are given for depths 2, 3 and 4, and for each depth they add up to its count.

Definition used (spec 7.5): perft(position, 0) = 1. For d ≥ 1, perft(position, d) is 0 if either side has no royal (the game is over), and otherwise the sum of perft(position after m, d − 1) over the legal moves m of the position, each move counted once in the sense of spec 7.5. Repetition and the move limit are not looked at.

| Depth | Count | Checked by |
| --- | --- | --- |
| 1 | 304 | Lean (also as a theorem, `perft_initial`) and Python |
| 2 | 92,675 | Lean (also as a theorem) and Python, below every first move |
| 3 | 28,481,873 | Lean and Python, below every first move |
| 4 | 8,756,798,986 under the default table, 8,756,794,560 under the option | Lean and the C++ engine, below every first move; not Python |

No game is over within the first three plies from the initial position: after each of the 28,481,873 sequences of three moves both sides still have a royal, under either table. The counts of depths 1 to 4 therefore do not depend on how an ended game is treated. A royal can be captured from ply 2 on (279 of the 92,675 second moves capture Sente's Emperor), but each side starts with two royals.

**Under the option** (`perft-enwiki.txt`) the counts of depths 1 to 3 are the same, below every first move, and they must be. The table in force matters only once a piece other than an Emperor has captured. From the initial position that happens at ply 2 at the earliest, when a Gote piece captures Sente's Emperor on rank h or i, and the kind this piece then is shows only at ply 4, when it moves again; at ply 3 Sente's moves do not depend on it, because Sente's Emperor is gone.

**Depth 4** is 8,756,798,986 under the default table and 8,756,794,560 under the option. The two differ below 25 first moves of the Emperor (`13y1h` to `13y7h`, `13y9h` to `13y17h`, `13y19h` to `13y25h`, `13y8i`, `13y18i`), by 4,426 in all. Below each of the 25 the whole difference follows one second move, the capture of the Emperor by the Pawn or the Go-between in front of it (`13g13h+` under the default table, `13g13h` under the option): the Pawn becomes a Gold general and the Go-between a Free goer under the default table, and both stay what they were under the option.

The lines of depth 4 were not made as the rest of the directory, because Python is too slow for them. `engine/scripts/check_perft4.py --all --golden` takes the position after each of the 304 first moves, lets the Lean executable count perft 3 of it with the count below every second move, and compares Lean's whole output with the C++ engine's and the count with the engine's `divide 4`. The lines were written, with Lean's numbers, after all 304 first moves had agreed under both tables; with them the two programs agree below every one of the 92,675 beginnings of two moves (2026-12-29; 171 and 168 hours of processor time for Lean, 15 seconds for the engine). The tables of the two runs are `engine/data/perft4_default.md` and `engine/data/perft4_enwiki.md`. `scripts/make_golden.py` does not compute depth 4: it keeps the lines of depth 4 that are in the files, after checking that they name the 304 first moves and add up.

Shogitter's engine counts by path and does not merge moves with the same result. Its own perft command gives 307 and 94,508 at depths 1 and 2, which are the numbers of sequences of valid move strings of this specification; the different positions behind them number 304 and 92,675 (`scripts/compare_shogitter.py --perft`).

## `sfen.txt`

```text
# <what the line tests>
accept <SFEN>
reject <SFEN>
```

A reader must load the `accept` lines and refuse the `reject` lines (spec 7.1, 7.3): wrong number of ranks or squares, unknown code, `+` on a kind that cannot promote, a side without a royal, a leading zero in a count of empty squares, digits that run together, a number of fields other than four. The content of the third field and of the move number is ignored. Positions that cannot arise in play for other reasons are accepted.

## Rules that the data depends on

In v0.1 these were readings of the model. v0.2 and v0.3 state each of them as a rule; the section is given. Nothing is left to a reading.

| Rule | Spec v0.3 | Where it shows |
| --- | --- | --- |
| A piece that captures the last royal inside a multi-landing move promotes or converts as after any move | 6 "End of the game" | `<plus>` and the board after the move on move lines with `<ends>` = 1; `last-royal`, `lion-two-royals`; game `last-royal-inside-a-move`; `enwiki-last-royal-promotion` |
| `+` is written exactly when the piece after the move is not the piece before it: a Teaching king that captures a Deva or a Teaching king, and a Buddhist spirit that captures a Dark spirit or a Buddhist spirit, have no `+` | 5.6, 7.5 | `conversion-cases` (`17m17l`), and any such move in the random placements |
| A piece that cannot promote and captures one of the four pieces of 5.6 converts, and its move has a `+`; a royal does not convert | 5.6, 7.5 | `conversion-cases` (`7m7l+`, `10m10l+`), `enwiki-conversion`, `enwiki-royals-do-not-convert`, and any such move in the random placements |
| A Deva that captures a Dark spirit becomes a Buddhist spirit, and a Dark spirit that captures a Deva a Teaching king | 5.6 | `conversion-cases` (`22m21l+`) |
| The Emperor's test applies when the captured piece is the last royal | 5.5 rule 3 | `emperor-last-royal` |
| The move limit is counted in plies of the game, the move number of the starting SFEN plays no part, and the other end conditions come first | 6 | the `move-limit` games |
| The fields of an SFEN are separated by single spaces | 7.1 | `sfen.txt`: "five fields" (and no accepted line has two spaces in a row) |
| Under the English Wikipedia table a `+` on one of the 57 kinds that do not promote there is an error, and conversion still applies to every piece | 4, 7.3 | `sfen-enwiki.txt`, `special-enwiki.txt`, `positions-enwiki-*` |

## Regenerating

```sh
lake build tai
python3 scripts/make_golden.py                  # perft 3 takes most of the time; --no-perft3 leaves it out; depth 4 is kept as it is
python3 engine/scripts/check_perft4.py [--promotion enwiki] --all --save engine/data/perft4_lean --golden   # depth 4, a night on 16 cores
python3 scripts/make_golden.py --only-enwiki    # only the files added for the option
```

The files of the option use their own random numbers, so the files of the default table do not depend on them: adding to the option does not change a byte of the others.
