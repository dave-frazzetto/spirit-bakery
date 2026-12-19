# 9. Behind-the-party combat camera and card flights (SDD)

## Summary

Fights in the dungeon keep starting the way they do today: the witch touches a group, "Fight!" pops, everyone gets positioned, the card overlay appears. No fade, no separate battle scene. What changes is how the fight is staged and shown, in the spirit of Clair Obscur: Expedition 33 (camera only, no dodge or parry):

1. **Staging.** The party stands in the foreground seen from behind, the enemies stand further away in the background, instead of one flat left-to-right row.
2. **Camera.** A low fight camera sits behind the party while the player chooses cards and **stays still during the player's plays**. Camera movement is saved for the enemies: on each enemy action it pushes in on that enemy and the lunge comes towards the player, one enemy at a time.
3. **Card flights.** Every card that fires (replays included) flies from its place in the sequence column to where it acts, with one generic animation per card kind (Attack, Defense, Utility), not per card.

The card UI (sequence on the left, hand at the bottom, meters, buttons) does not change. Combat rules, the engine and the event log do not change. Everything must stay snappy: cinematic, never a drag.

## Why

- The game is now about walking around inside the world. A flat side view row reads as a different, older game.
- Card plays have little weight on screen: the sequence column lights up but nothing travels from the card to the world.
- Enemy turns are small box lunges seen from far away; they are the moment of threat and should feel like it.
- It is cheap on what exists: the fight is already an overlay on the live 3D room, actors are already repositioned at fight start, badges already follow the camera every frame, and casts are already chosen per card kind.

## What exists today (so the change is clear)

- `RoomWorld.frame_fight` lines the witch, Obi and the group up in one row along x (`FightFormation`, `data/dungeon/fight_layout.tres`) and `FollowCamera` glides to frame them inside `CameraSettings.frame_rect`.
- `FollowCamera` has a fixed rotation for the whole game (pitch 55 degrees since the top-down change, no yaw); only its position moves. `PlaceholderBillboard` leans by the camera pitch only.
- The combat scene talks to the world only through `CombatStage` (`get_screen_anchor`, `play_lunge`, `play_cast`, `play_hit`, `play_death`). `WorldCombatStage` implements it in the dungeon.
- On a witch `ACTIVATION` the scene calls `play_cast(kind, target_slots, tier, duration)`: Obi shoots a star bolt (Attack), a ward ring blooms around the witch (Defense), sparkles spiral up from Obi (Utility) (`CastFx3D`, `CastSettings`). Enemy actions play `play_lunge`.
- Playback speed x1 / x2 / x4 / instant scales every beat (`beat_seconds` 0.2 s).

## Fight start (no transition)

- Unchanged order: touch, line-up, "Fight!" banner, overlay. Still no fade to another scene.
- The line-up becomes a little cartoony: each actor **hops** to its slot (a short arc with a small squash on landing and a dust puff) instead of sliding flat, all landing within the existing `fight_glide_seconds`. The camera glides to the home shot in the same time.
- After the fight the camera eases back to the exploring view as today (`release_camera`), Obi follows again.

## Staging: party in front, enemies behind

- **Depth formation.** The witch and Obi stand nearest the camera (south, +z), close together, Obi beside the witch. The enemies stand further away (north, -z) in two rows, at most two in front and two behind (a fight never has more than 4 living enemies). Front row first in the existing enemy order: 1 enemy alone in front, 2 side by side in front, 3 puts the first two in front and the third behind, 4 puts two and two. The back row is shifted sideways by half a step so each rear enemy shows between or beside the front two. Bosses take their place by order at their larger size, with spacing scaled by their size scale as today. An enemy spawned mid fight takes the first free place (front before back) and nobody already standing moves.
- **Composition.** In the home shot the party sits in the lower left of the free screen area and the enemies in the upper right. "Free area" stays `CameraSettings.frame_rect` (right of the sequence column, above the hand), so nobody is hidden behind the UI.
- **Seen from behind.** The witch and Obi face away from the camera. Placeholders: the block is drawn without eyes (a `facing_away` flag on `PlaceholderBillboard`); the witch hat stays. Real art later supplies a back view through the same flag. Enemies face the camera as today.
- **Finding room.** `FightFormation` gains 2D slot offsets (x and z) and keeps its rules: nearest open floor, clear of walls, props, doors and other enemies, the witch's hop path crosses no solid. Tried in this order: full size depth formation, depth formation mirrored (party lower right, enemies upper left), then **the current flat row with the current camera** as the fallback when no depth formation fits (narrow corridors), then today's "nobody moves". There is no compressed variant. No fight is ever blocked by the layout.
- **Badges.** Health, block, intent and status badges keep following their actors. The no-overlap rule becomes 2D (two badges may share a column if they are far enough apart vertically). Tunables stay in `fight_layout.tres`.
- **Things in the way.** Anything standing between the fight camera and the fight (props, gathering spots, other enemy groups, the centrepiece) fades to mostly transparent for the fight and comes back after.
- **Backdrop.** The low camera sees past the far wall of the room. Rooms get a simple abyss backdrop (dark fog colour through the scene environment, placeholder) so there is never empty void behind the enemies.

## Camera

All shots are positions of the one existing world camera. No second camera, no cut to another scene.

**Home shot (player's turn).** Low behind the party: lower tilt than exploring (about 18 degrees), closer, slightly to the side of the witch so she is not hiding the enemies. It frames the whole formation inside the free area. It is **completely still** whenever the player can act, so cards, drop zones and aim targets never move under the finger.

**Player plays: no camera movement.** While a play and its whole replay resolve, the camera stays on the home shot. The flying cards and the existing hit shakes of the actors carry the action. (Decision: camera movement is saved for the enemies, otherwise every play would move the camera.)

**Enemy turn: one shot per enemy.** For each enemy that acts, in turn:

1. The camera pushes in from the home shot towards that enemy (shorter distance, a few degrees of turn towards it), still from behind the party so the witch stays in the frame edge.
2. The enemy's action name pops as today and the enemy lunges **towards the camera** at the witch.
3. On the hit: the existing hit shake plus a short camera kick whose size grows with the damage dealt (none when fully blocked, a lighter "clank" kick).
4. The camera moves straight on to the next acting enemy (no return to home in between). After the last one it eases back to the home shot as the player's turn starts.

Non-attacking actions (guard, buff, heal) get a smaller push-in and no kick. A sleeping or skipping enemy gets no shot.

**Other moments.**
- Enemy death: no camera move (deaths often happen mid replay). The existing death animation plays.
- Victory: a short ease towards the party under the Victory banner, then release to exploring. Defeat: as today.
- Enemy spawned mid fight: the home shot re-frames to include it at the next player turn.

**Snappy rules (hard limits).**
- A shot never waits for the camera: enemy actions start on their existing beat, the camera is already moving. The whole enemy turn may get at most about 0.25 s longer per acting enemy at speed x1.
- Every camera time is divided by the playback speed; at x4 the push-ins shrink to small nudges; at instant there are no camera moves and no flights at all.
- A two state switch "Disable camera movements" (off by default, under a Graphics heading, in the game menu's Settings): on keeps the depth formation and the still home shot but no push-ins and no kicks. It never affects card flights or hops. There is no "Reduced" level.
- Compatibility renderer (web): no depth of field or blur. The cinematic feel comes from position, tilt, field of view and timing only.

## Card flights

One flight per resolving card, every time it fires, replays included. Enemy actions are not cards in the sequence and keep their lunge.

- **Where it starts.** A small copy of the card lifts off its entry in the sequence column (the entry itself stays in the column, highlighted as today).
- **Attack.** The card streaks to the enemy it hits, shrinking as it travels so it reads as flying into the world, and bursts into sparkles in the Attack colour on impact; the enemy's hit shake and damage number land at that moment. Sweep: the card splits into one copy per living enemy and they fan out.
- **Defense.** The card flies to the witch and the existing ward ring blooms around her on landing; the block number pops then.
- **Utility.** The card lifts off, does one quick loop above the party and dissolves into sparkles in the Utility colour. It never targets an enemy, even when the card's effect touches one.
- **The card replaces Obi's star bolt and sparkle spiral.** Obi keeps his body language (bob towards the target, spin, rise) and the sequence-tier escalation (glow, flames, fireworks) stays, now also scaling the card's trail and burst.
- **Timing.** The hit lands when the card lands. First time a card fires (the card just played): about 0.25 s flight. Replays of earlier cards: a faster streak, about 0.12 s, so long sequences stay a rapid cascade with the existing rising pitch. All divided by the playback speed.
- **Where it is drawn.** In the combat scene's own 2D layer, aimed at the actor's screen position read from the stage every frame. So it needs no 3D card, works the same in the standalone Combat Test, and the combat feature still knows nothing about the world.
- A pool of flight nodes, at most about 30 particles per burst (web budget, same as `CastFx3D`).

## Technical design

- **`CombatStage` contract** (`core/data_types/combat_stage.gd`), all no-ops in the base class:
  - `get_screen_point(slot) -> Vector2`: the actor's body centre on screen (flight target).
  - `play_shot(shot, slot, intensity, duration)`: `HOME`, `ENEMY_ACT`, `KICK`, `VICTORY`. The combat scene only names the moment; the stage decides what the camera does.
  - `play_cast` keeps its signature; the world stage stops drawing the bolt and sparkle spiral, keeps Obi's motion, the ward and the tier effects.
- **Combat scene** (`features/combat/scenes/`): a `CardFlightLayer` (pooled 2D flights and bursts) fed from the `ACTIVATION` event next to `_play_cast`; `play_shot` calls on `ENEMY_TURN_STARTED`, enemy `ACTIVATION`, enemy `DAMAGE` on the witch, `PLAYER_TURN_STARTED`, `FIGHT_ENDED`. The activation wait is the flight time for that card.
- **Node-free plans, unit tested:** `ShotPlan` (which shot, intensity and duration for an event, given speed and the camera movement switch) in `features/combat/logic/`; `FightFormation` 2D offsets, mirrored variant and fallback order in `features/dungeon/logic/`.
- **`FollowCamera`** (`core/world/`): learns to animate rotation and field of view as well as position (`glide_to(transform, fov, seconds)`), `framing_position` and `screen_point_from` take the view rotation as an argument instead of always reading the shared one, and a small additive kick (decaying offset). Exploring behaviour is untouched.
- **`PlaceholderBillboard`**: `facing_away`, a hop movement (`play_hop_to`), and it turns to the camera's yaw as well as its pitch so blocks stay facing the lens during push-ins.
- **Settings resources** (designer tuned, no code): `data/world/fight_camera_settings.tres` (`FightCameraSettings`: home tilt, distance, side offset, field of view, push-in amount, turn, kick sizes, times, per-speed scaling) and `data/combat/card_flight_settings.tres` (`CardFlightSettings`: flight times, arc height, shrink, colours per kind, burst sizes, tier scaling). `fight_layout.tres` gains the depth formation numbers.
- The prologue fights use the same path (prologue is a mode of `DungeonRun`). Nothing is saved: fights already restart from turn 1 on resume.

## Tests

- Unit: `FightFormation` depth offsets for 1 to 4 enemies and a boss, mirrored variant, fallback order (depth, mirrored, flat row, nobody moves), front enemy always nearest the party.
- Unit: `ShotPlan`: no shot for player activations, one `ENEMY_ACT` per acting enemy in order, none for a skipped enemy, kick scales with damage and is lighter when blocked, durations scale with speed, nothing at instant, the switch on.
- Unit: card flight plan: kind to destination (Attack to target, Sweep one per living enemy, Defense to the witch, Utility loop), first fire vs replay times.
- Integration: a fight opens with the depth formation and the home shot; the camera is at the home shot and still whenever the player can act; aim drop zones match the enemies' screen positions then; an enemy turn returns to home; a fight in a narrow corridor falls back to the flat row; instant mode produces no camera moves or flights; no soft lock (`test_no_soft_lock`).
- Presentation (framing, flights, kicks, backdrop, faded props) is checked with screenshots and a recorded fight on desktop and `--touch`, at x1 and x4.
- Run `tests/run_tests.sh`, then `tests/run_tests.sh full` before merging.

## Docs

- New PRD "Behind-the-party combat camera and card flights" and an ADR "Fights are staged in depth with a still home shot, enemy-turn camera shots and 2D card flights through CombatStage" (arkouda). Amend the ADRs `fight-line-up-repositions-actors-on-open-floor` (row becomes a depth formation with the row as fallback), `obi-casts-the-witch-s-cards-through-combatstage-play-cast` (the card replaces the bolt and sparkles) and `combat-overlay-through-combatstage-and-scenerouter-instantiate` (new stage methods). Update `features/combat/README.md`, `features/dungeon/README.md` and the root `CLAUDE.md`.

## Acceptance

- A fight starts with no fade or scene change: "Fight!", the actors hop into place, the camera settles low behind the party, the card UI is unchanged.
- The party is in the foreground seen from behind, every enemy is visible further away, front enemy nearest.
- The camera does not move while the player chooses or while the player's cards resolve.
- Every card that fires sends a card flying from the sequence: Attack onto its target (one per enemy for Sweep) with a sparkle burst, Defense onto the witch with the ward, Utility a loop and a sparkle dissolve. One animation per kind.
- On the enemy turn the camera pushes in on each acting enemy in turn, the lunge comes towards the player, hits kick the camera, and the camera is back home when the player can act.
- A full enemy turn is at most about 0.25 s longer per enemy than today at x1; x2 and x4 scale everything; instant shows none of it.
- Fights still start correctly in cramped spots (fallback to the current row and camera).
- All visuals are placeholders swappable later with no code change. Fast and full test suites pass.

## Suggested slices

1. `FollowCamera` rotation / field of view glides, depth `FightFormation` with fallbacks, `facing_away`, hop-in, home shot. (The fight already looks like the new game after this slice.)
2. Card flights for the three kinds, replacing the bolt and sparkle spiral, with timings and tier scaling.
3. Enemy-turn shots and kicks through `CombatStage.play_shot`, `ShotPlan`, speed scaling, the Camera motion option.
4. Faded props, abyss backdrop, 2D badge spacing, victory ease, docs.

Owner decision D1 (below) makes these four separate pull requests. Slice 1 also carries the docs (this SDD, the PRD and the ADR); slice 3 adds the settings switch and its own ADR.

## Risks and open points

- **Rooms seen from a low angle.** Rooms were built for the top-down tilt; the backdrop and faded props cover the worst of it, but some rooms may need a look after slice 1.
- **Pace.** Flight times and push-in sizes are placeholders to tune by feel in the first playtest; the hard limits above protect the "lots happening fast" pillar.
- **Back views.** Final witch and Obi art will need a back-facing sprite.
- Decided: the newly played card gets a bigger flight than replays (D2).

## Out of scope

- Dodge, parry or any timing input. Any change to combat rules, cards, enemies or balance.
- Final art, character animations (actors stay placeholder blocks with lunge, hop, shake).
- Changes to the card UI layout.
- Per-card bespoke animations.
- The shop front and bakery cameras.

## Decisions after the design review (2026-12-18)

These owner decisions win over the text above where they differ.

- **D1** Four pull requests, one per slice. Slice 1: `FollowCamera` glides of rotation and field of view (through a separate runtime helper, T1), the depth `FightFormation` with fallbacks, `facing_away`, hop-in, the home shot, enemy badges above heads, a fit report, and the docs. Not in slice 1: card flights (slice 2), enemy-turn shots, kicks, `ShotPlan`, `play_shot`, the settings switch (slice 3), faded props, bystanders, the abyss backdrop, the per frame badge sliding rule and the victory ease (slice 4).
- **D2** (slice 2) The played card gets a bigger flight than replays; the sequence tier scales both.
- **D3** In the flat row fallback the camera is exactly today's for the whole fight (no home shot, no push-ins). Kicks still play there (slice 3).
- **D4** (slice 2) One flight per card by its kind, with a two colour trail and burst.
- **D5** (slice 3) A two state switch "Disable camera movements", off by default, under a Graphics heading. On means the depth formation and a still home shot, no push-ins, no kicks. It never affects flights or hops. No "Reduced" level.
- **D6** (slice 3) The switch is stored in `user://settings.cfg` through a thin settings autoload, with a Settings entry in the game menu, and has its own ADR.
- **D7** (slice 4) Every enemy group not in the fight fades for the fight; props and gathering spots fade only when they block the view.
- **D8** Enemy badges sit above their heads in the depth formation; the witch's and Obi's stay below the feet as today. The per frame sliding rule comes in slice 4. In the flat row fallback badges stay exactly as today. The above or below choice is a field in `fight_layout.tres`.
- **D9** Fallback order exactly as written above: full size depth formation, mirrored depth formation, flat row with today's camera, then today's "nobody moves". No compressed variant. Fights that fall back in tight corridors are accepted.
- **D10** This replaces the single diagonal: two rows as described in "Staging", with rows carrying no rules meaning.

Taken from this SDD as written:

- The camera always looks north from behind the party (party south, +z; enemies north, -z) and never turns to suit a room.
- The witch and Obi both face away (placeholders: the same block without eyes, the hat stays).
- The prologue and the abyss edge fight use the new staging.
- Things in the way are not avoided by the formation search.

Technical notes:

- **T1** Fight shots live in a separate runtime helper next to the camera (`FightCameraRig`), not as new behaviour in the shared `@tool` `FollowCamera` follow path, so the shop front and the editor `CameraPreview`s behave exactly as today. `FollowCamera` only gains the glide of position, rotation and field of view, and framing maths that take a rotation and field of view as arguments.
- **T2** Every exit from a fight (won, lost, abandoned from the pause menu, resumed from a save, combat scene failing) resets camera rotation and field of view, the facing and any hop state. `snap()` and `release()` return the lens to the follow state.
- **T3** In instant mode, with a time of 0 and in headless runs every glide and hop collapses to immediate.
- New tunables go in designer resources: `data/world/fight_camera_settings.tres` and new fields of `data/dungeon/fight_layout.tres`. No buried literals.
