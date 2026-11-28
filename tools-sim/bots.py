"""Bot players for the Encore simulator.

A bot is asked once per tick, BEFORE core.step(), for the taps it makes at that
tick (at most one). It only reads what a human could see (orbs on the field,
their positions, the current combo/taps left) plus, for the expert only, the
recorded echo taps (a player who learned the pattern). Its randomness comes from
its own random.Random, never from the game's SeededRNG.
"""
import random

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
        self.info = {}
        self.last_tap_tick = -100
        self.round_seen = 0

    # -- lifecycle
    def start_round(self, core):
        self.leaked_prev = self.leaked_cur
        self.leaked_cur = set()
        self.info = {}
        self.last_tap_tick = -100
        self.round_seen = core.round

    def observe(self, events):
        for e in events:
            if e[0] == 'orbLeaked':
                oid = e[1][0]
                if oid < CHILD_ID_BASE:      # child ids are not stable between rounds
                    self.leaked_cur.add(oid)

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

    def wanted(self, core, o):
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
            if inf is None or inf[2] or t < inf[0] or not self.wanted(core, o):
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
        # peek at the recorded echo taps for this round: (tick, x, y)
        self.echo_taps = [(tk, x, y) for tk, lst in enumerate(core.echo_schedule) for (_r, x, y) in lst]

    def echo_will_pop(self, core, o, speed):
        """Would some future echo tap land on this orb (using its current path)?"""
        t = core.tick
        reach = core.echo_reach + o.radius
        reach2 = reach * reach
        life = o.y / speed                      # ticks until it leaks
        for (te, ex, ey) in self.echo_taps:
            dt = te - t
            if dt < 0:
                continue
            if dt >= life:
                break                           # echo_taps are in tick order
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


BOTS = {"careless": Careless, "average": Average, "expert": Expert}


# ---------------------------------------------------------------- card policies

# Priority for the "greedy" policy (first match among the offered cards wins).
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
    if policy == "greedy":
        return min(kinds, key=GREEDY_PRIORITY.index)
    raise ValueError(policy)
