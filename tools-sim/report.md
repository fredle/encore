# Encore simulator report

## Summary: echo layer limit (before / after)

**Rule.** An echo recorded in round k only pops orbs of layers 1...k; every burst it sets off has the
same limit. Newer orbs pass through it (its tap shows as a miss). Live taps and their bursts pop
anything. The Safety Net is not a tap and still catches any layer. So the newest layer is always
the player's to pop.

**Why.** Owner's first play: taps spread widely in early rounds, replayed as echoes, popped the new
layers' orbs, which felt silly. Measured with the quota switched off (nobody loses, random cards,
60 games, rounds 1-12): share of the NEWEST layer popped by echoes, old rule -> new rule
(the small remainder under the new rule is Safety Net catches):

| bot | round 6 | round 9 | round 12 |
|---|---|---|---|
| careless | 3.3 of 11 -> 0.4 | 6.3 of 14 -> 1.1 | 8.9 of 16 -> 1.0 |
| average | 2.6 of 11 -> 0.0 | 5.0 of 14 -> 0.1 | 7.8 of 16 -> 0.1 |
| sprayer | 4.2 of 11 -> 0.2 | 7.4 of 14 -> 0.7 | 10.1 of 16 -> 0.8 |

Under the old rule, by round 12 the echoes popped about half the new layer for every bot; for the
sprayer about two thirds. Under the new rule, nothing but the Safety Net does.

**Sprayer** (taps an even grid over the field and the round's time, never aims; plays round 1 like
the careless bot because nothing clears round 1 without aiming). Real games, N = 300: median
round 2 under BOTH rules (it clears round 1 92% of the time and never clears round 2). A pure sprayer
cannot get going: the echoes only blanket the field after several rounds, and rounds 2-4 need aimed
taps. With the quota switched off, its median score/quota in rounds 7-12 was 0.32-0.41 (20-25%
of rounds above quota) under the old rule, and 0.10-0.26 (5-17%) under the new rule. So spraying
was never a winning strategy in the simulator. The bug was the feel (old taps clearing new orbs),
not a balance exploit. Under the new rule the sprayer (median 2) is well below careless (median 7).

**Scores did not fall for good players.** Under the old rule an echo tap took the NEAREST orb, often
a newer one, so the older orb it was recorded for leaked. With the limit, echoes replay faithfully.
The careless bot fell (9 -> 7); the average (9 -> 11), expert (12 -> 15) and maestro bots rose
(old quota table, same seeds). The retune therefore made rounds 3-4 slightly harder and smoothed the
round-10 jump: quota table 3, 8, **22, 34**, 55, 85, 130, 200, 320, **460** (was 18, 32, ..., 520),
then x1.5 per round as before. Leak 10%, tap budget (new layer + 3 spare) and all card numbers are
unchanged. Tap budget check: the average and expert bots end every round of 1-10 with 3 taps
unused and no leaks, so the spare taps are enough. The careless bot uses all its taps (it also taps
old orbs the echoes would get) and leaks more of the new layer, which is its role.

| target | goal | before (old rule, old quotas) | after (new rule, new quotas) | |
|---|---|---|---|---|
| careless round-1 clear | >= 95% | 97% | 97% | hit |
| median rounds careless | 6-9 | 9 | 7 | hit |
| median rounds average | 9-13 | 9 | 12 | hit |
| median rounds expert | >= average + 2 | 12 | 16 | hit |
| median rounds maestro | > expert | 15.5 | 17 | hit |
| median rounds sprayer | <= careless | 2 | 2 | hit |
| average r3-9 clear rate | 85-97% each | 75-100% | 93-95% | hit |
| average r3-9 median score/quota | 1.2-2.5 | 1.33-1.62 | 1.36-1.97 | hit |
| losses < 15% short (average / expert) | >= 45% | 49% / 37% | 61% / 47% | hit |
| average median run length | 90-130 s | 72 s | 96 s | hit |
| greedy pick rate when offered | no 0%, no 100% | 2-79% | 2-83% | hit (but Safety Net only 2-9%, Splitter 71-83%) |
| greedy minus random median | <= ~2 rounds | +6.5 to +11 | +5 to +9 | MISSED by 3-7 rounds |

The greedy gap is a property of the look-ahead policy, not of one card: it replays the next two
rounds on an exact copy of the game and of the bot's own randomness, so it is an oracle. Making
Splitter children worth 1 instead of 2 (N = 150) only moved the gap to +4 to +8 and cost random
play a round for careless, so it was not adopted. Greedy runs of the better bots all end at round
21-23, where the x1.5 growth outruns any build.

**Combo dependence.** Yes, moderately. Echo pops score at the player's held combo, and echo points are
55-75% of the average bot's score from round 4 on. With the combo cap lowered from 10 to 5 the
median rounds drop by 1-3 (careless 7 -> 6, average 12 -> 10.5, expert 16 -> 13, maestro 17 -> 14). With cap 3
they drop by 2-7, and with cap 1 everyone dies around round 3-5. The average bot's median best
combo is only 2-4 in rounds 2-6 and 6-10 in rounds 7-10, so the targets do not need a big
combo early. They do need the player to keep a modest chain going (5+) from round 7 on.

Experiments: `tune.py trace`/fit-style replays (N = 300, random cards) for the quota candidates;
`tune.py full --n 300` for both rules (`--set ECHO_LAYER_LIMIT=False` for before); this file's
tables below are `run_sim.py --n 300` with the shipped values.


## Generated table: before vs after the echo layer limit
'Before' = ECHO_LAYER_LIMIT False with the old quota table (N = 300, same seeds). 'After' = this run (echo layer limit on, new quota table), random cards unless the row says greedy. 'greedy' is a look-ahead policy (plays the next 2 rounds with each offered card on a copy of the game and keeps the best).
```
                             target            goal                                                      before                                                       after
-----------------------------------  --------------  ----------------------------------------------------------  ----------------------------------------------------------
             careless round 1 clear          >= 95%                                                         97%                                                         97%
             median rounds careless             6-9                                                           9                                                           7
              median rounds average            9-13                                                           9                                                          12
               median rounds expert  >= average + 2                                                          12                                                          16
              median rounds maestro        > expert                                                        15.5                                                          17
              median rounds sprayer     <= careless                                                           2                                                           2
            average r3-9 clear rate     85-97% each                                                     75-100%                                                      93-95%
       average r3-9 med score/quota         1.2-2.5                                                   1.33-1.62                                                   1.36-1.97
      losses <15% short (avg / exp)          >= 45%                                                   49% / 37%                                                   61% / 47%
      average median run length (s)          90-130                                                          72                                                          96
             greedy - random median           <= ~2               careless 9; average 11; expert 7; maestro 6.5                  careless 5; average 9; expert 6; maestro 5
greedy pick rate range when offered  no 0%, no 100%  careless 6-79%; average 2-79%; expert 6-72%; maestro 5-75%  careless 9-71%; average 2-79%; expert 3-83%; maestro 2-80%
   max |first-pick median - median|           <= ~2                                              see old report                  careless 3; average 7; expert 3; maestro 2
```

N = 300 games per (bot, card policy); field height 780; 15 configurations; max rounds 30 (runs that clear that round stop and are counted as capped); 389 s wall time.
Same 300 game seeds are used in every configuration, so layers are identical across bots.
Port checks: self_check PASS; determinism_test PASS

'reached' = round number of the run's last round (the round it lost). Run length = reached x 8 s.
'short med' = median shortfall as a share of the quota at the losing round; 'near<15%' = share of losses short by less than 15% of quota.
'med score<quota @' = first round where the median score of runs that reached it is below quota.

## Summary (all configurations)
```
     bot   cards  min  p10  med   p90  max  capped  med sec  short med  near<15%  med score<quota @
--------  ------  ---  ---  ---  ----  ---  ------  -------  ---------  --------  -----------------
careless   first    1    3    7    13   16       0       56        40%       21%                 13
careless  random    1    3    7    12   17       0       56        45%       19%                 13
careless  greedy    1    5   12    14   18       0       96        70%       13%                 12
 average   first    3    4   12    20   21       0       96        12%       59%                 20
 average  random    3    4   12    20   21       0       96        12%       61%                 20
 average  greedy   12   20   21    22   22       0      168        15%       49%                 21
  expert   first    7   12   16  20.1   22       0      128        17%       46%                 20
  expert  random    6   12   16    21   22       0      128        17%       47%                 20
  expert  greedy   15   20   22    22   23       0      176        16%       47%                 22
 maestro   first   12   14   18    21   22       0      144        16%       48%                 20
 maestro  random   12   14   17    21   22       0      136        15%       50%                 20
 maestro  greedy   17   21   22    22   23       0      176        14%       52%                 22
 sprayer   first    1    2    2     2    2       0       16       100%        0%                  2
 sprayer  random    1    2    2     2    2       0       16       100%        0%                  2
 sprayer  greedy    1    2    2     2    2       0       16       100%        0%                  2
```

## careless bot, cards: first
rounds reached: min 1  p10 3  median 7  p90 13  max 16   median run length 56 s
losses: median shortfall 40% of quota; 21% of losses are near misses (<15%); p10 9% p90 100%
```
  round  1 | #                                           9 ( 3.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 | ####                                       32 (10.7%)
  round  4 | ######                                     42 (14.0%)
  round  5 | ##                                         14 ( 4.7%)
  round  6 | ######                                     43 (14.3%)
  round  7 | ###                                        19 ( 6.3%)
  round  8 | ####                                       28 ( 9.3%)
  round  9 | #                                           7 ( 2.3%)
  round 10 | ####                                       27 ( 9.0%)
  round 11 | ###                                        22 ( 7.3%)
  round 12 | ###                                        25 ( 8.3%)
  round 13 | ##                                         17 ( 5.7%)
  round 14 | #                                          10 ( 3.3%)
  round 15 |                                             3 ( 1.0%)
  round 16 |                                             2 ( 0.7%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2      97          0                2        100          0               1
 2      97      8         15          1.88     100          1                0         75         25               3
 3      97     22         36          1.64      89          2                0         66         34               4
 4    86.3     34         57          1.68      84          4                0         58         42               5
 5    72.3     55        133          2.42      94          6                0         51         49               7
 6    67.7     85        176          2.07      79          8                0         46         54               9
 7    53.3    130        368          2.83      88          9                0         46         54              11
 8      47    200        442          2.21      80         10                0         41         59              13
 9    37.7    320        773          2.42      94          8                0         42         58              15
10    35.3    460      773.5          1.68      75         10                0         39         61              16
11    26.3    690       1254          1.82      72         10                0         36         64              21
12      19   1035       1221          1.18      56         10                0         34         66              24
13    10.7   1553       1443          0.93      47        6.5                0         41         59            24.5
14       5   2330       1995          0.86      33          2                0         41         59              25
15     1.7   3495       2944          0.84      40          0                0         56         44              38
16     0.7   5243     3556.5          0.68       0        1.5              0.5         59         41              23
```

## careless bot, cards: random
rounds reached: min 1  p10 3  median 7  p90 12  max 17   median run length 56 s
losses: median shortfall 45% of quota; 19% of losses are near misses (<15%); p10 9% p90 100%
```
  round  1 | #                                           9 ( 3.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 | ####                                       32 (10.7%)
  round  4 | ######                                     42 (14.0%)
  round  5 | ###                                        25 ( 8.3%)
  round  6 | #####                                      35 (11.7%)
  round  7 | ###                                        20 ( 6.7%)
  round  8 | #####                                      35 (11.7%)
  round  9 | ##                                         12 ( 4.0%)
  round 10 | ####                                       27 ( 9.0%)
  round 11 | ##                                         13 ( 4.3%)
  round 12 | ###                                        25 ( 8.3%)
  round 13 | ##                                         13 ( 4.3%)
  round 14 | #                                           7 ( 2.3%)
  round 15 | #                                           4 ( 1.3%)
  round 17 |                                             1 ( 0.3%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2      97          0                2        100          0               1
 2      97      8         15          1.88     100          1                0         75         25               3
 3      97     22         36          1.64      89          2                0         66         34               4
 4    86.3     34         58          1.71      84          4                0         57         43               5
 5    72.3     55        115          2.09      88          5                0         50         50               7
 6      64     85        184          2.16      82          7                0         48         52               9
 7    52.3    130        325          2.50      87          8                0         44         56              11
 8    45.7    200        390          1.95      74         10                0         42         58              12
 9      34    320        724          2.26      88         10                0         38         62              16
10      30    460      731.5          1.59      70       12.5                0         36         64              17
11      21    690       1256          1.82      79         11                0         30         70              20
12    16.7   1035       1065          1.03      50         13                0         28         72            23.5
13     8.3   1553       1475          0.95      48         17                0         34         66              31
14       4   2330       2005          0.86      42        4.5                0         37         63              47
15     1.7   3495       2638          0.75      20          4                0         55         45              37
16     0.3   5243       8833          1.68     100          4                0         59         41              57
```

## careless bot, cards: greedy
rounds reached: min 1  p10 5  median 12  p90 14  max 18   median run length 96 s
losses: median shortfall 70% of quota; 13% of losses are near misses (<15%); p10 11% p90 100%
```
  round  1 | #                                           9 ( 3.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             3 ( 1.0%)
  round  4 | ##                                         16 ( 5.3%)
  round  5 |                                             3 ( 1.0%)
  round  6 | ###                                        20 ( 6.7%)
  round  7 | #                                           9 ( 3.0%)
  round  8 | ###                                        24 ( 8.0%)
  round  9 | #                                           8 ( 2.7%)
  round 10 | #####                                      34 (11.3%)
  round 11 | ###                                        22 ( 7.3%)
  round 12 | ###########                                82 (27.3%)
  round 13 | ###                                        20 ( 6.7%)
  round 14 | ####                                       30 (10.0%)
  round 15 | #                                           8 ( 2.7%)
  round 16 | #                                           9 ( 3.0%)
  round 17 |                                             2 ( 0.7%)
  round 18 |                                             1 ( 0.3%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2      97          0                2        100          0               1
 2      97      8         15          1.88     100          1                0         75         25               3
 3      97     22         43          1.95      99          2                0         69         31               4
 4      96     34         74          2.18      94          3                0         59         41               6
 5    90.7     55        192          3.49      99          6                0         50         50               9
 6    89.7     85        275          3.24      93          9                0         47         53              11
 7      83    130        632          4.86      96         12                0         40         60              14
 8      80    200        649          3.25      90         18                0         37         63              16
 9      72    320     1248.5          3.90      96         23                0         34         66              22
10    69.3    460       1074          2.33      84         29                0         31         69              21
11      58    690     1584.5          2.30      87         31                0         31         69              27
12    50.7   1035      824.5          0.80      46         37                0         29         71            30.5
13    23.3   1553     2262.5          1.46      71         15                0         37         63            37.5
14    16.7   2330     1530.5          0.66      40       12.5                0         37         63            31.5
15     6.7   3495     4133.5          1.18      60          4                0         49         51            28.5
16       4   5243       3639          0.69      25          4                0         42         58            34.5
```

## average bot, cards: first
rounds reached: min 3  p10 4  median 12  p90 20  max 21   median run length 96 s
losses: median shortfall 12% of quota; 59% of losses are near misses (<15%); p10 3% p90 34%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 | ##                                         14 ( 4.7%)
  round  4 | ###                                        19 ( 6.3%)
  round  5 | #                                           9 ( 3.0%)
  round  6 | ###                                        21 ( 7.0%)
  round  7 | #                                          11 ( 3.7%)
  round  8 | ##                                         17 ( 5.7%)
  round  9 | #                                          11 ( 3.7%)
  round 10 | ###                                        22 ( 7.3%)
  round 11 | ##                                         13 ( 4.3%)
  round 12 | ###                                        19 ( 6.3%)
  round 13 | ####                                       29 ( 9.7%)
  round 14 | ###                                        20 ( 6.7%)
  round 15 | #                                          11 ( 3.7%)
  round 16 | #                                           8 ( 2.7%)
  round 17 | #                                           4 ( 1.3%)
  round 18 |                                             3 ( 1.0%)
  round 19 | #                                          10 ( 3.3%)
  round 20 | #####                                      41 (13.7%)
  round 21 | ##                                         18 ( 6.0%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2     100          0                3        100          0               1
 2     100      8         14          1.75     100          0                3         56         44               2
 3     100     22         31          1.41      95          0                3         51         49               2
 4    95.3     34         50          1.47      93          0                3         45         55               3
 5      89     55         96          1.75      97          0                3         42         58               4
 6      86     85        131          1.54      92          0                3         35         65               4
 7      79    130        260             2      95          0                3         34         66               5
 8    75.3    200        336          1.68      92          0                3         31         69               6
 9    69.7    320        601          1.88      95          0                3         30         70               9
10      66    460        771          1.68      89          0                3         29         71              10
11    58.7    690       1503          2.18      93          0              1.5         28         72            15.5
12    54.3   1035       1797          1.74      88          0                1         26         74              17
13      48   1553       3315          2.13      80          0                0         24         76              22
14    38.3   2330       7126          3.06      83          0                0         24         76              30
15    31.7   3495      10630          3.04      88          0                0         24         76              42
16      28   5243    12700.5          2.42      90          0                0         23         77            49.5
```

## average bot, cards: random
rounds reached: min 3  p10 4  median 12  p90 20  max 21   median run length 96 s
losses: median shortfall 12% of quota; 61% of losses are near misses (<15%); p10 3% p90 36%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 | ##                                         16 ( 5.3%)
  round  4 | ##                                         17 ( 5.7%)
  round  5 | ##                                         16 ( 5.3%)
  round  6 | ##                                         18 ( 6.0%)
  round  7 | ##                                         14 ( 4.7%)
  round  8 | ##                                         13 ( 4.3%)
  round  9 | ##                                         15 ( 5.0%)
  round 10 | ####                                       29 ( 9.7%)
  round 11 | #                                           9 ( 3.0%)
  round 12 | ##                                         14 ( 4.7%)
  round 13 | ###                                        24 ( 8.0%)
  round 14 | ##                                         18 ( 6.0%)
  round 15 | ##                                         18 ( 6.0%)
  round 16 | #                                           8 ( 2.7%)
  round 17 |                                             3 ( 1.0%)
  round 18 | #                                           9 ( 3.0%)
  round 19 | ##                                         13 ( 4.3%)
  round 20 | ####                                       32 (10.7%)
  round 21 | ##                                         14 ( 4.7%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2     100          0                3        100          0               1
 2     100      8         14          1.75     100          0                3         56         44               2
 3     100     22         30          1.36      95          0                3         51         49               2
 4    94.7     34         48          1.41      94          0                3         44         56               3
 5      89     55         95          1.73      94          0                3         42         58               4
 6    83.7     85        135          1.59      93          0                3         37         63               4
 7    77.7    130        238          1.83      94          0                3         35         65               6
 8      73    200        353          1.76      94          0                3         31         69               7
 9    68.7    320        629          1.97      93          0                3         30         70               9
10    63.7    460        776          1.69      85          0                3         28         72              10
11      54    690     1378.5          2.00      94          0              1.5         27         73              16
12      51   1035       2052          1.98      91          0                1         26         74              18
13    46.3   1553       3142          2.02      83          0                0         26         74              26
14    38.3   2330       6926          2.97      84          0                0         24         76              29
15    32.3   3495      10585          3.03      81          0                0         25         75              44
16    26.3   5243      12458          2.38      90          0                0         23         77              46
```

## average bot, cards: greedy
rounds reached: min 12  p10 20  median 21  p90 22  max 22   median run length 168 s
losses: median shortfall 15% of quota; 49% of losses are near misses (<15%); p10 2% p90 30%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             0 ( 0.0%)
  round  7 |                                             0 ( 0.0%)
  round  8 |                                             0 ( 0.0%)
  round  9 |                                             0 ( 0.0%)
  round 10 |                                             0 ( 0.0%)
  round 11 |                                             0 ( 0.0%)
  round 12 | #                                           4 ( 1.3%)
  round 13 |                                             3 ( 1.0%)
  round 14 | #                                           4 ( 1.3%)
  round 15 |                                             3 ( 1.0%)
  round 16 | #                                           5 ( 1.7%)
  round 17 |                                             1 ( 0.3%)
  round 18 |                                             1 ( 0.3%)
  round 19 |                                             2 ( 0.7%)
  round 20 | ########                                   60 (20.0%)
  round 21 | ################                          117 (39.0%)
  round 22 | #############                             100 (33.3%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2     100          0                3        100          0               1
 2     100      8         14          1.75     100          0                3         56         44               2
 3     100     22         38          1.73     100          0                3         57         43               3
 4     100     34         61          1.79     100          0                3         48         52               4
 5     100     55      142.5          2.59     100          0              2.5         42         58               5
 6     100     85      196.5          2.31     100          0                3         36         64               6
 7     100    130        952          7.32     100          0                0         33         67              11
 8     100    200       1284          6.42     100          0                0         30         70              12
 9     100    320     2735.5          8.55     100          0                0         28         72            18.5
10     100    460       3408          7.41     100          0                0         26         74              19
11     100    690     5620.5          8.15     100          0                0         25         75              27
12     100   1035       6629          6.40      99          0                0         24         76              30
13    98.7   1553       9439          6.08      99          0                0         24         76              40
14    97.7   2330      10607          4.55      99          0                0         23         77              42
15    96.3   3495      14398          4.12      99          0                0         23         77              55
16    95.3   5243    16196.5          3.09      98          0                0         22         78              59
```

## expert bot, cards: first
rounds reached: min 7  p10 12  median 16  p90 20.1  max 22   median run length 128 s
losses: median shortfall 17% of quota; 46% of losses are near misses (<15%); p10 3% p90 39%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             0 ( 0.0%)
  round  7 |                                             2 ( 0.7%)
  round  8 | #                                           8 ( 2.7%)
  round  9 |                                             3 ( 1.0%)
  round 10 | #                                           7 ( 2.3%)
  round 11 |                                             2 ( 0.7%)
  round 12 | #                                          10 ( 3.3%)
  round 13 | ##                                         18 ( 6.0%)
  round 14 | ######                                     44 (14.7%)
  round 15 | ######                                     45 (15.0%)
  round 16 | ######                                     42 (14.0%)
  round 17 | ##                                         17 ( 5.7%)
  round 18 |                                             3 ( 1.0%)
  round 19 | ##                                         18 ( 6.0%)
  round 20 | #######                                    51 (17.0%)
  round 21 | ###                                        25 ( 8.3%)
  round 22 | #                                           5 ( 1.7%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3         10          3.33     100          0                3        100          0               3
 2     100      8         20          2.50     100          0                3         58         42               3
 3     100     22         45          2.05     100          0                3         55         45               4
 4     100     34         72          2.12     100          0                3         47         53               4
 5     100     55      150.5          2.74     100          0                3         43         57               6
 6     100     85        231          2.72     100          0                3         37         63               7
 7     100    130        429          3.30      99          0                3         36         64              10
 8    99.3    200        581          2.90      97          0                3         32         68              11
 9    96.7    320      979.5          3.06      99          0                3         30         70              16
10    95.7    460       1237          2.69      98          0                3         27         73              18
11    93.3    690       1945          2.82      99          0                3         24         76              19
12    92.7   1035     2158.5          2.09      96          0                3         22         78              20
13    89.3   1553       2995          1.93      93          0                0         21         79            23.5
14    83.3   2330       3407          1.46      82          0                0         21         79              25
15    68.7   3495       5946          1.70      78          0                0         20         80            43.5
16    53.7   5243      11929          2.28      74          0                0         19         81              60
```

## expert bot, cards: random
rounds reached: min 6  p10 12  median 16  p90 21  max 22   median run length 128 s
losses: median shortfall 17% of quota; 47% of losses are near misses (<15%); p10 4% p90 37%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             2 ( 0.7%)
  round  7 |                                             3 ( 1.0%)
  round  8 | ##                                         13 ( 4.3%)
  round  9 |                                             2 ( 0.7%)
  round 10 | #                                           5 ( 1.7%)
  round 11 |                                             0 ( 0.0%)
  round 12 | #                                           8 ( 2.7%)
  round 13 | ###                                        25 ( 8.3%)
  round 14 | #######                                    52 (17.3%)
  round 15 | #####                                      35 (11.7%)
  round 16 | #####                                      41 (13.7%)
  round 17 | ##                                         12 ( 4.0%)
  round 18 | #                                           4 ( 1.3%)
  round 19 | ##                                         18 ( 6.0%)
  round 20 | ######                                     48 (16.0%)
  round 21 | ####                                       28 ( 9.3%)
  round 22 | #                                           4 ( 1.3%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3         10          3.33     100          0                3        100          0               3
 2     100      8         20          2.50     100          0                3         58         42               3
 3     100     22         44             2     100          0                3         55         45               4
 4     100     34         72          2.12     100          0                3         46         54             4.5
 5     100     55        154          2.80     100          0                3         44         56             6.5
 6     100     85        232          2.73      99          0                3         39         61               8
 7    99.3    130        452          3.48      99          0                3         36         64              10
 8    98.3    200        601          3.00      96          0                3         33         67              12
 9      94    320        995          3.11      99          0                3         29         71              17
10    93.3    460     1223.5          2.66      98          0                3         27         73              18
11    91.7    690       1837          2.66     100          0                3         23         77              19
12    91.7   1035       2095          2.02      97          0                3         22         78              22
13      89   1553       2972          1.91      91          0                0         21         79              25
14    80.7   2330     3451.5          1.48      79          0                0         20         80              30
15    63.3   3495       8176          2.34      82          0                0         20         80            50.5
16    51.7   5243      11274          2.15      74          0                0         19         81              61
```

## expert bot, cards: greedy
rounds reached: min 15  p10 20  median 22  p90 22  max 23   median run length 176 s
losses: median shortfall 16% of quota; 47% of losses are near misses (<15%); p10 5% p90 29%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             0 ( 0.0%)
  round  7 |                                             0 ( 0.0%)
  round  8 |                                             0 ( 0.0%)
  round  9 |                                             0 ( 0.0%)
  round 10 |                                             0 ( 0.0%)
  round 11 |                                             0 ( 0.0%)
  round 12 |                                             0 ( 0.0%)
  round 15 |                                             3 ( 1.0%)
  round 16 | #                                           6 ( 2.0%)
  round 17 |                                             1 ( 0.3%)
  round 18 |                                             2 ( 0.7%)
  round 19 |                                             2 ( 0.7%)
  round 20 | ###                                        22 ( 7.3%)
  round 21 | #########                                  69 (23.0%)
  round 22 | ##########################                194 (64.7%)
  round 23 |                                             1 ( 0.3%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3         10          3.33     100          0                3        100          0               3
 2     100      8         20          2.50     100          0                3         58         42               3
 3     100     22         58          2.64     100          0                3         61         39               5
 4     100     34        106          3.12     100          0                3         51         49               6
 5     100     55      269.5          4.90     100          0                3         44         56              10
 6     100     85      401.5          4.72     100          0                3         39         61              12
 7     100    130       1772         13.63     100          0                0         33         67              23
 8     100    200     2279.5         11.40     100          0                0         30         70              29
 9     100    320     3996.5         12.49     100          0                0         26         74              41
10     100    460     4796.5         10.43     100          0                0         24         76              45
11     100    690       7367         10.68     100          0                0         21         79              56
12     100   1035     8479.5          8.19     100          0                0         20         80              59
13     100   1553      11729          7.55     100          0                0         20         80              68
14     100   2330      13052          5.60     100          0                0         19         81              75
15     100   3495    17785.5          5.09      99          0                0         20         80              90
16      99   5243      19537          3.73      98          0                0         18         82              94
```

## maestro bot, cards: first
rounds reached: min 12  p10 14  median 18  p90 21  max 22   median run length 144 s
losses: median shortfall 16% of quota; 48% of losses are near misses (<15%); p10 3% p90 32%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             0 ( 0.0%)
  round  7 |                                             0 ( 0.0%)
  round  8 |                                             0 ( 0.0%)
  round  9 |                                             0 ( 0.0%)
  round 10 |                                             0 ( 0.0%)
  round 11 |                                             0 ( 0.0%)
  round 12 |                                             2 ( 0.7%)
  round 13 | #                                           4 ( 1.3%)
  round 14 | ###                                        25 ( 8.3%)
  round 15 | ###                                        24 ( 8.0%)
  round 16 | #######                                    50 (16.7%)
  round 17 | ######                                     42 (14.0%)
  round 18 | ####                                       32 (10.7%)
  round 19 | ###                                        21 ( 7.0%)
  round 20 | #######                                    56 (18.7%)
  round 21 | #####                                      36 (12.0%)
  round 22 | #                                           8 ( 2.7%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3         12             4     100          0                3        100          0               4
 2     100      8         64             8     100          0                0         83         17              10
 3     100     22        127          5.77     100          0              0.5         61         39              11
 4     100     34        195          5.74     100          0                1         47         53              11
 5     100     55        408          7.42     100          0                1         44         56              13
 6     100     85        529          6.22     100          0                1         38         62              14
 7     100    130      891.5          6.86     100          0                1         39         61              17
 8     100    200       1112          5.56     100          0                1         35         65              19
 9     100    320       1584          4.95     100          0                1         35         65            22.5
10     100    460     1911.5          4.16     100          0                1         32         68              23
11     100    690     2741.5          3.97     100          0                1         31         69              33
12     100   1035       3148          3.04      99          0                1         29         71              34
13    99.3   1553       4048          2.61      99          0                1         27         73            38.5
14      98   2330     4646.5          1.99      91          0                1         27         73              43
15    89.7   3495       6732          1.93      91          0                1         26         74              56
16    81.7   5243       7815          1.49      80          0                1         26         74              64
```

## maestro bot, cards: random
rounds reached: min 12  p10 14  median 17  p90 21  max 22   median run length 136 s
losses: median shortfall 15% of quota; 50% of losses are near misses (<15%); p10 3% p90 29%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             0 ( 0.0%)
  round  7 |                                             0 ( 0.0%)
  round  8 |                                             0 ( 0.0%)
  round  9 |                                             0 ( 0.0%)
  round 10 |                                             0 ( 0.0%)
  round 11 |                                             0 ( 0.0%)
  round 12 |                                             3 ( 1.0%)
  round 13 | #                                          11 ( 3.7%)
  round 14 | ####                                       31 (10.3%)
  round 15 | #####                                      39 (13.0%)
  round 16 | #####                                      41 (13.7%)
  round 17 | #####                                      41 (13.7%)
  round 18 | ##                                         18 ( 6.0%)
  round 19 | ##                                         18 ( 6.0%)
  round 20 | #######                                    54 (18.0%)
  round 21 | #####                                      36 (12.0%)
  round 22 | #                                           8 ( 2.7%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3         12             4     100          0                3        100          0               4
 2     100      8         64             8     100          0                0         83         17              10
 3     100     22      126.5          5.75     100          0                0         61         39              11
 4     100     34        194          5.71     100          0                1         46         54              11
 5     100     55      401.5          7.30     100          0                1         44         56              13
 6     100     85        531          6.25     100          0                1         38         62              14
 7     100    130        819          6.30     100          0                1         40         60              17
 8     100    200     1027.5          5.14     100          0                1         36         64              19
 9     100    320     1504.5          4.70     100          0                1         33         67              23
10     100    460     1777.5          3.86     100          0                1         30         70              24
11     100    690       2453          3.56     100          0                1         29         71            28.5
12     100   1035       2814          2.72      99          0                1         27         73              30
13      99   1553       3806          2.45      96          0                2         26         74              37
14    95.3   2330       4148          1.78      89          0                1         26         74            42.5
15      85   3495       6382          1.83      85          0                1         25         75              56
16      72   5243     9264.5          1.77      81          0                1         25         75              69
```

## maestro bot, cards: greedy
rounds reached: min 17  p10 21  median 22  p90 22  max 23   median run length 176 s
losses: median shortfall 14% of quota; 52% of losses are near misses (<15%); p10 3% p90 26%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             0 ( 0.0%)
  round  7 |                                             0 ( 0.0%)
  round  8 |                                             0 ( 0.0%)
  round  9 |                                             0 ( 0.0%)
  round 10 |                                             0 ( 0.0%)
  round 11 |                                             0 ( 0.0%)
  round 12 |                                             0 ( 0.0%)
  round 17 |                                             1 ( 0.3%)
  round 18 | #                                           5 ( 1.7%)
  round 19 |                                             1 ( 0.3%)
  round 20 | #                                           9 ( 3.0%)
  round 21 | ######                                     48 (16.0%)
  round 22 | ###############################           231 (77.0%)
  round 23 | #                                           5 ( 1.7%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3         12             4     100          0                3        100          0               4
 2     100      8         64             8     100          0                0         83         17              10
 3     100     22        165          7.50     100          0                0         61         39              11
 4     100     34      250.5          7.37     100          0                1         45         55              12
 5     100     55      570.5         10.37     100          0                0         44         56              17
 6     100     85        752          8.85     100          0                0         38         62              18
 7     100    130       1745         13.42     100          0                0         36         64              34
 8     100    200       2205         11.03     100          0                0         33         67              38
 9     100    320       4474         13.98     100          0                0         33         67              53
10     100    460       5349         11.63     100          0                0         30         70              59
11     100    690       8409         12.19     100          0                0         31         69              76
12     100   1035       9564          9.24     100          0                0         29         71              80
13     100   1553      13362          8.60     100          0                0         29         71              93
14     100   2330    14854.5          6.38     100          0                0         28         72             101
15     100   3495      19210          5.50     100          0                0         27         73           121.5
16     100   5243      20857          3.98     100          0                0         26         74             123
```

## sprayer bot, cards: first
rounds reached: min 1  p10 2  median 2  p90 2  max 2   median run length 16 s
losses: median shortfall 100% of quota; 0% of losses are near misses (<15%); p10 62% p90 100%
```
  round  1 | ###                                        23 ( 7.7%)
  round  2 | #####################################     277 (92.3%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2      92          0                2        100          0               1
 2    92.3      8          0             0       0          7                0         12         88               1
 3       0     22          -             -       -          -                -          -          -               -
 4       0     34          -             -       -          -                -          -          -               -
 5       0     55          -             -       -          -                -          -          -               -
 6       0     85          -             -       -          -                -          -          -               -
 7       0    130          -             -       -          -                -          -          -               -
 8       0    200          -             -       -          -                -          -          -               -
 9       0    320          -             -       -          -                -          -          -               -
10       0    460          -             -       -          -                -          -          -               -
11       0    690          -             -       -          -                -          -          -               -
12       0   1035          -             -       -          -                -          -          -               -
13       0   1553          -             -       -          -                -          -          -               -
14       0   2330          -             -       -          -                -          -          -               -
15       0   3495          -             -       -          -                -          -          -               -
16       0   5243          -             -       -          -                -          -          -               -
```

## sprayer bot, cards: random
rounds reached: min 1  p10 2  median 2  p90 2  max 2   median run length 16 s
losses: median shortfall 100% of quota; 0% of losses are near misses (<15%); p10 62% p90 100%
```
  round  1 | ###                                        23 ( 7.7%)
  round  2 | #####################################     277 (92.3%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2      92          0                2        100          0               1
 2    92.3      8          0             0       0          7                0         12         88               1
 3       0     22          -             -       -          -                -          -          -               -
 4       0     34          -             -       -          -                -          -          -               -
 5       0     55          -             -       -          -                -          -          -               -
 6       0     85          -             -       -          -                -          -          -               -
 7       0    130          -             -       -          -                -          -          -               -
 8       0    200          -             -       -          -                -          -          -               -
 9       0    320          -             -       -          -                -          -          -               -
10       0    460          -             -       -          -                -          -          -               -
11       0    690          -             -       -          -                -          -          -               -
12       0   1035          -             -       -          -                -          -          -               -
13       0   1553          -             -       -          -                -          -          -               -
14       0   2330          -             -       -          -                -          -          -               -
15       0   3495          -             -       -          -                -          -          -               -
16       0   5243          -             -       -          -                -          -          -               -
```

## sprayer bot, cards: greedy
rounds reached: min 1  p10 2  median 2  p90 2  max 2   median run length 16 s
losses: median shortfall 100% of quota; 0% of losses are near misses (<15%); p10 62% p90 100%
```
  round  1 | ###                                        23 ( 7.7%)
  round  2 | #####################################     277 (92.3%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2      92          0                2        100          0               1
 2    92.3      8          0             0       0          7                0         12         88               1
 3       0     22          -             -       -          -                -          -          -               -
 4       0     34          -             -       -          -                -          -          -               -
 5       0     55          -             -       -          -                -          -          -               -
 6       0     85          -             -       -          -                -          -          -               -
 7       0    130          -             -       -          -                -          -          -               -
 8       0    200          -             -       -          -                -          -          -               -
 9       0    320          -             -       -          -                -          -          -               -
10       0    460          -             -       -          -                -          -          -               -
11       0    690          -             -       -          -                -          -          -               -
12       0   1035          -             -       -          -                -          -          -               -
13       0   1553          -             -       -          -                -          -          -               -
14       0   2330          -             -       -          -                -          -          -               -
15       0   3495          -             -       -          -                -          -          -               -
16       0   5243          -             -       -          -                -          -          -               -
```

## Power-ups
Pick rate is only informative under the random policy (about 33% = chance). 'med rounds' columns compare runs by what happened at their FIRST offer; the fair comparison is 'picked' against 'offered, not picked' (a first offer always contains Blast).

### careless bot, random cards
```
careless/random: 291 of 300 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast      498     162        33%          291                      10   98                    6  193            -    0
aftershock      123      39        32%            0                       -    0                    -    0            7  291
wideEchoes      286      98        34%           84                       6   24                    8   60            7  207
  splitter      263      83        32%           81                       6   32                    8   49            7  210
 longCombo      319     121        38%           89                       4   33                    8   56            7  202
    golden      269      81        30%           83                       6   24                    8   59            7  208
  echoGain      271     101        37%           80                       5   25                    9   55            7  211
  liveGain      284      91        32%           87                       6   28                    7   59          7.5  204
 extraTaps      270      85        31%           78                       8   27                    8   51            7  213
```

### average bot, random cards
```
average/random: 300 of 300 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast      760     252        33%          300                      15  100                   10  200            -    0
aftershock      276      97        35%            0                       -    0                    -    0           12  300
wideEchoes      516     180        35%           87                       5   26                   14   61           12  213
  splitter      465     148        32%           82                    12.5   32                   11   50           11  218
 longCombo      616     205        33%           90                    11.5   34                   10   56           12  210
    golden      491     151        31%           86                      14   25                   13   61           11  214
  echoGain      495     187        38%           82                       5   26                 13.5   56           11  218
  liveGain      491     155        32%           89                       7   29                   13   60           12  211
 extraTaps      534     173        32%           84                       5   28                   13   56           12  216
```

### expert bot, random cards
```
expert/random: 300 of 300 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast      970     322        33%          300                      17  100                   15  200            -    0
aftershock      382     129        34%            0                       -    0                    -    0           16  300
wideEchoes      733     252        34%           87                      14   26                   16   61           16  213
  splitter      658     211        32%           82                      17   32                   16   50           16  218
 longCombo      881     290        33%           90                      14   34                   16   56           16  210
    golden      672     218        32%           86                      17   25                   16   61         15.5  214
  echoGain      708     265        37%           82                      16   26                   16   56           16  218
  liveGain      722     228        32%           89                      13   29                 16.5   60           16  211
 extraTaps      742     241        32%           84                    14.5   28                 15.5   56           16  216
```

### maestro bot, random cards
```
maestro/random: 300 of 300 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast     1050     356        34%          300                      19  100                   17  200            -    0
aftershock      416     144        35%            0                       -    0                    -    0           17  300
wideEchoes      825     276        33%           87                    15.5   26                   17   61           17  213
  splitter      729     237        33%           82                      18   32                   17   50           17  218
 longCombo      988     326        33%           90                      15   34                 18.5   56           17  210
    golden      749     240        32%           86                      17   25                   17   61           17  214
  echoGain      783     288        37%           82                      17   26                   17   56           17  218
  liveGain      794     246        31%           89                      17   29                 18.5   60           17  211
 extraTaps      827     274        33%           84                      16   28                 16.5   56           17  216
```

### sprayer bot, random cards
```
sprayer/random: 0 of 300 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast        0       0          -            0                       -    0                    -    0            -    0
aftershock        0       0          -            0                       -    0                    -    0            -    0
wideEchoes        0       0          -            0                       -    0                    -    0            -    0
  splitter        0       0          -            0                       -    0                    -    0            -    0
 longCombo        0       0          -            0                       -    0                    -    0            -    0
    golden        0       0          -            0                       -    0                    -    0            -    0
  echoGain        0       0          -            0                       -    0                    -    0            -    0
  liveGain        0       0          -            0                       -    0                    -    0            -    0
 extraTaps        0       0          -            0                       -    0                    -    0            -    0
```

### careless bot, greedy cards (look-ahead: best of the offered cards over the next 2 rounds)
```
careless/greedy: 291 of 300 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast      643     322        50%          291                      12  146                   10  145            -    0
aftershock      256      81        32%            0                       -    0                    -    0           12  291
wideEchoes      424      39         9%           84                       8    7                   12   77           12  207
  splitter      370     264        71%           81                       8   53                   12   28           12  210
 longCombo      486     134        28%           89                       8   12                   12   77           12  202
    golden      443     113        26%           83                    11.5   26                   12   57           11  208
  echoGain      408     100        25%           80                     7.5    2                 11.5   78           12  211
  liveGain      432     154        36%           87                    10.5   26                   12   61           12  204
 extraTaps      423      88        21%           78                      12   19                   12   59           11  213
```

### average bot, greedy cards (look-ahead: best of the offered cards over the next 2 rounds)
```
average/greedy: 300 of 300 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast     1197     544        45%          300                      21  171                   21  129            -    0
aftershock      757     164        22%            0                       -    0                    -    0           21  300
wideEchoes     1005      18         2%           87                       -    0                   21   87           21  213
  splitter      665     528        79%           82                      21   73                   20    9           21  218
 longCombo     1126     392        35%           90                       -    0                   21   90           21  210
    golden      949     270        28%           86                      21   47                   21   39           21  214
  echoGain      920     496        54%           82                       -    0                   21   82           21  218
  liveGain      964     311        32%           89                      21    9                   21   80           21  211
 extraTaps     1003     139        14%           84                       -    0                   21   84           21  216
```

### expert bot, greedy cards (look-ahead: best of the offered cards over the next 2 rounds)
```
expert/greedy: 300 of 300 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast     1208     584        48%          300                      22  179                   22  121            -    0
aftershock      785     191        24%            0                       -    0                    -    0           22  300
wideEchoes     1041      28         3%           87                       -    0                   22   87           22  213
  splitter      663     551        83%           82                      22   81                   20    1           22  218
 longCombo     1221     154        13%           90                      22   10                   22   80           22  210
    golden      967     367        38%           86                      21   25                   22   61           22  214
  echoGain      930     578        62%           82                       -    0                   22   82           22  218
  liveGain     1021     358        35%           89                      22    5                   22   84           22  211
 extraTaps      996     133        13%           84                       -    0                   22   84           22  216
```

### maestro bot, greedy cards (look-ahead: best of the offered cards over the next 2 rounds)
```
maestro/greedy: 300 of 300 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast     1244     570        46%          300                      22  130                   22  170            -    0
aftershock      734     212        29%            0                       -    0                    -    0           22  300
wideEchoes     1072      24         2%           87                       -    0                   22   87           22  213
  splitter      702     564        80%           82                      22   82                    -    0           22  218
 longCombo     1248      75         6%           90                      22   11                   22   79           22  210
    golden      935     360        39%           86                      22   42                   22   44           22  214
  echoGain      952     589        62%           82                      22    1                   22   81           22  218
  liveGain     1026     455        44%           89                      22   31                   22   58           22  211
 extraTaps     1036     134        13%           84                      22    3                   22   81           22  216
```

### sprayer bot, greedy cards (look-ahead: best of the offered cards over the next 2 rounds)
```
sprayer/greedy: 0 of 300 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast        0       0          -            0                       -    0                    -    0            -    0
aftershock        0       0          -            0                       -    0                    -    0            -    0
wideEchoes        0       0          -            0                       -    0                    -    0            -    0
  splitter        0       0          -            0                       -    0                    -    0            -    0
 longCombo        0       0          -            0                       -    0                    -    0            -    0
    golden        0       0          -            0                       -    0                    -    0            -    0
  echoGain        0       0          -            0                       -    0                    -    0            -    0
  liveGain        0       0          -            0                       -    0                    -    0            -    0
 extraTaps        0       0          -            0                       -    0                    -    0            -    0
```
