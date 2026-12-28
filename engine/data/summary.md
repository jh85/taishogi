### Default table, without the flag

800,000 games, 1,290,379,467 plies in all, move limit 1,000,000. File `games_default_plain.csv`.

| game length in plies | games | mean | median | p10 | p90 | p99 | max |
| --- | --- | --- | --- | --- | --- | --- | --- |
| all games | 800,000 | 1,613.0 | 1,520 | 774 | 2,577 | 3,611 | 7,200 |

```
plies                 games    share
      0 - 199           441    0.06% 
    200 - 399          8125    1.02% #####
    400 - 599         27322    3.42% ##################
    600 - 799         52179    6.52% ##################################
    800 - 999         74715    9.34% ################################################
   1000 - 1199        88948   11.12% #########################################################
   1200 - 1399        93351   11.67% ############################################################
   1400 - 1599        90338   11.29% ##########################################################
   1600 - 1799        81086   10.14% ####################################################
   1800 - 1999        69569    8.70% #############################################
   2000 - 2199        57221    7.15% #####################################
   2200 - 2399        45422    5.68% #############################
   2400 - 2599        34714    4.34% ######################
   2600 - 2799        25108    3.14% ################
   2800 - 2999        17947    2.24% ############
   3000 - 3199        12148    1.52% ########
   3200 - 3399         8061    1.01% #####
   3400 - 3599         5078    0.63% ###
   3600 - 3799         3266    0.41% ##
   3800 - 3999         1967    0.25% #
   4000 - 1000000      2994    0.37%
limit reached             0    0.00%
```

| end reason | games | share |
| --- | --- | --- |
| all royals captured | 800,000 | 100.000 % |
| fourfold repetition, draw | 0 | 0.000 % |
| fourfold repetition, perpetual check loses | 0 | 0.000 % |
| fourfold repetition, mutual perpetual check, draw | 0 | 0.000 % |
| no legal move | 0 | 0.000 % |
| move limit reached | 0 | 0.000 % |

Winner: Sente 399,797 (49.975 %), Gote 400,203 (50.025 %), draw 0 (0.000 %), none because of the limit 0 (0.000 %).

| mate checker | moves played | per 1,000 plies | games with at least one | share of games |
| --- | --- | --- | --- | --- |
| win in 1 | 800,000 | 0.620 | 800,000 | 100.000 % |
| win in 3 | 48,279 | 0.037 | 48,279 | 6.035 % |

Of the 800,000 games that ended by capture of all royals, 48,279 (6.035 %) had a win in 3 played before the final capture.

Time: 0.158 s per game and 98 microseconds per ply (time of one thread, all threads busy); mean number of legal moves per position 383.

Pieces left on the board at the end (of 354): mean 264, median 270, p10 206, p90 315, minimum 14. Games that ended with only royals on the board: 0 (0.000 %).

| if the limit were | games cut off | share | of them with only royals left at the end of the game | plies played, relative to this run |
| --- | --- | --- | --- | --- |
| 2,000 | 213,614 | 26.702 % | 0 | 90.92 % |
| 3,000 | 33,428 | 4.178 % | 0 | 98.91 % |
| 4,000 | 2,987 | 0.373 % | 0 | 99.91 % |
| 5,000 | 208 | 0.026 % | 0 | 99.99 % |
| 6,000 | 18 | 0.002 % | 0 | 100.00 % |
| 8,000 | 0 | 0.000 % | 0 | 100.00 % |
| 10,000 | 0 | 0.000 % | 0 | 100.00 % |
| 12,000 | 0 | 0.000 % | 0 | 100.00 % |
| 15,000 | 0 | 0.000 % | 0 | 100.00 % |
| 20,000 | 0 | 0.000 % | 0 | 100.00 % |
| 30,000 | 0 | 0.000 % | 0 | 100.00 % |
| 50,000 | 0 | 0.000 % | 0 | 100.00 % |
| 100,000 | 0 | 0.000 % | 0 | 100.00 % |

### Default table, with `--avoid`

360,000 games, 1,172,353,785 plies in all, move limit 1,000,000. File `games_default_avoid.csv`.

| game length in plies | games | mean | median | p10 | p90 | p99 | max |
| --- | --- | --- | --- | --- | --- | --- | --- |
| all games | 360,000 | 3,256.5 | 3,244 | 1,870 | 4,561 | 5,937 | 378,013 |
| games that ended by capture of all royals | 359,824 | 3,242.1 | 3,243 | 1,870 | 4,558 | 5,905 | 111,754 |
| the other games | 176 | 32,871.1 | 30,070 | 18,553 | 44,541 | 66,969 | 378,013 |

```
plies                 games    share
      0 - 249            41    0.01% 
    250 - 499           573    0.16% #
    500 - 749          1666    0.46% ###
    750 - 999          3416    0.95% ######
   1000 - 1249         5427    1.51% #########
   1250 - 1499         7760    2.16% #############
   1500 - 1749        10731    2.98% ##################
   1750 - 1999        14248    3.96% ########################
   2000 - 2249        18631    5.18% ################################
   2250 - 2499        23531    6.54% ########################################
   2500 - 2749        28173    7.83% ################################################
   2750 - 2999        32210    8.95% #######################################################
   3000 - 3249        34407    9.56% ###########################################################
   3250 - 3499        35026    9.73% ############################################################
   3500 - 3749        32878    9.13% ########################################################
   3750 - 3999        29171    8.10% ##################################################
   4000 - 4249        23972    6.66% #########################################
   4250 - 4499        18431    5.12% ################################
   4500 - 4749        13176    3.66% #######################
   4750 - 4999         9169    2.55% ################
   5000 - 5249         6035    1.68% ##########
   5250 - 5499         4017    1.12% #######
   5500 - 5749         2485    0.69% ####
   5750 - 5999         1566    0.43% ###
   6000 - 6249         1067    0.30% ##
   6250 - 6499          696    0.19% #
   6500 - 1000000      1497    0.42%
limit reached             0    0.00%
```

| end reason | games | share |
| --- | --- | --- |
| all royals captured | 359,824 | 99.951 % |
| fourfold repetition, draw | 176 | 0.049 % |
| fourfold repetition, perpetual check loses | 0 | 0.000 % |
| fourfold repetition, mutual perpetual check, draw | 0 | 0.000 % |
| no legal move | 0 | 0.000 % |
| move limit reached | 0 | 0.000 % |

Winner: Sente 179,892 (49.970 %), Gote 179,932 (49.981 %), draw 176 (0.049 %), none because of the limit 0 (0.000 %).

| mate checker | moves played | per 1,000 plies | games with at least one | share of games |
| --- | --- | --- | --- | --- |
| win in 1 | 359,824 | 0.307 | 359,824 | 99.951 % |
| win in 3 | 359,824 | 0.307 | 359,824 | 99.951 % |

Of the 359,824 games that ended by capture of all royals, 359,824 (100.000 %) had a win in 3 played before the final capture.

Time: 0.334 s per game and 103 microseconds per ply (time of one thread, all threads busy); mean number of legal moves per position 412.

Pieces left on the board at the end (of 354): mean 157, median 150, p10 84, p90 241, minimum 2. Games that ended with only royals on the board: 155 (0.043 %).

In the 176 games that did not end by capture: pieces left median 2, maximum 7; 155 of them had only royals left (155 with exactly one royal each).

| if the limit were | games cut off | share | of them with only royals left at the end of the game | plies played, relative to this run |
| --- | --- | --- | --- | --- |
| 2,000 | 316,065 | 87.796 % | 155 | 59.52 % |
| 3,000 | 213,476 | 59.299 % | 155 | 82.62 % |
| 4,000 | 82,008 | 22.780 % | 155 | 95.02 % |
| 5,000 | 17,326 | 4.813 % | 155 | 98.70 % |
| 6,000 | 3,251 | 0.903 % | 155 | 99.41 % |
| 8,000 | 342 | 0.095 % | 155 | 99.59 % |
| 10,000 | 201 | 0.056 % | 155 | 99.63 % |
| 12,000 | 190 | 0.053 % | 155 | 99.67 % |
| 15,000 | 176 | 0.049 % | 151 | 99.71 % |
| 20,000 | 157 | 0.044 % | 136 | 99.79 % |
| 30,000 | 92 | 0.026 % | 82 | 99.89 % |
| 50,000 | 9 | 0.003 % | 6 | 99.96 % |
| 100,000 | 2 | 0.001 % | 0 | 99.98 % |

### English Wikipedia table, without the flag

800,000 games, 1,158,332,382 plies in all, move limit 1,000,000. File `games_enwiki_plain.csv`.

| game length in plies | games | mean | median | p10 | p90 | p99 | max |
| --- | --- | --- | --- | --- | --- | --- | --- |
| all games | 800,000 | 1,447.9 | 1,376 | 733 | 2,256 | 3,127 | 5,906 |

```
plies                 games    share
      0 - 199           506    0.06% 
    200 - 399          8909    1.11% #####
    400 - 599         32052    4.01% ##################
    600 - 799         63238    7.90% ###################################
    800 - 999         91360   11.42% ##################################################
   1000 - 1199       107742   13.47% ###########################################################
   1200 - 1399       108774   13.60% ############################################################
   1400 - 1599        99127   12.39% #######################################################
   1600 - 1799        83284   10.41% ##############################################
   1800 - 1999        65355    8.17% ####################################
   2000 - 2199        48504    6.06% ###########################
   2200 - 2399        34171    4.27% ###################
   2400 - 2599        22400    2.80% ############
   2600 - 2799        14262    1.78% ########
   2800 - 2999         8688    1.09% #####
   3000 - 3199         5140    0.64% ###
   3200 - 3399         2842    0.36% ##
   3400 - 1000000      3646    0.46%
limit reached             0    0.00%
```

| end reason | games | share |
| --- | --- | --- |
| all royals captured | 800,000 | 100.000 % |
| fourfold repetition, draw | 0 | 0.000 % |
| fourfold repetition, perpetual check loses | 0 | 0.000 % |
| fourfold repetition, mutual perpetual check, draw | 0 | 0.000 % |
| no legal move | 0 | 0.000 % |
| move limit reached | 0 | 0.000 % |

Winner: Sente 399,904 (49.988 %), Gote 400,096 (50.012 %), draw 0 (0.000 %), none because of the limit 0 (0.000 %).

| mate checker | moves played | per 1,000 plies | games with at least one | share of games |
| --- | --- | --- | --- | --- |
| win in 1 | 800,000 | 0.691 | 800,000 | 100.000 % |
| win in 3 | 39,307 | 0.034 | 39,307 | 4.913 % |

Of the 800,000 games that ended by capture of all royals, 39,307 (4.913 %) had a win in 3 played before the final capture.

Time: 0.151 s per game and 104 microseconds per ply (time of one thread, all threads busy); mean number of legal moves per position 393.

Pieces left on the board at the end (of 354): mean 272, median 277, p10 220, p90 317, minimum 43. Games that ended with only royals on the board: 0 (0.000 %).

| if the limit were | games cut off | share | of them with only royals left at the end of the game | plies played, relative to this run |
| --- | --- | --- | --- | --- |
| 2,000 | 139,384 | 17.423 % | 0 | 94.93 % |
| 3,000 | 11,595 | 1.449 % | 0 | 99.66 % |
| 4,000 | 592 | 0.074 % | 0 | 99.98 % |
| 5,000 | 39 | 0.005 % | 0 | 100.00 % |
| 6,000 | 0 | 0.000 % | 0 | 100.00 % |
| 8,000 | 0 | 0.000 % | 0 | 100.00 % |
| 10,000 | 0 | 0.000 % | 0 | 100.00 % |
| 12,000 | 0 | 0.000 % | 0 | 100.00 % |
| 15,000 | 0 | 0.000 % | 0 | 100.00 % |
| 20,000 | 0 | 0.000 % | 0 | 100.00 % |
| 30,000 | 0 | 0.000 % | 0 | 100.00 % |
| 50,000 | 0 | 0.000 % | 0 | 100.00 % |
| 100,000 | 0 | 0.000 % | 0 | 100.00 % |

### English Wikipedia table, with `--avoid`

360,000 games, 1,011,713,580 plies in all, move limit 1,000,000. File `games_enwiki_avoid.csv`.

| game length in plies | games | mean | median | p10 | p90 | p99 | max |
| --- | --- | --- | --- | --- | --- | --- | --- |
| all games | 360,000 | 2,810.3 | 2,757 | 1,724 | 3,904 | 5,208 | 320,563 |
| games that ended by capture of all royals | 359,911 | 2,801.8 | 2,757 | 1,724 | 3,903 | 5,192 | 41,307 |
| the other games | 89 | 37,399.3 | 32,514 | 17,516 | 49,944 | 320,563 | 320,563 |

```
plies                 games    share
      0 - 199             0    0.00% 
    200 - 399            25    0.01% 
    400 - 599           298    0.08% #
    600 - 799          1169    0.32% ##
    800 - 999          2584    0.72% ####
   1000 - 1199         4677    1.30% ########
   1200 - 1399         7366    2.05% #############
   1400 - 1599        10904    3.03% ###################
   1600 - 1799        15278    4.24% ##########################
   1800 - 1999        20542    5.71% ###################################
   2000 - 2199        25587    7.11% ############################################
   2200 - 2399        30438    8.46% ####################################################
   2400 - 2599        33704    9.36% ##########################################################
   2600 - 2799        34860    9.68% ############################################################
   2800 - 2999        33785    9.38% ##########################################################
   3000 - 3199        31182    8.66% ######################################################
   3200 - 3399        26306    7.31% #############################################
   3400 - 3599        21470    5.96% #####################################
   3600 - 3799        16647    4.62% #############################
   3800 - 3999        12650    3.51% ######################
   4000 - 4199         9236    2.57% ################
   4200 - 4399         6579    1.83% ###########
   4400 - 4599         4491    1.25% ########
   4600 - 4799         3023    0.84% #####
   4800 - 4999         2176    0.60% ####
   5000 - 5199         1374    0.38% ##
   5200 - 5399          951    0.26% ##
   5400 - 5599          692    0.19% #
   5600 - 5799          465    0.13% #
   5800 - 1000000      1541    0.43%
limit reached             0    0.00%
```

| end reason | games | share |
| --- | --- | --- |
| all royals captured | 359,911 | 99.975 % |
| fourfold repetition, draw | 89 | 0.025 % |
| fourfold repetition, perpetual check loses | 0 | 0.000 % |
| fourfold repetition, mutual perpetual check, draw | 0 | 0.000 % |
| no legal move | 0 | 0.000 % |
| move limit reached | 0 | 0.000 % |

Winner: Sente 180,353 (50.098 %), Gote 179,558 (49.877 %), draw 89 (0.025 %), none because of the limit 0 (0.000 %).

| mate checker | moves played | per 1,000 plies | games with at least one | share of games |
| --- | --- | --- | --- | --- |
| win in 1 | 359,911 | 0.356 | 359,911 | 99.975 % |
| win in 3 | 359,911 | 0.356 | 359,911 | 99.975 % |

Of the 359,911 games that ended by capture of all royals, 359,911 (100.000 %) had a win in 3 played before the final capture.

Time: 0.327 s per game and 116 microseconds per ply (time of one thread, all threads busy); mean number of legal moves per position 440.

Pieces left on the board at the end (of 354): mean 172, median 171, p10 103, p90 245, minimum 1. Games that ended with only royals on the board: 81 (0.022 %).

In the 89 games that did not end by capture: pieces left median 2, maximum 8; 79 of them had only royals left (79 with exactly one royal each).

| if the limit were | games cut off | share | of them with only royals left at the end of the game | plies played, relative to this run |
| --- | --- | --- | --- | --- |
| 2,000 | 297,043 | 82.512 % | 81 | 68.60 % |
| 3,000 | 138,624 | 38.507 % | 81 | 90.56 % |
| 4,000 | 30,478 | 8.466 % | 81 | 97.96 % |
| 5,000 | 5,013 | 1.393 % | 81 | 99.35 % |
| 6,000 | 1,203 | 0.334 % | 81 | 99.61 % |
| 8,000 | 217 | 0.060 % | 81 | 99.71 % |
| 10,000 | 121 | 0.034 % | 80 | 99.74 % |
| 12,000 | 111 | 0.031 % | 80 | 99.77 % |
| 15,000 | 97 | 0.027 % | 78 | 99.80 % |
| 20,000 | 80 | 0.022 % | 69 | 99.84 % |
| 30,000 | 52 | 0.014 % | 47 | 99.90 % |
| 50,000 | 8 | 0.002 % | 6 | 99.95 % |
| 100,000 | 2 | 0.001 % | 0 | 99.97 % |

### All variants side by side

| | default | default, `--avoid` | enwiki | enwiki, `--avoid` |
| --- | --- | --- | --- | --- |
| games | 800,000 | 360,000 | 800,000 | 360,000 |
| plies: mean | 1,613.0 | 3,256.5 | 1,447.9 | 2,810.3 |
| plies: median | 1,520 | 3,244 | 1,376 | 2,757 |
| plies: p10 | 774 | 1,870 | 733 | 1,724 |
| plies: p90 | 2,577 | 4,561 | 2,256 | 3,904 |
| plies: p99 | 3,611 | 5,937 | 3,127 | 5,208 |
| plies: p99.9 | 4,490 | 7,938 | 3,904 | 7,308 |
| plies: max | 7,200 | 378,013 | 5,906 | 320,563 |
| plies: max of the games that ended by capture | 7,200 | 111,754 | 5,906 | 41,307 |
| Sente wins | 49.97 % | 49.97 % | 49.99 % | 50.10 % |
| Gote wins | 50.03 % | 49.98 % | 50.01 % | 49.88 % |
| draws | 0.000 % | 0.049 % | 0.000 % | 0.025 % |
| mean legal moves per position | 383 | 412 | 393 | 440 |
| capturing moves per game: mean | 87.8 | 194.2 | 80.8 | 179.2 |
| capturing moves per 1,000 plies | 54.4 | 59.6 | 55.8 | 63.8 |
| moves with `+` per game: mean | 41.2 | 86.7 | 13.1 | 26.4 |
| moves with `+`, share of the capturing moves | 46.9 % | 44.7 % | 16.2 % | 14.7 % |
| pieces left at the end: mean | 264.5 | 156.9 | 271.8 | 172.2 |
| pieces left at the end: median | 270 | 150 | 277 | 171 |
| pieces left at the end: p10 | 206 | 84 | 220 | 103 |
| promoted pieces (`+XX`) left at the end: mean | 19.3 | 26.9 | 6.6 | 8.7 |
| promoted pieces, share of the pieces left | 7.3 % | 17.1 % | 2.4 % | 5.1 % |
| mobility of the pieces left, royals aside: mean per game | 6,939.9 | 3,423.1 | 7,748.1 | 4,488.5 |
| mobility per piece left, royals aside | 26.4 | 22.0 | 28.6 | 26.2 |
| royals left at the end, winner and loser together: mean | 1.2 | 1.1 | 1.2 | 1.1 |
| games that ended with only royals on the board | 0 (0.000 %) | 155 (0.043 %) | 0 (0.000 %) | 81 (0.022 %) |
| games longer than 10,000 plies | 0 (0.000 %) | 201 (0.056 %) | 0 (0.000 %) | 121 (0.034 %) |

Mobility of a piece: the number of squares it can move to from the middle of an empty board (13m), counted once per square. The initial position has 177 pieces a side.

### What is on the board when a game passes a candidate limit

Games of more than 3,000 plies were played again from their seeds, and the position after the
given number of plies was looked at. "Still running": the game is longer than the limit, so a
limit of that many plies would have stopped it there. "Looked at": where more than 2,000 games
of a variant were still running, 2,000 of them were looked at, taken at equal steps in the order
of the game numbers; the last four columns count among the games looked at.

**Default table, without the flag**

| limit | games still running | looked at | pieces on the board: median | fewest | most | promoted pieces: median | only royals left | one side has only royals | later ended by capture | later a draw by repetition |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 3,000 | 33,428 | 2,000 | 195 | 122 | 270 | 28 | 0 | 0 | 2,000 | 0 |
| 4,000 | 2,987 | 2,000 | 149 | 66 | 245 | 29 | 0 | 0 | 2,000 | 0 |
| 5,000 | 208 | 208 | 102 | 33 | 191 | 26 | 0 | 0 | 208 | 0 |
| 6,000 | 18 | 18 | 62 | 31 | 120 | 18 | 0 | 0 | 18 | 0 |
| 8,000 | 0 | 0 | - | - | - | - | - | - | - | - |
| 10,000 | 0 | 0 | - | - | - | - | - | - | - | - |
| 15,000 | 0 | 0 | - | - | - | - | - | - | - | - |
| 20,000 | 0 | 0 | - | - | - | - | - | - | - | - |
| 30,000 | 0 | 0 | - | - | - | - | - | - | - | - |
| 50,000 | 0 | 0 | - | - | - | - | - | - | - | - |

**Default table, with `--avoid`**

| limit | games still running | looked at | pieces on the board: median | fewest | most | promoted pieces: median | only royals left | one side has only royals | later ended by capture | later a draw by repetition |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 3,000 | 213,476 | 2,000 | 174 | 91 | 254 | 29 | 0 | 0 | 2,000 | 0 |
| 4,000 | 82,008 | 2,000 | 120 | 61 | 219 | 29 | 0 | 0 | 1,991 | 9 |
| 5,000 | 17,326 | 2,000 | 80 | 29 | 153 | 25 | 0 | 0 | 1,984 | 16 |
| 6,000 | 3,251 | 2,000 | 46 | 12 | 151 | 17 | 0 | 0 | 1,888 | 112 |
| 8,000 | 342 | 342 | 13 | 3 | 50 | 5 | 0 | 26 | 166 | 176 |
| 10,000 | 201 | 201 | 7 | 2 | 19 | 3 | 6 | 46 | 25 | 176 |
| 15,000 | 176 | 176 | 4 | 2 | 16 | 2 | 41 | 67 | 8 | 168 |
| 20,000 | 157 | 157 | 3 | 2 | 14 | 1 | 60 | 63 | 6 | 151 |
| 30,000 | 92 | 92 | 2 | 2 | 9 | 0 | 61 | 25 | 3 | 89 |
| 50,000 | 9 | 9 | 2 | 2 | 4 | 0 | 5 | 2 | 1 | 8 |

**English Wikipedia table, without the flag**

| limit | games still running | looked at | pieces on the board: median | fewest | most | promoted pieces: median | only royals left | one side has only royals | later ended by capture | later a draw by repetition |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 3,000 | 11,595 | 2,000 | 199 | 107 | 267 | 8 | 0 | 0 | 2,000 | 0 |
| 4,000 | 592 | 592 | 159 | 65 | 236 | 8 | 0 | 0 | 592 | 0 |
| 5,000 | 39 | 39 | 128 | 49 | 190 | 7 | 0 | 0 | 39 | 0 |
| 6,000 | 0 | 0 | - | - | - | - | - | - | - | - |
| 8,000 | 0 | 0 | - | - | - | - | - | - | - | - |
| 10,000 | 0 | 0 | - | - | - | - | - | - | - | - |
| 15,000 | 0 | 0 | - | - | - | - | - | - | - | - |
| 20,000 | 0 | 0 | - | - | - | - | - | - | - | - |
| 30,000 | 0 | 0 | - | - | - | - | - | - | - | - |
| 50,000 | 0 | 0 | - | - | - | - | - | - | - | - |

**English Wikipedia table, with `--avoid`**

| limit | games still running | looked at | pieces on the board: median | fewest | most | promoted pieces: median | only royals left | one side has only royals | later ended by capture | later a draw by repetition |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 3,000 | 138,624 | 2,000 | 165 | 93 | 251 | 9 | 0 | 0 | 1,998 | 2 |
| 4,000 | 30,478 | 2,000 | 110 | 56 | 213 | 9 | 0 | 0 | 1,993 | 7 |
| 5,000 | 5,013 | 2,000 | 69 | 18 | 160 | 7 | 0 | 0 | 1,970 | 30 |
| 6,000 | 1,203 | 1,203 | 41 | 10 | 110 | 4 | 0 | 5 | 1,114 | 89 |
| 8,000 | 217 | 217 | 16 | 2 | 44 | 1 | 1 | 16 | 128 | 89 |
| 10,000 | 121 | 121 | 9 | 2 | 26 | 0 | 1 | 18 | 32 | 89 |
| 15,000 | 97 | 97 | 4 | 2 | 20 | 0 | 11 | 49 | 11 | 86 |
| 20,000 | 80 | 80 | 3 | 2 | 18 | 0 | 28 | 34 | 3 | 77 |
| 30,000 | 52 | 52 | 2 | 2 | 14 | 0 | 34 | 11 | 1 | 51 |
| 50,000 | 8 | 8 | 2 | 2 | 8 | 0 | 5 | 1 | 0 | 8 |

### The kinds of the pieces left at the end

The first 4,000 games of every variant, played again from their seeds.

| | default | default, `--avoid` | enwiki | enwiki, `--avoid` |
| --- | --- | --- | --- | --- |
| games looked at | 4,000 | 4,000 | 4,000 | 4,000 |
| pieces left at the end: mean | 265.1 | 157.1 | 272.9 | 175.1 |
| promoted pieces left: mean | 19.0 | 26.8 | 6.6 | 8.7 |
| of them Gold generals: mean | 12.7 | 19.1 | 2.5 | 4.0 |
| Gold generals, share of the promoted pieces left | 66.4 % | 71.2 % | 38.5 % | 45.8 % |
| Gold generals of the initial position left (of 4): mean | 3.8 | 2.7 | 3.9 | 3.1 |
| Gold generals of both origins, share of all pieces left | 6.2 % | 13.9 % | 2.4 % | 4.1 % |

The promoted pieces left, by what they are (mean number per game, the ten most frequent of each variant):

| promoted to | default | default, `--avoid` | enwiki | enwiki, `--avoid` |
| --- | --- | --- | --- | --- |
| Gold general | 12.65 | 19.10 | 2.54 | 3.98 |
| Furious fiend | 0.67 | 0.34 | 0.63 | 0.39 |
| Great elephant | 0.52 | 0.24 | 0.54 | 0.27 |
| Free dream-eater | 0.49 | 0.37 | 0.48 | 0.46 |
| Free king | 0.41 | 0.30 | 0.37 | 0.33 |
| Square mover | 0.38 | 0.31 | 0.31 | 0.29 |
| Free demon | 0.34 | 0.12 | 0.33 | 0.18 |
| Bat | 0.30 | 0.39 | 0.00 | 0.00 |
| Wooden dove | 0.25 | 0.31 | 0.20 | 0.27 |
| Mountain witch | 0.19 | 0.42 | 0.08 | 0.19 |
| Buddhist spirit | 0.06 | 0.48 | 0.04 | 0.40 |
| Teaching king | 0.06 | 0.39 | 0.04 | 0.32 |
| Wizard stork | 0.11 | 0.18 | 0.27 | 0.35 |
| Great dragon | 0.14 | 0.20 | 0.12 | 0.18 |
