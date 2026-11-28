# Encore simulator report

## Before vs after (quota table + x1.5 growth, leaks cost 10% of quota, card rebalance)
'Before' = the previous report (old rules). 'After' = this run, random cards unless the row says greedy. 'greedy' is now a look-ahead policy (plays the next 2 rounds with each offered card on a copy of the game and keeps the best); the old fixed priority list is 'priority' in bots.py.
```
                             target            goal                                       before                                                       after
-----------------------------------  --------------  -------------------------------------------  ----------------------------------------------------------
             careless round 1 clear          >= 95%                                          76%                                                         96%
             median rounds careless             6-9                                           14                                                           8
              median rounds average           11-14                                           15                                                           9
               median rounds expert  >= average + 2                                           15                                                          12
            average r3-9 clear rate     85-97% each                                      99-100%                                                     75-100%
       average r3-9 med score/quota         1.2-2.5                                     5.6-11.8                                                   1.29-1.61
      losses <15% short (avg / exp)          >= 45%                                    42% / 40%                                                   55% / 36%
      average median run length (s)          90-130                                          120                                                          72
             greedy - random median         <= ~1.5                               2 (fixed list)                careless 10; average 11; expert 7; maestro 6
greedy pick rate range when offered  no 0%, no 100%  Echo Gain 100%, Wide Echoes 0%, Splitter 0%  careless 5-82%; average 2-82%; expert 5-74%; maestro 4-77%
   max |first-pick median - median|           <= ~2                                         <= 1                careless 4; average 3; expert 3.5; maestro 2
```

N = 200 games per (bot, card policy); field height 780; 12 configurations; max rounds 30 (runs that clear that round stop and are counted as capped); 148 s wall time.
Same 200 game seeds are used in every configuration, so layers are identical across bots.
Port checks: self_check PASS; determinism_test PASS

'reached' = round number of the run's last round (the round it lost). Run length = reached x 8 s.
'short med' = median shortfall as a share of the quota at the losing round; 'near<15%' = share of losses short by less than 15% of quota.
'med score<quota @' = first round where the median score of runs that reached it is below quota.

## Summary (all configurations)
```
     bot   cards  min  p10  med   p90  max  capped  med sec  short med  near<15%  med score<quota @
--------  ------  ---  ---  ---  ----  ---  ------  -------  ---------  --------  -----------------
careless   first    1    4    8    17   20       0       64        33%       22%                 18
careless  random    1    4    8  17.1   20       0       64        30%       32%                 19
careless  greedy    1    6   18    20   21       0      144        25%       32%                 20
 average   first    4    5    9    19   21       0       72        15%       49%                 20
 average  random    4    5    9    19   21       0       72        13%       55%                 20
 average  greedy    6   10   20    21   22       0      160        17%       46%                 20
  expert   first    6    8   12    18   20       0       96        20%       36%                 18
  expert  random    6    8   12    18   20       0       96        23%       36%                 18
  expert  greedy    6   10   19    20   21       0      152        23%       34%                 20
 maestro   first    9   13   16    20   22       0      128        16%       46%                 20
 maestro  random    8   13   16    20   22       0      128        17%       42%                 20
 maestro  greedy   14   20   22    22   22       0      176        15%       50%                 22
```

## careless bot, cards: first
rounds reached: min 1  p10 4  median 8  p90 17  max 20   median run length 64 s
losses: median shortfall 33% of quota; 22% of losses are near misses (<15%); p10 7% p90 98%
```
  round  1 | ##                                          8 ( 4.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 | #                                           3 ( 1.5%)
  round  4 | ###                                        15 ( 7.5%)
  round  5 | ##                                         12 ( 6.0%)
  round  6 | ####                                       21 (10.5%)
  round  7 | #####                                      23 (11.5%)
  round  8 | ####                                       20 (10.0%)
  round  9 | #                                           6 ( 3.0%)
  round 10 | ##                                         12 ( 6.0%)
  round 11 | ###                                        13 ( 6.5%)
  round 12 | ###                                        14 ( 7.0%)
  round 13 | ##                                         10 ( 5.0%)
  round 14 | ##                                         12 ( 6.0%)
  round 15 | #                                           5 ( 2.5%)
  round 16 | #                                           3 ( 1.5%)
  round 17 | #                                           5 ( 2.5%)
  round 18 | ##                                         10 ( 5.0%)
  round 19 | #                                           6 ( 3.0%)
  round 20 |                                             2 ( 1.0%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2      96          0                3        100          0               1
 2      96      8         15          1.88     100          1                0         73         27             2.5
 3      96     18         38          2.11      98          1                0         62         38               4
 4    94.5     32         59          1.84      92          2                0         51         49               5
 5      87     55        129          2.35      93          3                0         43         57               6
 6      81     85        180          2.12      87          4                0         40         60               7
 7    70.5    130        289          2.22      84          2                0         35         65               8
 8      59    200        430          2.15      83          1                0         35         65              10
 9      49    320      668.5          2.09      94          0                2         28         72              10
10      46    520        948          1.82      87          0                2         29         71              13
11      40    780     1256.5          1.61      84          0                4         26         74              13
12    33.5   1170       1914          1.64      79          0                3         24         76              16
13    26.5   1755       4249          2.42      81          0                3         22         78              20
14    21.5   2633       5451          2.07      72          0                3         20         80              25
15    15.5   3950       8870          2.25      84          0                2         19         81              28
16      13   5925     8141.5          1.37      88          0              2.5         17         83            34.5
```

## careless bot, cards: random
rounds reached: min 1  p10 4  median 8  p90 17.1  max 20   median run length 64 s
losses: median shortfall 30% of quota; 32% of losses are near misses (<15%); p10 3% p90 89%
```
  round  1 | ##                                          8 ( 4.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 | #                                           4 ( 2.0%)
  round  4 | ###                                        13 ( 6.5%)
  round  5 | ##                                         11 ( 5.5%)
  round  6 | ######                                     30 (15.0%)
  round  7 | ####                                       18 ( 9.0%)
  round  8 | ####                                       21 (10.5%)
  round  9 | ##                                          9 ( 4.5%)
  round 10 | ####                                       18 ( 9.0%)
  round 11 | ##                                         10 ( 5.0%)
  round 12 | ###                                        15 ( 7.5%)
  round 13 | ##                                          8 ( 4.0%)
  round 14 | #                                           4 ( 2.0%)
  round 15 |                                             2 ( 1.0%)
  round 16 | #                                           3 ( 1.5%)
  round 17 | #                                           6 ( 3.0%)
  round 18 | #                                           6 ( 3.0%)
  round 19 | ##                                         10 ( 5.0%)
  round 20 | #                                           4 ( 2.0%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2      96          0                3        100          0               1
 2      96      8         15          1.88     100          1                0         73         27             2.5
 3      96     18       39.5          2.19      98          1                0         63         37               4
 4      94     32         59          1.84      93          2                0         52         48               5
 5    87.5     55        125          2.27      94          2                0         44         56               6
 6      82     85        165          1.94      82          3                0         39         61               7
 7      67    130        288          2.22      87          1                0         36         64               8
 8      58    200      417.5          2.09      82          1                2         35         65               9
 9    47.5    320        735          2.30      91          0                2         28         72              12
10      43    520        870          1.67      79          0              3.5         28         72              11
11      34    780     1513.5          1.94      85          0                4         22         78              14
12      29   1170     2262.5          1.93      74          0              1.5         21         79            17.5
13    21.5   1755       5522          3.15      81          0                0         22         78              25
14    17.5   2633       6354          2.41      89          0                0         20         80              33
15    15.5   3950       7726          1.96      94          0                1         22         78              33
16    14.5   5925       8961          1.51      90          0                1         20         80              33
```

## careless bot, cards: greedy
rounds reached: min 1  p10 6  median 18  p90 20  max 21   median run length 144 s
losses: median shortfall 25% of quota; 32% of losses are near misses (<15%); p10 4% p90 55%
```
  round  1 | ##                                          8 ( 4.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 | #                                           6 ( 3.0%)
  round  5 |                                             2 ( 1.0%)
  round  6 | ##                                         10 ( 5.0%)
  round  7 | #                                           4 ( 2.0%)
  round  8 | ##                                          9 ( 4.5%)
  round  9 | #                                           3 ( 1.5%)
  round 10 | #                                           3 ( 1.5%)
  round 11 |                                             1 ( 0.5%)
  round 12 | ##                                          8 ( 4.0%)
  round 13 |                                             2 ( 1.0%)
  round 14 | ##                                          8 ( 4.0%)
  round 16 | #                                           5 ( 2.5%)
  round 17 | #                                           6 ( 3.0%)
  round 18 | ######                                     30 (15.0%)
  round 19 | ######                                     29 (14.5%)
  round 20 | ##########                                 52 (26.0%)
  round 21 | ###                                        14 ( 7.0%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2      96          0                3        100          0               1
 2      96      8         15          1.88     100          1                0         73         27             2.5
 3      96     18       49.5          2.75     100          1                0         64         36             4.5
 4      96     32         78          2.44      97          1                0         54         46               5
 5      93     55      199.5          3.63      99          2                0         41         59               8
 6      92     85      275.5          3.24      95          2                0         37         63               8
 7      87    130        657          5.05      98          2                0         30         70              12
 8      85    200        844          4.22      95          3                0         28         72            12.5
 9    80.5    320       2488          7.78      98          3                0         26         74              18
10      79    520       2882          5.54      98        3.5                0         24         76              18
11    77.5    780       4906          6.29      99          3                0         22         78              24
12      77   1170       5120          4.38      95          2                0         21         79              25
13      73   1755       7981          4.55      99          1                0         22         78              34
14      72   2633       8526          3.24      94          1                0         21         79              33
15      68   3950    12167.5          3.08     100          0                0         21         79              42
16      68   5925    12665.5          2.14      96          0                0         21         79              42
```

## average bot, cards: first
rounds reached: min 4  p10 5  median 9  p90 19  max 21   median run length 72 s
losses: median shortfall 15% of quota; 49% of losses are near misses (<15%); p10 3% p90 48%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 | ##                                          8 ( 4.0%)
  round  5 | ###                                        16 ( 8.0%)
  round  6 | ######                                     29 (14.5%)
  round  7 | ###                                        17 ( 8.5%)
  round  8 | #####                                      24 (12.0%)
  round  9 | ####                                       18 ( 9.0%)
  round 10 | ########                                   41 (20.5%)
  round 11 | ##                                          8 ( 4.0%)
  round 12 | #                                           3 ( 1.5%)
  round 13 |                                             2 ( 1.0%)
  round 15 |                                             1 ( 0.5%)
  round 16 |                                             1 ( 0.5%)
  round 17 |                                             1 ( 0.5%)
  round 18 | #                                           5 ( 2.5%)
  round 19 | ###                                        13 ( 6.5%)
  round 20 | ##                                         10 ( 5.0%)
  round 21 | #                                           3 ( 1.5%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2     100          0                3        100          0               1
 2     100      8         14          1.75     100          0                3         55         45               2
 3     100     18         30          1.67     100          0                3         45         55               2
 4     100     32         48          1.50      96          0                3         38         62               3
 5      96     55       84.5          1.54      92          0                4         34         66               3
 6      88     85        117          1.38      84          0                5         28         72               3
 7    73.5    130        208          1.60      88          0                5         26         74               4
 8      65    200      279.5          1.40      82          0                4         24         76               5
 9      53    320        484          1.51      83          0                3         24         76               7
10      44    520      542.5          1.04      53          0                0         22         78             8.5
11    23.5    780       5404          6.93      83          0                0         21         79              25
12    19.5   1170       6493          5.55      92          0                0         21         79              32
13      18   1755       8786          5.01      94          0                0         21         79              43
14      17   2633      10418          3.96     100          0                0         20         80              41
15      17   3950    12464.5          3.16      97          0              1.5         22         78              56
16    16.5   5925      13765          2.32      97          0                2         19         81              56
```

## average bot, cards: random
rounds reached: min 4  p10 5  median 9  p90 19  max 21   median run length 72 s
losses: median shortfall 13% of quota; 55% of losses are near misses (<15%); p10 3% p90 44%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 | ##                                         11 ( 5.5%)
  round  5 | #####                                      23 (11.5%)
  round  6 | ####                                       21 (10.5%)
  round  7 | ####                                       21 (10.5%)
  round  8 | ####                                       19 ( 9.5%)
  round  9 | #####                                      26 (13.0%)
  round 10 | #######                                    35 (17.5%)
  round 11 | ##                                         11 ( 5.5%)
  round 12 | #                                           5 ( 2.5%)
  round 13 |                                             1 ( 0.5%)
  round 15 |                                             1 ( 0.5%)
  round 16 |                                             1 ( 0.5%)
  round 18 | #                                           4 ( 2.0%)
  round 19 | ##                                          8 ( 4.0%)
  round 20 | ##                                         11 ( 5.5%)
  round 21 |                                             2 ( 1.0%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2     100          0                3        100          0               1
 2     100      8         14          1.75     100          0                3         55         45               2
 3     100     18         29          1.61     100          0                3         45         55               2
 4     100     32         46          1.44      94          0                3         38         62               2
 5    94.5     55         87          1.58      88          0                5         34         66               3
 6      83     85      116.5          1.37      87          0                6         28         72               3
 7    72.5    130        198          1.52      86          0                7         27         73               4
 8      62    200        258          1.29      85          0              7.5         24         76               5
 9    52.5    320        414          1.29      75          0                7         24         76               7
10    39.5    520        562          1.08      56          0                2         20         80               8
11      22    780       4104          5.26      75          0                0         20         80            18.5
12    16.5   1170       6321          5.40      85          0                0         20         80              18
13      14   1755       8114          4.62      96          0                0         23         77            35.5
14    13.5   2633      10030          3.81     100          0                0         21         79              37
15    13.5   3950      12975          3.28      96          0                0         24         76              46
16      13   5925      14339          2.42      96          0                0         23         77            51.5
```

## average bot, cards: greedy
rounds reached: min 6  p10 10  median 20  p90 21  max 22   median run length 160 s
losses: median shortfall 17% of quota; 46% of losses are near misses (<15%); p10 2% p90 41%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             1 ( 0.5%)
  round  7 |                                             1 ( 0.5%)
  round  8 | #                                           4 ( 2.0%)
  round  9 |                                             2 ( 1.0%)
  round 10 | ######                                     28 (14.0%)
  round 11 | ##                                          9 ( 4.5%)
  round 12 | ##                                          8 ( 4.0%)
  round 13 |                                             2 ( 1.0%)
  round 14 |                                             1 ( 0.5%)
  round 18 | #                                           4 ( 2.0%)
  round 19 | ###                                        14 ( 7.0%)
  round 20 | #############                              65 (32.5%)
  round 21 | ##########                                 49 (24.5%)
  round 22 | ##                                         12 ( 6.0%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3          6             2     100          0                3        100          0               1
 2     100      8         14          1.75     100          0                3         55         45               2
 3     100     18       37.5          2.08     100          0                4         51         49               3
 4     100     32       58.5          1.83     100          0                5         40         60               3
 5     100     55      122.5          2.23     100          0                4         34         66               4
 6     100     85        171          2.01     100          0                5         29         71               5
 7    99.5    130        652          5.02      99          0                0         27         73               9
 8      99    200        885          4.42      98          0                0         24         76               9
 9      97    320     2926.5          9.15      99          0                0         23         77              16
10      96    520     3587.5          6.90      85          0                0         22         78              18
11      82    780       6776          8.69      95          0                0         23         77              33
12    77.5   1170       7740          6.62      95          0                0         22         78              35
13    73.5   1755      11190          6.38      99          0                0         23         77              47
14    72.5   2633      12374          4.70      99          0                0         22         78              47
15      72   3950    16680.5          4.22     100          0                1         24         76              61
16      72   5925    17515.5          2.96     100          0                1         22         78            63.5
```

## expert bot, cards: first
rounds reached: min 6  p10 8  median 12  p90 18  max 20   median run length 96 s
losses: median shortfall 20% of quota; 36% of losses are near misses (<15%); p10 3% p90 51%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 | #                                           4 ( 2.0%)
  round  7 | ##                                          8 ( 4.0%)
  round  8 | ###                                        15 ( 7.5%)
  round  9 | ###                                        17 ( 8.5%)
  round 10 | #####                                      23 (11.5%)
  round 11 | ###                                        17 ( 8.5%)
  round 12 | #####                                      24 (12.0%)
  round 13 | #####                                      24 (12.0%)
  round 14 | ####                                       18 ( 9.0%)
  round 15 | ##                                          8 ( 4.0%)
  round 16 | #                                           4 ( 2.0%)
  round 17 | ##                                          8 ( 4.0%)
  round 18 | ####                                       20 (10.0%)
  round 19 | #                                           6 ( 3.0%)
  round 20 | #                                           4 ( 2.0%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3         10          3.33     100          0                3        100          0               3
 2     100      8         20          2.50     100          0                3         60         40               3
 3     100     18         42          2.33     100          0                3         49         51               4
 4     100     32         66          2.06     100          0                3         40         60               4
 5     100     55      132.5          2.41     100          0                3         36         64               5
 6     100     85        185          2.18      98          0                3         32         68               6
 7      98    130        296          2.28      96          0              5.5         29         71             7.5
 8      94    200        450          2.25      92          0                3         28         72               9
 9    86.5    320        687          2.15      90          0                4         26         74              13
10      78    520      928.5          1.79      85          0                3         24         76              15
11    66.5    780       1553          1.99      87          0                0         22         78              19
12      58   1170       1833          1.57      79          0                0         20         80              19
13      46   1755       3025          1.72      74          0                0         21         79            22.5
14      34   2633       7872          2.99      74          0                3         19         81            30.5
15      25   3950       9270          2.35      84          0                9         17         83              34
16      21   5925    10873.5          1.84      90          0               11         17         83              38
```

## expert bot, cards: random
rounds reached: min 6  p10 8  median 12  p90 18  max 20   median run length 96 s
losses: median shortfall 23% of quota; 36% of losses are near misses (<15%); p10 3% p90 57%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 | #                                           6 ( 3.0%)
  round  7 | #                                           7 ( 3.5%)
  round  8 | ###                                        15 ( 7.5%)
  round  9 | #####                                      23 (11.5%)
  round 10 | ######                                     28 (14.0%)
  round 11 | ####                                       18 ( 9.0%)
  round 12 | ####                                       19 ( 9.5%)
  round 13 | ####                                       21 (10.5%)
  round 14 | ###                                        15 ( 7.5%)
  round 15 | #                                           7 ( 3.5%)
  round 16 | #                                           6 ( 3.0%)
  round 17 | #                                           7 ( 3.5%)
  round 18 | ###                                        17 ( 8.5%)
  round 19 | ##                                          9 ( 4.5%)
  round 20 |                                             2 ( 1.0%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3         10          3.33     100          0                3        100          0               3
 2     100      8         20          2.50     100          0                3         60         40               3
 3     100     18         41          2.28     100          0                3         48         52               4
 4     100     32         66          2.06     100          0                3         39         61               4
 5     100     55      121.5          2.21     100          0              4.5         36         64               5
 6     100     85        165          1.94      97          0                6         33         67               6
 7      97    130      287.5          2.21      96          0                6         30         70               7
 8    93.5    200        397          1.99      92          0                6         28         72               9
 9      86    320      602.5          1.88      87          0                5         26         74              13
10    74.5    520        861          1.66      81          0                3         24         76              14
11    60.5    780       1615          2.07      85          0                2         24         76              19
12    51.5   1170       1917          1.64      82          0                1         21         79              19
13      42   1755     3160.5          1.80      75          0              1.5         22         78              22
14    31.5   2633       7343          2.79      76          0                2         22         78              35
15      24   3950    10398.5          2.63      85          0              7.5         20         80            37.5
16    20.5   5925      10463          1.77      85          0                8         18         82              37
```

## expert bot, cards: greedy
rounds reached: min 6  p10 10  median 19  p90 20  max 21   median run length 152 s
losses: median shortfall 23% of quota; 34% of losses are near misses (<15%); p10 3% p90 50%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             2 ( 1.0%)
  round  7 |                                             2 ( 1.0%)
  round  8 | #                                           5 ( 2.5%)
  round  9 | #                                           3 ( 1.5%)
  round 10 | ##                                         11 ( 5.5%)
  round 11 |                                             1 ( 0.5%)
  round 12 |                                             1 ( 0.5%)
  round 13 | #                                           3 ( 1.5%)
  round 14 | ##                                         11 ( 5.5%)
  round 15 | #                                           6 ( 3.0%)
  round 16 | #                                           5 ( 2.5%)
  round 17 | #                                           6 ( 3.0%)
  round 18 | ######                                     29 (14.5%)
  round 19 | #########                                  45 (22.5%)
  round 20 | ###########                                56 (28.0%)
  round 21 | ###                                        14 ( 7.0%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3         10          3.33     100          0                3        100          0               3
 2     100      8         20          2.50     100          0                3         60         40               3
 3     100     18         53          2.94     100          0                3         53         47               4
 4     100     32         83          2.59     100          0                3         43         57               5
 5     100     55      229.5          4.17     100          0                3         37         63               9
 6     100     85      320.5          3.77      99          0                3         32         68              10
 7      99    130        781          6.01      99          0                0         29         71              15
 8      98    200      938.5          4.69      97          0                0         28         72              16
 9    95.5    320       4341         13.57      98          0                0         25         75              31
10      94    520       5420         10.42      94          0                0         24         76              35
11    88.5    780       8542         10.95      99          0                0         24         76              48
12      88   1170     9035.5          7.72      99          0                0         22         78              46
13    87.5   1755      12577          7.17      98          0                1         21         79              53
14      86   2633      12080          4.59      94          0                3         19         81            39.5
15    80.5   3950      15818          4.00      96          0                6         19         81              44
16    77.5   5925      16064          2.71      97          0                7         18         82              41
```

## maestro bot, cards: first
rounds reached: min 9  p10 13  median 16  p90 20  max 22   median run length 128 s
losses: median shortfall 16% of quota; 46% of losses are near misses (<15%); p10 3% p90 44%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             0 ( 0.0%)
  round  7 |                                             0 ( 0.0%)
  round  8 |                                             0 ( 0.0%)
  round  9 |                                             1 ( 0.5%)
  round 10 | #                                           3 ( 1.5%)
  round 11 | #                                           3 ( 1.5%)
  round 12 | ##                                         11 ( 5.5%)
  round 13 | ###                                        14 ( 7.0%)
  round 14 | ####                                       19 ( 9.5%)
  round 15 | #####                                      27 (13.5%)
  round 16 | ######                                     32 (16.0%)
  round 17 | ###                                        13 ( 6.5%)
  round 18 | ##                                         10 ( 5.0%)
  round 19 | ###                                        16 ( 8.0%)
  round 20 | ########                                   38 (19.0%)
  round 21 | ##                                         12 ( 6.0%)
  round 22 |                                             1 ( 0.5%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3         12             4     100          0                3        100          0               4
 2     100      8         64             8     100          0                0         83         17              10
 3     100     18        124          6.89     100          0                1         61         39              11
 4     100     32        193          6.03     100          0                1         47         53              11
 5     100     55      392.5          7.14     100          0                1         42         58              13
 6     100     85        503          5.92     100          0                1         36         64              14
 7     100    130      820.5          6.31     100          0                1         34         66              15
 8     100    200        983          4.91     100          0                2         31         69            16.5
 9     100    320       1486          4.64     100          0                2         30         70              20
10    99.5    520       1721          3.31      98          0                2         28         72              20
11      98    780       2511          3.22      98          0                2         26         74              23
12    96.5   1170       2773          2.37      94          0                2         24         76              23
13      91   1755       3876          2.21      92          0                3         23         77            31.5
14      84   2633     4298.5          1.63      89          0                3         22         78            29.5
15    74.5   3950       7388          1.87      82          0                4         22         78              48
16      61   5925      12121          2.05      74          0                4         20         80              53
```

## maestro bot, cards: random
rounds reached: min 8  p10 13  median 16  p90 20  max 22   median run length 128 s
losses: median shortfall 17% of quota; 42% of losses are near misses (<15%); p10 3% p90 41%
```
  round  1 |                                             0 ( 0.0%)
  round  2 |                                             0 ( 0.0%)
  round  3 |                                             0 ( 0.0%)
  round  4 |                                             0 ( 0.0%)
  round  5 |                                             0 ( 0.0%)
  round  6 |                                             0 ( 0.0%)
  round  7 |                                             0 ( 0.0%)
  round  8 |                                             1 ( 0.5%)
  round  9 |                                             0 ( 0.0%)
  round 10 | #                                           3 ( 1.5%)
  round 11 |                                             1 ( 0.5%)
  round 12 | #                                           5 ( 2.5%)
  round 13 | ###                                        16 ( 8.0%)
  round 14 | ########                                   41 (20.5%)
  round 15 | ######                                     32 (16.0%)
  round 16 | #####                                      24 (12.0%)
  round 17 | ##                                          9 ( 4.5%)
  round 18 | #                                           7 ( 3.5%)
  round 19 | ###                                        13 ( 6.5%)
  round 20 | ######                                     31 (15.5%)
  round 21 | ###                                        15 ( 7.5%)
  round 22 |                                             2 ( 1.0%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3         12             4     100          0                3        100          0               4
 2     100      8         64             8     100          0                0         83         17              10
 3     100     18        126             7     100          0                0         61         39              11
 4     100     32        192             6     100          0                1         46         54              11
 5     100     55        386          7.02     100          0                1         42         58              13
 6     100     85        511          6.01     100          0                2         37         63              14
 7     100    130      772.5          5.94     100          0                2         36         64              15
 8     100    200      954.5          4.77     100          0                2         32         68              17
 9    99.5    320       1378          4.31     100          0                2         29         71              20
10    99.5    520       1624          3.12      98          0                2         28         72              21
11      98    780       2349          3.01      99          0                3         24         76              26
12    97.5   1170       2572          2.20      97          0                3         23         77              27
13      95   1755     3517.5          2.00      92          0                4         23         77            28.5
14      87   2633     4142.5          1.57      76          0                4         21         79              30
15    66.5   3950       7586          1.92      76          0                5         21         79              47
16    50.5   5925      13747          2.32      76          0                4         19         81              54
```

## maestro bot, cards: greedy
rounds reached: min 14  p10 20  median 22  p90 22  max 22   median run length 176 s
losses: median shortfall 15% of quota; 50% of losses are near misses (<15%); p10 4% p90 28%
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
  round 14 |                                             1 ( 0.5%)
  round 15 | #                                           3 ( 1.5%)
  round 16 |                                             1 ( 0.5%)
  round 17 | #                                           3 ( 1.5%)
  round 18 | #                                           3 ( 1.5%)
  round 19 |                                             1 ( 0.5%)
  round 20 | ###                                        13 ( 6.5%)
  round 21 | #########                                  45 (22.5%)
  round 22 | ##########################                130 (65.0%)

rd  reach%  quota  med score  med sc/quota  clear%  med leaks  med taps unused  live pts%  echo pts%  med best combo
--  ------  -----  ---------  ------------  ------  ---------  ---------------  ---------  ---------  --------------
 1     100      3         12             4     100          0                3        100          0               4
 2     100      8         64             8     100          0                0         83         17              10
 3     100     18      157.5          8.75     100          0                0         62         38              11
 4     100     32        233          7.28     100          0                1         47         53              12
 5     100     55        564         10.25     100          0                1         41         59              16
 6     100     85      712.5          8.38     100          0                2         34         66              17
 7     100    130     1475.5         11.35     100          0                0         30         70              29
 8     100    200     1846.5          9.23     100          0                0         27         73            32.5
 9     100    320       4848         15.15     100          0                0         25         75            43.5
10     100    520       5806         11.17     100          0                0         23         77              47
11     100    780       9313         11.94     100          0                0         22         78              57
12     100   1170    10520.5          8.99     100          0                0         21         79              60
13     100   1755    14451.5          8.23     100          0                0         20         80            66.5
14     100   2633    16116.5          6.12     100          0                0         19         81              72
15    99.5   3950      21079          5.34      98          0                0         20         80              78
16      98   5925    22766.5          3.84      99          0                1         19         81            80.5
```

## Power-ups
Pick rate is only informative under the random policy (about 33% = chance). 'med rounds' columns compare runs by what happened at their FIRST offer; the fair comparison is 'picked' against 'offered, not picked' (a first offer always contains Blast).

### careless bot, random cards
```
careless/random: 192 of 200 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast      417     135        32%          192                      12   60                    7  132            -    0
aftershock      130      46        35%            0                       -    0                    -    0            8  192
wideEchoes      260      83        32%           58                       7   17                   10   41            8  134
  splitter      231      74        32%           51                       6   18                   11   33            8  141
 longCombo      304     111        37%           62                     6.5   24                    9   38            9  130
    golden      233      76        33%           49                       8   19                   10   30            8  143
  echoGain      254      90        35%           54                       6   18                 10.5   36            9  138
  liveGain      249      77        31%           56                       6   19                   10   37            9  136
 extraTaps      256      86        34%           54                      10   17                    8   37            8  138
```

### average bot, random cards
```
average/random: 200 of 200 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast      432     140        32%          200                      10   62                  7.5  138            -    0
aftershock      117      45        38%            0                       -    0                    -    0            9  200
wideEchoes      260      91        35%           61                       6   19                    9   42            9  139
  splitter      226      67        30%           51                      11   18                    9   33            8  149
 longCombo      304     106        35%           63                       7   25                    9   38            9  137
    golden      249      84        34%           52                     9.5   20                    8   32            9  148
  echoGain      252      91        36%           56                       7   19                   10   37            8  144
  liveGain      253      79        31%           57                       7   19                  9.5   38            9  143
 extraTaps      265      83        31%           60                     6.5   18                    9   42            9  140
```

### expert bot, random cards
```
expert/random: 200 of 200 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast      542     184        34%          200                      11   62                   12  138            -    0
aftershock      137      52        38%            0                       -    0                    -    0           12  200
wideEchoes      354     132        37%           61                      11   19                   11   42           12  139
  splitter      333      99        30%           51                    15.5   18                   10   33           11  149
 longCombo      418     141        34%           63                      12   25                   13   38           11  137
    golden      331     100        30%           52                    12.5   20                 11.5   32           12  148
  echoGain      352     132        38%           56                      13   19                   12   37           11  144
  liveGain      356     113        32%           57                      10   19                 11.5   38           12  143
 extraTaps      372     112        30%           60                       9   18                 11.5   42           12  140
```

### maestro bot, random cards
```
maestro/random: 200 of 200 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast      672     226        34%          200                      17   62                   15  138            -    0
aftershock      249      85        34%            0                       -    0                    -    0           16  200
wideEchoes      504     174        35%           61                      14   19                   16   42           16  139
  splitter      446     141        32%           51                    17.5   18                   16   33           15  149
 longCombo      601     200        33%           63                      14   25                   17   38           16  137
    golden      459     147        32%           52                      16   20                   16   32           15  148
  echoGain      491     186        38%           56                      15   19                   16   37         15.5  144
  liveGain      472     148        31%           57                      16   19                 16.5   38           15  143
 extraTaps      525     166        32%           60                      15   18                   15   42           16  140
```

### careless bot, greedy cards (look-ahead: best of the offered cards over the next 2 rounds)
```
careless/greedy: 192 of 200 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast      604     271        45%          192                      19  109                   18   83            -    0
aftershock      372     104        28%            0                       -    0                    -    0           18  192
wideEchoes      481      26         5%           58                     6.5    2                   18   56           19  134
  splitter      335     274        82%           51                      14   43                 17.5    8           19  141
 longCombo      518     177        34%           62                    19.5    8                   19   54           18  130
    golden      475     125        26%           49                    18.5   10                   19   39           18  143
  echoGain      444     204        46%           54                       -    0                 18.5   54           18  138
  liveGain      475     160        34%           56                      13   15                   19   41           18  136
 extraTaps      466      49        11%           54                      19    5                   19   49           18  138
```

### average bot, greedy cards (look-ahead: best of the offered cards over the next 2 rounds)
```
average/greedy: 200 of 200 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast      678     321        47%          200                      20  125                   20   75            -    0
aftershock      415     110        27%            0                       -    0                    -    0           20  200
wideEchoes      551      13         2%           61                       -    0                   20   61           20  139
  splitter      337     277        82%           51                      20   41                   20   10           20  149
 longCombo      619     176        28%           63                      20    1                   20   62           20  137
    golden      559     171        31%           52                      12   25                   20   27           20  148
  echoGain      528     283        54%           56                       -    0                   20   56           20  144
  liveGain      528     176        33%           57                      20    8                   20   49           20  143
 extraTaps      564      66        12%           60                       -    0                   20   60           20  140
```

### expert bot, greedy cards (look-ahead: best of the offered cards over the next 2 rounds)
```
expert/greedy: 200 of 200 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast      728     240        33%          200                      19   62                   19  138            -    0
aftershock      311      68        22%            0                       -    0                    -    0           19  200
wideEchoes      524      25         5%           61                       -    0                   19   61           19  139
  splitter      395     291        74%           51                      19   51                    -    0           19  149
 longCombo      647     176        27%           63                      20   18                   18   45           19  137
    golden      514     198        39%           52                    17.5   36                   19   16           19  148
  echoGain      521     293        56%           56                      14    1                   18   55           19  144
  liveGain      565     211        37%           57                      18   31                   19   26           19  143
 extraTaps      538      79        15%           60                      20    1                   19   59           19  140
```

### maestro bot, greedy cards (look-ahead: best of the offered cards over the next 2 rounds)
```
maestro/greedy: 200 of 200 runs reached a first offer (after round 2).
      card  offered  picked  pick rate  1st offered  med rounds: picked 1st  (n)  offered, not picked  (n)  not offered  (n)
----------  -------  ------  ---------  -----------  ----------------------  ---  -------------------  ---  -----------  ---
     blast      862     320        37%          200                      22   79                   22  121            -    0
aftershock      486     106        22%            0                       -    0                    -    0           22  200
wideEchoes      705      31         4%           61                       -    0                   22   61           22  139
  splitter      465     360        77%           51                      22   49                 21.5    2           22  149
 longCombo      823     105        13%           63                      22    5                   22   58           22  137
    golden      588     258        44%           52                      22   31                   22   21           22  148
  echoGain      617     388        63%           56                      21    2                   22   54           22  144
  liveGain      657     296        45%           57                      22   29                   22   28           22  143
 extraTaps      671      94        14%           60                      22    5                   22   55           22  140
```
