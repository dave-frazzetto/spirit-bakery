# Spirit Bakery

A cosy-but-strange bakery game prototype (*Dave the Diver* meets *Slay the Spire*), made in Godot 4.7.
See `CLAUDE.md` for the layout, rules and how to run the game and the tests.

**Designers:** to add cards from a spreadsheet, export it as CSV and open **Project > Tools > Import Cards from CSV…**
in the Godot editor (press *Help* there for the columns and the list of abilities). Nothing is written until you press
Import, and existing cards are only replaced if you tick them and confirm.

## Play in the browser

The latest `main` is playable at **https://dave-frazzetto.github.io/spirit-bakery/**. Every push to `main` runs the
`Web release` GitHub Actions workflow (`.github/workflows/web-release.yml`): it imports the project with Godot 4.7.2, runs
the unit tests, exports the `Web` preset (threads off, so it runs without special server headers) and replaces the
GitHub Pages site. `version.txt` on the site shows the build tag (`YYYYMMDD-HHMMSS`) and commit; each run also keeps the
tagged zip as a workflow artifact. To build locally: `scripts/build_web.sh [OUT_DIR]` (default `../spirit-bakery-builds`).

## License

Code: [GNU GPL v3.0 or later](LICENSE). Art, audio, story and design documents: [CC BY-SA 4.0](LICENSE-ASSETS.md).
The bundled addons (Dialogic, GUT) keep their own MIT licenses.

## Decision history

Architecture decisions are recorded with [arkouda](https://github.com/manuelmauro/arkouda) in `docs/adr/`
(product requirements in `docs/prd/`).

| Date | ADR | Decision |
| --- | --- | --- |
| 2026-11-30 | [bakery-recipe-book-crafting](docs/adr/bakery-recipe-book-crafting.md) | Bakery recipe book resource and node-free crafting (crafting superseded by night-shift-planning-slots-reservation-and-spoilage) |
| 2026-11-30 | [combat-balance-bots-tuned-enemy-numbers-and-draw-cap](docs/adr/combat-balance-bots-tuned-enemy-numbers-and-draw-cap.md) | Combat balance: bots, tuned enemy numbers and draw cap |
| 2026-11-30 | [combat-engine-instant-resolution-event-log-and-replay-model](docs/adr/combat-engine-instant-resolution-event-log-and-replay-model.md) | Combat engine: instant resolution, event log and replay model |
| 2026-11-30 | [combat-scene-event-playback-over-a-mirrored-view-state-one-drag-controller](docs/adr/combat-scene-event-playback-over-a-mirrored-view-state-one-drag-controller.md) | Combat scene: event playback over a mirrored view state, one drag controller |
| 2026-11-30 | [dialogic-and-gut-plugins](docs/adr/dialogic-and-gut-plugins.md) | Dialogic 2 and GUT as pinned third-party plugins |
| 2026-11-30 | [dialogue-vn-style-portraits](docs/adr/dialogue-vn-style-portraits.md) | Dialogic visual-novel style as runtime default with placeholder portraits |
| 2026-11-30 | [dungeon-run-state-travels-in-router-payloads](docs/adr/dungeon-run-state-travels-in-router-payloads.md) | Dungeon run state travels in router payloads (superseded by dungeonrun-host-owns-the-run-state-for-the-whole-run) |
| 2026-11-30 | [effect-library-resources](docs/adr/effect-library-resources.md) | Effect library as CardEffect resources with source-relative targeting |
| 2026-11-30 | [feature-folders-and-autoloads](docs/adr/feature-folders-and-autoloads.md) | Feature folders and thin autoloads |
| 2026-11-30 | [placeholder-visuals-artview](docs/adr/placeholder-visuals-artview.md) | Placeholder visuals through ArtView |
| 2026-11-30 | [playthrough-tests-drive-real-scenes-with-seeded-runs-and-a-scene-api-bot](docs/adr/playthrough-tests-drive-real-scenes-with-seeded-runs-and-a-scene-api-bot.md) | Playthrough tests drive real scenes with seeded runs and a scene-API bot |
| 2026-11-30 | [scene-routing-payloads](docs/adr/scene-routing-payloads.md) | Scene routing with payloads and return-to-caller |
| 2026-11-30 | [combat-and-run-balance-strong-search-bot-sdd-closer-enemy-numbers](docs/adr/combat-and-run-balance-strong-search-bot-sdd-closer-enemy-numbers.md) | Combat and run balance: strong search bot, SDD-closer enemy numbers |
| 2026-11-30 | [dungeon-maps-as-layout-scenes](docs/adr/dungeon-maps-as-layout-scenes.md) | Dungeon maps authored as layout scenes |
| 2026-11-30 | [sequence-combinations-narrow-as-the-sequence-grows](docs/adr/sequence-combinations-narrow-as-the-sequence-grows.md) | Sequence combinations narrow as the sequence grows (PRD [sequence-combinations](docs/prd/sequence-combinations.md)) |
| 2026-11-30 | [sequence-combinations-link-each-card-to-the-previous-one](docs/adr/sequence-combinations-link-each-card-to-the-previous-one.md) | Sequence combinations link each card to the previous one (supersedes the narrowing rule) |
| 2026-11-30 | [descending-combination-switched-off](docs/adr/descending-combination-switched-off.md) | Descending combination switched off |
| 2026-11-30 | [turn-scoped-sequence-auto-end-turn-enemy-actions-outside](docs/adr/turn-scoped-sequence-auto-end-turn-enemy-actions-outside.md) | Turn-scoped sequence: auto end turn, clear at end of turn, enemy actions outside the sequence (PRD [second-prototype-turn-flow](docs/prd/second-prototype-turn-flow.md)) |
| 2026-11-30 | [combat-juice-ability-sfx-and-sequence-vfx-tiers](docs/adr/combat-juice-ability-sfx-and-sequence-vfx-tiers.md) | Combat juice: ability SFX by kind and sequence-length VFX tiers |
| 2026-12-01 | [static-mana-pool-flat-sacrifice-and-play-preview-on-a-clone](docs/adr/static-mana-pool-flat-sacrifice-and-play-preview-on-a-clone.md) | Static mana pool per turn, flat sacrifice mana, play preview on a clone (PRD [static-mana-pool](docs/prd/static-mana-pool.md)) |
| 2026-12-01 | [card-csv-importer](docs/adr/card-csv-importer.md) | Card CSV importer: GDScript editor plugin, CLI and Claude skill |
| 2026-12-01 | [starter-deck-is-a-deckdata-in-data-decks](docs/adr/starter-deck-is-a-deckdata-in-data-decks.md) | Starter deck is a DeckData in data/decks |
| 2026-12-01 | [pastry-time-beat-clock-and-shared-juice](docs/adr/pastry-time-beat-clock-and-shared-juice.md) | Pastry Time beat clock (audio-driven, latency compensated), beat-timed count-in, combat juice shared in core/ui/juice (PRD [night-shift](docs/prd/night-shift.md)) |
| 2026-12-01 | [night-shift-planning-slots-reservation-and-spoilage](docs/adr/night-shift-planning-slots-reservation-and-spoilage.md) | Night shift planning: slots, ingredient reservation, plan in GameState, consume on results, spoilage-enforced one shift per run (PRD [night-shift](docs/prd/night-shift.md); supersedes the crafting part of bakery-recipe-book-crafting) |
| 2026-12-01 | [night-shift-song-pipeline-stems-and-gated-theme](docs/adr/night-shift-song-pipeline-stems-and-gated-theme.md) | Night shift song pipeline: own stdlib synth, WAV in LFS, seamless loop + beat chart, two stems with hit-gated main theme, slot-machine jingle at two tempos (PRD [night-shift](docs/prd/night-shift.md)) |
| 2026-12-02 | [dungeon-rooms-as-3d-scenes-with-billboard-placeholders](docs/adr/dungeon-rooms-as-3d-scenes-with-billboard-placeholders.md) | Dungeon rooms as 3D layout scenes with billboard placeholders, RoomWorld host API and room catalog (PRD [explorable-abyss](docs/prd/explorable-abyss.md)) |
| 2026-12-02 | [combat-overlay-through-combatstage-and-scenerouter-instantiate](docs/adr/combat-overlay-through-combatstage-and-scenerouter-instantiate.md) | Combat overlay through CombatStage and SceneRouter.instantiate; the combat scene stays world-agnostic (PRD [explorable-abyss](docs/prd/explorable-abyss.md)) |
| 2026-12-02 | [substance-as-a-non-spoiling-ingredient-and-rewards-by-tier](docs/adr/substance-as-a-non-spoiling-ingredient-and-rewards-by-tier.md) | Substance as a non-spoiling ingredient, rewards by tier (guards: no commons, rare chance by depth), rarity MEDIUM renamed UNCOMMON (PRD [explorable-abyss](docs/prd/explorable-abyss.md)) |
| 2026-12-02 | [dungeonrun-host-owns-the-run-state-for-the-whole-run](docs/adr/dungeonrun-host-owns-the-run-state-for-the-whole-run.md) | DungeonRun host owns the run state and swaps rooms inside itself; per-node drops removed (supersedes dungeon-run-state-travels-in-router-payloads, amends dungeon-maps-as-layout-scenes; PRD [explorable-abyss](docs/prd/explorable-abyss.md)) |
| 2026-12-02 | [fight-line-up-repositions-actors-on-open-floor](docs/adr/fight-line-up-repositions-actors-on-open-floor.md) | Fight line-up: witch, Obi and the group move into one ordered row on the nearest open floor, spread so badges never overlap, then framed (amends combat-overlay-through-combatstage-and-scenerouter-instantiate; QoL SDD) |
| 2026-12-02 | [shared-inventory-view-in-core-ui](docs/adr/shared-inventory-view-in-core-ui.md) | Shared InventoryView in core/ui for the bakery pantry and the dungeon `I` overlay (pauses exploring like the map, marks this run's gains) |
| 2026-12-02 | [web-release-to-github-pages-with-github-actions](docs/adr/web-release-to-github-pages-with-github-actions.md) | Web release: GitHub Actions exports the threads-off Web preset on every push to main and deploys one GitHub Pages site; tagged zip kept as a workflow artifact |
| 2026-12-02 | [license-gpl-3-code-cc-by-sa-assets](docs/adr/license-gpl-3-code-cc-by-sa-assets.md) | License: GPL-3.0-or-later for code, CC BY-SA 4.0 for art, audio, story and docs; addons keep MIT |
| 2026-12-02 | [combat-hand-hover-preview-hand-sacrifice-and-obi-juice](docs/adr/combat-hand-hover-preview-hand-sacrifice-and-obi-juice.md) | Combat hand: hovering a card shows the drag's link and outcome preview, right click or a skull button sacrifices it (same engine action as the mana-pool drop), Obi carries the sequence juice tiers (SDD 5 quality of life) |
| 2026-12-02 | [macos-compatibility-renderer-on-angle](docs/adr/macos-compatibility-renderer-on-angle.md) | Compatibility renderer runs on ANGLE (Metal) on macOS: locked vsync, no shader-compile hitches; web and other desktops unchanged |
| 2026-12-02 | [bones-as-run-currency-and-shop-as-a-perk-node](docs/adr/bones-as-run-currency-and-shop-as-a-perk-node.md) | Bones as run currency (RunState, per defeated enemy, flying to the HUD with a rising chime) and the shop as a never-spent SHOP perk node with node-free ShopSession rules (PRD bone-shop) |
| 2026-12-02 | [played-cards-stay-in-the-sequence-until-it-breaks-or-clears](docs/adr/played-cards-stay-in-the-sequence-until-it-breaks-or-clears.md) | Played cards stay in the sequence until it breaks or clears, then go to the discard pile: no same-turn redraw and replay (PRD [dream-deck](docs/prd/dream-deck.md)) |
| 2026-12-02 | [dream-statuses-and-keywords-in-the-combat-engine](docs/adr/dream-statuses-and-keywords-in-the-combat-engine.md) | Dream statuses and keywords in the combat engine: Sleep / Charm statuses, Awakening, Once / Afterimage timing, Wildcard link, Echo, enemy traits and phase two (PRD [dream-deck](docs/prd/dream-deck.md)) |
| 2026-12-02 | [sugar-retired](docs/adr/sugar-retired.md) | Sugar retired: GainSugarEffect and Combatant.sugar removed, Sugar-era reward cards and the sugar_engine deck deleted (PRD [dream-deck](docs/prd/dream-deck.md)) |
| 2026-12-02 | [reward-offers-lean-toward-the-decks-dream-schools](docs/adr/reward-offers-lean-toward-the-decks-dream-schools.md) | Reward offers lean toward the deck's dream schools (RewardPool.school_weight_per_card; PRD [dream-deck](docs/prd/dream-deck.md)) |
| 2026-12-02 | [cards-target-the-front-enemy-or-every-enemy-with-sweep](docs/adr/cards-target-the-front-enemy-or-every-enemy-with-sweep.md) | Cards target the front enemy or every enemy with Sweep (no back/second targets on cards; Sleep and Charm cards are not Sweep; PRD [dream-deck](docs/prd/dream-deck.md)) |
| 2026-12-02 | [each-play-aims-the-whole-replay-at-one-enemy](docs/adr/each-play-aims-the-whole-replay-at-one-enemy.md) | Each play aims the whole replay at one enemy (option A, everything follows incl. statuses; aim persists and falls back to the front enemy; Sweep still hits all; Deep Slumber / Mass Somnambulism lose Sweep; refines the front-or-Sweep ADR; PRD [dream-deck](docs/prd/dream-deck.md)) |
| 2026-12-03 | [dream-deck-rough-balance](docs/adr/dream-deck-rough-balance.md) | Dream deck rough balance: enemy numbers only (HP and damage up, supporters kept modest), STRONG run win about 73%; fine balance deferred to after the owner's playtest (PRD [dream-deck](docs/prd/dream-deck.md)) |
| 2026-12-03 | [spores-attach-to-cards-as-fight-local-copies](docs/adr/spores-attach-to-cards-as-fight-local-copies.md) | Spores attach to cards as fight-local CardData copies: the spored card triggers the spore when played and loses it on discard; shared Resources never mutated (PRD [dream-deck](docs/prd/dream-deck.md)) |
| 2026-12-03 | [touch-mode-for-mobile-web](docs/adr/touch-mode-for-mobile-web.md) | Touch mode for mobile web: an InputMode autoload turns on touch controls (dungeon stick and buttons, tap-to-select combat, tap-to-bake, long press inspects cards and shows tooltips) only on phones and tablets; mouse and keyboard play unchanged; mobile web page shell (rotate hint, full screen) |
| 2026-12-03 | [grimoire-lists-every-card-by-scanning-data-cards](docs/adr/grimoire-lists-every-card-by-scanning-data-cards.md) | Grimoire lists every card by scanning data/cards: the main menu's card browser loads every CardData in data/cards at runtime (no hand-kept catalog), filters and sorts with the node-free GrimoireQuery |
| 2026-12-03 | [abyss-edge-start-room-and-one-time-obi-onboarding](docs/adr/abyss-edge-start-room-and-one-time-obi-onboarding.md) | Abyss edge start room (MapMarker.room overrides the catalog) with one mandatory guard fight, a once-per-game encounter intro timeline, and Obi's one-time sequence tip in dungeon fights (the only combat onboarding) |
| 2026-12-04 | [prologue-is-a-mode-of-dungeonrun](docs/adr/prologue-is-a-mode-of-dungeonrun.md) | Prologue is a mode of DungeonRun: New Game opens scene `prologue` (an inherited dungeon_run scene with a PrologueSettings resource), with generic RoomWorld fall-in and ambush calls, instead of a new feature (PRD [prologue](docs/prd/prologue.md)); its lines are now story beats |
| 2026-12-04 | [story-beats-selected-from-data-by-a-story-director](docs/adr/story-beats-selected-from-data-by-a-story-director.md) | Story beats selected from data by a story director: hosts announce a fixed list of triggers with `await StoryDirector.fire(trigger, context)`; a node-free BeatSelector picks StoryBeat resources from data/story (conditions, slot priority then specificity, once records); the StoryDirector autoload plays them |
| 2026-12-08 | [day-cycle-rules-in-core-day](docs/adr/day-cycle-rules-in-core-day.md) | Day cycle rules in core/day: orders, the shop opening and sleep are node-free rules shared by bakery, shop front and debug menu; the opening is computed once when Pastry Time ends as a customer event list applied one by one, sleep settles the rest (PRD [bakery-day-loop](docs/prd/bakery-day-loop.md)) |
| 2026-12-08 | [shared-3d-world-pieces-in-core-world](docs/adr/shared-3d-world-pieces-in-core-world.md) | Shared 3D world pieces in core/world: witch, Obi, follow camera, billboards, painter, walls, ground and layers move out of the dungeon so the shop front reuses them |
| 2026-12-08 | [debug-menu-in-the-main-menu](docs/adr/debug-menu-in-the-main-menu.md) | Debug menu in the main menu: a tabbed debug_menu feature (Bakery, Dungeon, Cards, Combat) available in every build, hosting Combat Test |
| 2026-12-09 | [bakery-book-overlay-with-sections-and-a-stage](docs/adr/bakery-book-overlay-with-sections-and-a-stage.md) | Bakery book overlay with sections and a stage: the cauldron opens one spell book (a single paged grimoire page beside a stage drawn in the world) with Recipes, Upgrades and Familiars sections jumped to by bookmark ribbons; it replaces the two-page planning spread and the renovation ledger (PRD [spell-book-planning](docs/prd/spell-book-planning.md)) |
| 2026-12-09 | [familiar-star-charts-as-data-and-witch-passives-through-the-combat-request](docs/adr/familiar-star-charts-as-data-and-witch-passives-through-the-combat-request.md) | Familiar star charts as data and witch passives through the combat request: StarData / ConstellationData / StarChartData resources, node-free StarChart and FamiliarModifiers in core/familiars over GameState.familiar_stars; the dungeon run adds max HP and heals after won fights, and passes start Block and sequence damage as CombatRequest.witch_passives (a permanent SequenceMightStatus in the engine) (PRD [familiar-constellations](docs/prd/familiar-constellations.md)) |
