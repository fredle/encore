# Encore headless simulator

Python 3 (standard library only) port of `ios/App/Tuning.swift` + `ios/App/GameCore.swift`, plus bot
players, so difficulty and power-up balance can be measured instead of guessed.

| File | What it is |
|---|---|
| `core.py` | Port of `Tuning`, `SeededRNG`, `GameCore`, cards, plus `self_check()` (port of `encoreCoreSelfCheck`) and `determinism_test()`. `python core.py` runs all checks. |
| `bots.py` | `careless`, `average`, `expert`, `maestro` and `sprayer` bots (`maestro` plays for the conductor rule: it spends every tap and strings them just in time through the stretch of the round where most echo taps land; `sprayer` is the owner's first-play complaint: from round 2 on it spends its whole budget on an evenly spread grid of taps at evenly spaced ticks, never aiming, and plays round 1 like `careless` because nothing clears round 1 without aiming) and the card policies `first`, `random`, `none`, `only:<kind>`, `priority` (the old fixed list). |
| `run_sim.py` | Runs N games per (bot, policy) in parallel (multiprocessing), writes `report.md`. Policy `greedy` is a look-ahead (`lookahead_pick`): it plays the next 2 rounds once per offered card on a copy of the game and keeps the card with the best sum of score/quota. |
| `tune.py` | Tuning experiments: `trace` (play with quota 0, record points and leaks per round), `fit` (replay traces exactly under many quota/leak rules), `cards` (each card alone against no cards), `full` (real games, compact metrics). |
| `what_if.py` | Optional: a few variants of `core.py`'s module-level parameters, single process. |
| `report.md` | Output of the last full run. |

## Run

    python core.py                      # splitmix64 vector + self_check + determinism test
    python run_sim.py                   # N=400 per configuration, ~90 s on 12 cores
    python run_sim.py --n 100 --procs 4 # smaller / fewer processes
    python what_if.py 60                # tuning variants, 60 games per bot, single process
    python tune.py trace --n 400 --out tr.pkl     # ~2-4 min on 12 cores
    python tune.py fit tr.pkl --per --cards       # candidates are listed in tune.py (CANDIDATES)
    python tune.py full --n 300 [--set LEAK_PERCENT=12]

## Tuning parameters

`core.py` keeps every number the rebalance introduced as a module-level parameter, with the
shipped value as default (same names as `Tuning.swift`, upper-case):
`QUOTA_TABLE`, `QUOTA_GROWTH_NUM/DEN`, `LEAK_PERCENT`, `LEAK_MIN`, `SAFETY_NET_PER_LEVEL`,
`SPLITTER_CHILD_VALUE`, `SPLITTER_CHILD_SPEED`, `SPLITTER_CHILDREN_FADE` (always on in Swift),
`ECHO_LAYER_LIMIT` (always on in Swift).

## Echo layer limit

An echo recorded in round k (source `('echo', k)`) only sees orbs with `layer <= k`: newer orbs are
skipped when it picks the nearest orb (so its `tap` event is a miss when only newer orbs were in reach)
and every blast/aftershock in a chain it starts skips them too. Splitter children carry the parent's
layer. Live taps and their chains are not limited; the Safety Net is not a tap and catches any layer.
`ECHO_LAYER_LIMIT = False` restores the old rule for before/after runs, e.g.
`python tune.py full --n 300 --set ECHO_LAYER_LIMIT=False`. Bots read the switch at run time:
the expert's echo peek skips echo taps from rounds older than the orb's layer, so it never leaves the
newest layer to the echoes. `self_check()` includes `layer_limit_check()` (an echo of round 1 placed on
a layer-2 orb in round 2 must miss it; a live tap right after must pop it); it only runs while the switch
is on.
Quota and leak penalty use integer maths only (no `pow`), so Python and Swift agree exactly.

Bots: the average and maestro bots always tap the newest layer themselves (plus last round's leaks),
which is exactly right under the layer limit. The average and expert bots treat splitter children as a bonus and tap one only when
they have more taps left than the orbs they still mean to tap (`Bot.child_ok`); before this they
spent their spare taps on children and let the new layer leak. The careless bot still taps
anything. Without the Splitter card the bots behave exactly as before.

Field height is 780. The same game seeds are used for every configuration. A run stops (and is
marked "capped") if it clears `--max-rounds` (default 30); no run came near that.

## Conventions

- Names are snake_case versions of the Swift names (`live_tap`, `begin_next_round`, `card_offer`,
  `tap_budget`, `echo_reach`, ...). `GameCore.step()` / `live_tap()` return lists of event tuples
  (`('orbPopped', orb_tuple, source, points, combo, by_blast)` etc.; see `core.py` docstring).
- Every 64-bit operation is masked; `Double` expressions keep the Swift operation order.
- Bots call `act(core)` once per tick before `core.step()`, matching the real app where a live
  tap recorded at tick t lands after `step(t-1)` and before `step(t)`.

## Fidelity

Faithful (read line by line against the Swift): SplitMix64 and `int(in:)` (checked against the
reference vector for seed 0), `encoreMix`, layer generation (incl. `fieldHeight.bitPattern`,
stratified spawn ticks, re-rolls), golden roll, notes, step order (echoes, spawn, move, leak, tick),
tap resolution (nearest orb within radius+reach), popping, combo window, scoring, blast/aftershock
frontier, splitter children and immunity, round end, `offersCard`, `card_offer` (first-offer Blast
and category preference, seeded slot swap), `begin_next_round` validation against the offer,
`restart_round`.

Not verified against a real Swift run (no Swift toolchain here), so treat as "believed identical":
- Python `list.sort` with a key replaces Swift's closure sort; the keys are total orders
  (`spawnTick, layer, id` and `dist, id`), so results are identical.
- Event payloads are tuples/snapshots instead of Swift value types; not byte-compatible traces.
- The Swift self-check only runs under DEBUG; the port passes it, but that proves internal
  consistency, not equality with Swift output. There is no recorded Swift trace to diff against.

The bots are a model, not the game: reaction time, aim noise, ignoring orbs, retry behaviour and the
expert's echo-peeking (ignores that an echo tap hits only the nearest orb, and ignores blast
side effects) are my approximations of the brief. Real players may differ a lot, especially in
round 1-3 where early losses are mostly down to the human.

## Re-checking the port when the Swift core changes

1. Diff `GameCore.swift` / `Tuning.swift` against the last version this port was made from and
   update `core.py` function by function (same names, same operation order).
2. `python core.py`; all three lines must say ok/PASS. Update the numbers in `self_check()` if the
   Swift self-check changed.
3. Best proof: on a Mac or in CI, print a trace (e.g. the event list and `history` of the self-check
   run, seed `0xE4C02E0012345678`, field 720) from Swift and diff it against
   `core.py`'s trace (`self_check` builds the same trace strings; adapt the formatting).
4. Re-run `python run_sim.py` and compare `report.md` with the old one.
