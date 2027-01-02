# Story beats (designer guide)

Every line the game plays at a gameplay moment is a **story beat**: one `StoryBeat` `.tres` in this folder. The game
code only announces moments (triggers); the `StoryDirector` picks the beats that match and plays them. Adding,
changing or overriding a line never needs code. Decision: ADR `story-beats-selected-from-data-by-a-story-director`.

## Add a beat

1. Write the timeline in `features/dialogue/timelines/<name>.dtl` (Dialogic editor).
2. In the FileSystem dock: right-click `data/story` > New > Resource > `StoryBeat`, save it as `<id>.tres`.
3. Fill in the Inspector:
   - `id`: unique, by convention the file name.
   - `trigger`: one of the triggers below.
   - `conditions`: add `ContextCondition` (a context key equals a value, or not with `negate`) or `FlagCondition`
     (a story flag is true or false). All must hold.
   - `slot`, `priority`, `once`, `once_flag`, `once_per`: see below.
   - `actions`, played in order: `PlayTimelineAction` (timeline name), `FadeAction` (to black or back, seconds),
     `SetFlagAction` (sets a story flag), `WaitAction` (seconds), `TeleportAction` (a flash of blue light; the dungeon host hides the witch and Obi at its peak).
     Fades and waits end when the scene changes, and the screen is cleared then. The new scene's `_ready` runs
     before that, so a fade or wait in a beat fired from a scene's `_ready` (e.g. `bakery_entered`) is cut short:
     use them only on triggers fired after a scene has started.
   - `teaches` (group Onboarding): the mechanic ids of `data/onboarding/catalogue.tres` the beat teaches, or tick
     `story_only` for a pure story beat. One of the two, never both (`test_onboarding_catalogue`). When a tagged
     mechanic changes, the beat's lines change in the same PR (CLAUDE.md "Onboarding follows mechanics");
     `res://tools/onboarding/report.tscn` lists what teaches what.
4. Run `tests/run_tests.sh -gselect=test_story_data` (and `-gselect=test_onboarding_catalogue`): it checks ids, triggers, context keys, timelines and slots.

The folder is scanned at start (subfolders too), so there is no list to update.

## Triggers and context keys

| Trigger | When | Context |
| --- | --- | --- |
| `room_entered` | the dungeon loaded a room (prologue: after the fall-in) | run_mode, node_id, touch, way_home |
| `fight_starting` | the camera framed a fight, before the "Fight!" banner | run_mode, node_id, touch, encounter |
| `fight_lost` | the witch lost a fight, before going home | run_mode, node_id, touch, encounter |
| `fight_won` | the witch won a fight, before bones and Obi's level-up offers | run_mode, node_id, touch, encounter |
| `run_abandoned` | the player abandoned a run, right before going home (never the prologue or a won run); not waited for, so only `SetFlagAction` belongs here: say the line on `bakery_entered` | run_mode, node_id, touch |
| `bring_home_opened` | a lost run is over and she picks what to carry home (each time the screen opens, Continue included; not when nothing was gathered) | touch |
| `sequence_linked` | in a dungeon fight, a play linked a card to the previous one | run_mode, node_id, touch, encounter |
| `moonlight_revealed` | the Moonlight meter grew into view in the first dungeon fight with a Moonlight card (once per save: the host's flag, not the beat's) | run_mode, node_id, touch, encounter |
| `moonlight_spent` | in a dungeon fight, a play locked Moonlight (a paid Spend card or Moon-phase link, never an unpaid one), after its animations and after `sequence_linked` | run_mode, node_id, touch, encounter |
| `familiar_swallowed` | in a dungeon fight, an enemy swallowed the familiar (the final boss's phase two), after the enemy turn's animations; until it is free `sequence_linked` and `moonlight_spent` are not fired | run_mode, node_id, touch, encounter |
| `campfire_rested` | the witch rested at a campfire | run_mode, node_id, touch |
| `shop_opened` | the bone shop opened | run_mode, node_id, touch |
| `bakery_entered` | every arrival in the bakery | touch |
| `planning_without_ingredients` | the table opened with an empty pantry | touch |
| `pastry_time_started` | Pastry Time's title has gone, before the first bake | touch |
| `well_approached` | the witch approached a sacrificial well, before its Feed / Leave choice | run_mode, node_id, touch, well_state |
| `well_answered` | the well answers: cannot pay, offered at full health, or fed | run_mode, node_id, touch, well_reply |
| `find_approached` | the witch came near the room's walk-in find | run_mode, node_id, touch, find |

Context keys (`StoryTriggers`): `run_mode` is `run` or `prologue`; `encounter` is the encounter file's name without
`.tres` (e.g. `abyss_edge`); `node_id` is the map node; `touch` is true on phones and tablets; `well_state` is `ready` or `spent`; `well_reply`
is `poor`, `charity` or `fed`; `find` is `gravestones`, `church`, `shrine` or `nest`;
`way_home` is true in a room with the small pentagram that takes her home. A trigger list change is
code (`core/narrative/story_triggers.gd`).

## Slots and specificity

Beats with an empty `slot` are additive: they all play, higher `priority` first (then by id).
Beats sharing a `slot` compete for one moment and exactly one plays: the highest `priority`, then the one with the
**most conditions** (the most specific), then the smallest id. So a no-condition beat is the default, and a beat with a
condition overrides it where the condition holds, with no code. Example, slot `defeat_line` on `fight_lost`:
`obi_defeat` (no condition) plays after a lost fight; `prologue_defeat` (`run_mode == prologue`) replaces it in the
prologue. The data test requires rivals in a slot to differ in priority or number of conditions.

## Once-only beats

- `once = None`: plays every time it matches.
- `once = Run`: once per dungeon run (forgotten when a new run starts).
- `once = Save`: once per game; recorded as a story flag in GameState (saved). The flag is `once_flag`, or
  `<id>_seen` when empty; keep an existing flag name when moving an old line here so saved games remember it.
- `once_per`: a context key; the record is kept per value (e.g. `node_id`: once for each map node).

The record is set when the beat **starts**, so skipping or leaving mid-line does not replay it. A spent beat in a slot
lets the next candidate win.

## What plays where today

`obi_strange_creature` (first fight at the edge, once per game), `obi_first_sequence` (first linked play outside the
prologue), `obi_moonlight_meter` (the meter's reveal, outside the prologue), `obi_first_moonlight_spent` (the first time Moonlight is locked, once per save `first_moonlight_spent_seen`, outside the prologue), `witch_obi_swallowed` (the first time the final boss swallows Obi, once per save `obi_swallowed_seen`: the witch alone, Obi says nothing), `obi_defeat` / `prologue_defeat` (slot `defeat_line`), `prologue_arrival`, `prologue_ambush`,
`obi_bring_home` (after every lost run that gathered something), `campfire_rest`, `blind_spirit_shop` / `blind_spirit_silent` (slot `shop_talk`: the shopkeeper's greeting once per run, then only "…" every time), `obi_bakery_nudge` (once per game, not while the first-defeat or first-abandon hint is on), `beat_defeat_first` (the first lost fight of a real run, once per save `first_defeat_seen`, slot `defeat_line`: sets flag `first_defeat_hint`, plays, then a blue-light `TeleportAction`) and its second part `beat_bakery_after_defeat` (on `bakery_entered` while `first_defeat_hint` is set, once per save `first_defeat_home_seen`; afterwards the bakery glows the cauldron until it is used, which clears the hint), `run_abandoned_first` (the first abandoned run, once per save `first_abandon_seen`, only before any defeat, recipe tour or Pastry Time: sets flag `first_abandon_hint`, no line) and its second part `beat_bakery_after_abandon` (on `bakery_entered` while `first_abandon_hint` is set, once per save `first_abandon_home_seen`; the same cauldron glow),
`find_gravestones` / `find_church` / `find_shrine` / `find_nest` (the first time she comes to that kind of walk-in find, once per save; placeholder lines `obi_find_*`),
`obi_way_home` (the first room with the small pentagram that takes her home, once per save: flag `obi_way_home_seen`),
`obi_no_ingredients` (once per run: the book also holds the upgrades, so the hint plays once each morning, not at every opening), `obi_pastry_time` / `obi_pastry_time_touch` (slot `pastry_intro`, once per save: flag `pastry_time_intro_seen`), the sacrificial well's `well_approach` /
`well_spent` (on `well_approached`) and `well_poor` / `well_charity` / `well_thanks` (on `well_answered`).
The intro scene's own `intro` timeline, the first pastry time's storyboard scene (`first_pastry_story`, timeline `beat_pastry_first_storyboard`, once per save by the flag `first_pastry_story_seen`, routed from the results screen; ADR `the-first-pastry-time-ends-in-a-storyboard-scene-routed-by-a-save-flag-not-a-story-beat`) and Obi's night shift tour (TourSteps) are not beats.
