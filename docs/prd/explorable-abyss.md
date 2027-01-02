---
type: Product Requirements Document
title: Explorable abyss
description: 'The dungeon is explored in real time in 3D rooms: gather, fight enemies in the world, pass guarded doors, reach the pentagram; substance is a new non-spoiling ingredient.'
tags: []
generated:
  by: arkouda/0.8.0
  at: 2026-12-02T11:44:52Z
status: stable
lifecycle: approved
owner: []
decisions:
  - promised-features-are-hidden-in-combat-rooms-at-a-featurespot-from-the-node-kind
  - dungeon-rooms-as-3d-scenes-with-billboard-placeholders
  - combat-overlay-through-combatstage-and-scenerouter-instantiate
  - substance-as-a-non-spoiling-ingredient-and-rewards-by-tier
  - dungeonrun-host-owns-the-run-state-for-the-whole-run
---

# Explorable abyss

## Status

Approved

## Problem

The dungeon was a node map: the player clicked a stop, a scene switched, and nothing in the abyss could be seen, walked or gathered. The Explorable Abyss SDD (`SDDs/4_Explorable Abyss Dungeon (SDD).pdf`) turns it into a place: the witch and Obi walk through rooms, gather ingredients, meet enemies in the world, and choose where to go by which door they take.

## Approach

A run is one `DungeonRun` scene hosting a 3D `RoomWorld` (flat ground, tilted camera, billboard placeholders). Rooms come from a catalog by node kind. Touching an enemy starts the existing card combat as an overlay over the world. Rewards, perks, the run map and the run summary are overlays of the same host. Ingredients and the new substance go straight to `GameState`.

## Requirements

> Amended 2027-01-02 (PRD `ingredients-from-monsters`): Substance is no longer an item. A won fight gives its monsters' own ingredients
> (FR-5, FR-10), a lost run keeps nothing apart (FR-6), and FR-11 no longer holds.

> Amended 2026-12-15 (PRD `combat-rooms-with-hidden-features`): perk nodes are no longer rooms of their own with a visible centrepiece. Every node except `n0_edge` is a large combat room (`MapNodeData.room`) and the campfire / cauldron / altar centrepiece is hidden at a `FeatureSpot` chosen from the node kind. The room catalog by kind stays for the old rooms. FR-8 below describes the old rooms.

- FR-1 Real-time exploration with the keyboard only (WASD and arrows to move, `interact`, `toggle_map`). The witch moves, Obi follows, the camera is a fixed tilted perspective that follows smoothly.
- FR-2 The bakery door starts the run in the first start node's room. A room has an entry area, gathering spots, optional enemies behind side corridors, exit doors (one per outgoing map link) each guarded by an enemy, and, in the final room, a pentagram: it looks like the way home, and using it the first time summons the boss (ADR `the-boss-is-summoned-by-pressing-the-pentagram`).
- FR-3 Gathering spots (bush, tree, barrel) give ingredients per press for a limited number of presses and then look depleted. The entry room's spots yield enough to craft at least one recipe (SDD 15 guarantee). Gathered ingredients reach `GameState` at once, so nothing is granted later (what a defeat keeps of them: FR-6; amended by ADR `gather-reactions-per-spot-kind-grant-when-the-animation-ends-flush-on-every-exit`: in real play a press is granted when its reaction ends, about 0.7 s, and every pending grant is flushed before a fight, a room change, the run's end or a save; an emptied spot vanishes).
- FR-4 Touching a living enemy group starts a fight after a grace period (room entry and after each fight); only the first touched group fights. The camera frames witch, Obi and the group above the card UI, a "Fight!" banner shows, then the unchanged combat scene plays as an overlay on the world.
- FR-5 A won fight removes the group for good, opens its door (or the pentagram for the boss), awards the encounter's substance and offers a card reward; the offer can always be skipped. Guard and boss fights use the guard tier (no commons, rare chance rising with depth), optional fights the normal tier.
- FR-6 A lost fight (or zero health) plays `obi_defeat`, ends the run as lost and returns to the bakery; she picks up to `GameState.carry_home_kinds` kinds of what this run gathered, each in full, Substance is always kept, and the lost fight drops nothing (ADR `a-lost-run-brings-home-three-kinds-and-an-abandoned-run-never-happened`).
- FR-7 Each combat map node can override guard and optional encounters per slot; the room layout holds the default encounters.
- FR-8 Campfire, cauldron and altar nodes are rooms with a centrepiece. Using it opens the existing perk overlay once per visit; behaviour of the perks is unchanged.
- FR-9 A read-only overview map (`toggle_map`) shows the tree and the current node while exploring; it never chooses a route and is refused during fights, rewards, perks and dialogue.
- FR-10 The HUD shows health, deck button, substance and gathered counts and an abandon that asks first. Abandon, defeat and victory each end the run exactly once (`EventBus.run_ended`). A first run abandoned before any defeat or baking gets Obi's lines and the cauldron glow back in the bakery, like the first defeat with its own words.
- FR-11 Substance is an ingredient that does not spoil. Exactly one placeholder high-value recipe uses it. The run summary lists the ingredients and the substance gained.
- FR-12 Rarity tiers are common, uncommon and rare (`MEDIUM` renamed `UNCOMMON`; the card importer still accepts "medium" as an alias).
- FR-13 Rooms, enemies, spots, doors, encounters, the catalog, settings and the reward pool are designer data (scenes and `.tres`); a designer can add or edit a room without code.

Acceptance criteria:

- A scripted run (`DungeonRun` with `dungeon_instant`) goes bakery door, gather, guard fight, door, perk room, final room, pentagram, boss, pentagram, summary, bakery, with `run_ended` fired once and the substance in `GameState`.
- A lost fight returns to the bakery with up to three kinds of what was gathered, an abandon with the state from before the run (ADR `a-lost-run-brings-home-three-kinds-and-an-abandoned-run-never-happened`); both fire `run_ended(false)` once.
- A guarded door stays closed until its guard is defeated; the pentagram leads home only once the boss is defeated.
- Unit tests cover `RoomRules` (grace, first-touched, doors, pentagram), `GatherSpotState`, `RewardGenerator` tiers and the non-spoiling carry-over in `NightShift.apply`; none pins designer numbers.

## Non-Goals

- Controller support (deferred by the owner); the card overlay stays mouse driven.
- Final art, animation and audio: all actors are placeholder billboards (SDD 14).
- Procedural maps or procedural rooms; maps stay hand-authored layout scenes.
- Combat rule changes and combat balance; the combat engine is untouched.
- Choosing a route on the overview map, fast travel, backtracking rules beyond walking back through rooms already loaded.
- A shop or use for substance beyond the one placeholder recipe.

## Success Metrics

- The fast unit suite and the full integration suite pass, including the no-soft-lock bots reaching the bakery through the new host.
- A playthrough from the bakery door to the summary needs no scene switch other than bakery, dungeon, bakery.
- A designer adds a room variant by saving a layout scene and listing it in the catalog, with no code change.

## Open Questions

- Real art and sprites for the billboards, and animation of lunges and deaths.
- Balance of gather yields, guard rare chance and substance amounts (deferred with the combat balance pass).
- Controller support and a gamepad-friendly card overlay.
