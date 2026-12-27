# Core

Shared code every feature may use. A feature uses `core/` and `data/` only.
The project rules are in [CLAUDE.md](../CLAUDE.md), the cross-feature loop in [docs/game-loop.md](../docs/game-loop.md).

## `core/autoload/`

- event_bus.gd, game_state.gd, scene_router.gd
- input_mode.gd (touch mode: phones / tablets)
- player_settings.gd:
  - PlayerSettings: the player's settings in user://settings.cfg, e.g. `disable_camera_movements`,
    `mute_in_background` (default on: the Master bus is muted while the window is unfocused, ADR
    `the-game-mutes-the-master-bus-while-its-window-is-in-the-background-by-a-player-setting`), `changed(key)`
  - apart from the save, survives New Game / Delete save, writes nothing in headless or with `--no-save`
  - ADR player-settings-live-in-user-settings-cfg-...
- story_director.gd (StoryDirector: plays the story beats a trigger selects, owns the story fade)
- home_music.tscn (HomeMusic: the one loop of everything outside the dungeon; follows `SceneRouter.scene_changed`,
  fades out and pauses in `silent_scenes`; `data/audio/home_music_settings.tres`, ADR
  `home-music-is-one-autoload-that-follows-the-scene-router`)

## `core/settings/`

- SettingsFile (node-free: user://settings.cfg (a web preview uses `settings_<name>.cfg`), `path_override` for tests,
  load_into / write)

## `core/save/`

- the save game (PRD save-game): SaveFile (node-free: user://save.json (a web preview under `/preview/<name>/` uses
  `save_<name>.json`), SAVE_VERSION, atomic write, read status, delete; `path_override` for tests),
- GameStateCodec (GameState <-> plain data, two-phase strict decode: a missing resource refuses the whole save),
- SaveReader / CardRefs (shared strict reading of saved data; a card ref is its path or, for a cauldron merge,
  `{first, second}`; `CardMerger` lives in `core/data_types/`), SaveScenes
  - static registry of the ONE live scene:
    - `KEY_CONTINUE_AS` in a provider's dict redirects Continue
    - `RESUME_VALIDATORS` names the feature script that checks a scene's saved data at launch: a bad run drops to the
      bakery, the rest of the save is kept
  - `register(owner, id, provider, continue_as, manual_save)`, `unregister(id, owner)`, `snapshot()`,
    `has_active()`, `can_manual_save()`, `KEY_RESUME` payload key
- SaveGame autoload (`save_now(reason, show_icon)`, `save_soon(reason)`, `replace_with_current`, `continue_game`,
  `delete_save`, `has_save_file`, `consume_discard_notice`, `enabled`: off in headless, with `--no-save`, and in
  editor-build runs unless `-- --save`; focus-out / web visibility saves)

## `core/onboarding/`

- OnboardingIndex:
  - node-free: every onboarding and the mechanics it teaches: story beats' `teaches` / `story_only`, every `TourSteps`
    file under data/, the code onboardings of `data/onboarding/catalogue.tres` (`OnboardingCatalogue` of
    `MechanicData` + `OnboardingEntry`, marked in code by `# Onboarding: <id>`)
  - `tools/onboarding/report.tscn` prints mechanic -> onboardings
  - ADR onboarding-is-tagged-with-the-mechanics-it-teaches-from-one-catalogue
- MoonlightOnboarding:
  - node-free: once-per-save Moonlight meter reveal flag, meter mode VISIBLE / HIDDEN / REVEAL the dungeon host passes
    to combat via `KEY_METER`, forced first offer
  - data `MoonlightFirstOffer`, `MoonlightRevealSettings` in core/data_types
  - ADR moonlight-meter-is-revealed-once-per-save-by-a-flag-the-dungeon-host-reads

## `core/narrative/`

- StoryTriggers (trigger ids + context keys), BeatSelector (node-free pick rule), StoryFacts, StoryBeatLibrary (scans
  data/story), BeatRunner

## `core/day/`

- the bakery's day, node-free rules: CardHexes (hex price, swap a deck copy for its hexed version, debug toggle),
  DayCycle (start_day, open_shop / shop_available / begin_shop_session (one live session a day), record_shop_entry
  (GameState.shop_log), sleep (composts unsold pastries), bakery_settings; static functions over GameState)
- BookTabs:
  - spell book tab onboarding: Familiars / Upgrades / Hexes revealed by day 2 / 3 / 4 (`BakerySettings`), one
    onboarding per day counting Obi's recipe tour, `GameState.book_last_reveal_day`
  - is_visible, due_tab, can_onboard_today, mark_revealed, record_onboarding, mark_visited, needs_pulse,
    reveal_all_quietly
  - PRD spell-book-tab-onboarding
- ShopOnboarding (which part of Obi's shop onboarding is due: the shop door's glow, opening, serving, Go to sleep; one
  story flag each; PRD cafe-and-popularity FR-32)
- SleepHint:
  - the Go to sleep moon's quiet ring after the first time: `day_is_spent()` (expedition used, cauldron cold, shop
    held or nothing to sell, `DayCycle.has_something_to_sell()`) and `ring_due(idle)` past
    `BakerySettings.sleep_hint_idle_seconds`
  - the idle count is `SleepIdleRing` inside `DayHud`, transient
  - ADR `go-to-sleep-is-taught-once-after-the-first-cafe-then-only-a-quiet-ring-when-the-day-is-spent-and-idle`
- Popularity (shop-wide score over GameState.popularity: change / clamp / EventBus popularity_changed, guests and
  arrival pace; it never limits what guests order)
- upgrades: BakeryModifiers (summed effects of owned upgrades), UpgradeShop (visible / buy / debug grant, remove),
  Garden (the morning compost -> ingredients harvest)
- RecipeDiscovery:
  - a recipe is known once the pantry covers one pastry of it, Substance included, and stays known once it has
    appeared
  - `GameState.discovered_ingredients` (marked by `add_ingredient(s)`, `EventBus.ingredient_discovered`) only drives
    the first-time reveal and the pantry strip
  - `GameState.recipes_seen`: due / announce / is_new / mark_looked_at for the book's one-at-a-time appearance
  - an old save without the keys has everything discovered
  - PRD `ingredient-discovery`, ADRs `recipes-unlock-from-discovered-ingredients-tracked-per-save`,
    `a-recipe-appears-once-the-pantry-covers-one-pastry-and-recipes-take-one-ingredient-besides-substance`

## `core/familiars/`

- familiar star charts, node-free rules over GameState.familiar_stars (star id -> rank) and familiar_stars_bought:
  StarChart:
  - the star currency: buy with Obols at base + step per star bought up to a cap of 60% of the chart's ranks, check /
    can_spend / spend one star on a node (light or rank up), free respec, debug grant_star / set_rank / reset, counts
- FamiliarModifiers (from_ranks: per-rank effects times rank: sacrifice unlock, max HP bonus, heal after won fight,
  start Block; to_witch_passives)

## `core/debug/`

- the debug menu's contract with live play (ADR debug-menu-reaches-the-live-run-through-a-core-contract): LiveSession
  (static registry), LiveRunControl (dungeon run: deck, HP, max HP, stars; DungeonRun registers a DungeonRunControl),
  LiveFightControl (witch HP in the live fight; CombatScene registers a CombatFightControl)

## `core/world/`

Shared 2.5D room pieces.

### WorldWitch

- WorldWitch (hand-drawn frames: walk / idle in 8 directions, each its own drawing, never mirrored; owns her facing,
  `face` / `face_point`, rules in the node-free `Facing8`, look `data/world/witch_look.tres` (`WitchLook`); a staged
  fight turns her to the enemies; ADR `the-witch-is-drawn-in-all-eight-directions-and-never-mirrored`)

### WorldObi, FollowCamera, FightCameraRig

- WorldObi, FollowCamera (`follow_limit_x` keeps a small room filling the screen; @tool: previews the game view in the
  editor; every room layout has an editor-only CameraPreview; `glide_to_pose`, static `fit_pose`), FightCameraRig:
  - the runtime fight shots: the still home shot behind the party, `push_in` / `ease_home` / `kick` for enemy turns
  - `go_flat` holds the flat row's follow-lens framing
  - every spawn or death re-frames at once in every formation, the camera pulling back until every living enemy fits,
    never moving an actor, ADR `the-fight-camera-reframes-at-once-on-every-spawn-and-death-and-only-the-camera-moves`
  - never used by the shop or the previews
  - PRD behind-the-party-combat-camera-and-card-flights

### PlaceholderBillboard, DustPuff

- PlaceholderBillboard (+ PlaceholderPainter; `facing_away`, `play_hop_to`; `sprite_frames`: animated pixel art on an
  AnimatedSprite3D, the `idle_animation` loops (with `animation_speed_scale`), attack / hit / death play with the
  fight movements) and DustPuff

### WallBlock, GlowSprite, GroundPatch, WorldLayers, PixelStrip

- WallBlock:
  - `stone`: masonry, `stone_wall.gdshader`
  - `drawn` off for the walls at a dungeon floor's edge, which are only collision under the fog, and for inner walls,
    which `InnerWalls` draws
  - PlaceholderBillboard `pixel_art` draws a textured still with nearest filtering, `glow_proof` keeps glows off it
- GlowSprite (halo and optional floor pool of a glowing thing, look `GlowLook` in `data/dungeon/scenery/glows/`:
  stepped pixel strips, flicker or pulse, no light; ADR
  `glows-are-stepped-additive-sprites-that-skip-shielded-drawings`),
- GroundPatch (grass, `planks`, or `stone`: flagstones with moss, `stone_ground.gdshader`; a room may set its own
  tint), WorldLayers (dungeon rooms and the shop front), PixelStrip
  - the platform's effects: a strip of square pixel frames on a sprite or in particles, 32 px per metre, never scaled
    or tinted
  - used by `CastFx3D` (Obi's casts) and the dungeon's `GatherFx`
  - ADR `platform-effects-are-hard-stepped-pixel-strips`

## `core/ui/`

### `game_menu/`

- GameMenu autoload: the in-game menu, Esc or a corner button, pauses the tree: Resume, scene actions, Save game
  (hidden where the live scene cannot be saved), Main menu (saves first), Debug: the debug menu as an overlay over
  the paused scene, Back returns to it
- Settings: `SettingsPanel` overlay with the Graphics switch "Disable camera movements" (`open_settings` /
  `close_settings`), reached from the game menu only
- ADR game-menu-is-a-global-overlay-autoload
- `add_scene_action(label, action, confirm_label)`: a confirm label makes it a two-press action
- in the dungeon the corner button sits in the HUD bar's right slot

### ArtView, CardView

- ArtView (placeholder-or-texture visual), CardView:
  - its face drawn by one shader, `card_face.gdshader`: metal frame by rarity, cost gem, panels, procedural night art
    with an emblem by `CardKindPalette.role_of` when the card has no art, foil by rarity (Uncommon art, Rare frame and
    body, Legendary everything) drifting at rest and following the pointer with a glare, hexed frame
  - labels on top
  - tunables `CardFaceLook`, `data/ui/card_face_look.tres`
  - gallery screenshots `tools/cards/card_gallery_probe.gd` (a tools/web_shots probe)
  - ADR card-faces-are-drawn-by-one-shader-with-foil-by-rarity
  - the body one colour or two solid halves
  - a spender's Moonlight cost as a moon glyph and number opening its clause, `assets/art/ui/moon_glyph.png`

### MoonIcon, DeckPicker, InventoryView, NightClock

- MoonIcon (the Moonlight crescent: plain / lit / unlit, shared by the meter and the column), DeckPicker,
  InventoryView (pantry + dungeon `I`, with "Bones: N" in a run), NightClock

### DayHud, CoinIcon, `guided_tour/`

- DayHud (Day N, Obols, SleepButton: the Go to sleep moon (its ring lit by Obi's first sleep line, then by
  `SleepIdleRing` when the day is spent and the player idles; hosts call `set_sleep_hint_blocked` while a panel covers
  the room), popularity and a +N / -N float), CoinIcon
- guided_tour/ (GuidedTour: the dimmed spotlight tour with Obi's lines, `play(tour, area_rect, seen_flag)`; the recipe
  tour, the shop front's tours, Go to sleep)

### ItemIcon, BlinkFrames, Cauldron

- ItemIcon:
  - one icon of an IngredientData / RecipeData / DrinkData via `set_item(res, count)`: art or placeholder colour, "xN"
    badge, SMALL / MEDIUM / LARGE, name tooltip, long press on touch, blinks when the ingredient has an
    `icon_animation`
  - `jinxed`: the shared red smoke wisp `assets/art/ui/jinx_wisp.png`, drawn by `tools/art/build_jinx_wisp.gd`
- BlinkFrames (a Node that plays an IconAnimation on its parent's / `target`'s `texture` property: TextureRect,
  Sprite3D, ArtView; each instance rolls its own timing)
- Cauldron (the drawn cauldron, shared by the kitchen, Pastry Time, the save icon and the boot screen: green brew,
  optional stirring ladle, `drive_ladle(angle)`, a charge ring, boil and red jinx mix, `magic_mix`: the purple flare
  of a hex)

### `save_indicator/`, `boot_notice/`

- save_indicator/ (SaveIndicator autoload: the stirring cauldron in the bottom-right corner on every visible save, no
  text, red when the write failed)
- boot_notice/:
  - the main scene: every launch, the auto-save notice, ~3 s or any input, then the main menu
  - behind it `BootWarmUp`, the game's one long loading: loads and keeps every screen, draws the letters, a bare copy
    of each screen (`SceneRouter.instantiate_bare`: no root script, so no side effects) and a fight once
  - a new screen joins its lists

### `juice/`, `touch/`

- juice/ (GlowFx, FireFx, FireworksFx, ConfettiFx, PuffFx (soft smoke / dust puffs): shared by combat and Pastry Time;
  CastFx2D: the Combat Test's ward and tier effects)
- touch/ (TouchGesture, CardInspector, TouchTooltip, TouchActionButton, TouchOnly, TouchText, FullscreenButton)

## `core/data_types/`

### Looks

- CardFaceLook (the card face shader's look), WitchLook, FrameExportSettings, IconAnimation (blink / glance frames and
  timings, `data/icons/substance_blink.tres`; `IngredientData.icon_animation`)

### Cards

- CardData:
  - with CardKindPalette: `colors_of(card)` gives a card's colours from what it does: a link card (kind `LINKER`, every
    Moon-phase / Wildcard / dynamic cost / Fits anywhere card, a data test checks it) is always plain pink, a spender
    all yellow, else attack red,
  - defense blue, utility (`CardEffect.is_utility`: draw, mana, statuses...) purple, at most two halves: red + blue,
    red + purple, blue + purple (red + blue wins over utility), PRD new-moonlight-meter FR-18 / FR-19,
  - ADR `card-colours-show-utility-halves-and-linkers-are-their-own-pink-kind`
  - the kind is not printed on the face
  - `CardData.cast_kind()`: a Linker casts by what it does
  - `hexed` / `hexed_of`: a hexed card is its own file in `data/cards/hexed/`, see PRD hexed-cards
  - HexSettings (hex prices), HexedLook (border colours)
  - flags ethereal, moon_phase / moon_phase_cost, fits_anywhere, dynamic_cost, token, hidden (out of the Grimoire,
    debug lists and rewards: the prologue cards)
  - School {NONE, DREAMS, ONI}

### Familiar rules, intents, camera, combat

- FamiliarRules (a familiar's fight rules: meter, sacrifice, healing; `DeckData.rules` -> `CombatRequest.rules`, null
  = Obi's; `data/combat/oni_rules.tres`), IntentIconSet (enemy intent / badge art by kind, incl. shield / on_death /
  spawn), CameraSettings,
- CardEffect, Targeting, EnemyData (+ `shield_charges`, `on_death_effects` / `on_death_text()`; `sprite` the still,
  `sprite_frames` the dungeon animations from `data/enemies/sprites/`), CombatStage
  - `play_shot` / `clear_shots` camera moments (VICTORY ease; `resolve_badge_anchors`: raw anchors by default, slid
    in depth fights), FightCameraSettings (+ Victory group), `add_enemy_actor` for spawned enemies,
  - `play_cast`: Obi's body language with a `landing_delay` for the ward, `get_screen_point(slot)`: where a card
    flight lands
- CastSettings (`data/combat/cast_settings.tres`: duration, Obi's bob / rise, the ward, tier escalation of Obi's
  casts), CardFlightSettings (`data/combat/card_flight_settings.tres`: times first fire vs replay, arc, sizes, trail,
  burst (at most 30 particles), colours, tier scaling), EnemyActionData, EncounterData

### Ingredients and recipes

- IngredientData:
  - rarity, gather_weight
  - ids stay, names: Ghostwheat, Cobweb Sugar, Larva Milk, Deep Cave Bat Wings, Toad Eyes, Glowing Mushroom, Cursed
    Wisps, Substance
  - every recipe needs Substance and one other ingredient, only the Dream Cake takes two
  - Larva Milk makes the Larva Milk Custard
- IngredientAmount, RecipeData, RecipeBook, NewGameConfig, CombatRequest, CombatResult

### Day loop, drinks, familiars

- day loop: BakerySettings (every cafe / popularity / espresso tunable), ShopCustomer (one shop log entry),
  DaySummary, BakeryUpgrade, UpgradeCatalog, GardenConfig
- cafe drinks: DrinkData (shots, milk, price, requires_upgrade), DrinkMenu (find, matching(shots, milk),
  unlocked(owned))
- spell book familiars: FamiliarData, FamiliarRoster, StarChartData, ConstellationData, StarData
- WitchPassives (CombatRequest.witch_passives)

### Bake plan and night shift

- bake plan / night shift: PlanSlot, ShiftPlan (the filled recipe slots), ShiftResult (one baked / jinxed flag per
  slot), YieldLine (one per slot, its flag), CauldronBakeData (a recipe's Pastry Time bake: the Heat and Stir zones,
  one press / turn, both sinking speeds, the ring's seconds), PastryTimeSettings, TourStep(s)

### Narrative

- narrative/: StoryBeat, BeatCondition (FlagCondition, ContextCondition), BeatAction (PlayTimelineAction, FadeAction,
  SetFlagAction, WaitAction, TeleportAction: the blue-light flash home)
- `StoryBeat.stage_prop`: something the host puts in the room for the beat (Obi's freed friend)
