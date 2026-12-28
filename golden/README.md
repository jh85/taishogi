# Golden data for a Tai Shogi move generator

Test data for the next step (the engine), for the rules of `tai_spec_en.md` v0.2 and `tai_pieces.json` (v0.2). The data was made for v0.1 under the readings of the first report; v0.2 states those readings as rules (its section 9.5), and no expected value changed. One game and three SFEN strings were added for sentences that are new in v0.2. The few places where the model still has to read the text are named under "Rules and readings that the data depends on" below.

Every expected value was printed by the Lean model (`lake exe tai`) and compared, line by line, with an independent Python implementation of the rules (`scripts/crosscheck.py`). A file is written only if the two agree on all of it. `scripts/make_golden.py` regenerates the directory; its output is deterministic.

## Files

| File | Content |
| --- | --- |
| `perft.txt` | Perft of the initial position, Sente to move, depths 1 to 3, with the count below every first move at depths 2 and 3 |
| `special.txt` | 45 hand-picked positions, one or more for every special rule, with all legal moves (11,228), all other valid move strings (1,186), and 131 strings that must be refused |
| `positions-games-NN.txt.gz` | 350 positions from 15 pseudo-random games of 40, 120, 300 and 700 plies, with all legal moves |
| `positions-random-NN.txt.gz` | 280 positions of randomly placed pieces, with all legal moves |
| `positions-enwiki-NN.txt.gz` | 50 positions of randomly placed pieces under the English Wikipedia promotion table (spec 4, "Option"), with all legal moves |
| `games.txt` | 21 games for the end of the game: repetition with each outcome, royal capture, a move cut short, no legal move, conversion in play, the move limit |
| `sfen.txt` | 39 SFEN strings that a reader must accept or reject |

The `.gz` files are plain text compressed with gzip, 25 positions to a file: 4.3 MB in all, 183 MB when unpacked (the board after every move is written out). Read them as a stream, for example `gzip -dc golden/positions-games-*.txt.gz | ./your_test`.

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

Position ids: `gameGG-plyNNNN` is the position before ply `NNNN` of game `GG`. `random-all-PPP-KK` is a placement of up to `PPP` pieces drawn from all 181 notations (93 unpromoted, 88 promoted) for either side on random squares, plus one royal each (`EM`, `CP` or `+DE`). `random-special-PPP-KK` is the same with pieces drawn from the special pieces only (lion move, line multi-step move, hook move, flying slide, the two Great dragons, Deva and Dark spirit, the royals, and pieces that can be left without a move). `enwiki-…` are placements under the English Wikipedia promotion table, where only 36 kinds have a `+XX` notation.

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
- `limit <n>`: the game is played with a move limit of `n` plies (`lake exe tai --limit n game FILE`). The limit of the rules is not set yet (spec 6); the model takes it as a parameter.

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

## `perft.txt`

```text
sfen <SFEN>
perft <depth> <count>
divide <depth> <move> <count>
```

`perft <d> <n>`: the initial position has `n` sequences of `d` legal moves. `divide <d> <move> <n>`: `n` of the sequences of length `d` begin with `<move>`; these lines are given for depths 2 and 3, and for each depth they add up to its count.

Definition used (spec 7.5): perft(position, 0) = 1. For d ≥ 1, perft(position, d) is 0 if either side has no royal (the game is over), and otherwise the sum of perft(position after m, d − 1) over the legal moves m of the position, each move counted once in the sense of spec 7.5. Repetition and the move limit are not looked at.

| Depth | Count | Checked by |
| --- | --- | --- |
| 1 | 304 | Lean (also as a theorem, `perft_initial`) and Python |
| 2 | 92,675 | Lean (also as a theorem) and Python, below every first move |
| 3 | 28,481,873 | Lean and Python, below every first move |

No game is over within the first three plies from the initial position, so the counts do not depend on how an ended game is treated.

Shogitter's engine counts by path and does not merge moves with the same result. Its own perft command gives 307 and 94,508 at depths 1 and 2, which are the numbers of sequences of valid move strings of this specification; the different positions behind them number 304 and 92,675 (`scripts/compare_shogitter.py --perft`).

## `sfen.txt`

```text
# <what the line tests>
accept <SFEN>
reject <SFEN>
```

A reader must load the `accept` lines and refuse the `reject` lines (spec 7.1, 7.3): wrong number of ranks or squares, unknown code, `+` on a kind that cannot promote, a side without a royal, a leading zero in a count of empty squares, digits that run together, a number of fields other than four. The content of the third field and of the move number is ignored. Positions that cannot arise in play for other reasons are accepted.

## Rules and readings that the data depends on

In v0.1 these were readings of the model. v0.2 states each of them as a rule; the section is given.

| Rule | Spec v0.2 | Where it shows |
| --- | --- | --- |
| A piece that captures the last royal inside a multi-landing move promotes or converts as after any move | 6 "End of the game" | `<plus>` and the board after the move on move lines with `<ends>` = 1; `last-royal`, `lion-two-royals`; game `last-royal-inside-a-move` |
| `+` is written exactly when the piece after the move is not the piece before it: a Teaching king that captures a Deva or a Teaching king, and a Buddhist spirit that captures a Dark spirit or a Buddhist spirit, have no `+` | 5.6, 7.5 | `conversion-cases` (`17m17l`), and any such move in the random placements |
| A Deva that captures a Dark spirit becomes a Buddhist spirit, and a Dark spirit that captures a Deva a Teaching king | 5.6 | `conversion-cases` (`22m21l+`) |
| The Emperor's test applies when the captured piece is the last royal | 5.5 rule 3 | `emperor-last-royal` |
| The move limit is counted in plies, and the other end conditions come first | 6 | the `move-limit` games |
| Under the English Wikipedia table a `+` on one of the 57 kinds that do not promote there is an error, and conversion still applies to every piece | 4 | `positions-enwiki-*` |

Three places are still read by the model (REPORT.md, findings C1, W12, W13):

| Reading | Where it shows |
| --- | --- |
| A piece that cannot promote and captures one of the four pieces of 5.6 converts, and its move has a `+` (5.6; the example in 7.5 says otherwise) | `conversion-cases` (`7m7l+`, `10m10l+`), and any such move in the random placements |
| The move limit counts the plies of the game record; the move number of the starting SFEN plays no part | game `move-limit-and-move-number` |
| The fields of an SFEN are separated by single spaces | none of the lines of `sfen.txt` has two spaces in a row |

## Regenerating

```sh
lake build tai
python3 scripts/make_golden.py                  # perft 3 takes most of the time; --no-perft3 leaves it out
```
