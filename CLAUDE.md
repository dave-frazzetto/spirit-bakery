# Spirit Bakery: project guide

Godot 4.7 / GDScript prototype. Design: `SDDs/1_First Prototype Technical Design Document.md`.
General Godot rules: `.claude/CLAUDE.md`; process and git workflow: `.claude/rules/project.md`.
Decisions are ADRs in `docs/adr/` (run `arkouda list -l`); the prototype scope is `docs/prd/first-prototype.md`.

## Layout

```text
addons/            Dialogic 2 (alpha-20), GUT 9.7.1 (vendored, do not edit); card_importer (ours: CSV -> data/cards)
core/autoload/     event_bus.gd, game_state.gd, scene_router.gd, input_mode.gd (touch mode: phones / tablets),
                   story_director.gd (StoryDirector: plays the story beats a trigger selects, owns the story fade)
core/save/         the save game (PRD save-game): SaveFile (node-free: user://save.json (a web preview under /preview/<name>/ uses save_<name>.json), SAVE_VERSION, atomic write, read status, delete;
                   `path_override` for tests), GameStateCodec (GameState <-> plain data, two-phase strict decode: a missing resource refuses the
                   whole save), SaveReader / CardRefs (shared strict reading of saved data; a card ref is its path or, for a cauldron merge, `{first, second}`; `CardMerger` lives in `core/data_types/`), SaveScenes (static registry of the ONE live scene (`KEY_CONTINUE_AS` in a provider's dict redirects Continue; `RESUME_VALIDATORS` names the feature script that checks a scene's saved data at launch: a bad run drops to the bakery, the rest of the save is kept): `register(id, provider, continue_as, manual_save)`,
                   `unregister(id, owner)`, `snapshot()`, `has_active()`, `can_manual_save()`, `KEY_RESUME` payload key), SaveGame autoload
                   (`save_now(reason, show_icon)`, `save_soon(reason)`, `replace_with_current`, `continue_game`, `delete_save`, `has_save_file`,
                   `consume_discard_notice`, `enabled`: off in headless, with `--no-save`, and in editor-build runs unless `-- --save`; focus-out / web visibility saves)
core/narrative/    StoryTriggers (trigger ids + context keys), BeatSelector (node-free pick rule), StoryFacts,
                   StoryBeatLibrary (scans data/story), BeatRunner
core/day/          the bakery's day, node-free rules: CardHexes (hex price, swap a deck copy for its hexed version, debug toggle), DayCycle (start_day, open_shop / shop_available / begin_shop_session
                   (one live session a day), record_shop_entry (GameState.shop_log), sleep (composts unsold
                   pastries), bakery_settings; static functions over
                   GameState); BookTabs (spell book tab onboarding: Familiars / Upgrades / Hexes revealed by day 2 / 3 / 4 (`BakerySettings`), one onboarding per day counting Obi's recipe tour, `GameState.book_last_reveal_day`; is_visible, due_tab, can_onboard_today, mark_revealed, record_onboarding, mark_visited, needs_pulse, reveal_all_quietly; PRD spell-book-tab-onboarding); Popularity (shop-wide score over GameState.popularity: change / clamp / EventBus
                   popularity_changed, tiers, recipe cost tiers from the walk-in price, guests and arrival pace);
                   upgrades: BakeryModifiers (summed effects of owned upgrades), UpgradeShop (visible / buy / debug grant,
                   remove), Garden (the morning compost -> ingredients harvest)
core/familiars/    familiar star charts, node-free rules over GameState.familiar_stars (star id -> rank) and familiar_stars_bought: StarChart (the star
                   currency: buy with Obols at base + step per star bought up to a cap of 60% of the chart's ranks, check / can_spend / spend one star on a node
                   (light or rank up), free respec, debug grant_star / set_rank / reset, counts), FamiliarModifiers (from_ranks: per-rank effects times rank:
                   sacrifice unlock, max HP bonus, heal after won fight, start Block; to_witch_passives)
core/debug/        the debug menu's contract with live play (ADR debug-menu-reaches-the-live-run-through-a-core-contract): LiveSession (static
                   registry), LiveRunControl (dungeon run: deck, HP, max HP, stars; DungeonRun registers a DungeonRunControl), LiveFightControl
                   (witch HP in the live fight; CombatScene registers a CombatFightControl)
core/world/        shared 2.5D room pieces: WorldWitch, WorldObi, FollowCamera (@tool: previews the game view in the editor;
                   every room layout has an editor-only CameraPreview), PlaceholderBillboard (+ PlaceholderPainter),
                   WallBlock, GroundPatch (dark abyss default tint; a room may set its own), WorldLayers (dungeon rooms and the shop front)
core/ui/           game_menu/ (GameMenu autoload: the in-game menu, Esc or a corner button, pauses the tree: Resume, scene
                   actions, Save game (hidden where the live scene cannot be saved), Main menu (saves first), Debug: the debug menu as an overlay over the paused scene, Back returns to it;
                   ADR game-menu-is-a-global-overlay-autoload; `add_scene_action(label, action, confirm_label)`: a confirm label makes it
                   a two-press action; in the dungeon the corner button sits in the HUD bar's right slot), ArtView (placeholder-or-texture visual), CardView, DeckPicker, InventoryView (pantry + dungeon `I`, with "Bones: N" in a run), NightClock,
                   DayHud (Day N, Obols, SleepButton: the Go to sleep moon, popularity with its tier and a +N / -N float),
                   CoinIcon; ItemIcon (one icon of an IngredientData / RecipeData / DrinkData via `set_item(res, count)`: art or placeholder colour, "xN" badge, SMALL / MEDIUM / LARGE, name tooltip, long press on touch, blinks when the ingredient has an `icon_animation`), BlinkFrames (a Node that plays an IconAnimation on its parent's / `target`'s `texture` property: TextureRect, Sprite3D, ArtView; each instance rolls its own timing); Cauldron (the drawn cauldron, shared by the kitchen and the save icon, optional stirring ladle);
                   save_indicator/ (SaveIndicator autoload: the stirring cauldron in the bottom-right corner on every visible
                   save, no text, red when the write failed); boot_notice/ (the main scene: every launch, the auto-save notice,
                   ~3 s or any input, then the main menu);
                   juice/ (GlowFx, FireFx, FireworksFx, ConfettiFx: shared by combat and Pastry Time; CastFx2D: the Combat Test's cast);
                   touch/ (TouchGesture, CardInspector, TouchTooltip, TouchActionButton, TouchOnly, TouchText, FullscreenButton)
core/data_types/   IconAnimation (blink / glance frames and timings, `data/icons/substance_blink.tres`; `IngredientData.icon_animation`), CardData (+ CardKindPalette; `hexed` / `hexed_of`: a hexed card is its own file in `data/cards/hexed/`, see PRD hexed-cards; HexSettings (hex prices), HexedLook (border colours); flags ethereal, moon_phase / moon_phase_cost, fits_anywhere, dynamic_cost, token; School {NONE, DREAMS}), IntentIconSet (enemy intent / badge art by kind, incl. shield / on_death / spawn), CameraSettings, CardEffect, Targeting, EnemyData (+ `shield_charges`, `on_death_effects` / `on_death_text()`), CombatStage (+ `add_enemy_actor` for spawned enemies, `play_cast`: Obi's card spells), CastSettings (`data/combat/cast_settings.tres`: duration, colours, sizes, tier escalation of Obi's casts), EnemyActionData, EncounterData,
                   IngredientData, IngredientAmount, RecipeData, RecipeBook, NewGameConfig, CombatRequest, CombatResult,
                   day loop: BakerySettings (every cafe / popularity / espresso tunable),
                   ShopCustomer (one shop log entry), DaySummary,
                   BakeryUpgrade, UpgradeCatalog, GardenConfig; cafe drinks: DrinkData (shots, milk, price, requires_upgrade),
                   DrinkMenu (find, matching(shots, milk), unlocked(owned)); spell book familiars: FamiliarData, FamiliarRoster,
                   StarChartData, ConstellationData, StarData; WitchPassives (CombatRequest.witch_passives);
                   night shift: NightConfig, ShiftPlan, ShiftResult, YieldLine, RhythmBalance, SongData, ChartData, TourStep(s);
                   narrative/: StoryBeat, BeatCondition (FlagCondition, ContextCondition), BeatAction (PlayTimelineAction,
                   FadeAction, SetFlagAction, WaitAction)
features/<name>/   one folder per module (see "Feature modules" below)
data/              designer content, one .tres per card / enemy / action / encounter / recipe / ingredient;
                   cards/dreams_cards.csv is the source of every card (imported with the card importer, kept as a plain file by its
                   .csv.import with importer=keep) and cards/tokens/ holds token cards (Sweet Dream); statuses/ (moonlight, sleep, charm, rally; weak and frail are two .tres of the one PercentStatus script, poison);
                   enemies/ (8 archetype enemies + the Brood Queen), enemy_actions/, encounters/ (ramped per map node);
                   combat/intent_icon_set.tres (IntentIconSet: icon textures and placeholder colours by intent kind);
                   world/camera_settings.tres (CameraSettings: the 3D camera of the whole game, lens, tilt, distance,
                   fight framing); bakery/ (bakery_settings.tres, upgrade_catalog.tres + upgrades/ one BakeryUpgrade
                   per file, garden_config.tres); drinks/ (one DrinkData per file, its icon from assets/art/drinks/, + drink_menu.tres, read through
                   DayCycle.drink_menu()); familiars/ (one FamiliarData per file + familiar_roster.tres; obi/: Obi's star chart, constellations/ and
                   stars/ one StarData per file);
                   night_shift/ (night config, rhythm balance, song + chart, tour steps);
                   story/ (one StoryBeat per file: which line plays at which trigger; designer guide data/story/README.md)
.github/workflows/ web-release.yml (builds the web zip: main, PRs into main), web-deploy.yml (Pages from main: main at the root, open PRs
                   labelled `preview` at /spirit-bakery/preview/<name>/; ADR web-previews-of-branches-under-preview-on-github-pages)
web/               head_include.html: the mobile web page shell (synced into export_presets.cfg by scripts/sync_web_head.py)
tools/             offline builders: music/ (song stems, chart, jingles; Python stdlib, see its README), sfx/ (combat SFX, bone chime),
                   art/ (placeholder icons drawn by script: build_drink_icons.gd, build_ingredient_icons.gd (+ the substance eye frames), build_pastry_icons.gd, shared painter icon_canvas.gd)
tests/             unit/ (pure rules), integration/ (scenes driven through SceneRouter), support/ (test kits and sims: combat_sim, combat_run_sim, route_sim)
docs/              adr/, prd/
```

## Feature modules

| Folder | Scene ids (`SceneRouter.SCENES`) | What it owns |
| --- | --- | --- |
| `features/main_menu` | `main_menu` | Continue (only with a save: routes to the saved scene, the save is loaded at launch), New Game (resets `GameState`, starts the prologue; with a save a two-press confirm that deletes it), a one-time notice when an old save was discarded, Grimoire, Debug (every build during the prototype), Quit |
| `features/debug_menu` | `debug_menu` | Debug menu (ADR `debug-menu-in-the-main-menu`, PRD `bakery-day-loop` FR-11; also reached in game from the `GameMenu`'s Debug button, as an overlay over the paused scene): a `TabContainer` with one tab per area that changes `GameState` directly or calls `DayCycle`: Bakery (+Obols, fill pantry, add pastries, reopen the shop today (`DayCycle.reopen_shop`: today's session can be held again), sleep now, clear compost, one toggle per upgrade: owned for free / removed, popularity slider and -10 / +10 through `Popularity`), Dungeon (max HP, unlock the door today, +10 bones and +1 Obi level on the live run: their offers open on resume), Cards (add any card of `data/cards`, remove, hex / unhex a copy for free, reset to the starting deck; during an expedition it edits the RUN deck, labelled "Current expedition deck", from the next fight, `GameState.deck` untouched), Combat (the Combat Test, `combat_test`; "Current HP": SpinBox, Full heal, Set to 1 on the live fight's witch, 0 loses the fight when play resumes), Familiars (a rank SpinBox per litable star of Obi's chart (free), +1 star, Reset Obi's stars; during a run the run's modifiers and max HP follow at once; PRD `familiar-constellations` FR-9); the Dungeon tab's Max HP also updates a live run and its "Current HP" sets the run's HP while exploring (0 ends the run like a lost fight); all of it through `LiveSession` (`core/debug/`); a status line (day, Obols, popularity and its tier, deck, pantry, stars lit); bottom bar: start a fresh game at the bakery (sets `intro_seen`), end game at the bakery (a fresh game with every onboarding flag set: the intro, Obi's tour, every spell book tab revealed and visited, and every save-scoped once-only story beat; every upgrade owned, the star cap bought and spent one rank at a time round the chart, popularity at max, 9999 Obols, a full pantry), go to the bakery, Delete save (two-press), Back (or Esc: where it was opened from, the main menu or the paused scene's game menu, exactly as it was). A new area adds a tab |
| `features/grimoire` | `grimoire` | Read-only card browser: every `CardData` in `data/cards` (ADR `grimoire-lists-every-card-by-scanning-data-cards`), search / school (Basic / Dreams) / kind / rarity filters and sort in the node-free `GrimoireQuery` (`logic/`), which hides tokens (as do the debug menu's Cards tab and the Combat Test's "All cards" deck), a detail panel with flavour text and keywords; Back or Esc returns to the main menu |
| `features/intro` | `intro` | `intro` timeline with a Skip button, sets flag `intro_seen`, then the bakery (reached from the prologue) |
| `features/bakery` | `bakery` | Kitchen with a bubbling cauldron (`Cauldron`, spot node `TableButton`; cold with a note once today's baking is done) that opens the spell book, one overlay (`PlanningPanel`, ADR `bakery-book-overlay-with-sections-and-a-stage`, PRD `spell-book-planning`): a single paged grimoire page on the left, a stage drawn in the world on the right, bookmark ribbons for its sections and arrows paging through the whole book. Sections in order Recipes, Familiars, Upgrades, Hexes; a new game shows only Recipes and the other tabs are absent (ribbon, pages, arrows) until their day: one onboarding per day, the new ribbon unfurls with a sparkle trail on the first book opening while it is due, then pulses until first clicked (PRD `spell-book-tab-onboarding`, ADR `one-onboarding-per-day-for-spell-book-tabs-unlocked-by-calendar-day`). Recipes: the night shift planning (recipes as spells, "ordered: N" ribbons, cost tier coin pips and a note when the tier is above the popularity tier; on the stage the cauldron inside the rune ring of night slots, tonight's incantation, reserved ingredients, Brew with its confirm popup; `ShiftPlanner` in `logic/`; Obi's tour flag `night_shift_tour_seen`). Upgrades (`book/UpgradesBook` of `UpgradeEntry`s, buy with Obols; `book/UpgradesStage`: owned upgrades; PRD `bakery-day-loop` FR-13). Hexes (`book/HexesBook`: the deck's copies, `book/HexesStage`: the copy normal vs hexed, Hex button, confirm popup and cauldron flare; PRD `hexed-cards`; open while the cauldron is cold). Familiars (`book/FamiliarsBook` medallions from `data/familiars/familiar_roster.tres`, "Stars: U unspent · B / CAP owned" from `StarChart`; `book/FamiliarStage`: the familiar's `book/StarChartView` (header with the Buy-a-star button and a two-press Reset stars; one `StarButton` per star with rank pips: click a glowing star to spend a star on it, hover or long press to read the current and next rank) or the summoning altar; PRD `familiar-constellations`). Look in the Theme `grimoire/grimoire_theme.tres` and the drawing nodes in `grimoire/` and `book/`. Also: shop spot (to `shop_front`), pantry (inventory), compost bin (ingredients and unsold pastries), the door to the dungeon (one expedition a day), the garden's back door (`GardenPanel`, only once Open Garden is owned) and the `DayHud`; on waking the `DaySummaryPopup`; first-visit nudge (flag `bakery_nudge_seen`) |
| `features/shop_front` | `shop_front` | Walkable 2.5D shop room built from `core/world` pieces (counter with the shop sign and the counter tray spot (`world/ShopSpot`s), display shelf showing today's pastries, entrance, kitchen door back to `bakery`, witch and Obi, `DayHud`), PRD `cafe-and-popularity` FR-12..FR-30: closed until the witch opens it at the sign (once a day after Pastry Time; otherwise the sign says why), which starts today's live session. Rules: the node-free `CafeSession` (`logic/`: guest arrivals, FIFO seat queue, chairs, bubbles with patience clocks (guest mix pastry only / drink only / both; drink candidates are the unlocked drinks at or below the tier), pick up / hold a drink / put back / deliver, table bonus (pastries only), drink correctness by id or shots + milk, `open_drink_bubbles` oldest first, popularity, happy bonus; `advance(delta)` and commands return events) and `CafeBridge` (`logic/`: starts today's session from `GameState`, records each event through `DayCycle.record_shop_entry`). The scene animates the events: guests (`world/Shopper`) stand in a seat queue inside the entrance and sit at the `world/CafeTable` seats (one `Marker3D` per chair), each with a `ui/GuestBubble` (one `BubbleItem` per pastry or drink: an `ItemIcon`, no name, `PatienceClock`); the counter tray (`ui/CounterTray` of `TraySlot`s) puts one pastry in the witch's hands (`ui/HeldItemBadge` above her head), serving happens at a table (nearer matching chair); Close shop and the leave-through-the-door confirm (`ShopHud`) end it early; every session ends with `ui/SessionEndCard`. Espresso (PRD FR-23..FR-27, stages 3 and 4: espresso and cappuccino): with the Espresso Machine owned (`BakeryUpgrade.unlocks_espresso_machine`) the machine stands on the counter (`EspressoSpot`); with empty hands during a session it opens `espresso/EspressoGame`, a full-screen `CanvasLayer` overlay (cup stack, grinder, machine, milk station, trash, the ticket and its guest's patience clock, Done; the shop keeps running, the witch stands still) over the node-free `espresso/logic/EspressoBrew` (grind 1 = single, 2 = double, capped; load, place, brew, pour, trash; `result()` matched in the `DrinkMenu` by shots and milk); the milk station works only with the Milk Steamer (`BakeryUpgrade.unlocks_milk_steamer`, `BakeryModifiers.milk_steamer`; otherwise a locked shelf): hold the oat milk carton to fill the jug into the target zone (`MilkGauge`, past it spills), steam and stop inside the thermometer band (past it scalds), a ruined jug goes in the trash, drag the jug onto the brewed cup, then unscored latte art (`LatteArtCanvas`) with Confirm (`EspressoBrew.Milk` states, tunables in `BakerySettings`); no text explains the steps: the first use plays the wordless onboarding demo `espresso/EspressoTour` (a `GhostHand` drives the real bench through the overlay's player API; espresso part, then the milk part once the Milk Steamer is owned; flags `espresso_tour_seen` / `milk_tour_seen` picked by the node-free `espresso/logic/EspressoTourPlan`; Skip or Esc; the whole cafe is frozen while it plays), and failures show on the items (jug overflowing or scorched, a red cross on a drink nobody orders, the trash bin pulsing); `espresso/EspressoCup` and `espresso/MilkJug` drag themselves with mouse or touch; Drink orders (stage 5, FR-23, FR-26, FR-29): at the machine with empty hands, no open drink bubble opens the game with no ticket, one opens it on that ticket, several show `ui/TicketRail` (tickets oldest first, `TraySlot`s numbered 1, 2, ...) to pick one; `drink_finished(drink)` puts the drink in the witch's hands (`CafeSession.hold_item`), not bound to the ticket's guest; she serves it at a table like a pastry (its price, no table bonus; a drink with other shots or milk fails the drink bubble); a drink nobody wants is poured away at the counter or the machine. Touch: the interact button names the action (open shop, counter, put back, serve, espresso, pour away, kitchen). Test API: `open_shop`, `step_session`, `pick_up`, `deliver_at`, `open_espresso`, `pick_ticket`, `close_ticket_rail`, `close_shop`, `go_to_kitchen` (and `EspressoGame.ticket_drink_id` / `ticket_patience`) |
| `features/pastry_time` | `pastry_time`, `shift_results` | Night shift rhythm game: node-free rules in `logic/` (beat clock, judge, calibration, meter, main-theme gate, grading, yield, `NightShift.apply`), the Pastry Time scene (title, warm-up, scored song; pause is the `GameMenu`, whose scene action abandons the shift; Fast forward (button or F) ends the shift at once with no score: grade Miss, no bonus pastries) and the results screen |
| `features/dungeon` | `dungeon`, `prologue` | Saved and resumed at room level (`RunSave` in `logic/`, see the README's "Saving and resuming"). `DungeonRun` host (`run/`) owns `RunState` for the whole run and swaps 3D rooms inside itself; `world/` (`RoomWorld`, enemies, gathering spots, doors, pentagram, centrepieces; witch, Obi, camera, walls, ground and billboard placeholders come from `core/world/`), `logic/` (`RoomRules`, `GatherSpotState`, `RewardGenerator`, `RunState`, `ShopSession`), `perks/` (campfire, cauldron (brews ONE new card: both cards' effects, the summed cost, the two sources stay; `CardMerger`, `CauldronSession`), altar, shop overlays), `ui/` (HUD, read-only overview map, reward picker, `BoneBurst`); `WorldCombatStage` also builds actors for enemies spawned mid-fight (`add_enemy_actor`, freed by `RoomWorld.finish_fight`); rooms are layout scenes in `data/dungeon/rooms/` picked by `room_catalog.tres`; the map is the `DungeonLayout` scene `data/dungeon/abyss_map.tscn`; the prologue is `DungeonRun` in prologue mode (`run/prologue_run.tscn`, `data/dungeon/prologue.tres`); see `features/dungeon/README.md` |
| `features/combat` | `combat`, `combat_test` | Node-free engine in `logic/`, scene in `scenes/` (standalone, or an overlay on the dungeon world when the payload has a `CombatStage`), debug picker in `debug/` (the Combat Test and the sims default to `mite_pair`); statuses `PercentStatus` (Weak, Frail) and `PoisonStatus`, effects `GainShieldEffect` and `SpawnEnemiesEffect`, events `ENEMY_SPAWNED` / `SHIELD_CHANGED` / `ON_DEATH_TRIGGERED`, `CombatSettings.max_living_enemies`; see `features/combat/README.md` |
| `features/dialogue` | (none) | `DialogueManager` over Dialogic: timelines, characters, portraits, style (Dialogic on canvas layer 20). Which timeline plays when is decided by story beats in `data/story`, played by the `StoryDirector` autoload |

Game loop: main menu > prologue (New Game, every time: the witch and Obi fall into the abyss edge room, talk as "...",
the hidden Brood Queen ambushes the witch near the door, intro deck of cost-1 starter cards at 10 HP; lost: the witch's
line, won or Skip: nothing; then a fade to "Some time earlier..."; nothing persistent changes; PRD `prologue`) > intro > bakery > door > dungeon (the first room is the edge of the abyss: a mandatory fight with
a Strange Creature, Obi's intro lines once per game, and the first linked pair of cards makes Obi explain sequences,
the only combat onboarding; then real-time 3D rooms: gather ingredients at bushes, trees and barrels;
touch an enemy to fight it as an overlay (each enemy's intent shows one icon per effect of its next action with the final number; its tooltip comes on hover, long press or a tap on the icon); a guarded door opens when its guard falls and leads to the next room; campfire /
cauldron / altar / shop nodes are large hand-built combat rooms too (PRD `combat-rooms-with-hidden-features`: every node after the edge sets its own `MapNodeData.room` in `data/dungeon/rooms/room_*.tscn`): the promised feature (campfire, cauldron, altar, the shop's chained spirit) stands hidden deep inside at the room's one `FeatureSpot`, often behind an optional enemy that blocks the way, and the map's gate icon is the only hint; each room has several fights that grow with depth (the guards of its doors plus up to six optional enemies, `MapNodeData.optional_encounters`; the final room has optionals too, `RoomRules.has_fights`), a small special gathering spot of a common ingredient near the feature (flour, mushrooms, bat wings, a sugar jar), and a sacrificial well in about half the rooms; the old `combat_room` / `final_room` / `campfire_room` / `cauldron_room` / `altar_room` / `shop_room` stay as the `room_catalog.tres` fallback for a node with no room of its own. A new room is checked with the node-free checker `tests/support/room_layout_check.gd` (`tests/support/run_layout_check.gd`; `test_room_layouts` runs it over the map: doors and guards per link, feature depth, well, unique enemy node names, nothing important in view at the spawn) and photographed with `tools/rooms/shoot_room.tscn`; two presses each on a spot; every won enemy gives bones (run currency, `DungeonSettings.bones_per_enemy`) that fly into the ankh of Obi's EXP bar in the HUD (heart + HP bar "cur / max", ankh + EXP bar "Lv N"; counted in the inventory, `I` or the HUD's Inventory button): bones earned are Obi's EXP (`ObiLevel`, geometric level costs in `DungeonSettings`, reset with the run) and every level gained gives one skippable 3-card offer after the bones land (fights give no offers themselves; ADR `obi-levels-trigger-card-offers`); sacrificial wells (`SacrificialWell`, `MapNodeData.well_spot` replaces a gathering spot in n1_combat, n2_combat, n3a_altar, n3b_campfire, n4b_combat, n6_final; rules `WellRules`, tunables `data/dungeon/well_settings.tres`; triggers `well_approached` / `well_answered`) take bones once each (8, +4 per earlier well) and heal 15% of max HP as blood drops into the HP bar (PRD `obi-level-and-sacrificial-well`); the shop room before the final room (a chained blind spirit) sells and removes cards for bones (PRD `bone-shop`); `M` shows a read-only overview map; the pause menu's two-press "Abandon run" ends the run as lost from any state, mid-fight included; keyboard only) > final room (boss: the Brood Queen, then
the pentagram ends the run) > summary > bakery (ingredients and substance go to `GameState` as they are gathered or won, deck
unchanged; substance never spoils; PRD `explorable-abyss`) > the cauldron opens the spell book, the night shift planning (batches fill the night's
slots and reserve ingredients) > Pastry Time rhythm game (warm-up calibration, then the song; the main theme plays only
while notes are hit) > results (grade Miss / Good / Perfect adds bonus pastries; the plan's ingredients are consumed
there, every leftover spoils to the compost bin and the cauldron goes cold; `DayCycle.open_shop()` makes today's shop
session available, nothing is resolved in advance) > bakery > shop front (one live `CafeSession` a day, ADR
`live-cafe-session-replaces-the-pre-resolved-shop-opening`: from day one `Popularity.guests_for()` guests sit at chairs
with pastry and drink bubbles (guest mix pastry only / drink only / both; pastries rolled by
`RecipeData.demand_weight`, drinks among those unlocked by the Espresso Machine / Milk Steamer, both at or below the
current popularity tier), patience clocks, the witch opens the shop at its sign, carries pastries from the counter tray
and drinks brewed in the espresso mini game to the tables and serves them (a wrong item or an expired clock fails the
bubble of its kind; a drink pays its price, no table bonus); Close shop or leaving through the kitchen door (confirm) ends it early
without penalty; Obols and popularity recorded through `CafeBridge` into `GameState.shop_log`; happy customers bonus
when it ends on its own with nothing failed; an end card sums it up) > Go to sleep (the moon in the `DayHud`: unsold
pastries go to the compost, the day advances) > next morning (wake-up summary). The bakery runs on days (PRD
`bakery-day-loop`, ADR `day-cycle-rules-in-core-day`): each day has one dungeon expedition (the door locks for the day once a run starts, whatever its
outcome) and one bake (the cauldron goes cold once Pastry Time is done); only sleeping unlocks both (Night Shift SDD
`SDDs/3_rhythm_game/`, PRD `night-shift`). Popularity (PRD `cafe-and-popularity`, 0-100, starts at 10, tiers low /
mid / high) is the shop-wide score: each guest served gives + `serve_win_popularity`, each failed
one loses half of it; it scales the cafe's guests and their pace and gates which recipes guests buy (a recipe's cost tier
comes from its walk-in price; ADR `recipe-cost-tier-derived-from-walk-in-price`); every number is in
`data/bakery/bakery_settings.tres` (ADR `bakerysettings-replaces-shopconfig`). The cafe is open from day one (no upgrade); the cafe upgrades are Espresso Machine (espresso mini game behind the counter: guests order espressos) and Milk Steamer (its milk
station: guests order cappuccinos too). Obols are the permanent currency: they buy bakery upgrades and the stars of Obi's star chart (ADR `familiar-stars-are-a-capped-point-currency-bought-with-obols`: a point currency with a rising price and a cap, spent on star ranks, free respec in the bakery; the chart header shows the Obols and the stars). Substance
(the non-spoiling abyss drop) is only for recipes. Familiar stars (PRD
`familiar-constellations`, ADRs `familiar-star-charts-as-data-and-witch-passives-through-the-combat-request`,
`substance-lights-the-familiar-stars` for the sacrifice unlock): ranked stars (rank 1..3, effects per rank) permanently boost the witch in the dungeon (the root star, Obi's
Heart, unlocks sacrificing cards for mana, locked in dungeon fights until then; max HP on top of the base at run start, heal after each won fight, start Block through
`CombatRequest.witch_passives`; the prologue and the Combat Test ignore them). The Lantern's two branches (ADR `obi-s-star-effects-are-per-rank-stardata-fields-summed-into-witchpassives-per-run-state-lives-in-the-saved-runstate`, PRD `familiar-constellations` FR-3): Shelter (Warm Wick, Kindly Glow, Shelter of Light, Bone Hoard +bones per defeated enemy, Lucky Basket +ingredient per gathering press, Keen Eye free rerolls per run on Obi's level-up offers and the bone shop stock through `RunState.use_reroll`, Second Wind: once per run a lethal hit leaves her at 30 / 40 / 50% HP, `CombatEngine._try_second_wind`, `RunState.second_wind_used` saved) and Might (Kindled Chain Moonlight when a play leaves 3+ cards, Desperation +15% damage per rank at or below 50% HP, Shellbreaker +25% vs Block, both added into one factor in `DamageCalc.hit` and shown by `CombatEngine.damage_notes` in "Damage now", Obi's Paw: `arm_paw` / `disarm_paw`, `live_cost` 0 while armed, the `PawButton` by Obi, bots and sims ignore it, Blaze Moonlight each turn); every effect is a per-rank `StarData` field. A lost fight plays `obi_defeat` and goes
home; everything gathered or won so far is kept, the lost fight gives nothing. Rarity tiers are common / uncommon / rare, plus Legendary (only made by the dungeon cauldron's merge: purple card border, tunable in `CardKindPalette`, never in offers, shop stock or rolls; a merged card is named by both full names, "Pillow Punch Dreamcatcher", and a long name drops to 22 px and wraps); reward offers (every Obi level-up and the bone shop stock) roll each slot's rarity from the map node's depth (`MapNodeData.level`; `RewardPool` `common_only_levels` (levels up to it offer commons only) / `uncommon_per_level` / `uncommon_cap` / `rare_per_level` / `rare_cap`, `RewardGenerator.generate_offer(level, rng)`), no guard tier (SDD `6_dreams_card_pool`, PRD `dreams-card-pool`). Every player card is a Dreams card from `data/cards/dreams_cards.csv` (24 cards plus the Sweet Dream token, and the hand-made Beauty Sleep; every card has an "In reward pool" checkbox (`CardData.in_reward_pool`, CSV column `reward`, blank = yes, `no` = out) and `RewardPool` scans `data/cards` for the ones that are on, skipping tokens, hexed and Legendary cards, ADR `reward-pool-scans-data-cards-with-a-per-card-in-reward-pool-flag`; tests inject cards with `RewardPool.cards`; Cuddle Up (uncommon, Shield 1) is in the CSV and in the pool; the starter deck is Moonlight Beam x2, Pillow Punch x3, Dreamcatcher x3, Moon Protection x2 (cost 0, Block 1 then Moonlight 1; never a reward), the prologue deck Pillow Punch x5 + Dreamcatcher x3; Spore stays as an enemy-only card of the Brood Queen). The hand is 4 cards (`combat_settings.tres`), all discarded at the end of every turn, with no draw cap. A combat card extends the sequence only when its chain cost is exactly the previous player card's + 1 (same cost, same colour and descending are switched off in `combat_settings.tres`; Wildcard is on (Spiritual Instinct links before and after any card and shows no cost in a `CardView`); Moon-phase, Fits anywhere and R.E.M. add always-on links (Moon-phase: any card may follow, it pays N Moonlight, short on Moonlight the next card starts a new sequence); PRD `sequence-combinations`). A witch card never makes her lunge: Obi casts a short spell by the card's kind on every resolution, replays included (Attack: a star bolt per hit enemy, Sweep fans one per enemy; Defense: Obi spins and a rune ward blooms around the witch; Utility: Obi rises in a swirl of moon sparkles), escalating with the sequence-length tier (glow, flames, fireworks); `CombatStage.play_cast`, `CastFx3D` in the world, `CastFx2D` in the Combat Test; enemy actions keep their lunge (ADR `obi-casts-the-witch-s-cards-through-combatstage-play-cast`). Moonlight (her stacking status) adds 1 per stack to every hit she deals to an enemy AND to every block she gains (once per gain, before Frail; enemy blocks never; ADR `moonlight-also-adds-to-the-block-the-witch-gains`). Cards hit the aimed enemy (every play of a card that hits a single enemy may aim at a living enemy, dragging it shows the aim arrow, and the whole replay follows it; self and Sweep cards just play; the aim persists, starts on and falls back to the front enemy), or every enemy with the Sweep keyword (PRD `dream-deck` "chain aim"). Every play replays the whole The hand peeks: at rest only the top half of each card (cost, name; `hand_peek_fraction` 0.5) shows at the bottom edge; hover, a click or a touch tap raises and grows a card to read it (FR-35, `CombatScene` Hand exports).
spirits, one archetype each (SDD `6_dreams_card_pool` FR-31): Glass cannon Strange Creature (the abyss edge), Crowd Ember Mites, Dies with a bang Brood Sac (splits into mites) and Puffcap (bursts for damage), Shielded Shell Beetle, Debuffer / DoT Hex Moth (Weak, Frail, Poison), Support / Shielded Lantern Wisp, Tank / Scaler Stone Husk; the boss Brood Queen (spores, a Brood spawn, phase two at 50%); every action loop has 2-3 actions with at least one direct damage or Poison. Poison ticks on the witch at the end of her turn, through block, then expires like any status; Frail cuts block gained by 10% per stack, rounded down (one `PercentStatus` script serves Weak and Frail); a shielded enemy spends one charge per hit and takes 0 (a Sweep is one hit per enemy; charges persist across turns; Eclipse halving ignores them); on-death effects resolve right after any death (also halving or sweep kills), splits cap at `CombatSettings.max_living_enemies` (4) and spawned enemies give no bones (PRD `dreams-card-pool` slice 3). Encounters are hand-placed per node in `abyss_map.tscn` and ramp with the node level (level 2: one to two enemies testing damage and protection; level 3: two; level 5: three to four mixed archetypes and kill-order puzzles; the final node's optionals have four; optional fights use their node's tier; at most 4 enemies); spores attach to deck cards (the spored card hurts the witch when played and loses the spore when discarded); hovering a card shows its keywords and a "Damage now" formula; Sugar is retired (PRD `dream-deck`).
The sequence holds only the player's cards of the current turn: a played card stays in it until the sequence breaks or
clears at end of turn (only then is it discarded), enemy actions resolve once on
their turn outside it, and the turn ends by itself when no hand card is payable even by sacrificing the others
(PRD `second-prototype-turn-flow`). Mana is a pool refilled to 3 every player turn (`CombatSettings.mana_per_turn`,
unspent mana is lost); once unlocked (Obi's Heart; locked in the prologue, always open in the Combat Test) any card can be sacrificed for a flat 1 mana (`sacrifice_mana`, cards have no sacrifice value), and
dragging a card over the sequence previews the play on an engine clone (PRD `static-mana-pool`). Enemy HP and action numbers are tuned by the route sim (FR-34, ADR `enemy-numbers-are-tuned-with-a-greedy-route-sim-on-the-real-map-to-half-the-combat-nodes-cleared`) so a first run (greedy bot, starter deck, Obi's Heart only) clears about half the combat nodes; cards are untouched.

## Readability (every platform)

Text and card size are the one exception to "desktop unchanged" (ADR `readability-bigger-text-and-cards-on-every-platform`):
`data/ui/base_theme.tres` (project `gui/theme/custom`) sets the default font to 24 and buttons to 28, no hard-coded font
size under 22 in `features/` / `core/`, `CardView.SIZE` is 252x350 (rules 22, name 24, cost 36; use the constant, never
literals), reward and bone shop cards are drawn at 1.15x (`DeckPicker.card_scale`, `DeckPicker.wrap_scaled`), the raised
hand card and the touch-selected card zoom 1.25. The touch tooltip bubble hides on scene change, menu open / close, any
key, and when its source control is hidden or freed (`InputMode.hide_tooltip()`); native hover tooltips are off in touch mode.

## Touch mode (mobile web)

Phones and tablets play in touch mode (`InputMode.is_touch()`, ADR `touch-mode-for-mobile-web`); mouse and keyboard
play must stay unchanged, so every touch behaviour is gated on it. Hover is a long press (a `touch_long_pressed(at)`
method, else the control's tooltip text), key-only actions get a `TouchActionButton` in a `TouchOnly` container, and
text naming a key or a click gets a `TouchText` child. Try it on a desktop with `$GODOT --path . -- --touch` (the mouse
acts as a finger) or the web build with `?touch=1`. Tunables: `data/ui/touch_settings.tres`.

## Rules

- Icons, not names (SDD `7_remove_orders_cafe_from_day_one`): ingredients, pastries and drinks show their `ItemIcon` (from the data resource) with a small "xN" / "+N"; the name lives only in the tooltip (hover, long press in touch mode). A gathering spot shows its icon only in the interact prompt when the witch is close.
- A feature may use `core/` and `data/` only. Cross-feature communication goes through `GameState` (persistent data),
  `SceneRouter` (scene switches with payloads) and `EventBus` (signals). Narrative is data: a host announces a moment with `await StoryDirector.fire(StoryTriggers.X,
  context)` and never names a timeline; which lines play (conditions, slots, once-only) is a `StoryBeat` `.tres` in
  `data/story` (ADR `story-beats-selected-from-data-by-a-story-director`). A new kind of moment is a new trigger in
  `StoryTriggers`; only the intro scene plays its own timeline through `DialogueManager`.
- Never load another feature's `.tscn`; route by id: `SceneRouter.goto(&"combat", payload)`. Called scenes (combat, perks)
  finish with `SceneRouter.return_to_caller(result)`. Scenes get their payload in `receive_payload(payload)` before `_ready`.
- Content is data: add a card / enemy / encounter / recipe by adding a `.tres`. Cards from a CSV go through the card
  importer (editor: Project > Tools > Import Cards from CSV; Claude: the `import-cards` skill), never hand-written. A new kind of effect is one new script in
  `features/combat/effects/` extending `CardEffect`. Never mutate a shared Resource at runtime.
- Combat rules are node-free `RefCounted` classes in `features/combat/logic/`; they resolve instantly and record events that
  the scene plays back as animations.
- Autosave moments call `SaveGame.save_now(reason)` (a no-op unless the live scene registered with `SaveScenes`); bump `SaveFile.SAVE_VERSION`
  when the saved shape changes.
- Typed GDScript, `class_name` for shared types, snake_case files, past-tense signals. Untyped declarations warn.

## Running

```sh
GODOT=/Applications/Godot.app/Contents/MacOS/Godot
$GODOT --headless --path . --import      # TWICE on a fresh worktree (the first run empties Dialogic's
                                          # [dialogic] directories in project.godot, the second restores them;
                                          # never commit the emptied section), and after adding class_name scripts
tests/run_tests.sh                        # fast (default): unit tests only, ~10 s; run this while working
tests/run_tests.sh full                   # everything incl. tests/integration (scenes, playthroughs, sims), ~1.5 min;
                                          # once before merging a PR
tests/run_tests.sh -gselect=test_combat   # a subset, searched in unit and integration
tests/run_tests.sh -gselect=test_full_loop   # whole-game playthroughs (also test_no_soft_lock)
tests/run_tests.sh -gselect=test_room_layouts   # every room of the map through the layout checker (tools/rooms/shoot_room.tscn photographs one)
$GODOT --headless --path . -s tests/support/run_route_sim.gd -- 200   # FR-34 difficulty yardstick: full runs on the real map, greedy bot, rarest + random picks (~2.5 min; parallel processes by seed offset, then `-- merge <outputs>`, see the script header)
$GODOT --headless --path . -s tests/support/run_combat_sim.gd -- 100 300   # combat balance sim: bots x fights (default fight mite_pair, the first ramp fight)
$GODOT --path . res://tools/perf/explore_bench.tscn -- 8 combat_room final_room   # windowed exploring benchmark (frame times, hitches, jerk)
$GODOT --headless --path . -s addons/card_importer/import_cards.gd -- cards.csv   # card import dry run (--apply, --catalog)
python3 tools/music/build_song.py         # rebuild the night shift song stems, chart and jingles (see tools/music/README.md)
$GODOT --path . -- --save                  # play with saving on (editor-build runs never save without it); Main menu > Debug > Combat tab > "Combat Test" opens the combat test scene (pick encounter, deck, seed, health)
```

## Tests never pin designer data

Rules are tested on in-memory fixtures (`tests/support/combat_test_kit.gd`, recipes built in the test), never on
`data/` values. Tests that read `data/` check only invariants that survive any tuning (loads, non-empty, unique ids,
references resolve, every card/action plays cleanly) and derive expected counts from the data itself; scene tests
pass their own `CombatSettings` (`CombatScene.KEY_SETTINGS`). Balance numbers come from the sims, not assertions.

## Playthrough tests

`tests/support/playthrough_test.gd` (`PlaythroughTest`, extends `RoutedTest`) walks real scenes through the router. They
test the flow (drops, rewards, perks, bakery, night shift, locks), not balance: `fight_node` forces each fight's result
with the combat scene's `finish()`, so tuning cards, decks or enemies never breaks them. The run is reseeded
(`WINNING_SEED`, any value) so rewards are deterministic. Real fights are still played by `test_no_soft_lock` (bots and
random legal actions for several seeds, must always reach the bakery) and the combat scene tests.

## When a design change breaks a test

Tests protect rules, not past designs. A change that deliberately alters a rule (combat links, turn flow, mana, yields,
grading) updates or deletes the tests that encoded the old rule in the same change; do not bend the design to keep an
old test green. A test that fails because it read a value from `data/` is a broken test: make it derive the expectation
from the data or delete it. Keep tests for rules still in flux few and broad (one per rule, numbers from the settings
resource); add detailed cases once a rule settles.

## GodotPrompter

Before building a new Godot system (not for work inside a system the project already has), check whether a matching
`godot-prompter:*` skill exists and use it; this applies to subagents too.
