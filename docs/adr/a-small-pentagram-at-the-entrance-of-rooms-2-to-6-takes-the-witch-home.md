---
type: Architecture Decision Record
title: A small pentagram at the entrance of rooms 2 to 6 takes the witch home
description: A smaller yellow pentagram lies where the witch arrives in every room between the first and the final one; pressing it outside a fight asks first, then ends the run as neither won nor lost with everything gathered and won, and the day's expedition is used up
tags: []
generated:
  by: arkouda/0.8.0
  at: 2027-01-02T04:38:51Z
status: stable
lifecycle: accepted
deciders: []
---

# A small pentagram at the entrance of rooms 2 to 6 takes the witch home

## Status

Accepted

## Context

Since a lost run brings home only three kinds and an abandoned one nothing (ADR
`a-lost-run-brings-home-three-kinds-and-an-abandoned-run-never-happened`), the boss was the only way to come home with everything.
The owner wants a choice in every room: go on for more, or stop in time (Trello 192).

## Decision

- **Where:** on the spot where she arrives, in every room from map level `DungeonSettings.way_home_from_level` (2) on, the final room
  excepted. Not in the first room, the prologue or the boss room, whose own pentagram is a trap a real one beside it would give away.
- **Pressed, never stepped on,** like everything she can use. It lies under her feet when she arrives, so a press only counts after the
  grace (a second after arriving and after a fight) and when the key was let go since she could last act: a key that skipped a line,
  went through a gate or closed the question does nothing (`WayHome`, node-free).
- **It asks first** with the shared `ConfirmPanel`. The run does not change before the yes, so a save meanwhile is an ordinary one, and
  opening the pause menu is a no. The boss's pentagram asks nothing: there is nothing left to lose.
- **She keeps everything,** sees the summary and goes to the bakery. `RunState.won` stays false and no story moment is
  announced: no lines of a defeat, an abandoned run or a beaten boss. The expedition of the day stays used up.
- **It is not in the layout and not in the save.** `RoomWorld` lays it down for the node's level each time it loads a room, so stitched and
  hand-made rooms, a rebuilt room and Continue have it with no new data, and no save version changes.
- **Free ground:** `WayHome.problems` says what it needs. `SectionLint`, `RoomPlanCheck` and `RoomLayoutCheck` all ask it, grass and
  clusters keep off it, and no floor square under it shows the parasite. Today's entry sections all pass, so no seed is refused.
- **A drawing of its own** (65x65), not the big one scaled. In a fight the drawing stays like the floor, its star and glow leave with the
  decorations. A fight may stand on it: it is no obstacle for the formation.

Rejected: a marker in every entry section (each new section could forget it); going home from the pause menu (too easy to reach in a bad
moment, and Abandon run is there); a red or dark drawing during a fight (red is the parasite's).

## Consequences

- A safe player can bank each haul from room 2. What the deeper rooms and the boss give has to be worth the risk; neither the route sim
  nor the economy sim knows this way out.
- A new entry section needs 1.3 m of free ground round its `Spawn`, 2 m to its spots and 2.4 m to its cosmetic slots.
- Obi has one line the first time she stands in a room with one (`obi_way_home`, mechanic `way_home`), on `room_entered` with the context key `way_home`.
