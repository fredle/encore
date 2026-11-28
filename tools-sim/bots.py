"""Bot players for the Encore simulator.

A bot is asked once per tick, BEFORE core.step(), for the taps it makes at that
tick (at most one). It only reads what a human could see (orbs on the field,
their positions, the current combo/taps left) plus, for the expert only, the
recorded echo taps (a player who learned the pattern). Its randomness comes from
its own random.Random, never from the game's SeededRNG.
"""
import math
import random

import core as _core          # read _core.ECHO_LAYER_LIMIT at run time (tune.py --set changes it)
from core import (Tuning, PLAYING, ALL_KINDS, BLAST, AFTERSHOCK, WIDE_ECHOES,
                  SPLITTER, LONG_COMBO, GOLDEN, ECHO_GAIN, LIVE_GAIN, EXTRA_TAPS)

HUD_HIDDEN = 110.0          # top strip of the field hidden by the HUD (units)
CHILD_ID_BASE = 100000


class Bot:
    name = "base"
    reaction_ticks = 20     # mean reaction delay in ticks
    aim_sigma = 10.0        # per-axis aim error, units
    min_gap = 8             # ticks between two taps (finger travel)
    retry_limit = 2

    def __init__(self, seed):
        self.rng = random.Random(seed)
        self.leaked_prev = set()
        self.leaked_cur = set()
        self.done = set()
        self.info = {}
        self.last_tap_tick = -100
        self.round_seen = 0

    # -- lifecycle
    def start_round(self, core):
        self.leaked_prev = self.leaked_cur
        self.leaked_cur = set()
        self.done = set()
        self.info = {}
        self.last_tap_tick = -100
        self.round_seen = core.round

    def observe(self, events):
        for e in events:
            if e[0] == 'orbLeaked':
                oid = e[1][0]
                if oid < CHILD_ID_BASE:      # child ids are not stable between rounds
                    self.leaked_cur.add(oid)
                    self.done.add(oid)
            elif e[0] == 'orbPopped':
                oid = e[1][0]
                if oid < CHILD_ID_BASE:
                    self.done.add(oid)

    def taps_needed(self, core):
        """Taps still needed this round for orbs the bot means to tap itself: the newest
        layer's orbs not yet popped or leaked, plus last round's leaks not yet resolved."""
        newest = core.round * 100
        n = Tuning.orb_count(core.round)
        done_new = sum(1 for oid in self.done if newest <= oid < newest + 100)
        patch = sum(1 for oid in self.leaked_prev if oid not in self.done)
        return (n - done_new) + patch

    def child_ok(self, core, o, reserve=0):
        """Splitter children are a bonus: only tap one with taps to spare."""
        return core.taps_left - reserve > self.taps_needed(core)

    # -- helpers
    def delay(self, scale=1.0):
        m = self.reaction_ticks * scale
        return max(2, int(round(self.rng.gauss(m, 0.2 * m))))

    def aim(self, o):
        return (o.x + self.rng.gauss(0.0, self.aim_sigma),
                o.y + self.rng.gauss(0.0, self.aim_sigma))

    def register(self, core):
        """Create reaction timers for orbs that just became tappable."""
        t = core.tick
        line = core.field_height - HUD_HIDDEN
        for o in core.orbs:
            if o.y <= line and o.id not in self.info:
                self.info[o.id] = self.new_info(core, o, t)

    def new_info(self, core, o, t):
        # [due_tick, tries, ignore]
        return [t + self.delay(), 0, False]

    def after_tap(self, core, o, inf):
        inf[1] += 1
        if inf[1] > self.retry_limit:
            inf[2] = True
        else:
            inf[0] = core.tick + self.delay(0.6)     # re-check after a quicker look

    def act(self, core):
        raise NotImplementedError

    def tap_orb(self, core, o):
        self.last_tap_tick = core.tick
        inf = self.info[o.id]
        self.after_tap(core, o, inf)
        return self.aim(o)


class Careless(Bot):
    name = "careless"
    reaction_ticks = 27          # ~450 ms
    aim_sigma = 18.0
    min_gap = 10
    ignore_p = 0.08
    stray_p = 0.0015             # per tick: a tap at a random spot
    retry_limit = 1

    def new_info(self, core, o, t):
        return [t + self.delay(), 0, self.rng.random() < self.ignore_p]

    def act(self, core):
        self.register(core)
        t = core.tick
        if core.taps_left <= 0 or t - self.last_tap_tick < self.min_gap:
            return None
        best = None
        for o in core.orbs:
            inf = self.info.get(o.id)
            if inf is None or inf[2] or t < inf[0]:
                continue
            if best is None or inf[0] < self.info[best.id][0]:
                best = o
        if best is not None:
            return self.tap_orb(core, best)
        if self.rng.random() < self.stray_p:
            self.last_tap_tick = t
            return (self.rng.uniform(0, Tuning.field_width),
                    self.rng.uniform(0, core.field_height - HUD_HIDDEN))
        return None


class Average(Bot):
    name = "average"
    reaction_ticks = 18          # ~300 ms
    aim_sigma = 10.0
    min_gap = 8
    reserve_until = 360          # keeps 1 tap back until the last 2 seconds

    def wanted(self, core, o, reserve):
        if o.is_child:
            return self.child_ok(core, o, reserve)
        return o.layer == core.round or o.id in self.leaked_prev

    def act(self, core):
        self.register(core)
        t = core.tick
        reserve = 1 if t < self.reserve_until else 0
        if core.taps_left - reserve <= 0 or t - self.last_tap_tick < self.min_gap:
            return None
        best = None
        for o in core.orbs:
            inf = self.info.get(o.id)
            if inf is None or inf[2] or t < inf[0] or not self.wanted(core, o, reserve):
                continue
            # most urgent first: lowest on the field
            if best is None or o.y < best.y:
                best = o
        if best is not None:
            return self.tap_orb(core, best)
        return None


class Expert(Bot):
    name = "expert"
    reaction_ticks = 11          # ~180 ms
    aim_sigma = 5.0
    min_gap = 5
    retry_limit = 3
    urgent_ticks = 30            # leave room for a retry before the orb leaks

    def start_round(self, core):
        super().start_round(core)
        # peek at the recorded echo taps for this round: (tick, echo round, x, y)
        self.echo_taps = [(tk, r, x, y) for tk, lst in enumerate(core.echo_schedule) for (r, x, y) in lst]

    def echo_will_pop(self, core, o, speed):
        """Would some future echo tap land on this orb (using its current path)?
        Under the echo layer limit an echo of round k never pops an orb of a layer > k,
        so the newest layer is never left to the echoes."""
        t = core.tick
        reach = core.echo_reach + o.radius
        reach2 = reach * reach
        life = o.y / speed                      # ticks until it leaks
        limit = _core.ECHO_LAYER_LIMIT
        for (te, er, ex, ey) in self.echo_taps:
            dt = te - t
            if dt < 0:
                continue
            if dt >= life:
                break                           # echo_taps are in tick order
            if limit and o.layer > er:
                continue
            dx = o.x - ex
            dy = (o.y - speed * dt) - ey
            if dx * dx + dy * dy <= reach2:
                return True
        return False

    def act(self, core):
        self.register(core)
        t = core.tick
        if core.taps_left <= 0 or t - self.last_tap_tick < self.min_gap:
            return None
        ready = []
        for i, o in enumerate(core.orbs):
            inf = self.info.get(o.id)
            if inf is None or inf[2] or t < inf[0]:
                continue
            if o.is_child and not self.child_ok(core, o):
                continue
            speed = core.speeds[i]
            if o.id not in self.leaked_prev and self.echo_will_pop(core, o, speed):
                continue
            ready.append((o.y / speed, o))
        if not ready:
            return None
        ready.sort(key=lambda p: p[0])
        life, a = ready[0]
        take = False
        if life <= self.urgent_ticks or t >= Tuning.round_ticks - 40:
            take = True
        elif core.combo > 0 and core.combo_ticks_left <= 4:
            take = True                          # refresh the chain just in time
        elif core.combo == 0 and len(ready) >= 2:
            take = True                          # two targets within the window: start a chain
        if take:
            return self.tap_orb(core, a)
        return None



class Maestro(Bot):
    """Plays for the conductor rule: spends every tap, and strings them just in time
    through the stretch of the round where most echo taps land."""
    name = "maestro"
    reaction_ticks = 11
    aim_sigma = 5.0
    min_gap = 5
    retry_limit = 3
    urgent_ticks = 30
    slack = 3                    # refresh the chain this many ticks before it lapses

    def start_round(self, core):
        super().start_round(core)
        ticks = [tk for tk, lst in enumerate(core.echo_schedule) for _ in lst]
        self.echo_ticks = ticks
        step = max(6, core.combo_window - self.slack)
        length = core.tap_budget * step
        best_t, best_n = 0, -1
        for t0 in range(0, max(1, Tuning.round_ticks - 30), 6):
            n = sum(1 for tk in ticks if t0 <= tk <= t0 + length)
            if n > best_n:
                best_n, best_t = n, t0
        self.chain_start = best_t
        self.chain_end = best_t + length

    def act(self, core):
        self.register(core)
        t = core.tick
        if core.taps_left <= 0 or t - self.last_tap_tick < self.min_gap:
            return None
        ready = []
        for i, o in enumerate(core.orbs):
            inf = self.info.get(o.id)
            if inf is None or inf[2] or t < inf[0]:
                continue
            needed = (not o.is_child) and (o.layer == core.round or o.id in self.leaked_prev)
            ready.append((0 if needed else 1, o.y / core.speeds[i], o))
        if not ready:
            return None
        ready.sort(key=lambda p: (p[0], p[1]))
        needed = [p for p in ready if p[0] == 0]
        # 1. never let a needed orb leak
        if needed and (needed[0][1] <= self.urgent_ticks or t >= Tuning.round_ticks - 40):
            return self.tap_orb(core, needed[0][2])
        still = self.taps_needed(core)
        spare = core.taps_left - still
        in_chain = self.chain_start <= t <= self.chain_end
        live = core.combo > 0 and core.combo_ticks_left > 0
        if live and core.combo_ticks_left <= self.slack:
            # keep the chain alive: a needed orb if there is one, else spend a spare tap
            if needed:
                return self.tap_orb(core, needed[0][2])
            if spare > 0 and in_chain:
                return self.tap_orb(core, min(ready, key=lambda p: p[1])[2])
            return None
        if not live and in_chain:
            if needed:
                return self.tap_orb(core, needed[0][2])
            if spare > 0:
                return self.tap_orb(core, min(ready, key=lambda p: p[1])[2])
        return None


class Sprayer(Careless):
    """The owner's complaint: taps spread widely and evenly over the field and over the
    round's time, never aimed at an orb. From round 2 on it spends its whole budget each
    round on a regular grid (cells visited in a shuffled order) at evenly spaced ticks
    with a little jitter. Under the old rule its echoes blanket every later layer.
    Pure spraying never clears round 1 (quota 3, about one lucky hit), so in round 1 it
    plays like the careless bot: a player has to clear round 1 before any echo exists,
    and the complaint is about what the echoes do afterwards."""
    name = "sprayer"
    jitter = 3                   # +/- ticks of timing jitter

    def start_round(self, core):
        super().start_round(core)
        self.plan = []
        self.cursor = 0
        if core.round < 2:
            return
        n = max(1, core.tap_budget)
        w = Tuning.field_width
        h = core.field_height - HUD_HIDDEN
        cols = max(1, int(round(math.sqrt(n * w / h))))
        rows = int(math.ceil(n / float(cols)))
        cells = [((c + 0.5) * w / cols, (r + 0.5) * h / rows) for r in range(rows) for c in range(cols)]
        self.rng.shuffle(cells)
        cells = cells[:n]
        span = Tuning.round_ticks - 20
        plan = []
        for i, (x, y) in enumerate(cells):
            t = 10 + int((i + 0.5) * span / n) + self.rng.randint(-self.jitter, self.jitter)
            plan.append((max(0, min(Tuning.round_ticks - 1, t)), x, y))
        plan.sort()
        self.plan = plan

    def act(self, core):
        if core.round < 2:
            return Careless.act(self, core)
        if self.cursor < len(self.plan) and core.tick >= self.plan[self.cursor][0] and core.taps_left > 0:
            _t, x, y = self.plan[self.cursor]
            self.cursor += 1
            return (x, y)
        return None


BOTS = {"careless": Careless, "average": Average, "expert": Expert, "maestro": Maestro, "sprayer": Sprayer}
BOT_SEED = {"careless": 1, "average": 2, "expert": 3, "maestro": 4, "sprayer": 5}


# ---------------------------------------------------------------- card policies

# Priority for the old fixed-order policy, now called "priority" (first match among the
# offered cards wins). The "greedy" policy is run_sim.lookahead_pick: it plays the next
# two rounds once per offered card on a copy of the game and keeps the best. This list
# was written for the pre-rebalance cards and is kept only for comparison.
# Reasoning: score = value * min(combo,10) * gain per pop, and from round ~4 on
# most pops are echo pops, so Echo Gain multiplies the largest share of points.
# Golden multiplies every pop by ~1.57x (2x at level 2) for free. Long Combo
# keeps the x10 cap alive when echoes leave gaps. Blast/Aftershock clear
# neighbours (more pops, longer combos). Live Gain only multiplies the new layer
# and patches. Splitter adds small orbs that echoes do not follow. Extra Taps and
# Wide Echoes only help bots that run short of taps / suffer echo misses.
GREEDY_PRIORITY = [ECHO_GAIN, GOLDEN, LONG_COMBO, BLAST, AFTERSHOCK,
                   LIVE_GAIN, EXTRA_TAPS, WIDE_ECHOES, SPLITTER]


def choose_card(policy, offer, rng):
    kinds = [c.kind for c in offer]
    if policy == "first":
        return kinds[0]
    if policy == "random":
        return rng.choice(kinds)
    if policy == "none":
        return None                     # never take a card (baseline)
    if policy.startswith("only:"):      # take that card whenever offered, nothing else
        k = policy[5:]
        return k if k in kinds else None
    if policy == "priority":
        return min(kinds, key=GREEDY_PRIORITY.index)
    raise ValueError(policy)
