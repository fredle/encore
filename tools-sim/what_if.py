"""Quick what-if experiments by monkeypatching Tuning in memory (no game file is touched).

    python what_if.py [n]
Prints median / p10 / p90 rounds reached per bot (greedy cards) for a few tuning variants.
"""
import sys
import math
import core
from core import Tuning
import run_sim

N = int(sys.argv[1]) if len(sys.argv) > 1 else 100
ORIG_QUOTA = Tuning.quota
MULT = {1: 1, 2: 1.5, 3: 3, 4: 5, 5: 7, 6: 6, 7: 5, 8: 4.4, 9: 3.5, 10: 2.7, 11: 2.1, 12: 1.6, 13: 1.2}


def early_boost(r):
    return int(math.ceil(ORIG_QUOTA(r) * MULT.get(max(1, r), 1.0)))


VARIANTS = {
    "baseline": (ORIG_QUOTA, 2, 18),
    "leak penalty 6": (ORIG_QUOTA, 6, 18),
    "leak penalty 10": (ORIG_QUOTA, 10, 18),
    "leak penalty 25": (ORIG_QUOTA, 25, 18),
    "early quotas boosted": (early_boost, 2, 18),
    "boosted x2 further": (lambda r: 2 * early_boost(r) if r < 14 else ORIG_QUOTA(r), 2, 18),
}

for name, (q, leak, win) in VARIANTS.items():
    Tuning.quota = staticmethod(q)
    Tuning.leak_penalty = leak
    Tuning.combo_window_ticks = win
    line = []
    for bot in run_sim.BOTS:
        rr = sorted(run_sim.play(bot, "greedy", i)["reached"] for i in range(N))
        line.append("%s med %s p10 %s p90 %s" % (bot, run_sim.fmt(run_sim.med(rr)),
                                                  run_sim.fmt(run_sim.pct(rr, .1)), run_sim.fmt(run_sim.pct(rr, .9))))
    print("%-38s | %s" % (name, " | ".join(line)), flush=True)
