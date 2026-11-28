"""Tuning experiments for the quota curve, leak penalty and card numbers.

The bots never look at the score or the quota, and the 'first' and 'random' card
policies do not either, so a game's play (taps, pops, leaks, offers) does not depend
on the quota rule or the leak penalty. That allows a fast two-step method:

  trace   Play every game with the quota forced to 0 (nobody ever loses) up to
          --max-rounds, and store per round the points scored and, for every leak,
          the points scored before it. Card rules (Echo Gain, Safety Net, Splitter)
          DO change play, so a trace is made per card-rule variant (--set NAME=VALUE).
  fit     Replay traces under many (quota rule, leak percent) candidates, exactly
          (the 0 floor of the round score is applied leak by leak), and print the
          target metrics side by side.
  full    Real games with the current core.py defaults (or --set overrides), all
          three card policies incl. the look-ahead 'greedy', and the full metric
          table plus the power-up tables.

    python tune.py trace --n 400 --out tr_new.pkl [--set SPLITTER_CHILD_VALUE=3 ...]
    python tune.py fit tr_new.pkl
    python tune.py full --n 300 [--set LEAK_PERCENT=12 ...]
"""
import argparse
import os
import pickle
import statistics
import sys
import time
from multiprocessing import Pool

import core
from core import GameCore, Tuning, PLAYING, GAME_OVER, ALL_KINDS
from bots import BOTS, choose_card
import run_sim
from run_sim import game_seed, FIELD, med, pct

import random

BOT_NAMES = list(BOTS)


# ---------------------------------------------------------------- parameter overrides

def parse_sets(items):
    out = {}
    for it in items or []:
        k, v = it.split("=", 1)
        out[k] = eval(v, {}, {})          # numbers or tuples, e.g. QUOTA_TABLE=(3,8,18)
    return out


def apply_sets(sets):
    for k, v in sets.items():
        if not hasattr(core, k):
            raise SystemExit("core has no parameter %s" % k)
        setattr(core, k, v)


def _init(sets, trace_mode):
    apply_sets(sets)
    if trace_mode:
        Tuning.quota = staticmethod(lambda r: 0)


# ---------------------------------------------------------------- trace

def trace_game(args):
    bot_name, policy, i, max_rounds = args
    seed = game_seed(i)
    c = GameCore(seed, FIELD)
    bot = BOTS[bot_name](seed ^ 0xB07B07B07 ^ {'careless': 1, 'average': 2, 'expert': 3, 'maestro': 4}[bot_name] * 0x1234567)
    card_rng = random.Random(seed ^ 0xCA4DCA4D)
    bot.start_round(c)
    rounds = []
    offers = []
    while True:
        pts = 0
        leaks = []
        nets = 0
        while c.phase == PLAYING:
            tap = bot.act(c)
            evs = []
            if tap is not None:
                evs = c.live_tap(tap[0], tap[1])
                bot.observe(evs)
            ev2 = c.step()
            bot.observe(ev2)
            for e in evs + ev2:
                if e[0] == 'orbPopped':
                    pts += e[3]
                    if e[1][3] <= 0:
                        nets += 1
                elif e[0] == 'orbLeaked':
                    leaks.append(pts)
        s = c.history[-1]
        rounds.append((pts, tuple(leaks), s.best_combo, s.echo_points, s.live_points, nets))
        if c.round >= max_rounds:
            break
        pick = None
        if c.phase[1]:
            offer = c.card_offer()
            if offer:
                pick = choose_card(policy, offer, card_rng)
                offers.append((c.round, tuple(k.kind for k in offer), pick))
        c.begin_next_round(pick)
        bot.start_round(c)
    return (bot_name, policy, i), {"rounds": rounds, "offers": offers}


def cmd_trace(a):
    sets = parse_sets(a.set)
    jobs = [(b, p, i, a.max_rounds) for b in BOT_NAMES for p in a.policies.split(",") for i in range(a.n)]
    t0 = time.time()
    res = {}
    with Pool(a.procs, initializer=_init, initargs=(sets, True)) as pool:
        for key, r in pool.imap_unordered(trace_game, jobs, chunksize=2):
            res[key] = r
    with open(a.out, "wb") as f:
        pickle.dump({"sets": sets, "n": a.n, "max_rounds": a.max_rounds, "games": res}, f)
    print("traced %d games in %.0f s -> %s" % (len(jobs), time.time() - t0, a.out))


# ---------------------------------------------------------------- replay a trace under a rule

def make_quota(table, num, den):
    def q(r):
        r = max(1, r)
        n = len(table)
        if r <= n:
            return table[r - 1]
        v = table[n - 1]
        for _ in range(n, r):
            v = (v * num + den - 1) // den
        return v
    return q


def replay(game, quota, leak_pct, leak_min=2):
    """Returns (reached, capped, shortfall share, rows) where rows = [(round, score, quota, leaks)]."""
    rows = []
    for idx, (pts, leaks, *_rest) in enumerate(game["rounds"]):
        r = idx + 1
        q = quota(r)
        pen = max(leak_min, (q * leak_pct + 99) // 100)
        s = 0
        prev = 0
        for cum in leaks:
            s = max(0, s + (cum - prev) - pen)
            prev = cum
        s += pts - prev
        rows.append((r, s, q, len(leaks)))
        if s < q:
            return r, False, (q - s) / q, rows
    return len(game["rounds"]) + 1, True, None, rows


def metrics(games, quota, leak_pct, policy="random", leak_min=2):
    """Target metrics for one rule over a trace (one card policy)."""
    out = {}
    for b in BOT_NAMES:
        runs = [replay(g, quota, leak_pct, leak_min) + (g,) for (bb, pp, i), g in games.items() if bb == b and pp == policy]
        reached = [r[0] for r in runs]
        out[b] = {
            "med": med(reached), "p10": pct(reached, .1), "p90": pct(reached, .9),
            "capped": sum(1 for r in runs if r[1]),
            "r1": sum(1 for r in runs if r[3][0][1] >= r[3][0][2]) / len(runs),
            "near": (lambda sf: sum(1 for v in sf if v < .15) / len(sf) if sf else float('nan'))(
                [r[2] for r in runs if not r[1]]),
        }
        per = {}
        for rd in range(1, 21):
            rs = [row for r in runs for row in r[3] if row[0] == rd]
            if len(rs) >= 10:
                per[rd] = (sum(1 for x in rs if x[1] >= x[2]) / len(rs), med([x[1] / x[2] for x in rs]), len(rs))
        out[b]["per"] = per
        # first-offer card effect (random policy only)
        firsts = {}
        allmed = med(reached)
        for r in runs:
            offs = r[4]["offers"]
            if offs and offs[0][0] < r[0]:
                firsts.setdefault(offs[0][2], []).append(r[0])
        out[b]["first"] = {k: (med(v) - allmed, len(v)) for k, v in firsts.items()}
    return out


def fmt(v, nd=1):
    if v != v:
        return "-"
    return ("%." + str(nd) + "f") % v


def print_metrics(name, m, show_cards=False):
    c, a, e = m["careless"], m["average"], m["expert"]
    per = a["per"]
    clears = [per[r][0] for r in range(3, 10) if r in per]
    ratios = [per[r][1] for r in range(3, 10) if r in per]
    print("%-34s r1c %4.0f%% | med c %4.1f a %4.1f e %4.1f (p10/p90 a %s/%s e %s/%s) | a r3-9 clr %3.0f-%3.0f%% "
          "ratio %.2f-%.2f | near a %2.0f%% e %2.0f%% | cap %d/%d"
          % (name, 100 * c["r1"], c["med"], a["med"], e["med"], fmt(a["p10"], 0), fmt(a["p90"], 0),
             fmt(e["p10"], 0), fmt(e["p90"], 0),
             100 * min(clears) if clears else 0, 100 * max(clears) if clears else 0,
             min(ratios) if ratios else 0, max(ratios) if ratios else 0,
             100 * a["near"], 100 * e["near"], a["capped"], e["capped"]))
    if show_cards:
        for b in BOT_NAMES:
            f = m[b]["first"]
            print("    %-8s first pick vs median: %s" % (b, "  ".join("%s %+.1f(%d)" % (k, v[0], v[1])
                                                                   for k, v in sorted(f.items()))))


def per_round_table(m, bot="average"):
    print("  %s per round: rd clear%% med(score/quota) n" % bot)
    for rd, (cl, ra, n) in sorted(m[bot]["per"].items()):
        print("   %2d %5.0f%% %5.2f %4d" % (rd, 100 * cl, ra, n))


def raw_table(games, policy="random"):
    """Gross points and leaks per round, per bot (independent of quota rules)."""
    for b in BOT_NAMES:
        print(" %s: rd  pts p10/p50/p90  leaks p50/p90  nets p50  combo p50" % b)
        for rd in range(1, 21):
            rs = [g["rounds"][rd - 1] for (bb, pp, i), g in games.items()
                  if bb == b and pp == policy and len(g["rounds"]) >= rd]
            if not rs:
                break
            p = [x[0] for x in rs]
            l = [len(x[1]) for x in rs]
            print("   %2d  %6.0f %6.0f %6.0f   %4.1f %4.1f   %3.0f   %4.0f"
                  % (rd, pct(p, .1), med(p), pct(p, .9), med(l), pct(l, .9), med([x[5] for x in rs]),
                     med([x[2] for x in rs])))


def cmd_fit(a):
    with open(a.trace, "rb") as f:
        tr = pickle.load(f)
    games = tr["games"]
    print("trace", a.trace, "sets", tr["sets"], "n", tr["n"], "max_rounds", tr["max_rounds"])
    if a.raw:
        raw_table(games)
    cands = CANDIDATES
    for name, cand in cands.items():
        table, num, den, lp = cand[:4]
        lm = cand[4] if len(cand) > 4 else 2
        if a.only and a.only not in name:
            continue
        m = metrics(games, make_quota(table, num, den), lp, a.policy, lm)
        print_metrics(name, m, a.cards)
        if a.per:
            per_round_table(m)


def cmd_cards(a):
    """Absolute effect of each card: 'only:X' traces against the 'none' trace (same seeds).
    Prints, per bot and round, the median ratio of gross points and the median leaks."""
    with open(a.trace, "rb") as f:
        games = pickle.load(f)["games"]
    pols = sorted({p for (_b, p, _i) in games})
    for b in BOT_NAMES:
        print(b)
        base = {i: g for (bb, p, i), g in games.items() if bb == b and p == "none"}
        for p in pols:
            if p == "none":
                continue
            cells = []
            for rd in (4, 6, 8, 10, 12, 14):
                ratios = []
                leaks = []
                for (bb, pp, i), g in games.items():
                    if bb != b or pp != p or len(g["rounds"]) < rd or i not in base:
                        continue
                    ratios.append(g["rounds"][rd - 1][0] / max(1, base[i]["rounds"][rd - 1][0]))
                    leaks.append(len(g["rounds"][rd - 1][1]) - len(base[i]["rounds"][rd - 1][1]))
                if ratios:
                    cells.append("r%d %.2f %+.1f" % (rd, med(ratios), statistics.mean(leaks)))
            print("  %-16s %s" % (p, " | ".join(cells)))


# Edit freely: name ->(table for rounds 1..n, growth num, growth den, leak percent)
CANDIDATES = {
    "old (3.5*1.7^n, leak 2)": ((4, 6, 11, 18, 30, 50, 85, 144, 245, 416, 706, 1200, 2040, 3467, 5894, 10019,
                                 17032, 28954, 49222, 83677), 170, 100, 0),
}
_T1 = (3, 10, 40, 90, 170, 280, 430, 560, 720, 900)
_T2 = (3, 8, 30, 70, 140, 240, 370, 500, 650, 850)
_T3 = (3, 10, 45, 100, 190, 310, 470, 620, 800, 1000)
CANDIDATES["T1 g1.5 leak10 min1"] = (_T1, 150, 100, 10, 1)
CANDIDATES["T1 g1.5 leak10 min1 q2"] = ((2,) + _T1[1:], 150, 100, 10, 1)
CANDIDATES["T4 g1.5 leak10 min1"] = ((3, 9, 35, 85, 160, 270, 410, 540, 700, 880), 150, 100, 10, 1)
CANDIDATES["T4 g1.5 leak12 min1"] = ((3, 9, 35, 85, 160, 270, 410, 540, 700, 880), 150, 100, 12, 1)
_T4 = (3, 9, 35, 85, 160, 270, 410, 540, 700, 880)
for _sc in (1.1, 1.2, 1.3):
    _t = tuple(v if i < 2 else int(round(v * _sc / 5.0)) * 5 for i, v in enumerate(_T4))
    for _g in (140, 150):
        CANDIDATES["T4x%.1f g%d leak10 min1 %s" % (_sc, _g, _t)] = (_t, _g, 100, 10, 1)
for _lp in (5, 10, 15, 20):
    CANDIDATES["T1 g1.5 leak%d" % _lp] = (_T1, 150, 100, _lp)
for _lp in (10, 15):
    CANDIDATES["T2 g1.5 leak%d" % _lp] = (_T2, 150, 100, _lp)
    CANDIDATES["T3 g1.5 leak%d" % _lp] = (_T3, 150, 100, _lp)
    CANDIDATES["T1 g1.4 leak%d" % _lp] = (_T1, 140, 100, _lp)
    CANDIDATES["T1 g1.6 leak%d" % _lp] = (_T1, 160, 100, _lp)


# ---------------------------------------------------------------- full simulation

def _full_job(args):
    return args[:3], run_sim.play(*args)


def cmd_full(a):
    sets = parse_sets(a.set)
    apply_sets(sets)
    t0 = time.time()
    pols = a.policies.split(",")
    jobs = [(b, p, i, FIELD, a.max_rounds) for b in BOT_NAMES for p in pols for i in range(a.n)]
    results = {(b, p): [None] * a.n for b in BOT_NAMES for p in pols}
    with Pool(a.procs, initializer=_init, initargs=(sets, False)) as pool:
        for key, r in pool.imap_unordered(_full_job, jobs, chunksize=2):
            results[(key[0], key[1])][key[2]] = r
    print("full sim, sets %r, n %d, %.0f s" % (sets, a.n, time.time() - t0))
    print_full(results, pols)
    if a.save:
        with open(a.save, "wb") as f:
            pickle.dump(results, f)


def print_full(results, pols):
    for p in pols:
        line = []
        for b in BOT_NAMES:
            runs = results[(b, p)]
            rr = [r["reached"] for r in runs]
            lost = [r["shortfall"] for r in runs if not r["capped"]]
            near = sum(1 for v in lost if v < .15) / len(lost) if lost else float('nan')
            r1 = sum(1 for r in runs if r["rows"][0][1] >= r["rows"][0][2]) / len(runs)
            line.append("%s med %s p10 %s p90 %s near %2.0f%% r1 %3.0f%%"
                        % (b[:4], fmt(med(rr)), fmt(pct(rr, .1), 0), fmt(pct(rr, .9), 0), 100 * near, 100 * r1))
        print("%-7s %s" % (p, " | ".join(line)))
    for p in pols:
        runs = results[("average", p)]
        cells = []
        for rd in range(1, 17):
            rs = [row for run in runs for row in run["rows"] if row[0] == rd]
            if len(rs) < 10:
                continue
            cells.append("%d:%3.0f%%/%.2f" % (rd, 100 * sum(1 for x in rs if x[1] >= x[2]) / len(rs),
                                              med([x[1] / x[2] for x in rs])))
        print("  avg/%s clear%%/ratio  %s" % (p, " ".join(cells)))
    for b in BOT_NAMES:
        for p in pols:
            if p not in ("random", "greedy"):
                continue
            runs = results[(b, p)]
            allmed = med([r["reached"] for r in runs])
            offered = {k: 0 for k in ALL_KINDS}
            picked = {k: 0 for k in ALL_KINDS}
            first = {}
            for run in runs:
                for idx, (rnd, kinds, pick) in enumerate(run["offers"]):
                    for k in kinds:
                        offered[k] += 1
                    picked[pick] += 1
                    if idx == 0:
                        first.setdefault(pick, []).append(run["reached"])
            print("  %s/%s cards (pick%% when offered, first-pick median - all %s):" % (b, p, fmt(allmed)))
            print("     " + "  ".join("%s %s%% %s" % (k, fmt(100.0 * picked[k] / offered[k], 0) if offered[k] else "-",
                                                    ("%+.1f" % (med(first[k]) - allmed)) if k in first else "")
                                     for k in ALL_KINDS))


# ---------------------------------------------------------------- main

def main():
    ap = argparse.ArgumentParser()
    sub = ap.add_subparsers(dest="cmd", required=True)
    t = sub.add_parser("trace")
    t.add_argument("--n", type=int, default=400)
    t.add_argument("--max-rounds", type=int, default=20)
    t.add_argument("--procs", type=int, default=os.cpu_count() or 1)
    t.add_argument("--out", required=True)
    t.add_argument("--set", action="append")
    t.add_argument("--policies", default="first,random")
    f = sub.add_parser("fit")
    f.add_argument("trace")
    f.add_argument("--policy", default="random")
    f.add_argument("--raw", action="store_true")
    f.add_argument("--per", action="store_true")
    f.add_argument("--cards", action="store_true")
    f.add_argument("--only")
    c = sub.add_parser("cards")
    c.add_argument("trace")
    u = sub.add_parser("full")
    u.add_argument("--n", type=int, default=300)
    u.add_argument("--max-rounds", type=int, default=30)
    u.add_argument("--procs", type=int, default=os.cpu_count() or 1)
    u.add_argument("--policies", default="first,random,greedy")
    u.add_argument("--set", action="append")
    u.add_argument("--save")
    a = ap.parse_args()
    {"trace": cmd_trace, "fit": cmd_fit, "full": cmd_full, "cards": cmd_cards}[a.cmd](a)


if __name__ == "__main__":
    main()
