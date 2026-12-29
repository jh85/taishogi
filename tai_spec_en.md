# Tai Shogi Provisional Specification v0.5 (English)

Date: 2026-12-29. Version 0.5 takes in the findings of the Lean 4 checks of v0.1 to v0.4 (sections 9.5 to 9.8) and the results of the engine step (section 9.7). No rule of v0.1 is changed. The text now states the readings that the checks had to choose, and since v0.4 the move limit, which earlier versions left open, is 10,000 plies. Companion files: `tai_pieces.json` (machine-readable piece data) and `tai_startpos.sfen` (initial position).

## 1. Scope of this document

This document defines the rules of Tai shogi (泰将棋, also 無上泰将棋) used by this project: the board, the initial setup, the move and promotion of every piece, the special pieces, the end of the game, and the SFEN and move notation. It is written so that a legal move generator can be implemented, and so that the rules can be checked in Lean 4 for contradictions and gaps.

Tai shogi is an Edo-period game for which no playing tradition survives. The sources disagree in places, and every rule below is a reconstruction. Section 8 lists the decisions that were taken and the readings that were not adopted. Section 9 lists the points that still need confirmation.

### Sources

- **Shogitter**: the reference engine `na2hiro/haitaka-variants`, commit `4cb91f0` (2026-12-26). Piece definitions are in `haitaka/src/extended/large/taishogi_defs.rs`. Its documentation gives 304 legal moves in the initial position.
- **Japanese Wikipedia**: the article 泰将棋 and the 93 piece articles, read as wikitext on 2026-12-27. The piece articles carry footnotes that report three Edo-period books: 象戯図式 (SZ), 諸象戯図式 (SSZ) and 象棋六種之図式 (SRZ). The books themselves were not consulted.
- **English Wikipedia**: the article "Tai shogi" with its table of moves in Betza notation.
- **Ludii**: the file `Tai_Shogi.lud`. Its initial setup agrees with Shogitter on all 354 occupied squares. Its promotion zone and several of its piece moves are supported by no other source, and it was used only as a check on the setup.
- **Existing repositories of this project**: `jh85/taikyokushogi2`, `jh85/makadaishogi` and `jh85/daishogi`, for the SFEN codes, the English names, the notation and the layout of this document.

### Adoption policy

1. The initial setup, the basic rules and the end of the game are the same in all sources and are taken as they stand.
2. Piece moves follow Shogitter. A full comparison showed that Shogitter's Tai shogi moves are the same as the main text of the Japanese Wikipedia piece articles for 92 of the 93 initial kinds and for every promoted piece.
3. Six pieces depart from Shogitter (section 8.2): the Neighboring king, the Poisonous serpent, the Guardian of the Gods, the Vermillion sparrow, the Turtle-snake and the Furious fiend.
4. Promotion follows Shogitter by default (88 of the 93 kinds promote). The promotion table of English Wikipedia (36 kinds promote) is an option (section 4).
5. The special lion rules of Chu shogi are not adopted.
6. The Emperor follows Shogitter's rule, with the protection of a captured piece judged on the position after the move (section 5.5).

## 2. Board and initial setup

The board is 25 by 25 squares. Each side has 177 pieces, 354 in all. There are no pieces in hand: a captured piece is removed from the game.

- **Coordinates**: Files are numbered 1 to 25 from the right as seen by Sente (the first player). Ranks are lettered a to y from the top, which is Gote's back rank. A square is written as file then rank. Sente's Emperor starts on `13y` and Gote's on `13a`.
- **A side's own camp is 8 ranks**: The main force stands on the 6 ranks nearest the owner (ranks t to y for Sente). The 7th rank (s) holds 25 Pawns. The 8th rank (r) holds 2 Go-betweens, on files 18 and 8. The 9 ranks i to q are empty.
- **No promotion zone**: Promotion does not depend on the square (section 4).
- **Gote's setup**: Sente's setup rotated by 180 degrees. A piece that stands on Sente's left therefore stands on Gote's left as seen by Gote.
- **Not mirror-symmetric**: The following pairs of mirror-image squares hold different kinds (Sente's squares): Turtle-snake `24y` / White tiger `2y`; Deva `14y` / Dark spirit `12y`; Left general `14x` / Right general `12x`; Buddhist devil `15w` / She-devil `11w`; Wrestler `14w` / Guardian of the Gods `12w`; Western barbarian `22v` / Northern barbarian `4v`; Eastern barbarian `21v` / Southern barbarian `5v`; Old kite `17v` / Rushing bird `9v`; Great dragon `15v` / Gold bird `11v`; Kirin `14v` / Phoenix `12v`; Left chariot `25u` / Right chariot `1u`; Blue dragon `24u` / Vermillion sparrow `2u`; Capricorn `14u` / Hook mover `12u`.
- **Piece kinds**: 93 kinds stand in the initial setup. Section 3.2 lists the 26 further forms that appear only by promotion.

Sente's 8 ranks are shown below. File 25 is on the left and file 1 on the right. The codes are those of the tables in section 3. The full SFEN is in section 7.4.

```text
     25 24 23 22 21 20 19 18 17 16 15 14 13 12 11 10  9  8  7  6  5  4  3  2  1
  |  .  .  .  .  .  .  . GB  .  .  .  .  .  .  .  .  . GB  .  .  .  .  .  .  . | r
  | PA PA PA PA PA PA PA PA PA PA PA PA PA PA PA PA PA PA PA PA PA PA PA PA PA | s
  | HD FH EN DN FO SM VM IB FT PS AB EW LD EW AB PS FT IB VM SM FO DN EN FH HD | t
  | LC BL WO EA ST TI IR CO OR CL RD CA DE HM RD CL OR CO IR TI ST EA WO VR RH | u
  | SO WB FL WU EB CC HF OM OK PE GD KR LI PH GW PE RU OM HF CC SB NB FL WB SO | v
  | UC WH RL VO CS BB SR GL BM BT BD WR NK GU SD BT BM GL SR BB CS VO RL WH UC | w
  | RC SG SE KN PN FU BI IE WE FN SI LE CP RI SI FN WE IE BI FU PN KN SE SG RC | x
  | LA TS WL FD TE WD RO DH DK FK GO DV EM DS GO FK DK DH RO WD TE FD WL WT LA | y
```

## 3. Piece list

### Move notation

Directions are as seen by the piece's owner: F (forward), B (backward), L (left), R (right), FL and FR (diagonally forward), BL and BR (diagonally backward). The tables are written from Sente's side. For a Gote piece, rotate by 180 degrees.

| Symbol | Meaning |
| --- | --- |
| `F3` | Moves up to 3 squares forward. It cannot pass over a piece. `F1` is one square only |
| `F*` | Moves any number of squares forward. It cannot pass over a piece |
| `F!2` | Leaps to the 2nd square forward, over any piece in between. Only that square can be reached |
| `!(1,2)` | Leaps to the square 1 to the right and 2 forward (a knight's leap) |
| `F~` | Moves any number of squares forward, jumping over any number of pieces (5.4) |
| `F^` | Slides forward and may turn 90 degrees once (5.3) |
| `F&2`, `F&3` | Line multi-step move forward within 2 or 3 squares, with up to 2 or 3 landings (5.2) |
| `lion` | Lion move (5.1) |
| `emperor` | Emperor move (5.5) |

For every kind of move, the piece moves to the destination if it is empty and captures if it holds an enemy piece. A square holding a friendly piece cannot be entered. A `;` in a move string only separates groups of moves: the piece has all of them. When two symbols name the same direction (as in `L* ; L!2`), the piece may use either.

The "Promotes to" column gives the piece after promotion under the default promotion rule. A name followed by `(=XX)` is also an initial kind, and the promoted piece moves exactly as that kind does. A name without it is a promoted form whose move is in 3.2. "—" marks a piece that cannot promote.

### 3.1 Initial pieces (93 kinds)

Kinds are listed from Sente's back rank forward. Within a rank, the kinds that appear there for the first time are listed from the left (file 25). "Count" is the number per side.

**Rank y (back rank): 15 kinds**

| Code | Name | Kanji | Count | Move | Promotes to |
| --- | --- | --- | --- | --- | --- |
| `LA` | Lance | 香車 | 2 | `F*` | Gold general (=GO) |
| `TS` | Turtle-snake | 玄武 | 1 | `F* B1 FL* FR* BL2 BR2` | Gold general (=GO) |
| `WL` | Whale | 鯨鯢 | 2 | `F* B* BL* BR*` | Gold general (=GO) |
| `FD` | Flying dragon | 飛龍 | 2 | `FL2 FR2 BL2 BR2` | Gold general (=GO) |
| `TE` | Tengu | 天狗 | 2 | `F1 B1 L1 R1 ; FL^ FR^ BL^ BR^` | Gold general (=GO) |
| `WD` | Wooden dove | 鳩槃 | 2 | `F2 B2 L2 R2 FL5 FR5 BL5 BR5` | Gold general (=GO) |
| `RO` | Rook | 飛車 | 2 | `F* B* L* R*` | Gold general (=GO) |
| `DH` | Dragon horse | 龍馬 | 2 | `F1 B1 L1 R1 FL* FR* BL* BR*` | — |
| `DK` | Dragon king | 龍王 | 2 | `F* B* L* R* FL1 FR1 BL1 BR1` | — |
| `FK` | Free king | 奔王 | 2 | `F* B* L* R* FL* FR* BL* BR*` | — |
| `GO` | Gold general | 金将 | 2 | `F1 B1 L1 R1 FL1 FR1` | Free gold |
| `DV` | Deva | 提婆 | 1 | `L1 FL1 FR1 BR1` | Teaching king |
| `EM` | Emperor | 自在天王 | 1 | `emperor` | — |
| `DS` | Dark spirit | 無明 | 1 | `R1 FL1 FR1 BL1` | Buddhist spirit |
| `WT` | White tiger | 白虎 | 1 | `F* B* L2 R2 FL* FR1` | Gold general (=GO) |

**Rank x: 14 kinds**

| Code | Name | Kanji | Count | Move | Promotes to |
| --- | --- | --- | --- | --- | --- |
| `RC` | Reverse chariot | 反車 | 2 | `F* B*` | Gold general (=GO) |
| `SG` | Side dragon | 横龍 | 2 | `F* B1 L* R*` | Gold general (=GO) |
| `SE` | Soaring eagle | 飛鷲 | 2 | `F* B* L* R* BL* BR* ; FL&2 FR&2` | Gold general (=GO) |
| `KN` | Knight | 桂馬 | 2 | `!(-1,2) !(1,2)` | Gold general (=GO) |
| `PN` | Poisonous serpent | 毒蛇 | 2 | `L1 R1 ; F!2 BL!2 BR!2` | Hook mover (=HM) |
| `FU` | Free dream-eater | 奔獏 | 2 | `F* B* L5 R5 FL* FR*` | Gold general (=GO) |
| `BI` | Bishop | 角行 | 2 | `FL* FR* BL* BR*` | Gold general (=GO) |
| `IE` | Fierce eagle | 猛鷲 | 2 | `F1 L2 R2 FL1 FR1 BL2 BR2` | Gold general (=GO) |
| `WE` | White elephant | 白象 | 2 | `F2 B2 L2 R2 FL2 FR2 BL* BR*` | Gold general (=GO) |
| `FN` | Free demon | 奔鬼 | 2 | `F5 B5 L* R* FL* FR*` | Gold general (=GO) |
| `SI` | Silver general | 銀将 | 2 | `F1 FL1 FR1 BL1 BR1` | Free silver |
| `LE` | Left general | 左将 | 1 | `F1 B1 R1 FL1 FR1 BL1 BR1` | Gold general (=GO) |
| `CP` | Crown prince | 太子 | 1 | `F1 B1 L1 R1 FL1 FR1 BL1 BR1` | — |
| `RI` | Right general | 右将 | 1 | `F1 B1 L1 FL1 FR1 BL1 BR1` | Gold general (=GO) |

**Rank w: 15 kinds**

| Code | Name | Kanji | Count | Move | Promotes to |
| --- | --- | --- | --- | --- | --- |
| `UC` | Running chariot | 走車 | 2 | `F* B* L* R* BL1 BR1` | Gold general (=GO) |
| `WH` | White horse | 白駒 | 2 | `F* B* FL* FR*` | Gold general (=GO) |
| `RL` | Ram's-head soldier | 羊兵 | 2 | `FL* FR*` | Gold general (=GO) |
| `VO` | Violent ox | 猛牛 | 2 | `F2 B2 L2 R2` | Gold general (=GO) |
| `CS` | Cat sword | 猫刄 | 2 | `FL1 FR1 BL1 BR1` | Free cat |
| `BB` | Blind bear | 盲熊 | 2 | `B* FL1 FR1 BL1 BR1` | Free bear |
| `SR` | Silver rabbit | 銀兎 | 2 | `FL2 FR2 BL* BR*` | Gold general (=GO) |
| `GL` | Gold stag | 金鹿 | 2 | `FL* FR* BL2 BR2` | Gold general (=GO) |
| `BM` | Blind monkey | 盲猿 | 2 | `L1 R1 FL1 FR1 BL1 BR1` | Mountain witch |
| `BT` | Blind tiger | 盲虎 | 2 | `B1 L1 R1 FL1 FR1 BL1 BR1` | Free tiger |
| `BD` | Buddhist devil | 羅刹 | 1 | `B1 L1 R1 FL3 FR3` | Gold general (=GO) |
| `WR` | Wrestler | 力士 | 1 | `L1 R1 FL3 FR3 BL3 BR3` | Gold general (=GO) |
| `NK` | Neighboring king | 近王 | 1 | `F1 B1 L1 R1 FL1 FR1 BL1 BR1` | Front standard (=FT) |
| `GU` | Guardian of the Gods | 金剛 | 1 | `F3 B3 L3 R3 FL1 FR1` | Gold general (=GO) |
| `SD` | She-devil | 夜叉 | 1 | `F5 B5 L5 R5 FL2 FR2 BL2 BR2` | Gold general (=GO) |

**Rank v: 18 kinds**

| Code | Name | Kanji | Count | Move | Promotes to |
| --- | --- | --- | --- | --- | --- |
| `SO` | Soldier | 兵士 | 2 | `F* B* L* R* BL* BR*` | Gold general (=GO) |
| `WB` | Water buffalo | 水牛 | 2 | `F2 B2 L* R* FL* FR* BL* BR*` | Free dream-eater (=FU) |
| `FL` | Ferocious leopard | 猛豹 | 2 | `F1 B1 FL1 FR1 BL1 BR1` | Free leopard |
| `WU` | Western barbarian | 西戎 | 1 | `F1 B1 L2 R2 FL1 FR1` | Lion dog (=LD) |
| `EB` | Eastern barbarian | 東夷 | 1 | `F2 B2 R1` | Lion (=LI) |
| `CC` | Chinese cock | 淮鶏 | 2 | `B1 L1 R1 FL1 FR1` | Wizard stork |
| `HF` | Horned falcon | 角鷹 | 2 | `B* L* R* FL* FR* BL* BR* ; F&2` | Gold general (=GO) |
| `OM` | Old monkey | 古猿 | 2 | `B1 FL1 FR1 BL1 BR1` | Mountain witch |
| `OK` | Old kite | 古鵄 | 1 | `F2 B2 L2 R2 FL1 FR1` | Tengu (=TE) |
| `PE` | Peacock | 孔雀 | 2 | `BL2 BR2 ; FL^ FR^` | Gold general (=GO) |
| `GD` | Great dragon | 大龍 | 1 | `F2 B2 L* R* BL3 BR3 ; L!2 L!3 R!2 R!3` | Gold general (=GO) |
| `KR` | Kirin | 麒麟 | 1 | `FL1 FR1 BL1 BR1 ; F!2 B!2 L!2 R!2` | Great dragon |
| `LI` | Lion | 獅子 | 1 | `lion` | Furious fiend |
| `PH` | Phoenix | 鳳凰 | 1 | `F1 B1 L1 R1 ; FL!2 FR!2 BL!2 BR!2` | Gold bird (=GW) |
| `GW` | Gold bird | 金翅 | 1 | `F* B* L2 R2 FL3 FR3 BL3 BR3` | Gold general (=GO) |
| `RU` | Rushing bird | 行鳥 | 1 | `F* L* R* FL* FR* BL* BR*` | Free demon (=FN) |
| `SB` | Southern barbarian | 南蛮 | 1 | `L1 R1 FL1 FR1 BL2 BR2` | White elephant (=WE) |
| `NB` | Northern barbarian | 北狄 | 1 | `L1 R1 FL2 FR2 BL1 BR1` | Fragrant elephant |

**Rank u: 16 kinds**

| Code | Name | Kanji | Count | Move | Promotes to |
| --- | --- | --- | --- | --- | --- |
| `LC` | Left chariot | 左車 | 1 | `F* B1 FL* BR*` | Gold general (=GO) |
| `BL` | Blue dragon | 青龍 | 1 | `F2 B2 L* R* FL1 FR*` | Gold general (=GO) |
| `WO` | Wood general | 木将 | 2 | `FL2 FR2` | Gold general (=GO) |
| `EA` | Earth general | 土将 | 2 | `F1 B1` | Free earth |
| `ST` | Stone general | 石将 | 2 | `FL1 FR1` | Free stone |
| `TI` | Tile general | 瓦将 | 2 | `B1 FL1 FR1` | Free tile |
| `IR` | Iron general | 鉄将 | 2 | `F1 FL1 FR1` | Free iron |
| `CO` | Copper general | 銅将 | 2 | `F1 B1 FL1 FR1` | Free copper |
| `OR` | Old rat | 老鼠 | 2 | `B2 FL2 FR2` | Bat |
| `CL` | Coiled serpent | 蟠蛇 | 2 | `F1 B1 BL1 BR1` | Free serpent |
| `RD` | Reclining dragon | 臥龍 | 2 | `F1 B1 L1 R1 BL1 BR1` | Free dragon |
| `CA` | Capricorn | 摩羯 | 1 | `FL^ FR^ BL^ BR^` | Gold general (=GO) |
| `DE` | Drunk elephant | 酔象 | 1 | `F1 L1 R1 FL1 FR1 BL1 BR1` | Crown prince (=CP) |
| `HM` | Hook mover | 鉤行 | 1 | `F^ B^ L^ R^` | Gold general (=GO) |
| `VR` | Vermillion sparrow | 朱雀 | 1 | `F1 B* FL* FR* BL2 BR2` | Gold general (=GO) |
| `RH` | Right chariot | 右車 | 1 | `F* B1 FR* BL*` | Gold general (=GO) |

**Rank t: 13 kinds**

| Code | Name | Kanji | Count | Move | Promotes to |
| --- | --- | --- | --- | --- | --- |
| `HD` | Howling dog | 𠵇犬 | 2 | `F* B1` | Gold general (=GO) |
| `FH` | Flying horse | 馬麟 | 2 | `F1 B1 L1 R1 FL2 FR2` | Free king (=FK) |
| `EN` | Enchanted badger | 変狸 | 2 | `F2 L2 R2` | Wooden dove (=WD) |
| `DN` | Donkey | 驢馬 | 2 | `F1 B1 L1 R1 ; F!2 B!2` | Gold general (=GO) |
| `FO` | Flying ox | 飛牛 | 2 | `F* B* FL* FR* BL* BR*` | Gold general (=GO) |
| `SM` | Side mover | 横行 | 2 | `F1 B1 L* R*` | Gold general (=GO) |
| `VM` | Vertical mover | 竪行 | 2 | `F* B* L1 R1` | Gold general (=GO) |
| `IB` | Fierce bear | 猛熊 | 2 | `L1 R1 FL2 FR2` | Gold general (=GO) |
| `FT` | Front standard | 前旗 | 2 | `F* B2 L2 R2 FL* FR* BL2 BR2` | Gold general (=GO) |
| `PS` | Prancing stag | 踊鹿 | 2 | `F1 L2 R2 FL1 FR1 BL1 BR1` | Square mover |
| `AB` | Angry boar | 嗔猪 | 2 | `F1 B1 L1 R1` | Free boar |
| `EW` | Evil wolf | 悪狼 | 2 | `F1 L1 R1 FL1 FR1` | Free wolf |
| `LD` | Lion dog | 狛犬 | 1 | `F&3 B&3 L&3 R&3 FL&3 FR&3 BL&3 BR&3` | Great elephant |

**Rank s: 1 kind**

| Code | Name | Kanji | Count | Move | Promotes to |
| --- | --- | --- | --- | --- | --- |
| `PA` | Pawn | 歩兵 | 25 | `F1` | Gold general (=GO) |

**Rank r: 1 kind**

| Code | Name | Kanji | Count | Move | Promotes to |
| --- | --- | --- | --- | --- | --- |
| `GB` | Go-between | 仲人 | 2 | `F1 B1` | Free goer |

### 3.2 Promoted forms (26 rows)

These forms appear only by promotion or conversion. "Written as" gives the SFEN notation: `+` followed by the code of the piece before promotion.

| Name | Kanji | Written as | Move |
| --- | --- | --- | --- |
| Free gold | 奔金 | `+GO` | `F* B* L* R* FL* FR*` |
| Teaching king | 教王 | `+DV` | `F* B* L* R* FL* FR* BL* BR* ; F&3 B&3 L&3 R&3 FL&3 FR&3 BL&3 BR&3` |
| Buddhist spirit | 法性 | `+DS` | `F* B* L* R* FL* FR* BL* BR* ; lion` |
| Free silver | 奔銀 | `+SI` | `F* FL* FR* BL* BR*` |
| Free cat | 奔猫 | `+CS` | `FL* FR* BL* BR*` |
| Free bear | 奔熊 | `+BB` | `L* R* BL* BR* ; FL~ FR~` |
| Mountain witch | 山母 | `+BM` `+OM` | `F1 B* FL* FR* BL* BR*` |
| Free tiger | 奔虎 | `+BT` | `B* L* R* FL* FR* BL* BR*` |
| Free leopard | 奔豹 | `+FL` | `F* B* FL* FR* BL* BR*` |
| Wizard stork | 仙鶴 | `+CC` | `F* B1 FL* FR* BL* BR*` |
| Great dragon (promoted form) | 大龍 | `+KR` | `F2 B2 L* R* FL3 FR3 BL3 BR3` |
| Furious fiend | 奮迅 | `+LI` | `lion ; F&3 B&3 L&3 R&3 FL&3 FR&3 BL&3 BR&3` |
| Fragrant elephant | 香象 | `+NB` | `F2 B2 L2 R2 FL* FR* BL2 BR2` |
| Free earth | 奔土 | `+EA` | `F* B*` |
| Free stone | 奔石 | `+ST` | `FL* FR*` |
| Free tile | 奔瓦 | `+TI` | `B* FL* FR*` |
| Free iron | 奔鉄 | `+IR` | `F* FL* FR*` |
| Free copper | 奔銅 | `+CO` | `F* B* FL* FR*` |
| Bat | 蝙蝠 | `+OR` | `F* BL* BR*` |
| Free serpent | 奔蛇 | `+CL` | `F* B* BL* BR*` |
| Free dragon | 奔龍 | `+RD` | `F* B* L* R* BL* BR*` |
| Square mover | 方行 | `+PS` | `F* B* L* R* FL1 FR1` |
| Free boar | 奔猪 | `+AB` | `L* R* FL* FR* BL* BR*` |
| Free wolf | 奔狼 | `+EW` | `F* L* R* FL* FR*` |
| Great elephant | 大象 | `+LD` | `F* B* L* R* FL2 FR2 BL* BR*` |
| Free goer | 奔人 | `+GB` | `F* B*` |

The Great dragon promoted from a Kirin (`+KR`) does not move as the initial Great dragon `GD` does: it moves 3 squares in all four diagonal directions and has no leap. Shogitter and the Japanese Wikipedia article for the Kirin both give this form.

A Teaching king or a Buddhist spirit can also arise by conversion (section 5.6). It is then written `+DV` or `+DS` whatever piece it was before.

## 4. Promotion

A piece promotes when it captures. There is no promotion zone, and a move that does not capture never promotes.

- **Compulsory**: A piece that has a promoted form promotes on the move in which it captures an enemy piece. The player cannot decline.
- **When the piece promotes**: After the move is finished. A piece that lands several times in one move (5.1, 5.2) moves as its unpromoted self for the whole move and promotes at the end if it captured at least one piece at any landing.
- **One promotion only**: A promoted piece never reverts and never promotes again. It can still convert (5.6), and a converted piece can convert again.
- **Pieces that cannot promote (5 kinds)**: Dragon horse `DH`, Dragon king `DK`, Free king `FK`, Emperor `EM`, Crown prince `CP`.
- **Promotion to Gold general**: 49 kinds promote to Gold general. Many of them become weaker by promoting, and because promotion is compulsory a capture with such a piece has a cost.
- **Royals**: The Drunk elephant `DE` promotes to Crown prince (`+DE`), which is a royal (section 6).
- **Conversion takes precedence**: A piece that captures a Deva, a Teaching king, a Dark spirit or a Buddhist spirit converts instead of promoting (section 5.6).
- **Pieces that can no longer move**: A Pawn, Lance, Knight or similar piece that reaches a square from which it has no move stays there. It is not promoted and it is not removed. It can still be captured.

All sources agree that promotion is by capture, and Shogitter and Japanese Wikipedia state that it is compulsory. The Ludii file adds a 7-rank promotion zone that no other source has; it is not used.

### Option: the English Wikipedia promotion table

Under this option only the 36 kinds below promote, and all other kinds never promote. The rule itself is unchanged: promotion is by capture and compulsory. The promoted piece moves as the piece of that name in this specification; the Great dragon from a Kirin uses the `+KR` form of 3.2.

| Piece | Promotes to |
| --- | --- |
| `FD` Flying dragon | Gold general |
| `RO` Rook | Gold general |
| `DV` Deva | Teaching king |
| `DS` Dark spirit | Buddhist spirit |
| `SG` Side dragon | Gold general |
| `KN` Knight | Gold general |
| `PN` Poisonous serpent | Hook mover |
| `BI` Bishop | Gold general |
| `BM` Blind monkey | Mountain witch |
| `BD` Buddhist devil | Gold general |
| `WR` Wrestler | Gold general |
| `NK` Neighboring king | Front standard |
| `GU` Guardian of the Gods | Gold general |
| `SD` She-devil | Gold general |
| `WB` Water buffalo | Free dream-eater |
| `WU` Western barbarian | Lion dog |
| `EB` Eastern barbarian | Lion |
| `CC` Chinese cock | Wizard stork |
| `OK` Old kite | Tengu |
| `KR` Kirin | Great dragon |
| `LI` Lion | Furious fiend |
| `PH` Phoenix | Gold bird |
| `RU` Rushing bird | Free demon |
| `SB` Southern barbarian | White elephant |
| `NB` Northern barbarian | Fragrant elephant |
| `OR` Old rat | Wizard stork |
| `CA` Capricorn | Gold general |
| `DE` Drunk elephant | Crown prince |
| `HM` Hook mover | Gold general |
| `FH` Flying horse | Free king |
| `EN` Enchanted badger | Wooden dove |
| `DN` Donkey | Gold general |
| `SM` Side mover | Gold general |
| `VM` Vertical mover | Gold general |
| `PS` Prancing stag | Square mover |
| `LD` Lion dog | Great elephant |

The default table and this option give the same result for these 36 kinds except the Old rat, which becomes a Bat by default and a Wizard stork under the option.

Under the option:

- A `+` on any of the 57 kinds that do not promote there is an error for a reader. Only 36 kinds have a `+XX` notation; `+DV` and `+DS` are among them.
- Of the 26 promoted forms of 3.2, 17 never occur: only the Teaching king, Buddhist spirit, Fragrant elephant, Furious fiend, Great dragon (`+KR`), Great elephant, Mountain witch, Square mover and Wizard stork remain. The Free bear is not among them, so no piece has the flying slide (5.4) under the option.
- Conversion (5.6) applies to every piece exactly as under the default table. A Pawn that captures a Deva becomes `+DV`, and its move is written with `+`.
- The royals are the same three notations: `EM`, `CP` and `+DE`.
- `+OR` is the only notation whose meaning depends on the table: a Bat by default, a Wizard stork under the option.
- The table in force is a setting of the engine. It is not recorded in the SFEN, so a position file must be read with the table it was written under.

## 5. Special pieces

### 5.1 Lion move (`lion`)

Three pieces have it: the Lion `LI` (including `+EB`, the Lion promoted from an Eastern barbarian), the Furious fiend `+LI` and the Buddhist spirit `+DS`. It is the same move as the Lion's in Chu shogi.

- Within one move the piece may take up to two steps, each to one of the 8 adjacent squares. The direction may change between the steps.
- It can capture an enemy piece on the first step and another on the second.
- The second step may return to the starting square. If the first step captured, this is igui (capture without moving). If it did not, the move is a pass in place.
- It can also leap directly to any of the 16 squares two squares away, over any piece in between.
- The Buddhist spirit adds slides in all 8 directions. The Furious fiend adds the Lion dog's move (5.2).

The special lion rules of Chu shogi are not adopted (section 6).

### 5.2 Line multi-step move (`&2` and `&3`)

A piece with `X&3` moves along the single line X and may land up to three times in one move, on squares at distance 1, 2 or 3 from its starting square. The allowed landing sequences are listed below. Each digit is the distance of a landing from the starting square, and 0 is the starting square itself.

| Symbol | Landing sequences |
| --- | --- |
| `X&2` | `1`, `1 0`, `1 2`, `2` |
| `X&3` | `1`, `1 0`, `1 2`, `1 2 1`, `1 2 3`, `1 3`, `2`, `2 1`, `2 3`, `3` |

- A landing square must be empty or hold an enemy piece, which is captured. A move can therefore capture up to two pieces (`&2`) or three pieces (`&3`).
- A square passed between two landings without landing on it is jumped: `2` jumps the first square, `3` jumps the first and second, `1 3` jumps the second. Any piece may be jumped, friend or enemy, and it is not captured.
- `1 0` returns to the starting square: igui if the first landing captured, a pass if it did not. The starting square is always available for the return, because the moving piece has left it.
- All landings of one move are on the same line. The piece cannot change direction except to go back along the line.
- Every prefix of a sequence in the table is also in the table, so a move may stop after any landing.

| Piece | Lines |
| --- | --- |
| Lion dog `LD` (including `+WU`) | `&3` in all 8 directions |
| Teaching king `+DV` | `&3` in all 8 directions, and slides in all 8 directions |
| Furious fiend `+LI` | `&3` in all 8 directions, and the lion move |
| Horned falcon `HF` | `&2` forward, and slides in the other 7 directions |
| Soaring eagle `SE` | `&2` diagonally forward (FL and FR), and slides in the other 6 directions |

The sequences are those of Shogitter's definitions. The Japanese Wikipedia article for the Lion dog lists the same moves except `1 3` and `2 1`, and it allows a jump only over a friendly piece. The three Edo-period books say only that the Lion dog "moves up to 3 squares in every direction" (section 8.3).

### 5.3 Hook move (`^`)

The Hook mover `HM` (including `+PN`) has it orthogonally, the Tengu `TE` (including `+OK`) and the Capricorn `CA` diagonally, and the Peacock `PE` diagonally forward.

- The piece slides any number of squares in the marked direction. On an empty square along the way it may turn 90 degrees once, to either side, and slide any number of squares more. It need not turn.
- It cannot jump over pieces. It stops where it captures. It captures at most one piece per move.
- The Peacock can start only in the two diagonally forward directions, but after turning it can also travel diagonally backward. Its `BL2 BR2` is a separate ordinary move.
- The Tengu also steps one square orthogonally, which lets it leave its own diagonals.

### 5.4 Flying slide (`~`)

Only the Free bear `+BB` has it, diagonally forward.

- The piece moves any number of squares in that direction, jumping over any number of pieces in between.
- It can land on an empty square or on an enemy piece, which it captures. Pieces jumped over are not captured. Friendly and enemy pieces can both be jumped.

This is Shogitter's definition. SZ and SSZ say that the Free bear can pass over a piece to the 2nd square diagonally forward, and SRZ has no jump (section 8.3).

### 5.5 Emperor (`emperor`)

The Emperor `EM` can move to any square of the board in one move. Pieces between its start square and its destination play no part.

1. **Empty squares**: The Emperor may move to any empty square. There is no condition. It may move to a square where it can be captured.
2. **Capture**: The Emperor may capture an enemy piece on any square, provided the Emperor could not be recaptured there by an enemy piece other than the enemy Emperor.
3. **The test is made on the position after the capture**: Remove the Emperor from its start square, remove the captured piece, and place the Emperor on the destination. The capture is legal if and only if, in that position, no enemy piece other than the enemy Emperor has a move that captures the piece on the destination square. The test applies also when the captured piece is the enemy's last royal, although the game would end with the capture.
4. **What counts as such a move**: Any move allowed by sections 3 and 5 that lands on the destination square at any landing. Repetition and the move limit are ignored in the test. (A later landing never adds anything: every other square that a lion move or a line multi-step move reaches at a later landing, it also reaches as its only landing. The one exception is the piece's own start square, and the Emperor is never there.)
5. **The enemy Emperor is ignored in the test**: An Emperor may capture a piece that only the enemy Emperor protects. It may capture the enemy Emperor itself when the test of rule 3 is passed.
6. The Emperor cannot capture a friendly piece. It does not promote and does not convert (5.6).
7. The Emperor's own square is not a destination: the Emperor cannot pass.

The test never refers to the Emperor's own rule, because the enemy Emperor is excluded, so it is well defined. In a game from the initial position the board always has an empty square (at most 354 pieces on 625 squares), so a side with an Emperor always has a legal move. A game set up from an SFEN with a full board is the one exception: there a side with an Emperor can be without a legal move, and it loses by the rule of section 6.

Because the start square is empty in the tested position, a line through the start square counts. Example: Sente's Emperor on `1e`, a Gote Pawn on `1c` and a Gote Rook on `1g`. The Emperor cannot capture the Pawn, because after the capture the Rook attacks `1c` along the file. With the Rook on `2g` instead, the capture is legal.

Shogitter makes the test on the position before the move, with the Emperor still on its start square, so it allows the first capture of the example. This is the only difference from Shogitter's Emperor rule (section 8.2). The test after the move is the stricter one: every capture it allows, the test before the move allows too (proved in the Lean check).

### 5.6 Deva, Dark spirit, Teaching king and Buddhist spirit

- A piece that captures an enemy Deva `DV` or Teaching king `+DV` becomes a Teaching king, written `+DV`.
- A piece that captures an enemy Dark spirit `DS` or Buddhist spirit `+DS` becomes a Buddhist spirit, written `+DS`.
- This holds for every capturing piece, promoted or not, including the kinds that cannot promote, with the exceptions below. Conversion replaces promotion on that move. The converted piece keeps no record of what it was.
- **Exceptions**: The royals (Emperor `EM`, Crown prince `CP` and `+DE`) do not convert and stay as they are. The Drunk elephant `DE` does not convert either: it promotes to Crown prince as on any capture.
- The piece converts after the move is finished, like a promotion.
- If one move captures more than one of these four pieces, the one captured last decides. The order of capture is the order of the landings, and a piece is captured at the first landing on its square. The landing sequences `1 2 1` and `2 1` of 5.2 can therefore give different results. This happens exactly when one of the two squares holds a Deva or a Teaching king, the other a Dark spirit or a Buddhist spirit, and the moving piece is not a royal or a Drunk elephant. In no other case does the order of capture matter.
- The first two bullets apply to the Deva and the Dark spirit as capturing pieces too. A Deva that captures a Dark spirit or a Buddhist spirit becomes a Buddhist spirit, and a Dark spirit that captures a Deva or a Teaching king becomes a Teaching king.
- A Deva that captures a piece other than these four promotes to Teaching king, and a Dark spirit to Buddhist spirit, by the ordinary rule of section 4.
- A Teaching king that captures a Deva or a Teaching king stays a Teaching king, and a Buddhist spirit that captures a Dark spirit or a Buddhist spirit stays a Buddhist spirit. The kind does not change, and the move is written without `+` (7.5).

### 5.7 Handed pieces

These initial kinds have a move that is not left-right symmetric: Deva `DV`, Dark spirit `DS`, White tiger `WT`, Left general `LE`, Right general `RI`, Eastern barbarian `EB`, Left chariot `LC`, Blue dragon `BL`, Right chariot `RH`. Promoted forms that are not symmetric: none. Gote's pieces are rotated by 180 degrees, not mirrored, so a Left general moves the same way relative to its owner for both sides.

## 6. Winning, illegal moves and repetition

The side that captures all of the opponent's royals wins.

### Winning and losing

- **Royals**: Three pieces are royals: the Emperor `EM`, the Crown prince `CP` and the Crown prince promoted from a Drunk elephant `+DE`. Each side starts with two royals and can have at most three.
- **End of the game**: The side that has lost all its royals loses. The game ends the moment the last royal is captured, and the rest of a multi-landing move is not played. The move is recorded with the landings actually made, and a string that goes on after that capture is not a valid move. The piece that made the capture promotes or converts as after any other move.
- **Check**: A player may leave a check unanswered and may move a royal to a square where it can be captured. Checkmate is not an end condition in the rules.
- **No legal move**: The side to move loses. Such a position can arise in a game from the initial position, but only for a side without an Emperor (5.5).
- **Passing**: There is no separate pass move. A lion move or a line multi-step move that returns to its starting square without capturing has the effect of a pass.
- **Move limit**: A game that reaches the move limit is a draw. The limit counts plies, that is moves by either side in total, from the start of the game. A game set up from an SFEN starts there: the move number of the SFEN plays no part. The limit is 10,000 plies. It was set from random-play experiments (section 9.7).
- **Order of the end conditions**: A side without royals has lost. Otherwise the repetition rule is applied. Otherwise a side to move without a legal move loses. Otherwise, if the move limit has been reached, the game is a draw. A game that ends by another rule on the move that reaches the limit ends by that rule.

All sources agree that the game is won by capturing the Emperor and the Crown prince.

### Repetition

When the same position (the pieces on the board and the side to move) occurs for the fourth time, the game is a draw. However, if every move made by one side between the first and the fourth occurrence of that position gave check, the side giving check loses. If both sides gave check with every move, the game is a draw. A move gives check if the opponent is in check after it. The starting position of the game counts as an occurrence. "Between the first and the fourth occurrence" means every move after the first occurrence, up to and including the move that produces the fourth.

Positions are compared exactly, by the SFEN board field and the side to move, and not by a hash alone. Promoted pieces of different origin, such as a Gold general `GO` and a promoted Pawn `+PA`, make the positions different.

A side is in check when the opponent could capture all of that side's royals with its next single move. With one royal, this is the state in which that royal can be captured. With two or more royals, it is check only if all of them can be captured in one move. Only pieces with the lion move or a line multi-step move can capture more than one piece in a move.

A capture by the Emperor counts when rule 5.5 allows it. A side whose only royal the opponent's Emperor may capture under 5.5 is in check. While that lasts, every move of the opponent gives check, whatever piece it moves. Check is determined anew in every position: a move of either side can give the royal a protector or take one away. Both sides can be in check at once.

This is the rule of the Taikyoku shogi project. No source gives a repetition rule for Tai shogi.

### Illegal moves

- **Two Pawns on one file**: Not included as a rule. There are no pieces in hand and a Pawn moves only along its file, so two Pawns of one side never stand on the same file.
- **The special lion rules of Chu shogi**: Not adopted. A Lion may capture a Lion in any situation. Tai shogi has many pieces stronger than the Lion, and no source other than Shogitter's implementation applies these rules to it.

## 7. SFEN

The format of `jh85/daishogi` and `jh85/taikyokushogi2` (two-letter codes, four fields) is used on the 25×25 board.

### 7.1 Format

```text
<board> <side to move> <lion-capture square> <move number>
```

- **Board**: The 25 ranks from a to y, separated by `/`. Each rank is written from file 25 to file 1. A run of empty squares is a decimal number from 1 to 25, and each rank adds up to exactly 25 squares. Digits that follow each other are one number.
- **Squares**: File then rank, as in `13y`. Digits and letters alternate, so squares are delimited unambiguously inside a move string.
- **Pieces**: Always two letters. Upper case for Sente, lower case for Gote. A promoted piece is `+` followed by the code it had before promotion.
- **Side to move**: `b` is Sente and `w` is Gote.
- **Third field**: Always `-`, because the special lion rules are not used.
- **Move number**: For information only.
- The fields are separated by single spaces. A reader requires exactly four fields and ignores the content of the third field and of the move number.

### 7.2 Codes

The tables in section 3 are authoritative. 91 of the 93 codes are the codes of the same pieces in `jh85/taikyokushogi2`, which in turn shares codes with the Dai shogi, Tenjiku shogi and Maka dai shogi repositories. Two codes are new:

- `EM` Emperor. Maka dai shogi writes its Emperor `+KI`, a promoted King. In Tai shogi the Emperor is an initial piece and there is no King.
- `HD` Howling dog. Taikyoku shogi has a left and a right Howling dog with the codes `HL` and `HR`. Tai shogi has one kind, two per side.

English names are those of `jh85/taikyokushogi2`, and those of `jh85/makadaishogi` for the pieces that Taikyoku shogi lacks. The Teaching king (教王) also takes its Maka dai shogi name, because it is the same piece there; the piece that Taikyoku shogi calls King of teachings moves differently. The same code can have a different move and promotion in each variant: the move and promotion tables of this document apply to Tai shogi only.

### 7.3 Notation of promoted pieces

- A promoted piece has a separate notation for each origin. A Gold general promoted from a Pawn is `+PA` and one promoted from a Rook is `+RO`. The move is the same.
- A Teaching king is always `+DV` and a Buddhist spirit is always `+DS`, whether it arose by promotion or by conversion.
- `+DE` is the Crown prince promoted from a Drunk elephant. It is a royal, as `CP` is.
- A `+` on any of the 5 kinds that cannot promote (section 4) is an error. Under the English Wikipedia option it is 57 kinds (section 4).
- A position in which either side has no royal is an error (see 7.5 for the final position of a finished game).
- A run of empty squares written with a leading zero is an error.
- Other positions that cannot arise in play are accepted by the reader. A separate validator may reject them.

### 7.4 Initial position

```text
lawtwlfdtewdrodhdkfkgodsemdvgofkdkdhrowdtefdwltsla/rcsgseknpnfubiiewefnsiricplesifnweiebifupnknsesgrc/ucwhrlvocsbbsrglbmbtsdgunkwrbdbtbmglsrbbcsvorlwhuc/sowbflnbsbcchfomrupegwphlikrgdpeokomhfccebwuflwbso/rhvrwoeasttiircoorclrdhmdecardclorcoirtisteawobllc/hdfhendnfosmvmibftpsabewldewabpsftibvmsmfodnenfhhd/papapapapapapapapapapapapapapapapapapapapapapapapa/7gb9gb7/25/25/25/25/25/25/25/25/25/7GB9GB7/PAPAPAPAPAPAPAPAPAPAPAPAPAPAPAPAPAPAPAPAPAPAPAPAPA/HDFHENDNFOSMVMIBFTPSABEWLDEWABPSFTIBVMSMFODNENFHHD/LCBLWOEASTTIIRCOORCLRDCADEHMRDCLORCOIRTISTEAWOVRRH/SOWBFLWUEBCCHFOMOKPEGDKRLIPHGWPERUOMHFCCSBNBFLWBSO/UCWHRLVOCSBBSRGLBMBTBDWRNKGUSDBTBMGLSRBBCSVORLWHUC/RCSGSEKNPNFUBIIEWEFNSILECPRISIFNWEIEBIFUPNKNSESGRC/LATSWLFDTEWDRODHDKFKGODVEMDSGOFKDKDHROWDTEFDWLWTLA b - 1
```

A script confirmed that Gote's ranks are Sente's ranks rotated by 180 degrees, that every rank has 25 squares, and that each side has 177 pieces.

### 7.5 Move notation

| Form | Meaning | Example |
| --- | --- | --- |
| `<from><to>` | Ordinary moves and captures. The hook move, the flying slide and the Emperor's move also use this form | `13s13r` |
| `<from><landing squares…>` | The lion move and the line multi-step move. The squares landed on are listed in order. When the piece returns to its starting square, that square is written last | `13t13s13t` |
| Trailing `+` | The moving piece changes kind at the end of the move, by promotion or by conversion | `13j13i+` |

The examples only show the form. Promotion and conversion are compulsory, so the `+` is determined by the rest of the move: a generator writes it exactly when the piece after the move is not the piece before it, and a reader rejects a string whose `+` does not match. A capture that leaves the piece as it was has no `+`: a Teaching king that captures a Deva, for example, or a Dragon king that captures a Pawn. A piece that cannot promote still converts unless it is a royal (5.6), and that move has a `+` when the piece changes: a Dragon horse that captures a Dark spirit becomes a Buddhist spirit. A hook move does not record its corner, because different paths to the same square give the same result.

Different landing sequences can give the same result. Two moves are the same move when they lead to the same position (the board and the side to move). A move generator lists each move once, written with its canonical string: the fewest landings, and among those the string that comes first in ASCII order. A reader accepts every valid string for the move. Move counts (perft) count moves in this sense.

The following conventions are taken over from the Taikyoku shogi project, where the Lean check found them missing (its decisions G6 to G8).

- **Same move, whichever piece**: The moving piece plays no part in whether two moves are the same. A position has at most one pass among its legal moves, however many pieces can pass. Two pieces that capture the same pieces and both end on their own start squares, unchanged in kind, also make one move.
- **ASCII order**: Strings are compared byte by byte as written, so `10r10q10r` comes before `9r9q9r`.
- **Perft**: perft(p, 0) = 1. For d ≥ 1, perft(p, d) is 0 if either side has no royal, and otherwise the sum of perft over the positions after each legal move. A position without a legal move counts 0. Repetition and the move limit are ignored.
- **Final position**: The rule of 7.3 that a position needs a royal on each side is a rule for readers. The position after the capture of the last royal is outside it; a game record may show it, and a reader may refuse it.

Perft of the initial position is 304, 92,675 and 28,481,873 at depths 1 to 3, under both promotion tables. The Lean model and an independent Python implementation agree on these counts below every first move.

Depth 4 is the first depth at which the two promotion tables differ: the C++ engine gives 8,756,798,986 under the default table and 8,756,794,560 under the English Wikipedia option. The difference of 4,426 lies below 25 first moves, all of them moves of the Emperor. Below each of them it follows one second move, the capture of the Emperor by the Pawn or Go-between in front of it. The Lean model has confirmed the counts of depth 4 below every one of the 304 first moves, under each table. Depth 4 rests on the Lean model and the engine; the Python implementation confirms depths 1 to 3 only.

## 8. Decisions and differences between sources

### 8.1 Decisions (2026-12-27)

| Item | Decision |
| --- | --- |
| Board, pieces, setup | 25×25, 177 pieces and 93 kinds per side, Shogitter's setup |
| Promotion | By capture and compulsory. Shogitter's table by default, English Wikipedia's table as an option |
| Piece moves | Shogitter's definitions, with the six changes of 8.2 |
| Free bear and Great elephant | Shogitter's definitions. To be reviewed at the Lean stage |
| Lion rules of Chu shogi | Not adopted |
| Emperor | Any empty square. A capture only if the Emperor cannot be recaptured by an enemy piece other than the enemy Emperor, judged after the move |
| Deva and Dark spirit | The capturing piece converts (5.6) |
| Winning | Capture all royals (Emperor and Crown prince) |
| Repetition | Fourth occurrence of a position, compared exactly |
| Move limit | 10,000 plies, set from random-play experiments (decided 2026-12-28, section 9.7) |
| Crown prince | Does not promote |

### 8.2 Differences from Shogitter

An implementation that is compared with Shogitter's engine move by move (perft) needs a compatibility switch for each of these points.

**Piece moves.** Five initial kinds and one promoted form move differently.

| Piece | This specification | Shogitter |
| --- | --- | --- |
| `TS` Turtle-snake | `F* B1 FL* FR* BL2 BR2` | `F1 B1 L1 R1 FL1 FR* BL* BR1` |
| `PN` Poisonous serpent | `L1 R1 ; F!2 BL!2 BR!2` | `F2 B1 L2 R2 FL1 FR1` |
| `NK` Neighboring king | `F1 B1 L1 R1 FL1 FR1 BL1 BR1` | `F1 L1 R1 FL1 FR1 BL1 BR1` |
| `GU` Guardian of the Gods | `F3 B3 L3 R3 FL1 FR1` | `F3 B3 L3 R3 FL1 FR1 BL1 BR1` |
| `VR` Vermillion sparrow | `F1 B* FL* FR* BL2 BR2` | `F1 B1 L1 R1 FR* BL* BR1` |
| `+LI` Furious fiend | `lion ; F&3 B&3 L&3 R&3 FL&3 FR&3 BL&3 BR&3` | `lion ; F3 B3 L3 R3 FL3 FR3 BL3 BR3` |

- Neighboring king: Japanese Wikipedia's Tai shogi section and English Wikipedia both give all 8 directions. Shogitter uses the move that Japanese Wikipedia gives for Taikyoku shogi.
- Poisonous serpent, Guardian of the Gods, Vermillion sparrow, Turtle-snake: SZ and SSZ (as reported in the Japanese Wikipedia footnotes) and English Wikipedia agree on the moves adopted here. Shogitter follows the main text of Japanese Wikipedia.
- Furious fiend: SZ and SSZ describe it as the Lion combined with the move of the "white dog" (白犬). No piece has that name, and it is taken to be the Lion dog (狛犬). Shogitter and Japanese Wikipedia give it a plain slide of up to 3 squares instead of the Lion dog's move, although both give the Teaching king (Free king combined with Lion dog) the Lion dog's full move. The Lion dog's full move was adopted for consistency.

**Emperor.** The protection of a captured piece is judged after the move here and before the move in Shogitter (5.5). This was confirmed by running the engine.

**Lion rules.** Shogitter applies the lion-capture rules of Chu shogi to the Lion. They are not used here.

**Check in the repetition rule.** With two or more royals, check here means that all of them can be captured in one move. Shogitter counts it as check when any one royal can be captured.

**No legal move.** Here the side to move loses. Shogitter gives the loss only when that side is not in check; when it is in check, the engine reports the game as going on with no move to play.

**Promotion on the last move of a game.** Here a piece that captures the last royal promotes or converts as after any move. Shogitter does not promote it when the capture is at a landing from which the move could have gone on: a Lion that takes the last royal with its first step stays a Lion. This changes the `+` of the last move and the final position, not the result.

**The `+` of a capture that does not change the kind.** Here a Teaching king that captures a Deva or a Teaching king, and a Buddhist spirit that captures a Dark spirit or a Buddhist spirit, move without `+`. Shogitter sets its promotion flag on these moves.

**Counting moves.** Shogitter counts by path and does not merge moves with the same result. Its perft command gives 307 and 94,508 at depths 1 and 2, where this specification has 304 and 92,675 moves. Counted by path, this specification gives 307 and 94,508 too, and the different positions behind Shogitter's move lists number 304 and 92,675. The figures 304 and 92,676 in the engine's documentation come from a reference file that is not in its repository, and the engine at this commit does not reproduce them.

In the initial position none of the points above that concern rules changes the positions reachable in one move: the six pieces have the same moves under both definitions there, and the Emperor has no capture. Both give 304 positions.

The Lean check compared the engine with this specification on 5,815 positions of 12 games (1,441,754 moves). With the piece moves and the Emperor's test switched to Shogitter's side, no difference was left. The lion rules were not exercised in those games.

### 8.3 Readings that were not adopted

Each row is a place where sources split and the reading on the left was kept. The alternatives can be added later as options. Directions follow the notation of section 3.

| Piece | Adopted | Alternative | Source of the alternative |
| --- | --- | --- | --- |
| Fierce eagle `IE` | `F1 L2 R2 FL1 FR1 BL2 BR2` | `L1 R1 FL2 FR2 BL2 BR2` | SSZ, English Wikipedia (SZ agrees with the adopted move) |
| Eastern barbarian `EB` | `F2 B2 R1` | `F2 B2 L1 R1 FL1 FR1` | English Wikipedia. The SZ diagram shows L1 where its text says R1 |
| Free demon `FN` | `F5 B5 L* R* FL* FR*` | also `BL* BR*` | English Wikipedia |
| Free dream-eater `FU` | `F* B* L5 R5 FL* FR*` | also `BL* BR*` | English Wikipedia |
| Great dragon `GD` | `F2 B2 L* R* BL3 BR3 ; L!2 L!3 R!2 R!3` | `F2 B2 L* R* FL3 FR3 BL3 BR3`, no leap | English Wikipedia, SSZ |
| Western barbarian `WU` | `F1 B1 L2 R2 FL1 FR1` | `F1 B1 L2 R2` | SZ |
| Southern barbarian `SB` | `L1 R1 FL1 FR1 BL2 BR2` | `L1 BL2 BR2` | SZ, SSZ |
| White tiger `WT` | `F* B* L2 R2 FL* FR1` | `F2 B2 L2 R2 FL* FR1` | SSZ |
| Tengu `TE` | hook move and `F1 B1 L1 R1` | hook move only | SZ and SSZ do not describe it for Tai shogi; in Dai dai shogi it has no orthogonal step |
| Lion dog `LD` | line multi-step move `&3` | a plain move of up to 3 squares in every direction | SZ, SSZ, SRZ as worded |
| Dark spirit `DS` | `R1 FL1 FR1 BL1` | `R1 FL1 FR1 BR1` | SZ (SSZ agrees with the adopted move) |
| Deva `DV` | `L1 FL1 FR1 BR1` | `L1 FL1 FR1 BL1` | SZ (SSZ agrees with the adopted move) |
| Wizard stork `+CC` | `F* B1 FL* FR* BL* BR*` | `B* L* R* FL* FR*` | SZ, SSZ, SRZ |
| Free dragon `+RD` | `F* B* L* R* BL* BR*` | `F* FL* FR* B1 BL1 BR1` | SZ, SSZ |
| Free wolf `+EW` | `F* L* R* FL* FR*` | `F* B* FL* FR* BL* BR* L5 R5` | SZ |
| Free bear `+BB` | `L* R* BL* BR* ; FL~ FR~` | `L* R* FL* FR* BL* BR* ; FL!2 FR!2` | SZ, SSZ |
| Promotion of the Poisonous serpent | Hook mover | Gold general | Japanese Wikipedia's Poisonous serpent article (its Hook mover article says Hook mover) |
| Promotion of the Northern barbarian | Fragrant elephant | Gold general | Japanese Wikipedia |
| Emperor | 5.5 | may also capture a protected piece that is not a royal | English Wikipedia |
| Emperor | 5.5 | cannot move to an attacked empty square either | the rule of `jh85/makadaishogi` |

SRZ gives different moves for most pieces in its Tai shogi chapter. Neither Wikipedia follows it, and its readings are not listed here. They are recorded per piece in the project's notes file `tai-shogi-ja-wikipedia-notes.tsv`.

## 9. Open points

### 9.1 Points to confirm

These points were filled in while writing this document and were not among the decisions of 8.1. The Lean check found each of them precise enough to implement and free of conflict with the rest of the text. The value of the move limit was open at that time and was set after the engine step (9.7).

1. **Poisonous serpent**: `F!2 BL!2 BR!2` is a leap that cannot stop on the first square, as in English Wikipedia. The Edo wording could also be read as a move of up to 2 squares that may pass over a piece.
2. **Perpetual check**: The clause that the side giving perpetual check loses, and the definition of check for several royals, were taken over from the Taikyoku shogi project together with the fourfold-repetition rule.
3. **No legal move**: The side to move loses. No source states this for Tai shogi.
4. **Conversion**: When one move captures two of the four pieces of 5.6, the one captured last decides. This follows Shogitter's code and the Maka dai shogi specification.
5. **Notation**: A converted piece is written `+DV` or `+DS`, and the `+` of a move marks both promotion and conversion.
6. **Codes**: `EM` and `HD` are new.
7. **Line multi-step move**: The sequences `1 3` and `2 1`, and jumping over enemy pieces, come from Shogitter and are not in the Japanese Wikipedia description of the Lion dog.
8. **Move limit**: The unit and the order against the other end conditions are in section 6. The value is 10,000 plies (9.7).

### 9.2 Sources not read

- SZ, SSZ and SRZ themselves. Their content is known only through the Japanese Wikipedia footnotes and English Wikipedia.
- 梅林勲・岡野伸『改訂版 世界の将棋』 (2000), the reference cited by the Japanese Wikipedia piece articles.
- The Tai shogi page of the Chess Variant Pages and the rule sheet of The Shogi Association.

Shogitter's Emperor rule (the test on the position before the move) was first read from the code. The Lean check confirmed it by running the engine: the engine allows `1e1c` in the example of 5.5.

### 9.3 Properties to check in Lean

All twelve hold for every version that was checked, v0.1 to v0.4 (reports of 2026-12-28 and 2026-12-29). Eight are proved in general, among them the Emperor property; the others are finite facts decided by evaluation. A position with no legal move can occur: a game of 468 plies from the initial position reaches one.

- The initial setup has 25 squares in every rank and 177 pieces per side, and Gote's setup is Sente's rotated by 180 degrees.
- The 93 codes are unique, and each `+XX` notation determines exactly one piece.
- Promotion stops after one step, and the move of every promoted form is defined.
- The landing sequences of 5.2 are closed under truncation.
- The Emperor's capture test terminates and does not depend on itself.
- The test after the move is at least as strict as the test before the move: there is no position in which the Emperor may capture under 5.5 but not under Shogitter's rule.
- A side never has more than 3 royals, and a game that ends by capture ends with exactly one side at 0 royals.
- Conversion and promotion never apply together, and the kind of the moving piece after a move is determined uniquely.
- The move notation determines the result uniquely. A hook move gives the same result even when two paths exist.
- Whether a position with no legal move can actually occur.
- A side that loses by having its royals captured was in check immediately before.
- The initial position has 304 legal moves.

### 9.4 Attached files

The Lean project of the check, with its `REPORT.md` and its test data `golden/`, is a separate repository.

- `tai_pieces.json`: the 93 kinds and the promoted forms with code, name, kanji, count, move string, promotion, the English Wikipedia promotion option, the landing sequences of 5.2, and the initial position. Where a move departs from Shogitter, the Shogitter move string is given beside it.
- `tai_startpos.sfen`: the initial position.

### 9.5 Decisions after the Lean check (2026-12-28)

The check of v0.1 found no contradiction, 5 gaps (G), 5 mismatches between document and data (M) and 8 wording points (W). Each was settled as follows. Where the report named a reading that its model had chosen, that reading was adopted, so the test data of the check stays valid.

| # | Point | Decision | Where |
| --- | --- | --- | --- |
| G1 | Promotion when a multi-landing move captures the last royal | The piece promotes or converts as after any move | 6, 8.2 |
| G2 | The Emperor's test when the captured piece is the last royal | The test applies | 5.5 |
| G3 | Move limit: unit and order | Plies in total; the other end conditions come first | 6 |
| G4 | SFEN under the English Wikipedia option | The table is an engine setting outside the SFEN; `+` on a kind that does not promote under the option is an error; conversion as by default | 4 |
| G5 | Differences from Shogitter that 8.2 did not list | Added: promotion on the last move, the `+` of a capture that does not change the kind, counting by path | 8.2 |
| M1 | No Shogitter move string for the Furious fiend in the JSON | Added to `promoted_only` | JSON |
| M2 | Values of `board` in the JSON not described | Described in `notes` | JSON |
| M3 | "Great dragon (promoted form)" in the document, "Great dragon" in the JSON | The JSON keeps the name and has `also_initial_kind`; `notes` explains it | JSON |
| M4 | `notes.sfen` said that a converted piece is written by its origin code | Corrected | JSON |
| M5 | Kanji of `DH`, `DK`, `DE` differ from `jh85/taikyokushogi2` | Changed to 龍馬, 龍王, 酔象 as there | 3.1, JSON |
| W1 | A Deva that captures a Dark spirit | Becomes a Buddhist spirit; the bullets of 5.6 were reworded | 5.6 |
| W2 | `+` when the kind does not change | No `+` | 5.6, 7.5 |
| W3 | "Never promotes again" | A promoted piece can still convert | 4 |
| W4 | "A later landing" in the Emperor's test | Shortened; a later landing never adds anything | 5.5 |
| W5 | Check by an Emperor | Stated | 6 |
| W6 | Digits in the SFEN | Digits that follow each other are one number | 7.1 |
| W7 | Third field and move number | A reader ignores both | 7.1 |
| W8 | Shogitter's Emperor rule not confirmed by running | Confirmed | 8.2, 9.2 |

### 9.6 Decisions after the second pass (2026-12-28)

The check of v0.2 confirmed that all 18 findings of the first pass were settled. In the text that v0.2 had added it found 1 contradiction (C), 1 mismatch (M) and 8 wording points (W). The model of the check needed no change, and no expected value of its test data changed.

| # | Point | Decision | Where |
| --- | --- | --- | --- |
| C1 | The example "any capture by a piece that cannot promote" has no `+` contradicted 5.6 | The example was wrong. A piece that cannot promote still converts unless it is a royal, and that move has a `+` | 7.5 |
| M6 | `shogitter_move_text` was `null` in `kinds` and absent in `promoted_only` | `null` in both where there is no departure | JSON |
| W9 | "In check for as long as the opponent has an Emperor" was too strong | Check is determined anew in every position | 6 |
| W10 | The counts of 8.2 | Stated by path and by position; the figures of Shogitter's documentation are not reproduced by its engine | 8.2 |
| W11 | "The board always has an empty square" | True in play; said so | 5.5 |
| W12 | Move limit and the move number of an SFEN | The limit counts the plies of the game; the move number of a starting SFEN plays no part | 6 |
| W13 | Separator of the SFEN fields | Single spaces | 7.1 |
| W14 | "Every square … at a later landing" | Every other square; the start square is the exception | 5.5 |
| W15 | When the order of capture matters | Stated exactly | 5.6 |
| W16 | 7.3 did not mention the 57 kinds of the option | Added | 7.3 |

### 9.7 Results of the engine step and decisions (2026-12-28)

A C++ engine was written from v0.3: legal move generator, game state, a mate checker for a win in 1 and a win in 3, and a random player. It gives the same output as the Lean model on all of the test data, on 108,920 positions sampled from random games (39.7 million moves) and on 172 replayed games (387,639 plies), under both promotion tables. No disagreement was found.

**Game length.** Random player against random player from the initial position, 2,320,000 games with a limit of 1,000,000 plies, which no game reached. The player takes a win in 1 or a win in 3 when there is one and a uniformly random legal move otherwise. With the flag it avoids moves after which the opponent has a win in 1.

| Promotion table | Flag | Games | Median | Mean | 99th percentile | Longest | Draws by repetition |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Default | no | 800,000 | 1,520 | 1,613 | 3,611 | 7,200 | 0 |
| Default | yes | 360,000 | 3,244 | 3,257 | 5,937 | 378,013 | 176 |
| English Wikipedia | no | 800,000 | 1,376 | 1,448 | 3,127 | 5,906 | 0 |
| English Wikipedia | yes | 360,000 | 2,757 | 2,810 | 5,208 | 320,563 | 89 |

Every game that was not a draw by repetition ended by the capture of all royals, and Sente won 49.97 to 50.10 % of the games. Without the flag, 47 % of the captures change the capturing piece under the default table and 16 % under the option; with the flag it is 45 % and 15 %. Of the moves that change the piece, 70 % give a Gold general under the default table and 42 % under the option. Games under the option are 10 % shorter without the flag and 14 % shorter with it, and 7 to 15 more pieces are left on the board at the end.

| # | Point | Decision | Where |
| --- | --- | --- | --- |
| L1 | Value of the move limit | 10,000 plies, for both promotion tables. It cuts none of the 1,600,000 games without the flag. With the flag it cuts 25 and 32 decided games of 360,000 (0.007 % and 0.009 %), and the 265 games that ended as draws by repetition, which are draws either way | 6 |
| W17 | "A piece that cannot promote still converts" was wider than the rule: royals never convert | "Unless it is a royal" added | 7.5 |
| P4 | Perft at depth 4 | Given for both tables; the Lean model has confirmed both below every first move (9.8) | 7.5 |
| R1 | "The moving piece is not a royal or a Drunk elephant" in 5.6 is true but never applies: none of them captures two pieces in one move | The sentence stays | 5.6 |
| R2 | "In play the board always has an empty square" does not cover a game set up from an SFEN with a full board | "In a game from the initial position", and the exception is named | 5.5 |
| R3 | Under the option 17 of the 26 promoted forms never occur, the Free bear among them | Said in the list under the option | 4 |

The setting of the promotion table is chosen at run time in the engine. Measured against a table fixed at compile time it costs nothing (perft at depth 3: 0.429 s against 0.431 s).

### 9.8 Decisions after the follow-up to the engine step (2026-12-29)

The check of v0.4 found no contradiction and no gap. Every number of 9.7 agreed with the data of the experiment. The move limit of 10,000 plies is a rule of the Lean model and of the engine, both of which read it from `move_limit_plies` in `tai_pieces.json`. No expected value of the test data changed. The test data gained one game for each promotion table that ends as a draw at the move limit, and perft at depth 4 with the count below every first move.

**Perft at depth 4.** The Lean model counted below all 304 first moves under each table and agrees with the engine on every one: 8,756,798,986 under the default table and 8,756,794,560 under the option. The two programs also agree below each of the 92,675 beginnings of two moves. No game is over within the first three plies under either table, so these counts do not depend on how an ended game is counted.

| # | Point | Decision | Where |
| --- | --- | --- | --- |
| P4 | Perft at depth 4 was confirmed by Lean only in part | Confirmed in full; the sentences were replaced, and the place of the difference between the tables is named | 7.5 |
| N1 | "That move has a `+`" is not true of a Teaching king that captures a Deva or a Teaching king, or of a Buddhist spirit that captures a Dark spirit or a Buddhist spirit | "When the piece changes" added | 7.5 |
| N2 | The 47 % and 16 % of 9.7 did not say which variant of the experiment they belong to | Both variants are given, and "mostly into a Gold general" is replaced by the measured shares | 9.7 |
| N3 | The introduction spoke of two passes of the check | It now covers all of them | title |
| N4 | The sentence on the versions for which the twelve properties hold was one version behind | Reworded | 9.3 |
