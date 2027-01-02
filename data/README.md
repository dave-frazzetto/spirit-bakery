# Data

Designer content, one `.tres` per card / enemy / action / encounter / recipe / ingredient.
A file and its id are the display name in snake_case (`test_names_match` checks it).
Rules never live here; see [CLAUDE.md](../CLAUDE.md). Story beats have their own guide in [story/README.md](story/README.md),
room sections in [dungeon/sections/README.md](dungeon/sections/README.md).

## Cards

- `cards/*.tres` are the only source of every card.
- Edit them in the Inspector or the Card Lab, or import a CSV.
- No card CSV is kept in the project.
- `CardData.active` / `is_active()`: an inactive card never reaches players.
- "Players" covers rewards, the bone shop, the Grimoire, new decks and a hex.
- Its copies are dropped from saves on load.
- The debug menu and the Combat Test still list it as "(inactive)".
- ADR `cards-have-an-active-switch`.
- `cards/tokens/` holds token cards (Sweet Dream).

## Card pool and decks

### Obi's cards

- Every card of Obi's witch is a Dreams card in `data/cards/`.
- There are 55 active reward and starter cards, the Sweet Dream token and three hidden prologue cards.
- The builds are Moonburst, Glacier (Recoil, damage equal to block) and Tempt (Craving).
- The builds are tagged in `tools/card_lab/design.csv` (PRDs `new-moonlight-meter` and `card-archetypes`).
- Cuddle Up (uncommon, Shield 1) is in the reward pool.
- Spore stays as an enemy-only card of the Abyss Devourer.

### Reward pool

- Every card has an "In reward pool" checkbox (`CardData.in_reward_pool`).
- Its CSV column is `reward`: blank means yes, `no` means out.
- `RewardPool` scans `data/cards` for the cards that are on.
- It skips tokens, hexed cards and Legendary cards.
- Tests inject cards with `RewardPool.cards`.
- ADR `reward-pool-scans-data-cards-with-a-per-card-in-reward-pool-flag`.

### Decks

- The starter deck has 10 cards, all plain: Moonlight Beam x2, Pillow Punch x3, Dreamcatcher x3 and Daydreaming x2.
- The prologue deck has `prologue_supreme_blast` x4 (100 damage).
- It also has `prologue_recharge` x2 (draw 2) and `prologue_mana_shield` x4 (5 block).
- The prologue cards use no Moonlight.
- They are `CardData.hidden`: out of the Grimoire, debug lists and rewards.
- `day6_tempt`, `day6_block` and `day6_attack` are reference decks for the boss's balance (`docs/balance/boss.md`): only the
  simulator and Combat Test's deck list use them.

### Oni

- The Oni familiar's cards are in `data/cards/oni/` (school ONI).
- They are only used in the Combat Test; see [features/combat/README.md](../features/combat/README.md), "Familiar rules".

## `statuses/`

- Each status carries its badge art in `StatusEffect.icon`, with no fallback shape (ADR
  `status-badges-use-the-status-s-own-icon-texture-with-no-placeholder-fallback`).
- `moonlight` is the Moonlight meter's status.
- `recoil` has a max of 6 and lasts until her next turn.
- `tempted` (Tempted): the enemy's next attack hits the witch and a random other enemy, or itself when alone.
- Each of a Tempted attack's two hits is lowered by 50%.
- A Tempted attack's debuffs split at 50%, rounded up, and its block does nothing (ADR
  `tempt-hits-the-witch-and-a-second-target-at-half`).
- `craving` adds to a Tempted enemy's hits on enemies only.
- `sleep` and `rally` are statuses too.
- `frail` (`FrailStatus`) is -10% damage dealt and block gained per stack, until its owner's turn ends (ADR
  `frail-cuts-damage-and-block-together-weak-is-merged-into-it`).
- `poison` is the other status of this list.

## `enemies/`, `enemy_actions/`, `encounters/`

- `enemies/` holds the 13 monsters, the Abyss Devourer and its eye (its `phase_two_partner`) and the prologue's one.
- A new monster is an `EnemyData` file with its actions, and an encounter that holds it. In the Inspector, group "Drop"
  names the ingredient and amount a won fight gives (empty: nothing) and "Where it lives" the biomes and how often.
- A rarer version is an `EnemyVariantData` file in `enemies/variants/`: its base, name, colour, size, strength (health,
  damage and block in percent of the base: 125 for an uncommon drop, 150 for a rare one) and drop. Everything else stays the base's; its base's actions leave
  `description` empty. The Combat Test lists every file of the folder.
- A new ingredient goes into `recipe_book.tres` with its recipe (one unit bakes one pastry), and into the gathering pool
  (`dungeon/ingredient_drop_settings.tres`).
- `enemies/sprites/` holds their `SpriteFrames`, exported by `tools/art/character_frames`.
- The source drawing of each is `assets/art/enemies/<id>/<id>.pxo`.
- Each enemy's `<id>_export.tres` (`FrameExportSettings`) holds its animation speeds and loops.
- `enemy_actions/` holds the enemy actions.
- `encounters/` holds the encounters, ramped per map node.

## `combat/` and `world/`

- `combat/intent_icon_set.tres` (`IntentIconSet`) holds the icon textures and placeholder colours by intent kind.
- `world/witch_look.tres` and `world/sprites/` hold the witch's `SpriteFrames`.
- `tools/art/character_frames` builds them from her eight Pixelorama projects in `assets/art/characters/witch/`.
- The tool only reads those projects.
- `world/fight_camera_settings.tres` (`FightCameraSettings`) tunes the fight home shot, the hop-in and the enemy-turn
  shots (push-in, kick sizes, per-speed scaling).
- `world/camera_settings.tres` (`CameraSettings`) is the 3D camera of the whole game: lens, tilt, distance (the
  dungeon has its own, closer on phones), look-ahead and fight framing.

## `bakery/`, `drinks/`, `familiars/`

- `bakery/` holds `bakery_settings.tres`, `upgrade_catalog.tres` and `garden_config.tres`.
- `bakery/upgrades/` has one `BakeryUpgrade` per file.
- `drinks/` has one `DrinkData` per file, with its icon from `assets/art/drinks/`.
- `drinks/drink_menu.tres` is read through `DayCycle.drink_menu()`.
- `familiars/` has one `FamiliarData` per file and `familiar_roster.tres`.
- `familiars/obi/` holds Obi's star chart, with `constellations/` and `stars/` (one `StarData` per file).

## `dungeon/scenery/`, `night_shift/`, `story/`

- `dungeon/finds/` has one `FindData` per walk-in find (the biomes it stands in, weight, place off its gathering spot) and
  `find_library.tres` (chance, clearances).
- `dungeon/biomes/` has one `DungeonBiome` per depth (`forest`, `caves`, `sunlit`, `boss`; listed in `biome_library.tres`): which look, floor, walls, gates
  and dressing it uses. The other files there belong to them: `*_look.tres`, `pale_edge_fog.tres`,
  `boss_room.tres` (the boss's dark and where his growths stand).
- `dungeon/infection.tres` is how infected the rooms are, from the first map level to the last and on towards the boss;
  `infection_multiplier` on a biome shows only a part of it (0.5 in the forest and the caves).
- `dungeon/abyss_look.tres` is the dark look of the caves; the forest's is `dungeon/biomes/forest_look.tres`.
- `dungeon/scenery/` holds the dungeon's drawings, one `SceneryArt` per piece (clean and infected; `usable` ones, which the witch can use, only clean), and the sets a biome
  names: `floor/tiles_*.tres` (tiles, patches, edge, light shafts), `*/*_walls.tres`, `*/*_clusters.tres`, `forest/forest_tall_grass.tres`, `gates/`, `glows/`.
- `dungeon/props/` has one `CosmeticProp` per decoration (`biomes` = where it may stand, tick at least one; `foot` = the size of its collision box, 0 = walk through) and
  `prop_library.tres` (the list, how far apart two of a kind stand, and what solid props keep clear of).
- `dungeon/scenery/edge_fog_settings.tres` is the black fog of the forest and the caves over the far, left and
  right edges: its reach over floor and pit, layers, wisps, and the plants that stick out of it.
- `night_shift/pastry_time_settings.tres` holds the default bake, drain and jinx grace, feedback and sounds.
- It also holds the song stems and the jingle.
- `night_shift/` also holds tour steps.
- `story/` has one `StoryBeat` per file: which line plays at which trigger.
- An example beat is `obi_moonlight_meter` on `moonlight_revealed`.
- The designer guide is [story/README.md](story/README.md).
