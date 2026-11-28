"""Run bots against the Encore core and write report.md.

    python run_sim.py [--n 400] [--max-rounds 30] [--field 780] [--procs N] [--out report.md]
"""
import argparse
import copy
import os
import random
import statistics
import sys
import time
from multiprocessing import Pool

from core import (GameCore, Tuning, PLAYING, GAME_OVER, ALL_KINDS, self_check, determinism_test)
from bots import BOTS, BOT_SEED, choose_card

POLICIES = ["first", "random", "greedy"]
MASK = (1 << 64) - 1
FIELD = 780.0
MAX_ROUNDS = 30


def game_seed(i):
    return ((i + 1) * 0x9E3779B97F4A7C15 ^ 0x5EED5EED5EED) & MASK


def play_round(core, bot):
    """Plays the current round to its end; returns the events of the round."""
    out = []
    while core.phase == PLAYING:
        tap = bot.act(core)
        if tap is not None:
            ev = core.live_tap(tap[0], tap[1])
            bot.observe(ev)
            out.extend(ev)
        ev = core.step()
        bot.observe(ev)
        out.extend(ev)
    return out


def lookahead_pick(core, bot, offer, horizon=2):
    """'greedy' policy: for each offered card, play the next `horizon` rounds on a copy
    of the game (same bot, same bot randomness) and take the card with the highest
    sum of score/quota over those rounds (a lost round ends the sum). Ties go to
    the earlier card in the offer."""
    best_kind = None
    best_v = None
    for card in offer:
        c = copy.deepcopy(core)
        b = copy.deepcopy(bot)
        c.begin_next_round(card.kind)
        b.start_round(c)
        v = 0.0
        for _ in range(horizon):
            play_round(c, b)
            s = c.history[-1]
            v += s.score / max(1, s.quota)
            if c.phase == GAME_OVER:
                break
            c.begin_next_round(None)
            b.start_round(c)
        if best_v is None or v > best_v:
            best_v = v
            best_kind = card.kind
    return best_kind


def play(bot_name, policy, i, field=FIELD, max_rounds=MAX_ROUNDS):
    """One full game. Returns a plain dict of per-run records."""
    seed = game_seed(i)
    core = GameCore(seed, field)
    bot = BOTS[bot_name](seed ^ 0xB07B07B07 ^ BOT_SEED[bot_name] * 0x1234567)
    card_rng = random.Random(seed ^ 0xCA4DCA4D)
    bot.start_round(core)
    budgets = [core.tap_budget]
    offers = []                 # (round, [kinds offered], picked)
    capped = False
    while True:
        if core.phase == PLAYING:
            tap = bot.act(core)
            if tap is not None:
                bot.observe(core.live_tap(tap[0], tap[1]))
            bot.observe(core.step())
        elif core.phase == GAME_OVER:
            break
        else:
            if core.round >= max_rounds:
                capped = True
                break
            pick = None
            if core.phase[1]:
                offer = core.card_offer()
                if offer:
                    if policy == "greedy":
                        pick = lookahead_pick(core, bot, offer)
                    else:
                        pick = choose_card(policy, offer, card_rng)
                    offers.append((core.round, [c.kind for c in offer], pick))
            core.begin_next_round(pick)
            budgets.append(core.tap_budget)
            bot.start_round(core)
    rows = [(s.round, s.score, s.quota, s.leaks, budgets[s.round - 1] - s.taps_used,
             s.live_points, s.echo_points, s.best_combo, s.pops) for s in core.history]
    last = core.history[-1]
    return {"reached": core.round + (1 if capped else 0), "capped": capped,
            "shortfall": (None if capped else last.shortfall / last.quota),
            "rows": rows, "offers": offers, "total": core.total_score}


def _job(args):
    return args[:3], play(*args)


# ---------------------------------------------------------------- statistics helpers

def pct(vals, p):
    s = sorted(vals)
    if not s:
        return float('nan')
    k = (len(s) - 1) * p
    lo = int(k)
    hi = min(lo + 1, len(s) - 1)
    return s[lo] + (s[hi] - s[lo]) * (k - lo)


def med(vals):
    return statistics.median(vals) if vals else float('nan')


def fmt(v, nd=1):
    if v != v:
        return "-"
    if abs(v - round(v)) < 1e-9:
        return str(int(round(v)))
    return ("%." + str(nd) + "f") % v


def table(rows, header):
    w = [max(len(str(h)), *(len(str(r[i])) for r in rows)) if rows else len(str(h)) for i, h in enumerate(header)]
    out = ["  ".join(str(h).rjust(w[i]) for i, h in enumerate(header))]
    out.append("  ".join("-" * w[i] for i in range(len(header))))
    for r in rows:
        out.append("  ".join(str(c).rjust(w[i]) for i, c in enumerate(r)))
    return "\n".join(out)


def fmt_stat(runs):
    """Summary line values for a list of runs."""
    rr = [r["reached"] for r in runs]
    return rr


# ---------------------------------------------------------------- report sections

def summary_section(results, n, max_rounds):
    header = ["bot", "cards", "min", "p10", "med", "p90", "max", "capped", "med sec",
              "short med", "near<15%", "med score<quota @"]
    rows = []
    for bot in BOTS:
        for pol in POLICIES:
            runs = results[(bot, pol)]
            rr = [r["reached"] for r in runs]
            lost = [r for r in runs if not r["capped"]]
            sf = [r["shortfall"] for r in lost]
            near = sum(1 for v in sf if v < 0.15) / len(sf) if sf else float('nan')
            rows.append([bot, pol, min(rr), fmt(pct(rr, .1)), fmt(med(rr)), fmt(pct(rr, .9)), max(rr),
                         sum(1 for r in runs if r["capped"]), fmt(med(rr) * 8),
                         fmt(med(sf) * 100, 0) + "%" if sf else "-",
                         fmt(near * 100, 0) + "%" if sf else "-",
                         first_median_fail(runs)])
    return table(rows, header)


def first_median_fail(runs):
    """First round where the median score among runs that reached it is below quota."""
    for r in range(1, 40):
        sc = [row[1] / row[2] for run in runs for row in run["rows"] if row[0] == r]
        if len(sc) < 10:
            return "-"
        if med(sc) < 1.0:
            return r
    return "-"


def histogram(runs, max_rounds):
    rr = [r["reached"] for r in runs]
    top = max(rr)
    out = []
    for k in range(1, top + 1):
        c = sum(1 for v in rr if v == k)
        if c or k <= 12:
            out.append("  round %2d | %-40s %4d (%4.1f%%)" % (k, "#" * int(round(40 * c / len(rr))), c, 100.0 * c / len(rr)))
    return "\n".join(out)


def per_round_section(runs):
    header = ["rd", "reach%", "quota", "med score", "med sc/quota", "clear%", "med leaks", "med taps unused",
              "live pts%", "echo pts%", "med best combo"]
    rows = []
    n = len(runs)
    for r in range(1, 17):
        rs = [row for run in runs for row in run["rows"] if row[0] == r]
        reach = sum(1 for run in runs if run["reached"] >= r)
        if not rs:
            rows.append([r, fmt(100.0 * reach / n), Tuning.quota(r), "-", "-", "-", "-", "-", "-", "-", "-"])
            continue
        live = sum(x[5] for x in rs)
        echo = sum(x[6] for x in rs)
        tot = max(1, live + echo)
        rows.append([r, fmt(100.0 * reach / n), Tuning.quota(r), fmt(med([x[1] for x in rs])),
                     fmt(med([x[1] / x[2] for x in rs]), 2),
                     fmt(100.0 * sum(1 for x in rs if x[1] >= x[2]) / len(rs), 0),
                     fmt(med([x[3] for x in rs])), fmt(med([x[4] for x in rs])),
                     fmt(100.0 * live / tot, 0), fmt(100.0 * echo / tot, 0), fmt(med([x[7] for x in rs]))])
    return table(rows, header)


def cards_section(runs, label):
    offered = {k: 0 for k in ALL_KINDS}
    picked = {k: 0 for k in ALL_KINDS}
    first_pick = []           # (run, offered kinds, pick)
    for run in runs:
        for idx, (rnd, kinds, pick) in enumerate(run["offers"]):
            for k in kinds:
                offered[k] += 1
            picked[pick] += 1
            if idx == 0:
                first_pick.append((run["reached"], kinds, pick))
    header = ["card", "offered", "picked", "pick rate", "1st offered", "med rounds: picked 1st",
              "(n)", "offered, not picked", "(n)", "not offered", "(n)"]
    rows = []
    for k in ALL_KINDS:
        a = [r for r, ks, p in first_pick if p == k]
        b = [r for r, ks, p in first_pick if k in ks and p != k]
        c = [r for r, ks, p in first_pick if k not in ks]
        rows.append([k, offered[k], picked[k], fmt(100.0 * picked[k] / offered[k], 0) + "%" if offered[k] else "-",
                     sum(1 for r, ks, p in first_pick if k in ks),
                     fmt(med(a)), len(a), fmt(med(b)), len(b), fmt(med(c)), len(c)])
    reached_first = len(first_pick)
    return ("%s: %d of %d runs reached a first offer (after round 2).\n" % (label, reached_first, len(runs))
            + table(rows, header))


# Before the echo layer limit: ECHO_LAYER_LIMIT = False with the old quota table
# (3, 8, 18, 32, 55, 85, 130, 200, 320, 520), N = 300, same seeds, random cards unless noted.
BEFORE = {
    "r1": "97%", "careless": "9", "average": "9", "expert": "12", "maestro": "15.5", "sprayer": "2",
    "a39clear": "75-100%", "a39ratio": "1.33-1.62", "near_a": "49%", "near_e": "37%",
    "sec": "72", "gap": "careless 9; average 11; expert 7; maestro 6.5",
    "greedy_pick": "careless 6-79%; average 2-79%; expert 6-72%; maestro 5-75%",
    "first_dev": "see old report",
}


def before_after(results):
    def runs(b, p="random"):
        return results[(b, p)]

    def medr(b, p="random"):
        return med([r["reached"] for r in runs(b, p)])

    def near(b):
        sf = [r["shortfall"] for r in runs(b) if not r["capped"]]
        return 100.0 * sum(1 for v in sf if v < .15) / len(sf) if sf else float('nan')

    r1 = 100.0 * sum(1 for r in runs("careless") if r["rows"][0][1] >= r["rows"][0][2]) / len(runs("careless"))
    clears, ratios = [], []
    for rd in range(3, 10):
        rs = [row for run in runs("average") for row in run["rows"] if row[0] == rd]
        clears.append(100.0 * sum(1 for x in rs if x[1] >= x[2]) / len(rs))
        ratios.append(med([x[1] / x[2] for x in rs]))
    picks, devs, gaps = [], [], []
    for b in BOTS:
        if b == "sprayer":
            continue
        gaps.append("%s %s" % (b, fmt(medr(b, "greedy") - medr(b))))
        offered = {k: 0 for k in ALL_KINDS}
        picked = {k: 0 for k in ALL_KINDS}
        for run in runs(b, "greedy"):
            for (_rd, kinds, pick) in run["offers"]:
                for k in kinds:
                    offered[k] += 1
                picked[pick] += 1
        rates = [100.0 * picked[k] / offered[k] for k in ALL_KINDS if offered[k]]
        picks.append("%s %.0f-%.0f%%" % (b, min(rates), max(rates)))
        allm = medr(b)
        first = {}
        for run in runs(b):
            if run["offers"]:
                first.setdefault(run["offers"][0][2], []).append(run["reached"])
        devs.append("%s %s" % (b, fmt(max(abs(med(v) - allm) for v in first.values()))))
    rows = [
        ["careless round 1 clear", ">= 95%", BEFORE["r1"], fmt(r1, 0) + "%"],
        ["median rounds careless", "6-9", BEFORE["careless"], fmt(medr("careless"))],
        ["median rounds average", "9-13", BEFORE["average"], fmt(medr("average"))],
        ["median rounds expert", ">= average + 2", BEFORE["expert"], fmt(medr("expert"))],
        ["median rounds maestro", "> expert", BEFORE["maestro"], fmt(medr("maestro"))],
        ["median rounds sprayer", "<= careless", BEFORE["sprayer"], fmt(medr("sprayer"))],
        ["average r3-9 clear rate", "85-97% each", BEFORE["a39clear"], "%.0f-%.0f%%" % (min(clears), max(clears))],
        ["average r3-9 med score/quota", "1.2-2.5", BEFORE["a39ratio"], "%.2f-%.2f" % (min(ratios), max(ratios))],
        ["losses <15% short (avg / exp)", ">= 45%", BEFORE["near_a"] + " / " + BEFORE["near_e"],
         "%.0f%% / %.0f%%" % (near("average"), near("expert"))],
        ["average median run length (s)", "90-130", BEFORE["sec"], fmt(medr("average") * 8)],
        ["greedy - random median", "<= ~2", BEFORE["gap"], "; ".join(gaps)],
        ["greedy pick rate range when offered", "no 0%, no 100%", BEFORE["greedy_pick"], "; ".join(picks)],
        ["max |first-pick median - median|", "<= ~2", BEFORE["first_dev"], "; ".join(devs)],
    ]
    return table(rows, ["target", "goal", "before", "after"])


def build_report(results, n, max_rounds, checks, elapsed):
    L = []
    L.append("# Encore simulator report")
    L.append("")
    L.append("## Generated table: before vs after the echo layer limit")
    L.append("'Before' = ECHO_LAYER_LIMIT False with the old quota table (N = 300, same seeds). 'After' = this run "
             "(echo layer limit on, new quota table), random cards unless the row says greedy. 'greedy' is a "
             "look-ahead policy (plays the next 2 rounds with each offered card on a copy of the game and keeps the best).")
    L.append("```")
    L.append(before_after(results))
    L.append("```")
    L.append("")
    L.append("N = %d games per (bot, card policy); field height %g; %d configurations; max rounds %d "
             "(runs that clear that round stop and are counted as capped); %.0f s wall time."
             % (n, FIELD, len(results), max_rounds, elapsed))
    L.append("Same %d game seeds are used in every configuration, so layers are identical across bots." % n)
    L.append("Port checks: " + checks)
    L.append("")
    L.append("'reached' = round number of the run's last round (the round it lost). Run length = reached x 8 s.")
    L.append("'short med' = median shortfall as a share of the quota at the losing round; "
             "'near<15%' = share of losses short by less than 15% of quota.")
    L.append("'med score<quota @' = first round where the median score of runs that reached it is below quota.")
    L.append("")
    L.append("## Summary (all configurations)")
    L.append("```")
    L.append(summary_section(results, n, max_rounds))
    L.append("```")
    for bot in BOTS:
        for pol in POLICIES:
            runs = results[(bot, pol)]
            rr = [r["reached"] for r in runs]
            L.append("")
            L.append("## %s bot, cards: %s" % (bot, pol))
            L.append("rounds reached: min %d  p10 %s  median %s  p90 %s  max %d   median run length %s s"
                     % (min(rr), fmt(pct(rr, .1)), fmt(med(rr)), fmt(pct(rr, .9)), max(rr), fmt(med(rr) * 8)))
            lost = [r["shortfall"] for r in runs if not r["capped"]]
            if lost:
                L.append("losses: median shortfall %s%% of quota; %s%% of losses are near misses (<15%%); "
                         "p10 %s%% p90 %s%%"
                         % (fmt(med(lost) * 100, 0), fmt(100.0 * sum(1 for v in lost if v < .15) / len(lost), 0),
                            fmt(pct(lost, .1) * 100, 0), fmt(pct(lost, .9) * 100, 0)))
            L.append("```")
            L.append(histogram(runs, max_rounds))
            L.append("")
            L.append(per_round_section(runs))
            L.append("```")
    L.append("")
    L.append("## Power-ups")
    L.append("Pick rate is only informative under the random policy (about 33% = chance). "
             "'med rounds' columns compare runs by what happened at their FIRST offer; the fair comparison "
             "is 'picked' against 'offered, not picked' (a first offer always contains Blast).")
    for bot in BOTS:
        L.append("")
        L.append("### %s bot, random cards" % bot)
        L.append("```")
        L.append(cards_section(results[(bot, "random")], bot + "/random"))
        L.append("```")
    for bot in BOTS:
        L.append("")
        L.append("### %s bot, greedy cards (look-ahead: best of the offered cards over the next 2 rounds)" % bot)
        L.append("```")
        L.append(cards_section(results[(bot, "greedy")], bot + "/greedy"))
        L.append("```")
    return "\n".join(L) + "\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, default=400)
    ap.add_argument("--max-rounds", type=int, default=MAX_ROUNDS)
    ap.add_argument("--procs", type=int, default=os.cpu_count() or 1)
    ap.add_argument("--out", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "report.md"))
    a = ap.parse_args()

    t0 = time.time()
    fails = self_check()
    ok, tr = determinism_test()
    checks = "self_check %s; determinism_test %s" % ("PASS" if not fails else "FAIL %r" % fails,
                                                     "PASS" if ok else "FAIL")
    print(checks)
    jobs = [(b, p, i, FIELD, a.max_rounds) for b in BOTS for p in POLICIES for i in range(a.n)]
    results = {(b, p): [None] * a.n for b in BOTS for p in POLICIES}
    with Pool(a.procs) as pool:
        done = 0
        for key, res in pool.imap_unordered(_job, jobs, chunksize=4):
            results[(key[0], key[1])][key[2]] = res
            done += 1
            if done % 200 == 0:
                print("  %d / %d games, %.0f s" % (done, len(jobs), time.time() - t0), flush=True)
    rep = build_report(results, a.n, a.max_rounds, checks, time.time() - t0)
    with open(a.out, "w", encoding="utf-8") as f:
        f.write(rep)
    print(rep)


if __name__ == "__main__":
    main()
