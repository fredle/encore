"""Faithful Python 3 port of Encore's Tuning.swift and GameCore.swift.

Names are snake_case versions of the Swift names. Operation order of every
Double expression is kept as in Swift. Every UInt64 operation is masked.

Events are plain tuples (snapshots, like Swift's value-type enum payloads):
    ('orbSpawned', orb)
    ('tap', x, y, source, hit)
    ('tapRefused', x, y)
    ('orbPopped', orb, source, points, combo, by_blast)
    ('blast', x, y, radius, source)
    ('orbLeaked', orb, penalty)
where orb is the tuple (id, layer, x, y, radius, is_golden, is_child, note)
and source is LIVE or ('echo', round).

Phases: PLAYING, GAME_OVER, ROUND_CLEARED_OFFER = ('roundCleared', True),
ROUND_CLEARED_NO_OFFER = ('roundCleared', False).
"""
import math
import random
import struct
from dataclasses import dataclass

MASK = (1 << 64) - 1


def to_int64(v):
    v &= MASK
    return v - (1 << 64) if v >= (1 << 63) else v


# ---------------------------------------------------------------- Random

class SeededRNG:
    """SplitMix64."""

    def __init__(self, seed):
        self.state = seed & MASK

    def next(self):
        self.state = (self.state + 0x9E3779B97F4A7C15) & MASK
        z = self.state
        z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) & MASK
        z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & MASK
        return z ^ (z >> 31)

    def unit(self):
        bits = self.next() >> 11
        return float(bits) * (1.0 / 9007199254740992.0)

    def int_in(self, lo, hi):
        """Uniform integer in the closed range lo...hi."""
        width = (hi - lo) & MASK          # UInt64(bitPattern: Int64(hi) &- Int64(lo))
        span = (width + 1) & MASK
        r = self.next()
        if span == 0:
            return to_int64(lo + to_int64(r))
        return lo + (r % span)


def encore_mix(a, b):
    rng = SeededRNG((a & MASK) ^ (((b & MASK) * 0xD1B54A32D192ED03) & MASK))
    rng.next()
    return rng.next()


def double_bit_pattern(d):
    return struct.unpack('<Q', struct.pack('<d', d))[0]


# ---------------------------------------------------------------- Tuning parameters
#
# Module-level so tune.py can try variants (set them before creating a GameCore,
# in every worker process). Defaults are the values shipped in Tuning.swift.

# Quota: QUOTA_TABLE[r-1] for rounds 1..len(QUOTA_TABLE); after that each round is
# ceil(previous * QUOTA_GROWTH_NUM / QUOTA_GROWTH_DEN), integer maths only.
QUOTA_TABLE = (3, 8, 22, 34, 55, 85, 130, 200, 320, 460)
QUOTA_GROWTH_NUM = 150
QUOTA_GROWTH_DEN = 100
QUOTA_CAP = 1_000_000_000_000_000

# Leak: max(LEAK_MIN, ceil(quota * LEAK_PERCENT / 100)), integer maths only.
LEAK_PERCENT = 10
LEAK_MIN = 1

# Safety Net (CardKind wideEchoes): the first SAFETY_NET_PER_LEVEL * level orbs that
# would leak in a round are caught and popped by the newest echo instead.
SAFETY_NET_PER_LEVEL = 4

# Splitter children: points each (before combo and gain) and speed relative to the parent.
SPLITTER_CHILD_VALUE = 2
SPLITTER_CHILD_SPEED = 1.0
# Children that reach the bottom fade away (no leak, no penalty, no combo break, no event).
SPLITTER_CHILDREN_FADE = True
# Live Gain: your own pops score x(1 + LIVE_GAIN_PER_LEVEL * level).
LIVE_GAIN_PER_LEVEL = 1
# Extra Taps: + this many taps per round per level.
EXTRA_TAPS_PER_LEVEL = 3
# Blast: an orb popped by a burst (not by the tap itself) is worth this many points.
BURST_POP_VALUE = 2
# Echo layer limit: an echo recorded in round k (and any burst it sets off) only sees
# orbs of layers 1...k; newer layers pass through it. False = the old rule (an echo
# pops whatever is nearest), kept so before/after can be measured. Swift: always on.
ECHO_LAYER_LIMIT = True


def _quota_rule(round):
    r = max(1, round)
    n = len(QUOTA_TABLE)
    if r <= n:
        return QUOTA_TABLE[r - 1]
    q = QUOTA_TABLE[n - 1]
    k = n
    while k < r:
        q = (q * QUOTA_GROWTH_NUM + QUOTA_GROWTH_DEN - 1) // QUOTA_GROWTH_DEN
        if q > QUOTA_CAP:
            q = QUOTA_CAP
        k += 1
    return q


# ---------------------------------------------------------------- Tuning

class Tuning:
    ticks_per_second = 60
    round_ticks = 480
    field_width = 360.0

    @staticmethod
    def orb_count(layer):
        l = max(1, layer)
        return min(16, 5 + l)

    @staticmethod
    def orb_radius(layer):
        l = max(1, layer)
        r = 27 - l
        return float(max(18, r))

    @staticmethod
    def fall_ticks(layer):
        l = max(1, layer)
        t = 247 - 7 * l
        return max(170, t)

    spawn_quantum = 12

    live_reach = 14.0
    echo_reach = 14.0

    @staticmethod
    def tap_budget(round, extra_taps_level):
        return Tuning.orb_count(round) + 3 + EXTRA_TAPS_PER_LEVEL * max(0, extra_taps_level)

    combo_window_ticks = 18
    long_combo_per_level = 6
    combo_cap = 10
    golden_value = 5

    @staticmethod
    def leak_penalty(round):
        q = Tuning.quota(round)
        return max(LEAK_MIN, (q * LEAK_PERCENT + 99) // 100)

    @staticmethod
    def quota(round):
        return _quota_rule(round)

    @staticmethod
    def safety_net(level):
        return SAFETY_NET_PER_LEVEL * max(0, level)

    blast_base_radius = 40.0
    blast_per_level = 22.0

    @staticmethod
    def max_level(kind):
        return _MAX_LEVEL[kind]

    card_every_rounds = 2


# ---------------------------------------------------------------- Cards

BLAST = 'blast'
AFTERSHOCK = 'aftershock'
WIDE_ECHOES = 'wideEchoes'
SPLITTER = 'splitter'
LONG_COMBO = 'longCombo'
GOLDEN = 'golden'
ECHO_GAIN = 'echoGain'
LIVE_GAIN = 'liveGain'
EXTRA_TAPS = 'extraTaps'

ALL_KINDS = (BLAST, AFTERSHOCK, WIDE_ECHOES, SPLITTER, LONG_COMBO, GOLDEN,
             ECHO_GAIN, LIVE_GAIN, EXTRA_TAPS)  # CaseIterable order = declaration order

_MAX_LEVEL = {BLAST: 3, AFTERSHOCK: 2, WIDE_ECHOES: 3, SPLITTER: 2,
              LONG_COMBO: 3, GOLDEN: 2, ECHO_GAIN: 3, LIVE_GAIN: 3, EXTRA_TAPS: 3}

_SLOT = {k: i for i, k in enumerate(ALL_KINDS)}   # encoreSlot
SLOT_COUNT = 9

# EncoreCardCategory raw values
CAT_YOUR_TAPS, CAT_ECHOES, CAT_ORBS, CAT_CHAIN, CAT_COMBO = 0, 1, 2, 3, 4
CATEGORY = {LIVE_GAIN: CAT_YOUR_TAPS, EXTRA_TAPS: CAT_YOUR_TAPS,
            WIDE_ECHOES: CAT_ECHOES, ECHO_GAIN: CAT_ECHOES,
            SPLITTER: CAT_ORBS, GOLDEN: CAT_ORBS,
            BLAST: CAT_CHAIN, AFTERSHOCK: CAT_CHAIN,
            LONG_COMBO: CAT_COMBO}


@dataclass(frozen=True)
class Card:
    kind: str
    level: int
    title: str
    detail: str
    symbol: str


def echo_gain_text(level):
    """Echo Gain multiplier (2 + level) / 2 as text: 1.5, 2, 2.5 (port of Tuning.echoGainText)."""
    halves = 2 + max(0, level)
    if halves % 2 == 0:
        return "%d" % (halves // 2)
    return "%d.5" % (halves // 2)


def make_card(kind, level):
    if kind == BLAST:
        title, symbol = "Blast", "burst.fill"
        detail = "Any orb you or an echo taps bursts and pops orbs touching it." if level <= 1 else "Bursts reach further."
    elif kind == AFTERSHOCK:
        title, symbol = "Aftershock", "sparkles"
        detail = "Orbs popped by a burst burst too." if level <= 1 else "Burst chains go one more step."
    elif kind == WIDE_ECHOES:
        title, symbol = "Safety Net", "shield.lefthalf.filled"
        detail = ("The first %d orbs to reach the bottom each round are caught and popped."
                  % Tuning.safety_net(level))
    elif kind == SPLITTER:
        title, symbol = "Splitter", "arrow.triangle.branch"
        detail = ("Popped orbs split into 2 small orbs worth %d points each." % SPLITTER_CHILD_VALUE
                  if level <= 1 else "Popped orbs split into 3 small orbs.")
    elif kind == LONG_COMBO:
        title, symbol = "Long Combo", "timer"
        if level <= 1:
            detail = "Combos last a third longer between pops."
        elif level == 2:
            detail = "Combos last two thirds longer between pops."
        else:
            detail = "Combos last twice as long between pops."
    elif kind == GOLDEN:
        title, symbol = "Golden", "star.fill"
        detail = "1 in 7 orbs turns gold, worth 5 points." if level <= 1 else "Gold orbs are worth 8 points."
    elif kind == ECHO_GAIN:
        title, symbol = "Echo Gain", "waveform"
        detail = "Every echo pop scores x%s." % echo_gain_text(level)
    elif kind == LIVE_GAIN:
        title, symbol = "Live Gain", "hand.tap.fill"
        detail = "Your own pops score x%d." % (1 + LIVE_GAIN_PER_LEVEL * level)
    else:  # EXTRA_TAPS
        title, symbol = "Extra Taps", "plus.circle.fill"
        detail = ("+%d taps every round." % EXTRA_TAPS_PER_LEVEL) if level <= 1 else "+%d more taps every round (+%d in all)." % (EXTRA_TAPS_PER_LEVEL, EXTRA_TAPS_PER_LEVEL * level)
    return Card(kind, level, title, detail, symbol)


# ---------------------------------------------------------------- Orbs, events, phases

class Orb:
    __slots__ = ('id', 'layer', 'x', 'y', 'radius', 'is_golden', 'is_child', 'note')

    def __init__(self, id, layer, x, y, radius, is_golden, is_child, note):
        self.id = id
        self.layer = layer
        self.x = x
        self.y = y
        self.radius = radius
        self.is_golden = is_golden
        self.is_child = is_child
        self.note = note

    def snap(self):
        return (self.id, self.layer, self.x, self.y, self.radius,
                self.is_golden, self.is_child, self.note)


LIVE = 'live'

PLAYING = 'playing'
GAME_OVER = 'gameOver'
ROUND_CLEARED_OFFER = ('roundCleared', True)
ROUND_CLEARED_NO_OFFER = ('roundCleared', False)


@dataclass(frozen=True)
class RoundSummary:
    round: int
    score: int
    quota: int
    pops: int
    live_pops: int
    echo_pops: int
    leaks: int
    best_combo: int
    taps_used: int
    live_points: int
    echo_points: int

    @property
    def cleared(self):
        return self.score >= self.quota

    @property
    def shortfall(self):
        return max(0, self.quota - self.score)


# ---------------------------------------------------------------- Private helpers

class _OrbDef:
    __slots__ = ('id', 'layer', 'spawn_tick', 'x', 'radius', 'speed', 'golden_roll', 'note')

    def __init__(self, id, layer, spawn_tick, x, radius, speed, golden_roll, note):
        self.id = id
        self.layer = layer
        self.spawn_tick = spawn_tick
        self.x = x
        self.radius = radius
        self.speed = speed
        self.golden_roll = golden_roll
        self.note = note


def encore_note(x, layer):
    raw = int(x / 72.0)                 # Int(Double) truncates toward zero
    column = min(4, max(0, raw))
    band = (max(1, layer) - 1) % 3
    return column + 5 * band


def encore_golden_roll(seed, orb_id):
    h = encore_mix(seed ^ 0x601DE50000000001, orb_id)
    return h % 7 == 0


def encore_crowded(x, spawn_tick, min_gap, defs):
    for d in defs:
        if abs(d.spawn_tick - spawn_tick) <= 24 and abs(d.x - x) < min_gap:
            return True
    return False


def encore_make_layer(seed, layer, field_height):
    layer_seed = encore_mix(encore_mix(seed, layer), double_bit_pattern(field_height))
    rng = SeededRNG(layer_seed)
    count = Tuning.orb_count(layer)
    radius = Tuning.orb_radius(layer)
    fall = Tuning.fall_ticks(layer)
    quantum = max(1, Tuning.spawn_quantum)
    max_tick = max(0, Tuning.round_ticks - fall - 12)
    slot_count = max_tick // quantum + 1
    speed = (field_height + radius) / float(max(1, fall))
    margin = 12.0
    x_low = radius + margin
    x_high = max(x_low, Tuning.field_width - radius - margin)
    min_gap = 2.5 * radius

    defs = []
    for i in range(count):
        s_low = min(slot_count - 1, (slot_count * i) // count)
        s_high = (slot_count * (i + 1)) // count - 1
        if s_high < s_low:
            s_high = s_low
        if s_high > slot_count - 1:
            s_high = slot_count - 1
        spawn_tick = rng.int_in(s_low, s_high) * quantum

        x = x_low + rng.unit() * (x_high - x_low)
        rerolls = 0
        while rerolls < 12 and encore_crowded(x, spawn_tick, min_gap, defs):
            x = x_low + rng.unit() * (x_high - x_low)
            rerolls += 1

        oid = layer * 100 + i
        defs.append(_OrbDef(oid, layer, spawn_tick, x, radius, speed,
                            encore_golden_roll(seed, oid), encore_note(x, layer)))
    return defs


# ---------------------------------------------------------------- Core

class GameCore:
    def __init__(self, seed, field_height):
        self.seed = seed & MASK
        self.field_height = float(field_height)

        self.round = 1
        self.tick = 0
        self.phase = PLAYING
        self.orbs = []
        self.round_score = 0
        self.total_score = 0
        self.combo = 0
        self.taps_left = 0
        self.history = []

        self.speeds = []
        self.levels = [0] * SLOT_COUNT
        self.recordings = []       # index = round - 1, list of (tick, x, y)
        self.layer_defs = []       # index = layer - 1
        self.spawn_list = []
        self.spawn_cursor = 0
        self.echo_schedule = []    # index = tick, list of (round, x, y)
        self.next_child_id = 100000
        self.last_pop_tick = -1000000
        self.stat_pops = 0
        self.stat_live_pops = 0
        self.stat_echo_pops = 0
        self.stat_leaks = 0
        self.stat_best_combo = 0
        self.stat_taps_used = 0
        self.stat_live_points = 0
        self.stat_echo_points = 0
        self.net_left = 0
        self._set_up_round()

    # -- computed properties
    @property
    def quota(self):
        return Tuning.quota(self.round)

    @property
    def tap_budget(self):
        return Tuning.tap_budget(self.round, self.level(EXTRA_TAPS))

    @property
    def echo_count(self):
        return self.round - 1

    def level(self, kind):
        return self.levels[_SLOT[kind]]

    @property
    def combo_window(self):
        return Tuning.combo_window_ticks + Tuning.long_combo_per_level * self.level(LONG_COMBO)

    @property
    def combo_ticks_left(self):
        if not self.combo > 0:
            return 0
        return max(0, self.combo_window - (self.tick - self.last_pop_tick))

    @property
    def echo_reach(self):
        return Tuning.echo_reach

    # -- public actions
    def live_tap(self, x, y):
        if self.phase != PLAYING:
            return []
        if self.taps_left <= 0:
            return [('tapRefused', x, y)]
        self.taps_left -= 1
        self.stat_taps_used += 1
        index = self.round - 1
        if 0 <= index < len(self.recordings):
            self.recordings[index].append((self.tick, x, y))
        events = []
        self._resolve_tap(x, y, LIVE, Tuning.live_reach, events)
        return events

    def step(self):
        if self.phase != PLAYING:
            return []
        events = []

        # 0. the combo lapses once its window has passed with no pop of the player's own
        if self.combo > 0 and self.tick - self.last_pop_tick > self.combo_window:
            self.combo = 0

        # 1. echo taps recorded at this tick (before this tick's spawns)
        if 0 <= self.tick < len(self.echo_schedule):
            due = self.echo_schedule[self.tick]
            if due:
                reach = Tuning.echo_reach
                for (er, ex, ey) in due:
                    self._resolve_tap(ex, ey, ('echo', er), reach, events)

        # 2. spawn
        golden_owned = self.level(GOLDEN) > 0
        while self.spawn_cursor < len(self.spawn_list) and self.spawn_list[self.spawn_cursor].spawn_tick <= self.tick:
            d = self.spawn_list[self.spawn_cursor]
            self.spawn_cursor += 1
            golden = d.golden_roll and golden_owned
            orb = Orb(d.id, d.layer, d.x, self.field_height + d.radius, d.radius, golden, False, d.note)
            self.orbs.append(orb)
            self.speeds.append(d.speed)
            events.append(('orbSpawned', orb.snap()))

        # 3. move
        orbs = self.orbs
        speeds = self.speeds
        for m in range(len(orbs)):
            orbs[m].y -= speeds[m]

        # 4. leaks (the safety net catches the first few of the round)
        i = 0
        while i < len(self.orbs):
            if self.orbs[i].y <= 0:
                if self.orbs[i].is_child and SPLITTER_CHILDREN_FADE:
                    # splitter children fade out at the floor: no penalty, no combo break, no event
                    del self.orbs[i]
                    del self.speeds[i]
                elif self.net_left > 0:
                    self.net_left -= 1
                    source = ('echo', self.round - 1) if self.round >= 2 else LIVE
                    self._pop_orb(i, source, False, events, [], False)
                else:
                    leaked = self.orbs[i]
                    del self.orbs[i]
                    del self.speeds[i]
                    penalty = Tuning.leak_penalty(self.round)
                    self.round_score = max(0, self.round_score - penalty)
                    self.combo = 0
                    self.stat_leaks += 1
                    events.append(('orbLeaked', leaked.snap(), penalty))
            else:
                i += 1

        # 5. advance tick; finish round
        self.tick += 1
        if self.tick >= Tuning.round_ticks:
            self._finish_round()
        return events

    def card_offer(self):
        if self.phase != ROUND_CLEARED_OFFER:
            return []
        pool = self._eligible_kinds()
        rng = SeededRNG(encore_mix(self.seed ^ 0xCA2D0FFE20000001, self.round))
        kinds = []
        used_categories = []

        owns_any = False
        for lv in self.levels:
            if lv > 0:
                owns_any = True
        if not owns_any and BLAST in pool:
            pool.remove(BLAST)
            kinds.append(BLAST)
            used_categories.append(CATEGORY[BLAST])

        while len(kinds) < 3 and pool:
            candidates = []
            for p in range(len(pool)):
                if CATEGORY[pool[p]] not in used_categories:
                    candidates.append(p)
            if not candidates:
                pick_index = rng.int_in(0, len(pool) - 1)
            else:
                pick_index = candidates[rng.int_in(0, len(candidates) - 1)]
            kind = pool[pick_index]
            del pool[pick_index]
            kinds.append(kind)
            used_categories.append(CATEGORY[kind])

        if not owns_any and len(kinds) > 1 and kinds[0] == BLAST:
            slot = rng.int_in(0, len(kinds) - 1)
            kinds[0], kinds[slot] = kinds[slot], kinds[0]

        return [make_card(k, self.level(k) + 1) for k in kinds]

    def begin_next_round(self, picked):
        if not (isinstance(self.phase, tuple) and self.phase[0] == 'roundCleared'):
            return
        offers_card = self.phase[1]
        if offers_card and picked is not None:
            allowed = False
            for card in self.card_offer():
                if card.kind == picked:
                    allowed = True
            if allowed:
                slot = _SLOT[picked]
                self.levels[slot] = min(Tuning.max_level(picked), self.levels[slot] + 1)
        self.round += 1
        self.phase = PLAYING
        self._set_up_round()

    def restart_round(self):
        if self.phase != PLAYING and self.history and self.history[-1].round == self.round:
            last = self.history.pop()
            self.total_score -= last.score
        index = self.round - 1
        if 0 <= index < len(self.recordings):
            self.recordings[index] = []
        self.phase = PLAYING
        self._set_up_round()

    # -- private
    def _eligible_kinds(self):
        result = []
        for kind in ALL_KINDS:
            if self.level(kind) >= Tuning.max_level(kind):
                continue
            if kind == AFTERSHOCK and self.level(BLAST) == 0:
                continue
            result.append(kind)
        return result

    def _set_up_round(self):
        self.tick = 0
        self.orbs = []
        self.speeds = []
        self.round_score = 0
        self.combo = 0
        self.taps_left = self.tap_budget
        self.next_child_id = 100000
        self.last_pop_tick = -1000000
        self.stat_pops = 0
        self.stat_live_pops = 0
        self.stat_echo_pops = 0
        self.stat_leaks = 0
        self.stat_best_combo = 0
        self.stat_taps_used = 0
        self.stat_live_points = 0
        self.stat_echo_points = 0
        self.net_left = Tuning.safety_net(self.level(WIDE_ECHOES))

        while len(self.recordings) < self.round:
            self.recordings.append([])
        while len(self.layer_defs) < self.round:
            layer = len(self.layer_defs) + 1
            self.layer_defs.append(encore_make_layer(self.seed, layer, self.field_height))

        lst = []
        l = 0
        while l < self.round and l < len(self.layer_defs):
            lst.extend(self.layer_defs[l])
            l += 1
        lst.sort(key=lambda d: (d.spawn_tick, d.layer, d.id))
        self.spawn_list = lst
        self.spawn_cursor = 0

        schedule = [[] for _ in range(Tuning.round_ticks)]
        r = 0
        while r < self.round - 1 and r < len(self.recordings):
            for (t_tick, tx, ty) in self.recordings[r]:
                if 0 <= t_tick < Tuning.round_ticks:
                    schedule[t_tick].append((r + 1, tx, ty))
            r += 1
        self.echo_schedule = schedule

    def _finish_round(self):
        summary = RoundSummary(
            round=self.round, score=self.round_score, quota=self.quota,
            pops=self.stat_pops, live_pops=self.stat_live_pops, echo_pops=self.stat_echo_pops,
            leaks=self.stat_leaks, best_combo=self.stat_best_combo, taps_used=self.stat_taps_used,
            live_points=self.stat_live_points, echo_points=self.stat_echo_points)
        self.history.append(summary)
        self.total_score += self.round_score
        self.orbs = []
        self.speeds = []
        if summary.cleared:
            offers = (self.round % Tuning.card_every_rounds == 0) and len(self._eligible_kinds()) > 0
            self.phase = ROUND_CLEARED_OFFER if offers else ROUND_CLEARED_NO_OFFER
        else:
            self.phase = GAME_OVER

    def _resolve_tap(self, x, y, source, reach, events):
        # Echo layer limit: an echo of round k (and its bursts) ignores orbs of layers > k.
        # Live taps (max_layer 0 = no limit) can pop anything.
        max_layer = max(1, source[1]) if (ECHO_LAYER_LIMIT and source != LIVE) else 0
        best = -1
        best_dist = float('inf')
        orbs = self.orbs
        sqrt = math.sqrt
        for k in range(len(orbs)):
            o = orbs[k]
            if max_layer > 0 and o.layer > max_layer:
                continue
            dx = o.x - x
            dy = o.y - y
            d = sqrt(dx * dx + dy * dy)
            if d <= o.radius + reach and d < best_dist:
                best = k
                best_dist = d
        events.append(('tap', x, y, source, best >= 0))
        if not best >= 0:
            return

        immune = []
        first = self._pop_orb(best, source, False, events, immune)

        blast_level = self.level(BLAST)
        if not blast_level > 0:
            return
        radius = Tuning.blast_base_radius + Tuning.blast_per_level * float(blast_level - 1)
        generations = 1 + self.level(AFTERSHOCK)

        frontier = [(first.x, first.y)]
        gen = 0
        while gen < generations and frontier:
            next_frontier = []
            for (cx, cy) in frontier:
                events.append(('blast', cx, cy, radius, source))
                targets = []
                for o in self.orbs:
                    if o.id in immune:
                        continue
                    if max_layer > 0 and o.layer > max_layer:
                        continue
                    dx = o.x - cx
                    dy = o.y - cy
                    d = sqrt(dx * dx + dy * dy)
                    if d <= radius + o.radius:
                        targets.append((d, o.id))
                targets.sort()          # (dist asc, id asc)
                for (_d, tid) in targets:
                    idx = -1
                    for j in range(len(self.orbs)):
                        if self.orbs[j].id == tid:
                            idx = j
                            break
                    if idx >= 0:
                        popped = self._pop_orb(idx, source, True, events, immune)
                        next_frontier.append((popped.x, popped.y))
            frontier = next_frontier
            gen += 1

    def _pop_orb(self, index, source, by_blast, events, immune, can_split=True):
        orb = self.orbs[index]
        parent_speed = self.speeds[index]
        del self.orbs[index]
        del self.speeds[index]

        # Conductor rule: only the player's own pops build the combo and keep its window
        # open; an echo pop scores at that combo while the window is open, else at x1.
        window = Tuning.combo_window_ticks + Tuning.long_combo_per_level * self.level(LONG_COMBO)
        if source == LIVE:
            if self.tick - self.last_pop_tick <= window:
                self.combo += 1
            else:
                self.combo = 1
            self.last_pop_tick = self.tick
            if self.combo > self.stat_best_combo:
                self.stat_best_combo = self.combo
            event_combo = self.combo
        else:
            event_combo = self.combo if (self.combo > 0 and self.tick - self.last_pop_tick <= window) else 1
        multiplier = min(event_combo, Tuning.combo_cap)

        value = 1
        if orb.is_golden:
            value = 8 if self.level(GOLDEN) >= 2 else Tuning.golden_value
        elif orb.is_child:
            value = SPLITTER_CHILD_VALUE
        elif by_blast:
            value = BURST_POP_VALUE
        if source == LIVE:
            gain = 1 + LIVE_GAIN_PER_LEVEL * self.level(LIVE_GAIN)
            self.stat_live_pops += 1
            points = value * multiplier * gain
        else:
            # Echo Gain: x(1 + 0.5 * level), in integer halves
            halves = 2 + self.level(ECHO_GAIN)
            self.stat_echo_pops += 1
            points = (value * multiplier * halves) // 2
        self.stat_pops += 1
        self.round_score += points
        if source == LIVE:
            self.stat_live_points += points
        else:
            self.stat_echo_points += points
        events.append(('orbPopped', orb.snap(), source, points, event_combo, by_blast))

        split_level = self.level(SPLITTER)
        if can_split and split_level > 0 and not orb.is_child:
            n = 3 if split_level >= 2 else 2
            child_radius = orb.radius * 0.6
            child_speed = parent_speed * SPLITTER_CHILD_SPEED
            spread = orb.radius * 0.9
            for c in range(n):
                fraction = float(c) / float(n - 1) if n > 1 else 0.5
                cx = orb.x - spread + 2.0 * spread * fraction
                cx = min(Tuning.field_width - child_radius, max(child_radius, cx))
                child = Orb(self.next_child_id, orb.layer, cx, orb.y, child_radius,
                            False, True, encore_note(cx, orb.layer))
                self.next_child_id += 1
                self.orbs.append(child)
                self.speeds.append(child_speed)
                immune.append(child.id)
                events.append(('orbSpawned', child.snap()))
        return orb


# ---------------------------------------------------------------- Self-check (port of encoreCoreSelfCheck)

def self_check():
    failures = []
    if Tuning.quota(1) != 3:
        failures.append("quota(1) should be 3, got %d" % Tuning.quota(1))
    if Tuning.quota(2) != 8:
        failures.append("quota(2) should be 8, got %d" % Tuning.quota(2))
    if Tuning.quota(3) != 22:
        failures.append("quota(3) should be 22, got %d" % Tuning.quota(3))
    if Tuning.quota(4) != 34:
        failures.append("quota(4) should be 34, got %d" % Tuning.quota(4))
    if Tuning.quota(11) != 690:
        failures.append("quota(11) should be 690, got %d" % Tuning.quota(11))
    if Tuning.leak_penalty(1) != 1:
        failures.append("leakPenalty(1) should be 1, got %d" % Tuning.leak_penalty(1))
    if Tuning.leak_penalty(4) != 4:
        failures.append("leakPenalty(4) should be 4, got %d" % Tuning.leak_penalty(4))
    if Tuning.orb_count(1) != 6:
        failures.append("round 1 should have 6 orbs")

    def run_once():
        res = {'trace': [], 'history': [], 'total': 0, 'echo_l1': 0, 'tapfail': []}
        core = GameCore(0xE4C02E0012345678, 720.0)
        if core.quota != 3:
            res['tapfail'].append("core.quota in round 1 should be 3, got %d" % core.quota)
        if core.taps_left != core.tap_budget:
            res['tapfail'].append("tapsLeft should start at tapBudget")
        tapped = []
        guard = 0
        while core.round <= 3 and guard < 10000:
            guard += 1
            if core.phase == GAME_OVER:
                guard = 10000
            elif isinstance(core.phase, tuple):          # roundCleared
                offers_card = core.phase[1]
                if core.round >= 3:
                    guard = 10000
                else:
                    offer = core.card_offer()
                    if offers_card and not offer:
                        res['tapfail'].append("card due but offer empty")
                    if not offers_card and offer:
                        res['tapfail'].append("offer should be empty when no card is due")
                    pick = offer[0].kind if (offers_card and offer) else None
                    res['trace'].append("pick %r" % (pick,))
                    core.begin_next_round(pick)
                    tapped = []
                    if core.taps_left != core.tap_budget:
                        res['tapfail'].append("tapsLeft should reset to tapBudget")
                    if core.quota != Tuning.quota(core.round):
                        res['tapfail'].append("quota mismatch in round %d" % core.round)
            else:                                        # playing
                newest = core.round
                snapshot = [o.snap() for o in core.orbs]
                for orb in snapshot:
                    oid, layer, ox, oy, _r, _g, is_child, _n = orb
                    if layer == newest and not is_child and oid not in tapped:
                        if oy <= core.field_height / 2:
                            tapped.append(oid)
                            current = None
                            for o in core.orbs:
                                if o.id == oid:
                                    current = o
                                    break
                            if current is not None:
                                before = core.taps_left
                                events = core.live_tap(current.x, current.y)
                                if before > 0 and core.taps_left != before - 1:
                                    res['tapfail'].append(
                                        "tapsLeft should drop by 1 (was %d, now %d)" % (before, core.taps_left))
                                for e in events:
                                    res['trace'].append("r%dt%d %r" % (core.round, core.tick, e))
                round_before = core.round
                events = core.step()
                for e in events:
                    res['trace'].append("r%d %r" % (round_before, e))
                    if (round_before == 2 and e[0] == 'orbPopped' and e[2] == ('echo', 1) and e[1][1] == 1):
                        res['echo_l1'] += 1
        res['history'] = list(core.history)
        res['total'] = core.total_score
        return res

    a = run_once()
    b = run_once()
    failures.extend(a['tapfail'])
    if a['trace'] != b['trace']:
        failures.append("two identical runs produced different event traces")
    if a['history'] != b['history']:
        failures.append("two identical runs produced different histories")
    if a['total'] != b['total']:
        failures.append("two identical runs produced different total scores")
    if len(a['history']) < 3:
        failures.append("expected 3 finished rounds, got %d" % len(a['history']))
    if a['history']:
        first = a['history'][0]
        if first.quota != 3:
            failures.append("round 1 summary quota should be 3")
        if not first.cleared:
            failures.append("round 1 should be cleared by tapping every orb")
        if first.live_pops != 6:
            failures.append("round 1 should have 6 live pops, got %d" % first.live_pops)
    if len(a['history']) >= 2:
        if a['history'][1].quota != 8:
            failures.append("round 2 summary quota should be 8")
        if a['history'][1].echo_pops < 1:
            failures.append("round 2 should have echo pops")
    if a['echo_l1'] < 1:
        failures.append("echo of round 1 should pop layer 1 orbs in round 2")
    if ECHO_LAYER_LIMIT:                  # always on in Swift
        failures.extend(layer_limit_check())
    return failures


def layer_limit_check():
    """Echo layer limit (port of the Swift self-check block): in round 1 a tap is placed
    where layer 2's first orb will be at tick T in round 2. In round 2 that echo tap
    must pass through the orb (no pop, tap shows as a miss); a live tap on the same orb
    right after must pop it."""
    failures = []
    seed = 0xE4C02E0012345678
    h = 720.0
    d2 = encore_make_layer(seed, 2, h)[0]
    t_hit = d2.spawn_tick + Tuning.fall_ticks(2) // 2
    y_hit = h + d2.radius - d2.speed * float(t_hit - d2.spawn_tick)
    core = GameCore(seed, h)
    tapped = []
    guard = 0
    while core.phase == PLAYING and guard < 1000:
        guard += 1
        if core.tick == t_hit:
            core.live_tap(d2.x, y_hit)
        for o in list(core.orbs):
            if o.layer == 1 and o.id not in tapped and o.y <= h / 2:
                tapped.append(o.id)
                core.live_tap(o.x, o.y)
        core.step()
    if core.phase != ROUND_CLEARED_NO_OFFER:
        failures.append("layer limit: round 1 should clear with no card offer")
        return failures
    core.begin_next_round(None)
    echo_popped = False
    echo_missed = False
    guard = 0
    while core.phase == PLAYING and core.tick <= t_hit and guard < 1000:
        guard += 1
        at = core.tick
        for e in core.step():
            if e[0] == 'orbPopped' and e[1][0] == d2.id:
                echo_popped = True
            if (at == t_hit and e[0] == 'tap' and e[3] == ('echo', 1)
                    and e[1] == d2.x and e[2] == y_hit and not e[4]):
                echo_missed = True
    if echo_popped:
        failures.append("an echo of round 1 must not pop a layer 2 orb")
    if not echo_missed:
        failures.append("the round 1 echo tap on the layer 2 orb should show as a miss")
    live_popped = False
    for o in list(core.orbs):
        if o.id == d2.id:
            for e in core.live_tap(o.x, o.y):
                if e[0] == 'orbPopped' and e[1][0] == d2.id and e[2] == LIVE:
                    live_popped = True
    if not live_popped:
        failures.append("a live tap should pop the layer 2 orb")
    return failures


def _rng_vector_check():
    """SplitMix64 reference: seed 0 -> 0xE220A8397B1DCDAF, 0x6E789E6AA1B965F4."""
    r = SeededRNG(0)
    return [r.next() for _ in range(2)] == [0xE220A8397B1DCDAF, 0x6E789E6AA1B965F4]


def determinism_test(rounds=6, seed=0xC0FFEE12345):
    """Two identical scripted runs (random-ish taps from a separate Python RNG,
    first-offered cards, all card kinds eventually in play) must give identical
    event traces, histories and card offers."""
    def run():
        gr = random.Random(99)
        core = GameCore(seed, 780.0)
        trace = []
        guard = 0
        while core.round <= rounds and guard < 100000:
            guard += 1
            if core.phase == GAME_OVER:
                core.restart_round()           # keep going: exercises restart_round too
                trace.append("restart")
            elif isinstance(core.phase, tuple):
                offer = core.card_offer()
                trace.append("offer %r" % ([c.kind for c in offer],))
                pick = gr.choice(offer).kind if offer else None
                core.begin_next_round(pick)
            else:
                if gr.random() < 0.08 and core.orbs:
                    o = gr.choice(core.orbs)
                    for e in core.live_tap(o.x + gr.gauss(0, 8), o.y + gr.gauss(0, 8)):
                        trace.append(repr(e))
                for e in core.step():
                    trace.append(repr(e))
        return trace, list(core.history), core.levels[:]
    a = run()
    b = run()
    return a == b, len(a[0])


if __name__ == "__main__":
    print("splitmix64 reference vector:", "ok" if _rng_vector_check() else "MISMATCH")
    f = self_check()
    print("self_check:", "PASS (no failures)" if not f else "FAIL: %r" % (f,))
    ok, n = determinism_test()
    print("determinism_test:", "PASS" if ok else "FAIL", "(%d trace entries)" % n)
