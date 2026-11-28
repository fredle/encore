# Encore simulator report

N = 400 games per (bot, card policy); field height 780; 9 configurations; max rounds 30 (runs that clear that round stop and are counted as capped); 85 s wall time.
Same 400 game seeds are used in every configuration, so layers are identical across bots.
Port checks: self_check PASS; determinism_test PASS

'reached' = round number of the run's last round (the round it lost). Run length = reached x 8 s.
'short med' = median shortfall as a share of the quota at the losing round; 'near<15%' = share of losses short by less than 15% of quota.
'med score<quota @' = first round where the median score of runs that reached it is below quota.

## Summary (all configurations)
```
     bot   cards  min  p10  med  p90  max  capped  med sec  short med  near<15%  med score<quota @
--------  ------  ---  ---  ---  ---  ---  ------  -------  ---------  --------  -----------------
careless   first    1    1   14   17   19       0      112        23%       32%                 16
careless  random    1    1   14   17   19       0      112        25%       30%                 16
careless  greedy    1    1   16   17   18       0      128        25%       28%                 16
 average   first   11   13   15   17   19       0      120        19%       41%                 16
 average  random   10   13   15   17   19       0      120        18%       42%                 16
 average  greedy   13   15   17   17   18       0      136        18%       42%                 17
  expert   first   11   13   15   17   19       0      120        19%       43%                 17
  expert  random    7   13   15   18   19       0      120        20%       40%                 18
  expert  greedy   13   15   17   18   18       0      136        19%       44%                 17
```

## careless bot, cards: first
rounds reached: min 1  p10 1  median 14  p90 17  max 19   median run length 112 s
losses: median shortfall 23% of quota; 32% of losses are near misses (<15%); p10 6% p90 35%
```
  round  1 | ##########                                 98 (24.5%)
  round  2 |                                             1 ( 0.2%)
  round  3 |                                             1 ( 0.2%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             0 ( 0.0%)
  round  7 |                                             0 ( 0.0%)
  round  8 |                                             0 ( 0.0%)
  round  9 |                                             0 ( 0.0%)
  round 10 |                                             0 ( 0.0%)
  round 11 |                                             3 ( 0.8%)
  round 12 | ###                                        28 ( 7.0%)
  round 13 | ##                                         21 ( 5.2%)
  round 14 | ######                                     59 (14.8%)
  round 15 | ####                                       42 (10.5%)
  round 16 | ########                                   84 (21.0%)
  round 17 | ####                                       37 ( 9.2%)
  round 18 | ##                                         24 ( 6.0%)
  round 19 |                                             2 ( 0.5%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      4          6          1.50      76          0                2        100          0               2
 2    75.5      6         19          3.17     100          1                0         68         32               4
 3    75.2     11         61          5.55     100          2                0         56         44               7
 4      75     18        145          8.06     100          3                0         46         54              12
 5      75     30        348         11.60     100          5                0         40         60              26
 6      75     50      533.5         10.67     100          7                0         36         64              37
 7      75     85      821.5          9.66     100         10                0         33         67              49
 8      75    144     1047.5          7.27     100         12                0         29         71            59.5
 9      75    245       1486          6.07     100         15                0         28         72            69.5
10      75    416       1767          4.25     100       17.5                0         25         75              79
11      75    706     2581.5          3.66      99       19.5                0         22         78              96
12    74.2   1200       3068          2.56      91         20                0         20         80             112
13    67.2   2040       4391          2.15      92         10                0         19         81             152
14      62   3467       5107          1.47      76       11.5                0         18         82           166.5
15    47.2   5894       7691          1.30      78         14                0         18         82             185
16    36.8  10019       9023          0.90      43         16                0         16         84             461
```

## careless bot, cards: random
rounds reached: min 1  p10 1  median 14  p90 17  max 19   median run length 112 s
losses: median shortfall 25% of quota; 30% of losses are near misses (<15%); p10 7% p90 35%
```
  round  1 | ##########                                 98 (24.5%)
  round  2 |                                             1 ( 0.2%)
  round  3 |                                             3 ( 0.8%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             0 ( 0.0%)
  round  7 |                                             0 ( 0.0%)
  round  8 |                                             0 ( 0.0%)
  round  9 |                                             0 ( 0.0%)
  round 10 |                                             0 ( 0.0%)
  round 11 |                                             4 ( 1.0%)
  round 12 | ##                                         20 ( 5.0%)
  round 13 | ##                                         24 ( 6.0%)
  round 14 | #######                                    73 (18.2%)
  round 15 | ######                                     59 (14.8%)
  round 16 | #######                                    66 (16.5%)
  round 17 | ###                                        29 ( 7.2%)
  round 18 | ##                                         20 ( 5.0%)
  round 19 |                                             3 ( 0.8%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      4          6          1.50      76          0                2        100          0               2
 2    75.5      6         19          3.17     100          1                0         68         32               4
 3    75.2     11         62          5.64      99          2                0         56         44               7
 4    74.5     18      149.5          8.31     100          3                0         46         54              13
 5    74.5     30      321.5         10.72     100          4                0         40         60              26
 6    74.5     50        465          9.30     100          6                0         35         65              38
 7    74.5     85        746          8.78     100          8                0         32         68            49.5
 8    74.5    144        959          6.66     100         10                0         30         70              59
 9    74.5    245       1356          5.53     100         14                0         25         75            69.5
10    74.5    416       1594          3.83     100         16                0         23         77              80
11    74.5    706     2259.5          3.20      99         18                0         23         77             103
12    73.5   1200       2604          2.17      93       18.5                0         21         79           119.5
13    68.5   2040     3905.5          1.91      91         19                0         20         80             152
14    62.5   3467     4661.5          1.34      71       19.5                0         18         82             169
15    44.2   5894       6990          1.19      67         19                0         17         83             295
16    29.5  10019       9391          0.94      44         20                0         17         83           507.5
```

## careless bot, cards: greedy
rounds reached: min 1  p10 1  median 16  p90 17  max 18   median run length 128 s
losses: median shortfall 25% of quota; 28% of losses are near misses (<15%); p10 6% p90 35%
```
  round  1 | ##########                                 98 (24.5%)
  round  2 |                                             1 ( 0.2%)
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
  round 13 |                                             2 ( 0.5%)
  round 14 | ##                                         23 ( 5.8%)
  round 15 | #####                                      46 (11.5%)
  round 16 | ##############                            135 (33.8%)
  round 17 | #########                                  89 (22.2%)
  round 18 | #                                           6 ( 1.5%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      4          6          1.50      76          0                2        100          0               2
 2    75.5      6         19          3.17     100          1                0         68         32               4
 3    75.2     11         70          6.36     100          2                0         49         51               7
 4    75.2     18        174          9.67     100          3                0         39         61              14
 5    75.2     30        403         13.43     100          5                0         30         70              26
 6    75.2     50        581         11.62     100          7                0         26         74              36
 7    75.2     85        995         11.71     100          8                0         20         80              46
 8    75.2    144       1288          8.94     100         10                0         18         82              57
 9    75.2    245       1924          7.85     100          5                0         15         85              69
10    75.2    416       2331          5.60     100          3                0         14         86              79
11    75.2    706       3376          4.78     100          2                0         12         88              92
12    75.2   1200       3964          3.30     100          2                0         10         90             107
13    75.2   2040       5175          2.54      99          1                1          9         91             130
14    74.8   3467       5839          1.68      92          1                2          9         91             148
15      69   5894     7926.5          1.34      83          1                3          8         92           174.5
16    57.5  10019       9415          0.94      41        0.5                3          7         93             193
```

## average bot, cards: first
rounds reached: min 11  p10 13  median 15  p90 17  max 19   median run length 120 s
losses: median shortfall 19% of quota; 41% of losses are near misses (<15%); p10 4% p90 34%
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
  round 11 |                                             5 ( 1.2%)
  round 12 | ##                                         17 ( 4.2%)
  round 13 | #####                                      47 (11.8%)
  round 14 | ########                                   75 (18.8%)
  round 15 | #######                                    69 (17.2%)
  round 16 | ##########                                100 (25.0%)
  round 17 | #####                                      50 (12.5%)
  round 18 | ###                                        30 ( 7.5%)
  round 19 | #                                           7 ( 1.8%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      4          6          1.50     100          0                3        100          0               1
 2     100      6         22          3.67     100          0                3         53         47               3
 3     100     11         72          6.55     100          0                3         41         59               7
 4     100     18        171          9.50     100          0                3         32         68              13
 5     100     30      363.5         12.12     100          0                4         29         71              27
 6     100     50      569.5         11.39     100          0                4         25         75              43
 7     100     85        907         10.67     100          0                5         24         76            60.5
 8     100    144       1108          7.69     100          1                5         21         79              74
 9     100    245       1576          6.43     100          1                6         19         81              89
10     100    416       1818          4.37     100          1                6         17         83             104
11     100    706       2603          3.69      99          2                8         16         84             120
12    98.8   1200       3101          2.58      96          2                8         14         86             136
13    94.5   2040     4305.5          2.11      88          2               11         13         87             153
14    82.8   3467       5165          1.49      77          2               11         11         89             169
15      64   5894     7395.5          1.25      73        4.5               12         10         90             185
16    46.8  10019       9464          0.94      47          6               12          8         92             295
```

## average bot, cards: random
rounds reached: min 10  p10 13  median 15  p90 17  max 19   median run length 120 s
losses: median shortfall 18% of quota; 42% of losses are near misses (<15%); p10 4% p90 34%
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
  round 10 |                                             2 ( 0.5%)
  round 11 |                                             5 ( 1.2%)
  round 12 | #                                          14 ( 3.5%)
  round 13 | #####                                      52 (13.0%)
  round 14 | ##########                                102 (25.5%)
  round 15 | ######                                     57 (14.2%)
  round 16 | #########                                  87 (21.8%)
  round 17 | ####                                       43 (10.8%)
  round 18 | ###                                        34 ( 8.5%)
  round 19 |                                             4 ( 1.0%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      4          6          1.50     100          0                3        100          0               1
 2     100      6         22          3.67     100          0                3         53         47               3
 3     100     11         71          6.45     100          0                3         42         58               7
 4     100     18        171          9.50     100          0                3         33         67              14
 5     100     30        355         11.83     100          0                4         29         71              30
 6     100     50        465          9.30     100          0                4         24         76              48
 7     100     85        805          9.47     100          0                5         23         77              62
 8     100    144       1014          7.04     100          1                5         20         80              75
 9     100    245     1450.5          5.92     100          1                5         20         80              89
10     100    416       1744          4.19     100          1                6         17         83             104
11    99.5    706     2382.5          3.37      99          2                7         17         83             120
12    98.2   1200       2770          2.31      96          1                8         14         86             136
13    94.8   2040       4059          1.99      86          3                9         14         86             153
14    81.8   3467       4875          1.41      69          3               10         12         88             169
15    56.2   5894       7623          1.29      75          7               11         10         90             255
16      42  10019     9735.5          0.97      48          7               11          8         92           322.5
```

## average bot, cards: greedy
rounds reached: min 13  p10 15  median 17  p90 17  max 18   median run length 136 s
losses: median shortfall 18% of quota; 42% of losses are near misses (<15%); p10 4% p90 33%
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
  round 13 |                                             2 ( 0.5%)
  round 14 | ###                                        27 ( 6.8%)
  round 15 | ####                                       39 ( 9.8%)
  round 16 | #############                             129 (32.2%)
  round 17 | #################                         170 (42.5%)
  round 18 | ###                                        33 ( 8.2%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      4          6          1.50     100          0                3        100          0               1
 2     100      6         22          3.67     100          0                3         53         47               3
 3     100     11       91.5          8.32     100          0                3         33         67               7
 4     100     18        235         13.06     100          0                3         25         75              14
 5     100     30        517         17.23     100          0                4         18         82              28
 6     100     50        729         14.58     100          0                4         15         85              47
 7     100     85       1255         14.76     100          0                5         11         89              62
 8     100    144       1577         10.95     100          0                6         10         90              74
 9     100    245       2363          9.64     100          0                8          8         92              89
10     100    416     2789.5          6.71     100          0               10          7         93             104
11     100    706       4078          5.78     100          0               11          6         94             120
12     100   1200       4723          3.94     100          0               11          5         95             136
13     100   2040     5964.5          2.92     100          0               13          5         95             152
14    99.5   3467     6630.5          1.91      93          0               13          4         96             168
15    92.8   5894       9354          1.59      89          0               14          3         97             184
16      83  10019    10857.5          1.08      61          0               14          3         97             200
```

## expert bot, cards: first
rounds reached: min 11  p10 13  median 15  p90 17  max 19   median run length 120 s
losses: median shortfall 19% of quota; 43% of losses are near misses (<15%); p10 4% p90 36%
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
  round 11 | #                                          12 ( 3.0%)
  round 12 | ##                                         24 ( 6.0%)
  round 13 | ####                                       40 (10.0%)
  round 14 | ########                                   81 (20.2%)
  round 15 | ######                                     59 (14.8%)
  round 16 | #########                                  90 (22.5%)
  round 17 | ######                                     55 (13.8%)
  round 18 | ###                                        34 ( 8.5%)
  round 19 |                                             5 ( 1.2%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      4          7          1.75     100          0                3        100          0               2
 2     100      6         34          5.67     100          0                3         53         47               6
 3     100     11        129         11.73     100          0                3         41         59              12
 4     100     18        255         14.17     100          0                3         31         69              30
 5     100     30        461         15.37     100          0                3         28         72              40
 6     100     50        662         13.24     100          0                3         24         76              51
 7     100     85      991.5         11.66     100          0                5         23         77              63
 8     100    144       1191          8.27     100          0                5         21         79              76
 9     100    245     1637.5          6.68     100          0                5         20         80              90
10     100    416       1879          4.52     100          0                5         18         82             105
11     100    706       2560          3.63      97          0                5         18         82             121
12      97   1200       3074          2.56      94          0                5         16         84             137
13      91   2040       4455          2.18      89          0              6.5         15         85             153
14      81   3467       5357          1.55      75          0                7         14         86             169
15    60.8   5894       8023          1.36      76          0                7         14         86             185
16      46  10019    10247.5          1.02      51          0                7         12         88           566.5
```

## expert bot, cards: random
rounds reached: min 7  p10 13  median 15  p90 18  max 19   median run length 120 s
losses: median shortfall 20% of quota; 40% of losses are near misses (<15%); p10 5% p90 36%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             0 ( 0.0%)
  round  7 |                                             2 ( 0.5%)
  round  8 |                                             0 ( 0.0%)
  round  9 |                                             2 ( 0.5%)
  round 10 |                                             2 ( 0.5%)
  round 11 | #                                           8 ( 2.0%)
  round 12 | ##                                         15 ( 3.8%)
  round 13 | #####                                      54 (13.5%)
  round 14 | #########                                  92 (23.0%)
  round 15 | #####                                      52 (13.0%)
  round 16 | #########                                  86 (21.5%)
  round 17 | ####                                       43 (10.8%)
  round 18 | ####                                       38 ( 9.5%)
  round 19 | #                                           6 ( 1.5%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      4          7          1.75     100          0                3        100          0               2
 2     100      6         34          5.67     100          0                3         53         47               6
 3     100     11        127         11.55     100          0                3         42         58              13
 4     100     18        255         14.17     100          0                3         31         69              30
 5     100     30        377         12.57     100          0                5         27         73              40
 6     100     50        520         10.40     100          0                5         23         77              51
 7     100     85        848          9.98     100          0                5         22         78              63
 8    99.5    144     1094.5          7.60     100          0                5         21         79              76
 9    99.5    245       1491          6.09      99          0                5         21         79              90
10      99    416       1796          4.32      99          0                5         19         81             105
11    98.5    706       2457          3.48      98          0                5         19         81             121
12    96.5   1200       2810          2.34      96          0                5         17         83             137
13    92.8   2040       4160          2.04      85          0                5         17         83             153
14    79.2   3467       5017          1.45      71          0                5         15         85             169
15    56.2   5894       7903          1.34      77          0                5         15         85             441
16    43.2  10019      10082          1.01      50          0                7         14         86             563
```

## expert bot, cards: greedy
rounds reached: min 13  p10 15  median 17  p90 18  max 18   median run length 136 s
losses: median shortfall 19% of quota; 44% of losses are near misses (<15%); p10 4% p90 34%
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
  round 13 |                                             3 ( 0.8%)
  round 14 | ##                                         24 ( 6.0%)
  round 15 | ####                                       41 (10.2%)
  round 16 | ############                              125 (31.2%)
  round 17 | ################                          161 (40.2%)
  round 18 | #####                                      46 (11.5%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      4          7          1.75     100          0                3        100          0               2
 2     100      6         34          5.67     100          0                3         53         47               6
 3     100     11        165            15     100          0                3         33         67              13
 4     100     18        255         14.17     100          0                3         24         76              30
 5     100     30        610         20.33     100          0                3         17         83              40
 6     100     50        820         16.40     100          0                3         14         86              51
 7     100     85       1364         16.05     100          0                6         11         89              63
 8     100    144       1677         11.65     100          0                7          9         91              76
 9     100    245       2452         10.01     100          0                9          7         93              90
10     100    416       2895          6.96     100          0               10          7         93             105
11     100    706       4211          5.96     100          0               12          5         95             121
12     100   1200     4929.5          4.11     100          0               13          5         95             137
13     100   2040     6285.5          3.08      99          0               14          4         96             153
14    99.2   3467       6796          1.96      94          0               15          3         97             169
15    93.2   5894       9897          1.68      89          0               16          3         97             185
16      83  10019      11217          1.12      62          0               16          2         98             201
```

## Power-ups
Pick rate is only informative under the random policy (about 33% = chance). 'med rounds' columns compare runs by what happened at their FIRST offer; the fair comparison is 'picked' against 'offered, not picked' (a first offer always contains Blast).

### careless bot, random cards
```
careless/random: 301 of 400 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast      930     319        34%          301                      15  105                   15  196            -    0
aftershock      334     113        34%            0                       -    0                    -    0           15  301
wideEchoes      672     222        33%           85                      14   23                   15   62           15  216
  splitter      646     212        33%           93                      15   33                   15   60           15  208
 longCombo      784     264        34%           94                      14   34                   15   60           15  207
    golden      616     184        30%           76                      16   26                   15   50           15  225
  echoGain      647     228        35%           82                      15   20                   15   62           15  219
  liveGain      677     224        33%           89                      15   31                   15   58           15  212
 extraTaps      691     233        34%           83                      14   29                 14.5   54           15  218
```

### average bot, random cards
```
average/random: 400 of 400 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast     1257     426        34%          400                      15  133                   15  267            -    0
aftershock      430     148        34%            0                       -    0                    -    0           15  400
wideEchoes      917     314        34%          113                      14   38                   15   75           15  287
  splitter      864     281        33%          116                      16   41                   15   75           15  284
 longCombo     1061     357        34%          128                      14   48                   15   80           15  272
    golden      826     259        31%          102                      16   31                   15   71           15  298
  echoGain      877     306        35%          113                      16   31                   15   82           15  287
  liveGain      901     299        33%          117                      15   39                 15.5   78           15  283
 extraTaps      928     297        32%          111                      14   39                   14   72           15  289
```

### expert bot, random cards
```
expert/random: 400 of 400 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast     1255     423        34%          400                      15  133                   15  267            -    0
aftershock      431     148        34%            0                       -    0                    -    0           15  400
wideEchoes      924     314        34%          113                      14   38                   15   75           15  287
  splitter      856     280        33%          116                      16   41                   15   75           15  284
 longCombo     1058     359        34%          128                      14   48                   15   80           15  272
    golden      828     258        31%          102                      16   31                   15   71           15  298
  echoGain      868     307        35%          113                      16   31                   15   82           15  287
  liveGain      898     297        33%          117                      15   39                   16   78           15  283
 extraTaps      925     295        32%          111                      14   39                 14.5   72           15  289
```

### careless bot, greedy cards (what the priority list picks)
```
careless/greedy: 301 of 400 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast     1045     348        33%          301                      16   95                   16  206            -    0
aftershock      328     117        36%            0                       -    0                    -    0           16  301
wideEchoes      745       0         0%           85                       -    0                   16   85           16  216
  splitter      779       0         0%           93                       -    0                   16   93           16  208
 longCombo      848     502        59%           94                      16   69                   16   25           16  207
    golden      608     422        69%           76                      16   55                   17   21           16  225
  echoGain      662     662       100%           82                      16   82                    -    0           16  219
  liveGain      773      54         7%           89                       -    0                   16   89           16  212
 extraTaps      743      72        10%           83                       -    0                   16   83           16  218
```

### average bot, greedy cards (what the priority list picks)
```
average/greedy: 400 of 400 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast     1436     488        34%          400                      16  122                   17  278            -    0
aftershock      458     166        36%            0                       -    0                    -    0           17  400
wideEchoes     1020       0         0%          113                       -    0                   16  113           17  287
  splitter     1069       0         0%          116                       -    0                   16  116           17  284
 longCombo     1168     684        59%          128                      16   89                   17   39           17  272
    golden      814     583        72%          102                      17   76                   17   26           16  298
  echoGain      890     890       100%          113                      17  113                    -    0           16  287
  liveGain     1052      70         7%          117                       -    0                   17  117           16  283
 extraTaps     1015      93         9%          111                       -    0                   16  111           17  289
```

### expert bot, greedy cards (what the priority list picks)
```
expert/greedy: 400 of 400 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast     1438     491        34%          400                      16  122                   17  278            -    0
aftershock      461     167        36%            0                       -    0                    -    0           17  400
wideEchoes     1024       0         0%          113                       -    0                   16  113           17  287
  splitter     1072       0         0%          116                       -    0                   16  116           17  284
 longCombo     1167     684        59%          128                      16   89                   17   39           17  272
    golden      814     582        71%          102                      17   76                   17   26           16  298
  echoGain      892     892       100%          113                      17  113                    -    0           16  287
  liveGain     1056      71         7%          117                       -    0                   17  117           17  283
 extraTaps     1016      93         9%          111                       -    0                   16  111           17  289
```
