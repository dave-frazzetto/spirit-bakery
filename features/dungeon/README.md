# Dungeon (explorable abyss)

Scene id `dungeon` (`run/dungeon_run.tscn`, class `DungeonRun`). One scene hosts the whole run: it owns the `RunState`,
swaps rooms inside itself and talks to the world only through `RoomWorld`. Decisions: ADRs
`dungeon-rooms-as-3d-scenes-with-billboard-placeholders`, `combat-overlay-through-combatstage-and-scenerouter-instantiate`,
`dungeonrun-host-owns-the-run-state-for-the-whole-run`; scope in PRD `explorable-abyss`.

## Rooms

A room is a layout scene in `data/dungeon/rooms/` (`combat_room`, `final_room`, `campfire_room`, `cauldron_room`,
`altar_room`, `shop_room`, `abyss_edge_room`). `data/dungeon/room_catalog.tres` (`DungeonRoomCatalog.scene_for(node)`) picks one per map node:
a marker's own `room` (one-off rooms) first, else final -> `final_room`, combat -> `combat_room`, perk nodes (and the shop) by kind.

## The edge of the abyss (start node)

The map opens with `n0_edge`, a COMBAT marker whose `room` is `abyss_edge_room`: a rocky ledge over the void with the
abyss entrance (door 0, to `n1_combat`) guarded by the Strange Creature (`data/encounters/abyss_edge.tres`). Nothing to
gather; the fight is mandatory because the guard holds the only door. The encounter's `intro_timeline`
(`obi_strange_creature`) plays once per game after the camera frames the fight (`DungeonRun` sets the story flag
`<timeline>_seen`). Every dungeon fight asks the combat overlay for the sequence tip (`CombatScene.KEY_SEQUENCE_TIP`):
the first time the witch links two cards, Obi plays `obi_first_sequence` (story flag `first_sequence_seen`). That tip is
the game's only combat onboarding.

## Prologue

Scene id `prologue` (`run/prologue_run.tscn`): an inherited `dungeon_run.tscn` whose `prologue` field holds
`data/dungeon/prologue.tres` (`PrologueSettings`: map, deck, start health, fall, ambush, timelines, fade, flashback text,
next scene). New Game routes there. The map `data/dungeon/prologue_map.tscn` plays `abyss_edge_room` with the guard
overridden to `data/encounters/prologue_brood_queen.tres` (the Brood Queen alone); `n1_beyond` and `n2_end` only exist so
door 0 shows and the map validates. The deck is `data/decks/intro.tres` (the starter deck's cost-1 cards: no sequence can
form). Flow: `RoomWorld.play_fall_in` -> `prologue_arrival` -> exploring; the guard is set as an ambush
(`RoomWorld.set_ambush`) and appears when the witch comes within `ambush_radius`; once the camera frames the fight `ambush_timeline`
(`prologue_ambush`: the monster "???" roars, the witch answers) plays before the banner; the fight skips the encounter
intro and the sequence tip; lost -> fade to black (`DefeatBlack` on canvas layer 0, under the dialogue layer) -> `prologue_defeat` over the black, then (won or lost, or the Skip button at any time) the fade to black
with the flashback text and `SceneRouter.goto(next_scene_id)` (the intro). No run events, rewards, bones, substance or
flags; the HUD is walk-only (`DungeonHud.set_walk_only`). ADR `prologue-is-a-mode-of-dungeonrun`, PRD `prologue`.

## RoomWorld API (`world/room_world.gd`)

Signals: `encounter_triggered(enemy)`, `door_entered(slot)`, `pentagram_entered`, `centrepiece_used(kind)`,
`gathered(bundle)`. Calls: `load_room(layout, node, next_nodes, settings)`, `set_exploring(bool)`, `play_fall_in(height, seconds)`, `set_ambush(enemy, radius, pop_seconds)`, `frame_fight`,
`release_camera`, `make_combat_stage(enemy)`, `finish_fight(enemy, won)`, `plan_fight_line(enemy)`. Test calls: `get_witch`, `get_enemies`,
`get_gathering_spots`, `get_doors`, `trigger_encounter`, `harvest`, `enter_door`, `use_centrepiece`, `enter_pentagram`,
`teleport_witch`, `get_rules`. Rules are node-free: `logic/room_rules.gd`, `logic/gather_spot_state.gd`.

## Fight line-up

When a fight starts, `frame_fight` moves Obi, the witch and the enemy group into one row (allies left, enemies right in
encounter order) on the nearest open floor that fits it (ground patches minus walls, props, doors, other enemies and
triggers, reachable by the witch without crossing a solid; if none fits nobody moves), spreads it until no two combat badges overlap on screen, and frames it with the camera. Pure geometry:
`logic/fight_formation.gd` (`FightFormation`); tunables: `data/dungeon/fight_layout.tres` (`FightLayoutSettings`: spacing,
gap, free-floor margins, search radius, badge width); framing: `FollowCamera.frame_rect` / `frame_min_distance`. After the
fight the witch stays at her slot and Obi follows again; a lost fight sends the group's actors home. ADR
`fight-line-up-repositions-actors-on-open-floor`.

## Add or edit a room (designer, no code)

1. Open a room scene in `data/dungeon/rooms/` (or save a copy) and move, add or delete the entity prefabs from
   `features/dungeon/world/`: `WorldEnemy`, `GatheringSpot`, `ExitDoor`, `Pentagram`, `Centrepiece`, `WallBlock`.
2. `WorldEnemy`: set `encounter` (the default fight), `role` (OPTIONAL, GUARD or BOSS), `door_slot` (guard: which exit door
   it blocks, 0..n-1) or `optional_slot` (optional enemies). A guard blocks its door until it is defeated; the boss blocks the
   pentagram.
3. `GatheringSpot`: label (bush, tree, barrel), `yields` per press and total `presses`. Keep at least one spot in the entry
   room that yields enough for one recipe.
4. `ExitDoor`: its `slot` is the index into the node's `next` links; doors beyond the number of links are hidden.
5. For a new kind of room set the field in `room_catalog.tres`; for a variant of an existing kind just edit the scene.

## Per-node encounter overrides

In `abyss_map.tscn` a `MapMarker` (combat or final) has `guard_encounters` (index = exit door slot; on the final node index 0
is the boss) and `optional_encounters` (index = optional enemy slot). A missing index or an empty entry keeps the room's
default encounter. `EncounterData.substance_reward` sets the substance a win gives. Rewards: guard and boss fights use the
guard tier in `data/dungeon/reward_pool.tres` (`guard_rare_chance_*`), optional fights the normal tier.

## Bones and the shop

A won fight gives `DungeonSettings.bones_per_enemy` bones per enemy of the encounter (`RunState.bones`, lost when the
run ends). `ui/bone_burst.tscn` (`BoneBurst`) flies them from the vanished group to the HUD counter; each landing bone
plays `assets/audio/sfx/bone_dlin.wav` (built by `tools/sfx/generate_bone_sfx.py`) a step higher. Flight and sound
tunables are exports on that scene. The card reward waits until the bones land.

The shop is map kind `SHOP` (`shop_room`: the blind spirit centrepiece, chains, blood). Its overlay `perks/shop.tscn`
(`ShopScene`) runs `logic/shop_session.gd`: a stock drawn once per shop per run from the reward pool, prices by
rarity and an escalating removal price from `data/dungeon/shop_settings.tres`. It is never spent; the spirit greets
once per shop per run (`blind_spirit_shop` timeline). PRD `bone-shop`, ADR `bones-as-run-currency-and-shop-as-a-perk-node`.

## Keyboard

`move_left/right/up/down` (A D W S, arrows), `interact` (E, Space), `toggle_map` (M, Tab), `inventory` (I; I or Esc closes it). No controller support yet.

The inventory is the shared `core/ui/inventory_view.tscn` (`InventoryView`, also the bakery pantry). It shows everything
in `GameState` and marks this run's gains (`RunState.gains_by_ingredient`) with "+N this run". Like the map it opens only
while exploring (not during a fight, reward, perk overlay, the map or the deck overlay) and exploring pauses while it is open.
