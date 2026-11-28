# Encore

Tap the falling orbs, then play again alongside every earlier you.

A one-thumb, portrait arcade game for iPhone. This is a prototype whose only
job is to answer one question on a real phone: is it hard to put down, played
alone? Feel (sound, haptics, motion, instant restart) matters more than
features.

## The game

- A run is a series of **rounds**, each exactly 8 seconds (480 ticks at 60 Hz).
- Orbs fall from the top. Tapping an orb pops it with a pitched pluck.
- Round 1 has one **layer** of 6 orbs. Every round adds a new layer on top of
  all earlier layers, and earlier layers fall exactly as they did before.
- Every tap you make is recorded. In each later round a translucent **echo** of
  that round replays its taps at the same moment and place. So the echo of
  round 1 keeps popping layer 1, the echo of round 2 keeps popping layer 2, and
  you only have to play the newest layer and patch what the echoes miss.
- Echoes only replay against the orbs that existed when they were recorded: an
  echo of round k (and any burst it sets off) passes straight through orbs of
  layers added after round k. The new layer is always yours to pop; old taps
  spread around the screen can never clear it for you.
- A tap you missed is recorded too: the orb it should have hit leaks every
  round until you patch it with a live tap, which is then part of that round's
  echo for good. A stray tap may later land on something by luck.
- You have a limited number of **taps per round** (the new layer's size plus a
  few spare), shown as pips. This is what stops mashing and makes each tap count.
- Your own pops in quick succession build a **combo** that multiplies points.
  Echo pops do not build it: they score at whatever combo you are holding at
  that moment (x1 if you are holding none). So you conduct the choir: string
  your limited taps through the stretch where most echoes pop. An orb that
  reaches the bottom costs points and breaks the combo.
- Each round has a **quota** that rises about 1.5x per round. Finish the round
  under quota and the run ends, with the shortfall shown ("12 short").
- After every second round, pick **one of three upgrade cards** (pops that
  explode, orbs that split, golden orbs, a safety net, longer combos, ...).
- Game over shows score, round reached, best, and one "if only" line; one tap
  restarts in under two seconds.

## Feel

- Sound is made from the player's own taps: each orb has a note from a
  pentatonic scale, echo pops play the same notes quieter, so later rounds
  sound like a choir built from earlier ones.
- Haptic tick on every live pop, heavier on chains, a thump at round end.
- Echo taps are visible: a ring in that echo's colour where it tapped.
- Dark background, bright orbs, numbers that pop out of every hit.

## Non-goals (this prototype)

- No accounts, friends, sharing, leaderboards, Game Center.
- No in-app purchases, ads, analytics or tracking.
- No network use apart from the template's feedback note.
- No tutorial screens: one line of hint text at most.

The exact types and file ownership are in `CONTRACT.md`.
