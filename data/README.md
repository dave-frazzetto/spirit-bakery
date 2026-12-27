# Data

Designer content, one `.tres` per card / enemy / action / encounter / recipe / ingredient.
Rules never live here; see [CLAUDE.md](../CLAUDE.md). Story beats have their own guide in [story/README.md](story/README.md),
room sections in [dungeon/sections/README.md](dungeon/sections/README.md).

## Cards

- cards/*.tres are the only source of every card:
  - edit them in the Inspector or the Card Lab, or import a CSV
  - no card CSV is kept in the project
  - `CardData.active` / `is_active()`: an inactive card never reaches players (rewards, bone shop, Grimoire, new
    decks, a hex) and its copies are dropped from saves on load, while the debug menu and the Combat Test list it as
    "(inactive)"
  - ADR `cards-have-an-active-switch`
- `cards/tokens/` holds token cards (Sweet Dream)

## Card pool and decks

- Every card of Obi's witch is a Dreams card in `data/cards/`:
  - 57 reward and starter cards, the Sweet Dream token and the three hidden prologue cards, PRDs `new-moonlight-meter`
    and `card-archetypes`: the builds Moonburst, Glacier (Recoil, damage equal to block) and Tempt (Craving), tagged
    in `tools/card_lab/design.csv`
  - every card has an "In reward pool" checkbox (`CardData.in_reward_pool`, CSV column `reward`, blank = yes, `no` =
    out) and `RewardPool` scans `data/cards` for the ones that are on, skipping tokens, hexed and Legendary cards, ADR
    `reward-pool-scans-data-cards-with-a-per-card-in-reward-pool-flag`
  - tests inject cards with `RewardPool.cards`
  - Cuddle Up (uncommon, Shield 1) is in the pool
  - the starter deck is Moonlight Beam x2, Pillow Punch x3, Dreamcatcher x3, Daydreaming x2 (10 cards), all plain, the
    prologue deck `prologue_supreme_blast` x4 (100 damage) + `prologue_recharge` x2 (draw 2) + `prologue_mana_shield`
    x4 (5 block) (no Moonlight, `CardData.hidden`: out of the Grimoire, debug lists and rewards)
  - Spore stays as an enemy-only card of the Brood Queen
- The Oni familiar's cards are in `data/cards/oni/` (school ONI) and are only used in the Combat Test
- see [features/combat/README.md](../features/combat/README.md), "Familiar rules".

## `statuses/`

- statuses/:
  - each carries its badge art in `StatusEffect.icon`, no fallback shape
  - ADR `status-badges-use-the-status-s-own-icon-texture-with-no-placeholder-fallback`
  - moonlight, recoil (max 6, until her next turn), tempt:
    - Tempted: its next attack hits the witch and a random other enemy, itself when alone, each lowered by 50%, its
      debuffs split at 50% rounded up, its block does nothing
    - ADR `tempt-hits-the-witch-and-a-second-target-at-half`
  - craving (adds to a Tempted enemy's hits on enemies only), sleep, rally
  - frail (`FrailStatus`: -10% damage dealt and block gained per stack, until its turn ends; ADR
    `frail-cuts-damage-and-block-together-weak-is-merged-into-it`) and poison

## `enemies/`, `enemy_actions/`, `encounters/`

- enemies/ (8 archetype enemies + the Brood Queen; sprites/: their SpriteFrames, exported by
  tools/art/character_frames from the hand-drawn `assets/art/enemies/<id>/<id>.pxo`, and each one's `<id>_export.tres`
  (`FrameExportSettings`: animation speeds and loops)), enemy_actions/, encounters/ (ramped per map node)

## `combat/`, `world/`

- combat/intent_icon_set.tres (IntentIconSet: icon textures and placeholder colours by intent kind)
- world/witch_look.tres and world/sprites/ (the witch's SpriteFrames, built by tools/art/character_frames from her
  eight Pixelorama projects in assets/art/characters/witch/, which are only read)
- world/fight_camera_settings.tres (FightCameraSettings: the fight home shot, the hop-in and the enemy-turn shots:
  push-in, kick sizes, per-speed scaling), world/camera_settings.tres (CameraSettings: the 3D camera of the whole
  game, lens, tilt, distance, fight framing)

## `bakery/`, `drinks/`, `familiars/`

- bakery/ (bakery_settings.tres, upgrade_catalog.tres + upgrades/ one BakeryUpgrade per file, garden_config.tres)
- drinks/ (one DrinkData per file, its icon from assets/art/drinks/, + drink_menu.tres, read through
  DayCycle.drink_menu())
- familiars/ (one FamiliarData per file + familiar_roster.tres; obi/: Obi's star chart, constellations/ and stars/ one
  StarData per file)

## `dungeon/scenery/`, `night_shift/`, `story/`

- dungeon/scenery/ (the dungeon's drawings: gates and floor tiles in groups, one `SceneryArt` per piece, and
  edge_fog_settings.tres: the fog over the edge walls)
- night_shift/ (pastry_time_settings.tres: default bake, drain and jinx grace, feedback, sounds, the song stems and
  jingle; tour steps)
- story/ (one StoryBeat per file, e.g. obi_moonlight_meter on `moonlight_revealed`: which line plays at which trigger;
  designer guide data/story/README.md)
