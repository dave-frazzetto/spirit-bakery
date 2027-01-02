# Core

Shared code every feature may use. A feature uses `core/` and `data/` only.
The project rules are in [CLAUDE.md](../CLAUDE.md), the cross-feature loop in [docs/game-loop.md](../docs/game-loop.md).

## `core/autoload/`

- `event_bus.gd`, `game_state.gd` and `scene_router.gd` are autoloads.
- `input_mode.gd` holds touch mode (phones and tablets).
- `player_settings.gd` (`PlayerSettings`) holds the player's settings in `user://settings.cfg`.
- `disable_camera_movements` is one of those settings.
- `mute_in_background` is another, on by default: the Master bus is muted while the window is unfocused (ADR
  `the-game-mutes-the-master-bus-while-its-window-is-in-the-background-by-a-player-setting`).
- `PlayerSettings` emits `changed(key)`.
- The settings are apart from the save: they survive New Game and Delete save.
- `PlayerSettings` writes nothing in headless or with `--no-save` (ADR `player-settings-live-in-user-settings-cfg-...`).
- `story_director.gd` (`StoryDirector`) plays the story beats a trigger selects and owns the story fade.
- `home_music.tscn` (`HomeMusic`) is the one loop of everything outside the dungeon.
- `HomeMusic` follows `SceneRouter.scene_changed`, and fades out and pauses in `silent_scenes`
  (`data/audio/home_music_settings.tres`, ADR `home-music-is-one-autoload-that-follows-the-scene-router`).

## `core/settings/`

- `SettingsFile` is node-free and reads and writes `user://settings.cfg` (`load_into` / `write`).
- A web preview uses `settings_<name>.cfg`.
- Tests set `path_override`.

## `core/save/`

The save game (PRD `save-game`).

### `SaveFile`

- `SaveFile` is node-free and owns `user://save.json`: `SAVE_VERSION`, atomic write, read status and delete.
- A web preview under `/preview/<name>/` uses `save_<name>.json`.
- Tests set `path_override`.

### Encoding

- `GameStateCodec` turns `GameState` into plain data and back.
- Its decode is strict and has two phases: a missing resource refuses the whole save.
- `SaveReader` and `CardRefs` hold the shared strict reading of saved data.
- `RenamedIds` maps an old saved id to its name today, so a save from before a rename loads. Renaming an ingredient,
  recipe, drink, upgrade or star adds a line there (ADR `internal-names-match-player-facing-names-and-renamed-saved-ids-are-mapped-on-load`).
- A card ref is the card's path or, for a cauldron merge, `{first, second}`.
- `CardMerger` lives in `core/data_types/`.

### `SaveScenes`

- `SaveScenes` is a static registry of the ONE live scene.
- Its calls are `register(owner, id, provider, continue_as, manual_save)`, `unregister(id, owner)`, `snapshot()`,
  `has_active()` and `can_manual_save()`.
- `KEY_RESUME` is the payload key.
- `KEY_CONTINUE_AS` in a provider's dict redirects Continue; `KEY_CONTINUE_DATA` beside it is what that scene resumes from.
- `RESUME_VALIDATORS` names the feature script that checks a scene's saved data at launch.
- A bad run drops to the bakery, and the rest of the save is kept.

### `SaveGame` autoload

- Its calls are `save_now(reason, show_icon)`, `save_soon(reason)`, `replace_with_current`, `continue_game`,
  `delete_save`, `has_save_file` and `consume_discard_notice`.
- `enabled` is off in headless, with `--no-save`, and in editor-build runs unless `-- --save`.
- It also saves on focus-out and on web visibility changes.

## `core/onboarding/`

### `OnboardingIndex`

- `OnboardingIndex` is node-free and gathers every onboarding with the mechanics it teaches.
- One source is the `teaches` / `story_only` fields of the story beats.
- Another is every `TourSteps` file under `data/`.
- The third is the code onboardings of `data/onboarding/catalogue.tres` (`OnboardingCatalogue` of `MechanicData` and
  `OnboardingEntry`), marked in code by `# Onboarding: <id>`.
- `tools/onboarding/report.tscn` prints which onboardings teach each mechanic.
- ADR `onboarding-is-tagged-with-the-mechanics-it-teaches-from-one-catalogue`.

### `MoonlightOnboarding`

- `MoonlightOnboarding` is node-free and holds the once-per-save flag of the Moonlight meter reveal.
- It gives the meter mode (VISIBLE, HIDDEN or REVEAL) that the dungeon host passes to combat via `KEY_METER`.
- It also gives the forced first offer.
- `reset()` (debug menu) also clears the once flag of the beat about the first locked Moonlight (`SPENT_ONCE_FLAG`).
- Its data classes are `MoonlightFirstOffer` and `MoonlightRevealSettings` in `core/data_types/`.
- ADR `moonlight-meter-is-revealed-once-per-save-by-a-flag-the-dungeon-host-reads`.

## `core/narrative/`

- `StoryTriggers` holds the trigger ids and context keys.
- `BeatSelector` is the node-free pick rule.
- `StoryFacts` is what story beats may know and record: story flags (saved) and run-scoped once records.
- `StoryBeatLibrary` scans `data/story`.
- `BeatRunner` is what a `BeatAction` can ask of whoever plays it: the `StoryDirector` in the game, a fake in tests.

## `core/day/`

The bakery's day, as node-free rules.

### Cards and the day

- `CardHexes` holds the hex price, swaps a deck copy for its hexed version, and has a debug toggle.
- `DayCycle` is static functions over `GameState`: `start_day`, `open_shop` / `shop_available` / `begin_shop_session`,
  `record_shop_entry`, `sleep` and `bakery_settings`.
- There is one live shop session a day.
- `record_shop_entry` writes to `GameState.shop_log`.
- `sleep` composts unsold pastries.

### `BookTabs` (spell book tab onboarding, PRD `spell-book-tab-onboarding`)

- The Familiars, Upgrades and Hexes tabs are revealed by day 2, 3 and 4 (`BakerySettings`).
- There is one onboarding per day, and Obi's recipe tour counts as one (`GameState.book_last_reveal_day`).
- Its calls are `is_visible`, `due_tab`, `can_onboard_today`, `mark_revealed`, `record_onboarding`, `mark_visited`,
  `needs_pulse` and `reveal_all_quietly`.

### Shop and sleep hints

- `ShopOnboarding` says which part of Obi's shop onboarding is due: the shop door's glow, opening, serving,
  the counter or Go to sleep.
- Each part has one story flag (PRD `cafe-and-popularity` FR-32).
- `SleepHint` rules the Go to sleep moon's quiet ring after the first time.
- `day_is_spent()` means the expedition is used, the cauldron is cold, and the shop was held or there is nothing to sell
  (`DayCycle.has_something_to_sell()`: no pastry; drinks alone do not count).
- `ring_due(idle)` is true past `BakerySettings.sleep_hint_idle_seconds`.
- The idle count is `SleepIdleRing` inside `DayHud`, and it is transient.
- ADR `go-to-sleep-is-taught-once-after-the-first-cafe-then-only-a-quiet-ring-when-the-day-is-spent-and-idle`.

### Popularity and upgrades

- `Popularity` is the shop-wide score over `GameState.popularity`: change, clamp and `EventBus` `popularity_changed`.
- `Popularity` also sets the guests and the pace of those at the cafe's counter; `guests_with_stock` caps the guests at the
  pastries on sale.
- `Popularity` never limits what guests order.
- `BakeryModifiers` sums the effects of owned upgrades.
- `UpgradeShop` handles which upgrades are visible, buying, and debug grant and remove.
- `Garden` is the morning harvest that turns compost into ingredients.

### `RecipeDiscovery` (PRD `ingredient-discovery`)

- A recipe is known once the pantry covers one pastry of it.
- It stays known once it has appeared.
- `GameState.discovered_ingredients` only drives the first-time reveal and the pantry strip.
- `add_ingredient(s)` marks it and `EventBus.ingredient_discovered` announces it.
- `GameState.recipes_seen` drives the book's one-at-a-time appearance: due, `announce`, `is_new` and `mark_looked_at`.
- An old save without these keys has everything discovered.
- ADRs `recipes-unlock-from-discovered-ingredients-tracked-per-save` and
  `a-recipe-takes-one-unit-of-one-ingredient-and-only-the-dream-cake-mixes`.

## `core/familiars/`

Familiar star charts, as node-free rules over `GameState.familiar_stars` (star id -> rank) and `familiar_stars_bought`.

- `StarChart` is the star currency.
- A star is bought with Obols at a base price plus a step per star already bought.
- Buying stops at a cap of 60% of the chart's ranks.
- `StarChart` also checks `can_spend`, and spends one star on a node to light it or rank it up.
- Respec is free.
- It has the debug calls `grant_star`, `set_rank` and `reset`, and counts.
- `FamiliarModifiers` (`from_ranks`) gives each star's per-rank effects times its rank.
- Those effects include the sacrifice unlock, the max HP bonus, the heal after a won fight and the start Block.
- `FamiliarModifiers` turns them into `WitchPassives` with `to_witch_passives`.

## `core/debug/`

The debug menu's contract with live play (ADR `debug-menu-reaches-the-live-run-through-a-core-contract`).

- `LiveSession` is a static registry.
- `LiveRunControl` covers the dungeon run: deck, HP, max HP, stars and removing the room's enemies. `DungeonRun` registers a `DungeonRunControl`.
- `LiveFightControl` covers the live fight: the witch's HP and winning it. `CombatScene` registers a `CombatFightControl`.

## `core/world/`

Shared 2.5D room pieces.

### `WorldWitch`

- `WorldWitch` uses hand-drawn frames: walk and idle in 8 directions, each its own drawing, never mirrored.
- She owns her facing (`face` / `face_point`), with the rules in the node-free `Facing8`.
- Her look is `data/world/witch_look.tres` (`WitchLook`).
- A staged fight turns her to the enemies.
- ADR `the-witch-is-drawn-in-all-eight-directions-and-never-mirrored`.

### `WorldObi` and `FollowCamera`

- `WorldObi` is Obi in the 3D rooms. `hop_to` posts him somewhere (the cafe's counter), `hop_back` makes him follow again.
- `FollowCamera` has `follow_limit_x`, which keeps a small room filling the screen, and `pull_back`, a Callable that gives the
  exploring camera more distance for the point it follows (the boss's arena).
- `FollowCamera.exploring` (the dungeon) uses the "Exploring the dungeon" group of `CameraSettings`: 10 m on desktop,
  8 m in touch mode, and the view leads the witch by the same time when she walks up or down the screen.
- `FollowCamera` is `@tool` and previews the game view in the editor.
- Every room layout has an editor-only `CameraPreview`.
- `FollowCamera` also has `glide_to_pose` and the static `fit_pose`.

### `FightCameraRig` (PRD `behind-the-party-combat-camera-and-card-flights`)

- `FightCameraRig` makes the runtime fight shots: the still home shot behind the party.
- `push_in`, `ease_home` and `kick` are for enemy turns.
- `go_flat` holds the flat row's follow-lens framing.
- Every spawn or death re-frames at once, in every formation.
- The camera pulls back until every living enemy fits, and never moves an actor (ADR
  `the-fight-camera-reframes-at-once-on-every-spawn-and-death-and-only-the-camera-moves`).
- The shop and the editor previews never use it.

### `PlaceholderBillboard` and `DustPuff`

- `PlaceholderBillboard`, `GlowSprite`, `InteractionStar` and `GroundShadow` follow the camera and their thing by themselves,
  and move their pieces only when one of them has changed. A new property that changes where a piece stands joins that
  comparison (`_seen_*`) and `tests/unit/test_facing_camera.gd`.
- `PlaceholderBillboard` is painted by `PlaceholderPainter`, and has `facing_away` and `play_hop_to`.
- Its `sprite_frames` show animated pixel art on an `AnimatedSprite3D`.
- The `idle_animation` loops (with `animation_speed_scale`), and attack, hit and death play with the fight movements.
- Its `pixel_art` flag draws a textured still with nearest filtering.
- Its `glow_proof` flag keeps glows off it.
- `DustPuff` is the puff of dust of a landing.

### Walls, ground and layers

- `WallBlock` with `stone` on is masonry (`stone_wall.gdshader`).
- `drawn` is off for every dungeon wall: there it is only collision, and the dungeon's `InnerWalls` and `FloorEdge` draw.
- `GroundPatch` is grass, `planks`, or `stone` (flagstones with moss, `stone_ground.gdshader`).
- A room may set its own ground tint.
- `WorldLayers` is used by the dungeon rooms and the shop front.

### Glows, shadows and effects

- `GroundShadow.attach(thing, width_m, back_m)` lays a hard-edged drawn shadow under a thing; opt-in, only the dungeon uses it.
- `back_m` moves it behind the foot: a wide round thing floats over a shadow that reaches out in front of it.
- `InteractionStar` is the white star that says "you can use this" (ADR
  `usable-things-carry-one-white-star-that-flashes-now-and-then`).
- Put it under a `PlaceholderBillboard`, or anywhere at the thing's upper right corner, and set `usable`.
- `nudge_px` moves one star. Its look, place and timing are `data/world/interaction_star.tres` (`InteractionStarSettings`).
- Only the dungeon uses it: the bakery and the cafe have no stars, doors included.
- `GlowSprite` is the halo and optional floor pool of a glowing thing.
- Its look is a `GlowLook` in `data/dungeon/scenery/glows/`: stepped pixel strips, flicker or pulse, and no light.
- ADR `glows-are-stepped-additive-sprites-that-skip-shielded-drawings`.
- `PixelStrip` is the platform's effects: a strip of square pixel frames on a sprite or in particles.
- A `PixelStrip` is 32 px per metre and is never scaled or tinted.
- `CastFx3D` (Obi's casts) and the dungeon's `GatherFx` use it.
- ADR `platform-effects-are-hard-stepped-pixel-strips`.

## `core/ui/`

### The pixel-art UI set

- Frames, buttons, slots, bars and small icons are baked into the project theme: plain controls wear them, other looks are theme type
  variations (`PanelSmall`, `ButtonWarning`, `BarHealth`...). How to use and change it: [ui/UI_SET.md](ui/UI_SET.md).
- A fight takes the colours of its familiar from `FamiliarColours` (`data/ui/familiar_colours/<id>.tres`).

### `game_menu/`

- The `GameMenu` autoload is the in-game menu: Esc or the pause button opens it, and it pauses the tree.
- It offers Resume and the live scene's own actions.
- Save game is hidden where the live scene cannot be saved.
- Main menu saves first.
- Debug opens the debug menu as an overlay over the paused scene, and Back returns to the game menu.
- Settings opens the `SettingsPanel` overlay with the Graphics switch "Disable camera movements".
- `open_settings` and `close_settings` drive that overlay, which in game is reached from the game menu only.
- `add_scene_action(label, action, confirm_note)` adds an action; with a note (what is lost) the menu asks first.
  `remove_scene_action(label)` takes it away again.
- `confirm_panel/` is the shared `ConfirmPanel` ("Are you sure?", "Actually...", "Yes"; it keeps the keyboard focus): `ask(note)`, then `confirmed` or
  `declined`. Use it for whatever cannot be undone.
- `pause_button/` is its `PauseButton`: always 80x72 at the same place top right, in every scene. Nothing may stand under it:
  neighbours end at `PauseButton.NEIGHBOUR_RIGHT`. Pressing it again closes the menu.
- ADRs `game-menu-is-a-global-overlay-autoload`, `one-pause-button-at-one-place-top-right`.

### `ArtView` and `CardView`

- `ArtView` is a visual that shows a texture or a placeholder.
- `CardView` wears the face of the card's school, always one shader with the labels on top (ADR `dreams-cards-are-white-spell-pages-and-a-symbol-names-the-kind`).
- **Spell page** (Dreams): `card_page.gdshader`, drawings and colours in a `CardPageLook` (`data/ui/dreams_card_page.tres`),
  chosen by `CardFaceLook.pages`; its labels stand under `Page` in the scene.
- The symbol under the mana gem (`CardKindSymbols`) names the kind; the border's metal and 0 to 3 studs the rarity.
- A card without art shows the placeholder of its kind (`data/ui/dreams_card_placeholders.tres`); the cost is centred in the gem by
  the digits' visible shape.
- The page and its art window never change size. A long name gets smaller letters. A rules text that does not fit gets the
  short wording (`data/ui/dreams_short_wording.tres`, phrase by phrase, `CardShortWording`) at the normal size; a cauldron
  card first gets smaller letters, down to `CardPageLook.smallest_rules` (20). A shortened card's tooltip opens with "Full text".
- **Older face** (Oni, the Spore, a card without a school): `card_face.gdshader`, the points below.
- The face has a metal frame by rarity, a cost gem and panels.
- A card with no art gets procedural night art with an emblem by `CardKindPalette.role_of`.
- Foil depends on rarity: Uncommon on the art, Rare on the frame and body, Legendary on everything.
- The foil drifts at rest and follows the pointer with a glare.
- A hexed card has a hexed frame.
- The body is one colour or two solid halves.
- A spender's Moonlight cost is a moon glyph and a number that open its clause (`assets/art/ui/moon_glyph.png`).
- The tunables are `CardFaceLook` in `data/ui/card_face_look.tres`.
- `tools/cards/card_gallery_probe.gd` (a `tools/web_shots` probe) takes gallery screenshots.
- ADR `card-faces-are-drawn-by-one-shader-with-foil-by-rarity`.

### Small shared views

- `CardKindLine` names a card's kind beside its symbol (tooltip, touch inspector, Grimoire).
- `MoonIcon` is the Moonlight crescent (plain, lit or unlit), shared by the meter and the sequence column.
- `DeckPicker` is the shared deck picker.
- `InventoryView` is the pantry, and the dungeon's `I` screen, which adds "Bones: N" in a run.

### `DayHud`, `CoinIcon`, `guided_tour/`

- `DayHud` shows Day N, Obols, the Go to sleep button, popularity and a +N / -N float.
- `SleepButton` is the Go to sleep moon.
- Its ring is lit by Obi's first sleep line, and later by `SleepIdleRing` when the day is spent and the player idles.
- Hosts call `set_sleep_hint_blocked` while a panel covers the room.
- `CoinIcon` and `CheckMark` show the set's coin, tick and cross at their own size.
- `PixelBatch` draws shapes in hard pixels, colours by palette name (`ui/UI_SET.md`).
- `GuidedTour` is the dimmed spotlight tour with Obi's lines: `play(tour, area_rect, seen_flag)`.
- It runs the recipe tour, the shop front's tours and the Go to sleep tour.

### `ItemIcon`, `BlinkFrames`, `Cauldron`, `ShapeBatch`

- `ItemIcon` shows one `IngredientData`, `RecipeData` or `DrinkData` via `set_item(res, count)`.
- It draws the art or a placeholder colour, with an "xN" badge, in SMALL, MEDIUM or LARGE.
- It has a name tooltip (long press on touch).
- It blinks when the ingredient has an `icon_animation`.
- `jinxed` adds the shared red smoke wisp `assets/art/ui/jinx_wisp.png`, drawn by `tools/art/build_jinx_wisp.gd`.
- `BlinkFrames` is a Node that plays an `IconAnimation` on the `texture` property of its parent or of `target`.
- It works on a `TextureRect`, a `Sprite3D` or an `ArtView`, and each instance rolls its own timing.
- `Cauldron` is the drawn cauldron, shared by the kitchen, Pastry Time, the save icon and the boot screen.
- Its brew is green, with an optional stirring ladle (`drive_ladle(angle)`), a charge ring, a boil and a red jinx mix.
- `magic_mix` is the purple flare of a hex.
- It moves every frame, so it collects its shapes in `ShapeBatch`es, each drawn in one go. Use one for any drawing of many
  moving shapes: every `draw_circle`, `draw_arc` or polygon is a draw call of its own, which is slow in the web build.

### `save_indicator/`, `studio_logo/` and `boot_notice/`

- The `SaveIndicator` autoload shows a stirring cauldron under the pause button, at the right edge, on every visible save, with no text.
- The cauldron is red when the write failed.
- Off screen it is hidden and `stepped`, so it neither animates nor redraws; `_ready` runs it in so it first shows with bubbles.
- `studio_logo/` is the main scene: every launch starts with the logo of the studio, Fika Palace (`logo/fika_palace.png`).
- The camera starts at the foot of the tower, climbs slowly then faster, stops at the tea room and moves in on the name.
- Then the screen fades to black and the boot notice follows. Any input skips to the fade.
- Its timings, the climb `Curve`, the two focus points and the zoom are exports of `studio_logo.tscn`.
- "Disable camera movements" shows the picture still, on the name. Nothing loads behind the logo.
- `boot_notice/` follows the logo: it shows the auto-save notice for about 3 s or until any input.
- The main menu follows the notice.
- Behind the notice `BootWarmUp` does the game's one long loading.
- It loads and keeps every screen, draws the letters, and draws a fight once.
- It also draws a bare copy of each screen (`SceneRouter.instantiate_bare`: no root script, so no side effects).
- A new screen joins its lists.

### `juice/` and `touch/`

- `juice/` holds `GlowFx`, `FireFx`, `FireworksFx`, `ConfettiFx` and `PuffFx` (soft smoke and dust puffs).
- Combat and Pastry Time share those effects.
- `CastFx2D` in `juice/` is the Combat Test's ward and tier effects.
- `touch/` holds `TouchGesture`, `CardInspector`, `TouchTooltip`, `TouchActionButton`, `TouchOnly`, `TouchText` and
  `FullscreenButton`.

## `core/data_types/`

### Looks

- `CardFaceLook` is the older card face's look and says which school wears a `CardPageLook`.
- `CardKindSymbols` holds the symbol of each kind (`data/ui/card_kind_symbols.tres`).
- `WitchLook` is the witch's look.
- `FrameExportSettings` holds the export settings of character frames.
- `IconAnimation` holds blink and glance frames and timings (`data/icons/substance_blink.tres`,
  `IngredientData.icon_animation`).

### Cards

- `CardData` is the card resource.
- `CardKindPalette.role_of(card)` gives a card's kind from what it does: a symbol on a Dreams card, colours
  (`colors_of`) on the older face.
- A link card (kind `LINKER`) is always plain pink.
- Every Moon-phase, Wildcard, dynamic cost or Fits anywhere card is a link card, and a data test checks it.
- A spender is all yellow.
- Other cards are attack red, defense blue and utility purple.
- Utility (`CardEffect.is_utility`) is draw, mana, statuses and the like.
- A card has at most two colour halves: red + blue, red + purple or blue + purple.
- Red + blue wins over utility.
- PRD `new-moonlight-meter` FR-18 / FR-19, ADR `card-colours-show-utility-halves-and-linkers-are-their-own-pink-kind`.
- The kind is not printed on the card face.
- `CardData.cast_kind()` makes a Linker cast by what it does.
- `hexed` / `hexed_of`: a hexed card is its own file in `data/cards/hexed/` (PRD `hexed-cards`).
- `HexSettings` holds the hex prices and `HexedLook` the hexed border colours.
- The card flags are ethereal, `moon_phase` / `moon_phase_cost`, `fits_anywhere`, `dynamic_cost`, token and hidden.
- A hidden card (the prologue cards) is out of the Grimoire, debug lists and rewards.
- `CardData.School` is {NONE, DREAMS, ONI}.

### Familiar rules, intents, camera, combat

- `FamiliarRules` is a familiar's fight rules: meter, sacrifice and healing.
- `DeckData.rules` goes to `CombatRequest.rules`; null means Obi's rules.
- Oni's rules are `data/combat/oni_rules.tres`.
- `IntentIconSet` holds the enemy intent and badge art by kind, including shield, `on_death` and spawn.
- `CameraSettings`, `CardEffect` and `Targeting` are here too.
- `EnemyData` has `shield_charges` and `on_death_effects` / `on_death_text()`.
- `EnemyData.sprite` is the still image.
- `EnemyData.sprite_frames` holds the dungeon animations from `data/enemies/sprites/`.
- `EnemyData.drop_ingredient` and `drop_amount` are what the monster gives when its fight is won (empty = nothing).
- `EnemyData.biomes` says where it lives and how often it is met there; nothing reads it yet.
- `EnemyVariantData` (`data/enemies/variants/`) is a rarer version of a monster: a small file over its `base` with only a
  name, a colour, a size, its strength in percent (health, damage, block) and its own drop. `resolved()` gives the
  `EnemyData` that is fought, always the same object; the base is never changed (ADR
  `a-rarer-monster-is-a-small-file-over-its-base-resolved-into-one-runtime-copy`).
- A new effect that hits or gives block overrides `CardEffect.strengthened`, or variants keep the base's number. An action of
  a monster with variants has no hand-written `description`.
- `EnemyActionData` and `EncounterData` describe enemy actions and encounters.
- `CombatStage` has the camera moments `play_shot` / `clear_shots`, including the VICTORY ease.
- `CombatStage.resolve_badge_anchors` returns raw anchors by default, and slid ones in depth fights.
- `FightCameraSettings` has a Victory group.
- `CombatStage.add_enemy_actor` handles spawned enemies.
- `CombatStage.play_cast` is Obi's body language, with a `landing_delay` for the ward.
- `CombatStage.get_screen_point(slot)` is where a card flight lands.
- `CastSettings` (`data/combat/cast_settings.tres`) tunes Obi's casts: duration, Obi's bob and rise, the ward and the
  tier escalation.
- `CardFlightSettings` (`data/combat/card_flight_settings.tres`) times a first fire against a replay.
- It also sets the arc, sizes, trail, colours, tier scaling and the burst (at most 30 particles).

### Ingredients and recipes

- `IngredientData` has a rarity and a `gather_weight`.
- The ingredient ids stay, and the names are Ghostwheat, Cobweb Sugar, Larva Milk, Deep Cave Bat Wings, Toad Eyes,
  Glowing Mushroom and Cursed Wisps.
- Every recipe takes one ingredient; only the Dream Cake takes two.
- Larva Milk makes the Larva Milk Custard.
- The other classes here are `IngredientAmount`, `RecipeData`, `RecipeBook`, `NewGameConfig`, `CombatRequest` and
  `CombatResult`.

### Day loop, drinks, familiars

- `BakerySettings` holds every cafe, popularity and espresso tunable.
- `ShopCustomer` is one shop log entry.
- `DaySummary`, `BakeryUpgrade`, `UpgradeCatalog` and `GardenConfig` are the other day loop classes.
- `DrinkData` has shots, milk, price and `requires_upgrade`.
- `DrinkMenu` has `find`, `matching(shots, milk)` and `unlocked(owned)`.
- The spell book familiars use `FamiliarData`, `FamiliarRoster`, `StarChartData`, `ConstellationData` and `StarData`.
- `WitchPassives` travels in `CombatRequest.witch_passives`.

### Bake plan and night shift

- `PlanSlot` is one recipe slot, and `ShiftPlan` is the filled recipe slots.
- `ShiftResult` has one baked or jinxed flag per slot.
- `YieldLine` is one per slot, with its flag.
- `CauldronBakeData` is a recipe's Pastry Time bake.
- It holds the Heat and Stir zones, one press or turn, both sinking speeds and the ring's seconds.
- `PastryTimeSettings` and `TourStep(s)` are here too.

### Narrative (`narrative/`)

- `StoryBeat` is one story beat.
- A `BeatCondition` is a `FlagCondition` or a `ContextCondition`.
- A `BeatAction` is a `PlayTimelineAction`, `FadeAction`, `SetFlagAction`, `WaitAction` or `TeleportAction`.
- `TeleportAction` is the blue-light flash home.
- `StoryBeat.stage_prop` is something the host puts in the room for the beat (Obi's freed friend).
