"""Quick what-if experiments by changing core.py's module-level parameters in memory
(no game file is touched). For anything serious use tune.py (parallel, more metrics).

    python what_if.py [n]
Prints median / p10 / p90 rounds reached per bot (random cards) for a few tuning variants.
"""
import sys
import core
import run_sim

N = int(sys.argv[1]) if len(sys.argv) > 1 else 60

DEFAULTS = {k: getattr(core, k) for k in ("LEAK_PERCENT", "QUOTA_GROWTH_NUM", "SPLITTER_CHILD_VALUE", "ECHO_LAYER_LIMIT")}
VARIANTS = {
    "shipped": {},
    "old rule: echoes pop any layer": {"ECHO_LAYER_LIMIT": False},
    "leak 5%": {"LEAK_PERCENT": 5},
    "leak 15%": {"LEAK_PERCENT": 15},
    "late growth x1.4": {"QUOTA_GROWTH_NUM": 140},
    "splitter children worth 3": {"SPLITTER_CHILD_VALUE": 3},
}

for name, sets in VARIANTS.items():
    for k, v in DEFAULTS.items():
        setattr(core, k, sets.get(k, v))
    line = []
    for bot in run_sim.BOTS:
        rr = sorted(run_sim.play(bot, "random", i)["reached"] for i in range(N))
        line.append("%s med %s p10 %s p90 %s" % (bot, run_sim.fmt(run_sim.med(rr)),
                                                  run_sim.fmt(run_sim.pct(rr, .1)), run_sim.fmt(run_sim.pct(rr, .9))))
    print("%-28s | %s" % (name, " | ".join(line)), flush=True)
