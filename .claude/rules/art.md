# Art direction

What the art of this project looks like: the one place for it. It is loaded in every session, so it holds for every
drawing, whoever asks and whether or not a skill was called. How to make, check and install a drawing is the skill
`spirit-bakery-art`: load it before touching any art. A new art direction changes this file, not the skill.

## The game is 2.5D

A 3D world with 2D pixel sprites standing in it. Positions, camera, depth, physics and the invisible collision walls stay
3D; only the art you see is flat. These rules are about new drawings: they are no reason to strip lights, fog, bloom or 3D
shapes from a scene. The abyss background, the bakery and the cafe keep their look until a task says to convert them.

## Rules for a sprite

1. **Flat.** A drawn sprite or a flat textured piece, never a modelled shape.
2. **Its own colours.** Draw it as it should look on screen, without counting on a light to finish it. The game may still
   fade it, flash it on a hit, grey it out once used or lay fog over it.
3. **Light from the top left**, painted in: lighter shades on upper left faces, darker ones lower right. A drawing is never
   mirrored or turned to stand for another side: the other side is its own drawing, lit from the top left again. The
   witch's left directions are the example: a flipped copy with its light and shadow painted again (ADR
   `the-witch-is-drawn-in-all-eight-directions-and-never-mirrored`). Movement (a hop, a sway, a shake) is fine.
4. **A glow is a drawing:** the bright object, a see-through halo in two or three hard steps, and a pool on the floor where
   it stands on one. Keep glows rare: a decoration glows only when it is a real flame or lamp (lantern, candles, soul flames).
   Any other glow says "you can use this"; the mushrooms are only drawn in bright blue.
5. **Mood comes from the art.** Warm for the bakery; the dungeon by its biome (below). Never tint a character to fit a room.
6. **Hard pixels.** Clear steps of colour: no smooth gradients, no blur, no half-covered edge pixels. Only glows, fog and
   shadows are see-through.
7. **Doors face the camera.** A gate is drawn from the front.
8. **32 pixels per metre, never rescaled.** Draw at the true size. Bosses and minibosses are enlarged in the room
   (`BOSS_SCALE`, `MINIBOSS_SCALE` in `features/dungeon/world/world_enemy.gd`): the one written exception.

## Colours

One palette (owner rule): only the colours of `concept_art/color_palette/spirit-bakery.gpl` (12 ramps of 4).
Read the file each time: its colour names say what each ramp is for, and it changes. Never copy its values here, into a
script or into a note; scripts take colours by name through `tools/art/art_palette.gd`, never from a typed value.
`tools/art/art_report.gd` warns about a drawing outside the palette. Art made before this rule is brought to the palette
when it is next redrawn.

### Muted scenery, vivid accents

ADR `scenery-wears-the-muted-ramps-and-vivid-colours-are-kept-for-what-matters`. This decides what the player looks at:

- **Scenery and backgrounds use only the muted ramps:** Earth (bark, gravestones, soil, old wood), Moss (plants, lichen,
  overgrowth), Dungeon cold (stone, shadow, distance), Bakery warm (the bakery's wood and walls) and Neutral.
- **The vivid ramps are only for** characters, magic, danger, food, light and the UI. A lantern's flame is vivid, its post
  is not.
- Plants use Moss, never the ramp "Green": that one is the brew.
- Older scenery follows when it is next redrawn; the abyss background has its own rule ("Background" below).

### What a colour means

ADR `red-marks-the-parasite-and-danger-green-is-the-brew-purple-and-white-are-the-witch-s`. Red (the palette's
"Parasite red") is the parasite and danger: jinx, Substance, Spore, Poison, a meter's bad range.
Green is every cauldron's brew and a meter's good zone, and not a bad colour. Purple and white are the witch's, her magic
included, and mean friendly and usable ("The star" below). Never blend or overlay red on green (it goes brown): keep hard edges.

**What a card is is never told by colour alone** (ADR `dreams-cards-are-white-spell-pages-and-a-symbol-names-the-kind`), and
neither is anything else in combat: a shape, a number or a word says it too ("Cards" below).

## Cards

- **Dreams cards** are white pages with Obi's four blues, in pixel art: 126x175, shown at 2 screen pixels per pixel. Ribbon at the
  top left with the mana gem and the kind's symbol under it, name in dark blue ink on plain white, art window, blue parchment
  with white text. Nothing is ever drawn behind the name or the rules text. The gem is the same on every card: a dark blue
  orb, brighter towards the bottom, with a thin gold rim, 29x29, a little wider than the ribbon; the digit stands in its exact middle.
- **Ribbon:** in the kind's colour, which repeats the symbol: attack Bakery warm shadow, defense Obi blue shadow, utility Witch
  purple shadow, spender Moonlight yellow dark, linker Link pink shadow; a double kind is split in both. Never Parasite red.
- **Symbols** (19x19, white on the ribbon, cut-outs see-through, told apart by shape): sword attack, shield defense, five-pointed star utility, crescent
  spender, two chain links linker; the double kinds combine two of them. Copy them from `assets/art/ui/card_kinds/`. This
  star is fat and five-pointed and only on cards: it is not "The star" below.
- **Rarity:** metal of the border (bronze, silver, gold, purple) and 0 to 3 studs at the bottom middle, with pixel glints on
  Rare and Legendary. No smooth foil.
- **Art window:** 94x66 on every card, never another size or ratio, with 5 pixels of paper between it and the text parchment.
- **Placeholder art:** one drawing per kind, its symbol large on a plain ground (double kinds: a ground split in two colours). It may use
  any ramp but Parasite red, and goes once a card has its own art.
- Oni cards and the Spore keep their older look until they are restyled.

## UI

ADR `the-ui-is-one-pixel-art-set-baked-into-the-project-theme`; how to use and change it: `core/ui/UI_SET.md`.

- **One pixel-art set** for every frame, button, slot, bar, tab, tooltip and small icon. Bakery brown (the ramp "Bakery warm")
  everywhere, with a dark outline, a light upper left edge and hard pixels. No rounded flat boxes, no soft shadows, no gradients.
- **One scale:** a drawn pixel is 4 screen pixels. Never scale a piece; sizes and gaps are multiples of 4.
- **Fights wear the familiar's colours** (Obi: the blues of his cards) on panels, slots and his own buttons. What belongs to the game
  and not to the familiar stays brown: End Turn, Turn, Speed and the pause button.
- **Health and mana in a fight are two glass balls** (ADR `in-a-fight-health-and-mana-are-two-balls-and-the-piles-are-cards`): red bottom left,
  blue bottom right, the rim in the familiar's colours, the number inside. Block is a small blue shield on the red one. The draw pile is card
  backs in his colours, the discard pile one plain card in the colour of his cards.
- **Buttons:** calm brown; dark red only for what cannot be undone; green for the one thing to do next.
- **Bars:** health red, EXP purple, mana blue, good green, anything else gold. An icon or a number always says which it is.
- **The pause button** is always the same size at the same place top right, with nothing under it.
- **The main menu** is a drawn night street with the lit bakery, in pieces at the same 4 screen pixels (ADR
  `the-main-menu-is-a-drawn-night-street-in-pieces-at-the-pixel-size-of-the-ui`): vivid only where there is light, food, roof and awning.
- **A kind of room** is one small drawing, the same on the map and in a gate: campfire, cauldron, altar, blind spirit, skull (miniboss), skull with red horns (the last room).
- **The level-up's crystal ball** (ADR `the-crystal-ball-is-drawn-by-a-shader-in-whole-pixels-at-every-size`): hard-stepped rim, purple
  mist in hard steps, one hard highlight at the top left, a dark pink cushion (no Parasite red) with a gold cord. It grows by whole drawn pixels and is never stretched.
- Text keeps its smooth font (`TextStyle`); only what is drawn is pixel art.

## Dungeon art

ADR `dungeon-art-on-the-platform-is-flat-unlit-pixel-sprites-in-the-3d-world`; the game stays 2.5D. What
is on the platform (floor, walls, gates, props, gathering spots, characters) is a flat, unlit pixel sprite placed in
the 3D world, never a 2D scene or TileMap. Light is painted in from the top left; no mirroring of a sprite once each
side is drawn; glows are `GlowSprite`s: Moonlight yellow for lanterns, candles, open gates, the campfire and the
pentagram while it says "Go home" (before the boss is summoned and once he is beaten; dark red without a glow in between; the small one at the entrance always), Obi blue for soul flames, green for the cauldron, red for nothing
(ADR `glows-are-stepped-additive-sprites-that-skip-shielded-drawings`; a new character sets `glow_proof`); never tint
a character to fit a room. Every door stands on the far wall and faces the camera (ADR
`dungeon-doors-stand-on-the-far-wall-and-face-the-camera`; `SectionLint`, `RoomPlanCheck` and `RoomLayoutCheck` reject
any other). Exempt: the 3D abyss background, the cliff under the floor, the fogs, the fight mist, the specks and all lights;
their colours are the biome's.

### The three biomes

ADR `the-dungeon-has-three-natural-biomes-by-depth-and-nothing-in-its-structure-looks-built`. Built; how:
ADR `the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs`. The biome goes
strictly by map level: a campfire on level 5 stands in the caves. The prologue room is the forest, darker.

**Nothing in the structure looks built by humans:** floor, walls, columns, edges and gates are natural. What people or
spirits made is only decoration or something you find. No Japanese shrine look (no torii, jizo, fox statue, paper lantern).

| | Sunken forest (rooms 1-3) | Caves (4-5) | Sunlit depths (6-7) |
| --- | --- | --- | --- |
| What it is | a dead forest swallowed up by the earth | made by people going through | enormous and open, sunlit though underground, pale fog all round |
| Floor | earth tiles | dark grey and pale blue tiles | mossy tiles |
| Low walls | roots, stumps, thorns | jagged rocks | mossy boulders, tall grass |
| Giant columns | dead trunks with roots | rock pillars | giant living roots, overgrown rock |
| Gate, closed / open | knotted roots / pulled apart | boulder / rolled aside | curtain of vines / drawn back, daylight behind |
| Floor edge | broken soil, hanging roots | cracked rock | grass hanging over the drop |
| Decorations | soul flames, iron lantern, grave post with a rag, dead trees and rocks, hollow fallen log | bone pile, candle stubs on a ledge, mushrooms, crooked gravestones, small shrine to an unknown god, hanging bones and string, rope and pickaxe, bedroll and pack | offering bowl, toppled mossy idol, overgrown snail shell, broken sundial, white flowers |
| Walk-in finds | ruined church | graveyard, small shrine | giant bird's nest |

A decoration stands only in its biomes (owner's choice, ADR `each-decoration-names-the-biomes-it-may-stand-in`): nothing stands everywhere.
The boss room is a biome of its own with only bone piles, hanging bones and standing growths. The prologue is the forest.

- **The boss room** ends in a long corridor running north into a large round arena, one place decorated by hand; the parasite takes
  over more and more of the corridor on the way. It is the sunlit depths being eaten by the parasite: red growths over the moss, pale fog on
  the lit side and the dark abyss closing in round the boss from the moment he is summoned: he floats up out of a dark circle under the
  pentagram (hard steps of the cold and neutral darks, no red) and stays floating about 3 m up for the whole fight, his shadow on the floor. Beaten, the dark pulls back and the pale fog returns.
- **Walls** are rows of upright flat pieces, uneven in height, never a box with a top and sides. Where a wall runs away from
  the camera they stand one every half metre and overlap. The far floor edge gets a low row. A low wall turns see-through while exploring when it hides the witch, an enemy, a spot or a door.
- **Floor edges:** the left, right and far edges sink into living fog, drifting wisps in several layers that melt away over
  the drop, never a flat sheet or a straight cut: black in the forest and the caves, so a corridor ends in darkness, pale in
  the sunlit depths and the boss room. Here and there a plant, root or stone sticks out of it onto the floor. Only the edge
  nearest the camera is open, with hanging pieces. In the sunlit depths and the boss room that edge is a thick piece of
  ground: grass hanging over a band of soil with a few stones and roots, darker in hard steps downwards, ragged with bare
  roots at the bottom.
- **Light shafts** (sunlit depths, boss room) fall from the top left like all light, also where the concept art shows them
  from the right.
- **Columns are round,** never square: a flat drawing with curved shading (light on the left, dark on the right, no hard
  corner line), a curved foot with roots or rubble round it, and a second drawing just behind it. The game turns them to
  the screen, so they stand straight up in every camera.
- **Gates** open by themselves once their guard is beaten, glow yellow when open, and keep a clear spot at the witch's
  height for the icon of what comes next. Closed or open they are never infected.
- **Lit remains** stand near the exits and show the way: iron lanterns in the forest, candle stubs in the caves. The sunlit
  depths and the boss room have none; their open gates glow all the same.
- **Ground shadows** lie under everything that stands: dark patches with a hard edge.
- **Clusters** (grass, mushrooms) stay below knee height, so they hide no enemy or ingredient.
- **Tall grass** is the one exception, in the sunken forest only (ADR `tall-grass-grows-in-patches-in-the-sunken-forest-and-hides-only-the-witch`):
  a few patches of blades about 70% of the witch's height, with low grass round them. It covers about half of her body while she
  walks through (with so few plants there are gaps), her hat always shows, and it hides nothing else but, now and then, one ingredient that nothing gives away: patches stay clear of enemies' posts, gathering spots, gates,
  the well, features, finds and props, more so on the camera's side. A few broad blades per drawing, and space
  between the plants (about 1.9 in a square metre): each stays readable, packed tighter they look like spines (owner's choice). None in the prologue.
- **Grass stands still** (owner's choice), low and tall, in every biome: it sways and bends only where the witch touches it.
- **Walk-in finds** (graveyard, small shrine, giant nest, the rare ruined church) are one asset of several drawings, each at
  its own depth with a small collision box at its foot, so the witch can walk inside. The ruined church is a broken pointed
  arch, two broken pews and a fallen bell. Obi's first-time lines about finds are placeholders for now.
- **The shopkeeper** (owner's choice): a blind spirit, calm, bare head, blindfold, a torn beige-white cape that hides his
  arms and body. He floats just above a faint shadow; eight chains fan out from behind his shoulders up into the dark, none
  at his wrists or to the floor. The parasite never touches him or his chains.
  He always stands in the middle of a square of four giant columns of the biome.
- **Background** (owner's choice): today's 3D abyss. No painted sky, backdrop, valley or flat silhouettes; the background
  in `sunlit_depths.png` and `boss_room.png` is not a target. Caves keep it, its objects and its dim light. The
  forest shows a little more of it: many red glows in the pit round the platform, past the edge fog, with rocks dark against
  them. Vague shapes, never clear; the platform stays the brightest thing and no red lies over it. The
  sunlit depths wrap it in pale bright fog, so at most a vague shape shows. Flying creatures only there, all of them
  faint like shadows in clouds: small birds far away, and now and then one huge, calm, strange creature (long-tailed crane, whale with a wide winding eel's tail)
  that may glide over the platform and the witch. Flat silhouettes in two tones of a muted ramp, no outline, no beak colour,
  never like a bat; never so dark that an enemy, a spot or the witch is hard to see; no huge one in a fight. The fight mist stays, in the biome's fog colour.
- **Nothing in the screen's corners** (owner's choice): no shapes close to the camera. They read as part of the UI.
- **Fights:** every decoration fades out completely, with its shadow and glow, and comes back afterwards, as do the enemies
  not in the fight (props, clusters, finds, spots, edge plants, standing growths, gate icons, campfire and other
  room features). Floor, edge, background, low walls, columns, gates, pentagram and flat growths stay.
- **Infected pieces:** every piece of `pieces.png` has a clean drawing, `_infected_1` (a few red veins, one small growth)
  and `_infected_2` (red over a good part, thick growths, now and then an eye, "The parasite's eye" below): a red layer
  over the clean drawing, hard edges, same size and footprint. Mixed by seed; the share rises from room to room
  and is halved in the sunken forest and the caves (owner's choice): about 1% of the decorations have an eye in room 1, about 4% in room 5,
  about 10% in room 7, and from there it climbs towards the boss (`data/dungeon/infection.tres`, `infection_multiplier` of the biome).
  The floor keeps its own share.
- **What the witch can use is always free of the parasite** (owner's rule): no red, no eye, in every biome and the boss room.
  That is whatever carries the star ("The star" below) with all its parts, and every gate: cauldron, campfire (burning and spent),
  tea, pastries, altar, well, shopkeeper and chains, gathering spots, pentagram. Tick `usable` on its `SceneryArt` and draw no
  infected versions. Only decorations, walls, columns, edges, plants, walk-in finds and the boss's growths are infected, and no
  growth stands on or in front of something usable.
- **Simple pieces** (owner's choice, `concept_art/dungeon/pieces.png`): one to three plain shapes that overlap cleanly, big flat
  areas, a light left edge, a dark right side, a few detail lines. No bark texture, no tangle of many thin parts. Pieces it
  does not show get the same style, one version for all biomes. The church bell is golden, the grave post's rag dull brown.

### The parasite's eye

One eye, always drawn the same way (ADR `the-parasite-has-one-eye-in-three-sizes-that-blinks-from-the-sides`). The exact
pixels are in `concept_art/parasite_eye/`: `parasite_eye.txt` (with palette names) and one strip per size (open, halfway,
closed). Copy them; never draw it anew, stretch it or turn it.

- **Look:** round and yellow, a dark upright almond pupil at least 3 pixels wide in every size, a dark outline, light from
  the top left.
- **Sizes, outline included:** small 9x9, medium 13x13, large 17x17. There is always parasite red all round it: a growth too
  small for its eye is drawn larger, or gets a smaller eye or none.
- **The red round it differs from piece to piece** (owner's choice), never the same badge: lopsided lumps with the eye off their
  middle, some that drip, some with one root crawling out, some with one or two uneven horns, some creeping flat sideways.
- **Blink:** the lids close from the left and the right, never from the top, and meet in an upright seam. About a quarter
  of a second, every 4 to 9 seconds, each eye at its own moment.
- The open eye is part of the drawing; the game lays the blink over it. After drawing one run
  `tools/art/scenery/write_eyes.gd`, which finds the eyes and notes their places in the `SceneryArt`. The Abyss Devourer's
  giant eye keeps this shape and its sideways blink, in its own colours.

## The star: "you can use this"

ADR `usable-things-carry-one-white-star-that-flashes-now-and-then`. Everything the witch can use **in the dungeon** carries the same small white
star at its upper right, and nothing else does. The bakery and the cafe have no stars, doors included (owner's choice). The exact pixels are in `concept_art/interaction_star/interaction_star.txt` (with palette
names) and one picture each. Never draw it anew, stretch it or turn it.

- **At rest** the small star (9x9 with its rim) always shows, without a glow.
- **Flash:** every 1.6 to 3 seconds, each star at its own moment, the full star (13x13) for about 0.22 s, with a pale purple
  diamond glow in two hard steps.
- **Out** once the thing is used up or cannot be used now, and for the whole of a fight.
- **The pentagram** is pressed, never stepped on: it has the star whenever it is yellow, also when it is the boss's trap.
- **The small pentagram** at the entrance of rooms 2 to 6 takes her home. Always yellow, one drawing of its own (65x65, one ring and the star,
  never the big one scaled). In a fight the drawing stays, without star and glow.
- **Not on** dungeon gates (they glow yellow), decorations, walk-in finds or anything in the bakery and the cafe.

## Sizes and places

Sizes are one frame, in pixels. The report is the truth, not this table:
`$GODOT --headless --path . -s tools/art/art_report.gd` prints every piece's size, the file to save and where it is
set, and whose it is.

| Kind | Size | Where | Goes into the game |
| --- | --- | --- | --- |
| Floor tile, patch, overlay | 32x32; tiles and patches repeat with no seam | `assets/art/dungeon/floor/` | its `SceneryArt` |
| Hanging floor edge, ragged foot of the band | 32 wide, 24-48 high | `assets/art/dungeon/floor/` | its `SceneryArt` |
| Band of thick ground | 32x56, any one goes on into any other sideways | `assets/art/dungeon/floor/` | its `SceneryArt` |
| Low wall piece | 50-54 wide, narrow 28, 22-34 high | `assets/art/dungeon/walls/` | its `SceneryArt` |
| Tall grass, forest only | 16-20 wide, 25-26 high | `assets/art/dungeon/clusters/` | its `SceneryArt` |
| Giant column | foot 48-52 x 24-30, repeating shaft and back 26-28 x 64; wide: foot 68x34, shaft 40x64 | `assets/art/dungeon/walls/` | its `SceneryArt` |
| Gate, closed and open | 72-76 x 64-68, the caves' open one 96x64 | `assets/art/dungeon/gates/` | its `SceneryArt` |
| Cluster, edge plant or stone | 12-20 wide, at most 12 high (edge: 14) | `assets/art/dungeon/{clusters,props}/` | its `SceneryArt` |
| Walk-in find piece | see the report | `assets/art/dungeon/finds/` | its `SceneryArt` |
| Boss growth | flat mass 128x88, long roots up to 160x48 or 64x128 (cut end = `anchor_px`), standing 32-46 x 28-36 | `assets/art/dungeon/{floor,props}/` | its `SceneryArt` |
| Bird | 48x28, 4 frames, one drawing per direction | `assets/art/dungeon/birds/` | its `SceneryArt` |
| Huge flying creature | 288x132, 6 frames, one drawing per direction (a strip stays under 4096 wide) | `assets/art/dungeon/birds/` | its `SceneryArt` |
| Ground shadow | 16x6, 24x8, 32x12, 56x18, 80x24 | `assets/art/dungeon/shadows/` | `core/world/ground_shadow.gd` |
| Glow | see the report; a strip of frames, small to large | `assets/art/dungeon/glow/` | `halo` / `pool` of its `GlowLook` |
| The star | 9x9, 13x13, glow 21x21 | `assets/art/world/` | `data/world/interaction_star.tres` |
| Dungeon prop | see the report | `assets/art/dungeon/props/` | `art` of its `CosmeticProp` |
| Gathering spot, room feature | see the report | `assets/art/dungeon/{spots,features}/` | its scene |
| Walking character | 24x32, feet on the bottom row | `assets/art/characters/<id>/` | `tools/art/character_frames` |
| Enemy | its own, feet on the bottom row, facing left | `assets/art/enemies/<id>/<id>.pxo` | `tools/art/character_frames` |
| Portrait | 64x80 | `assets/art/characters/<id>/portraits/` | the character's `.dch` |
| Card art and placeholders; mana gem; card page, border, studs | 94x66; 29x29; 126x175 | `assets/art/cards/<school>/` | `art` of its card; `data/ui/<school>_card_page.tres` |
| UI piece; fight ball; small UI icon | 5-32 px, nine-patch; 52x52; at most 27x17 | `assets/art/ui/set/`; `assets/art/ui/icons/` | `tools/ui_set/bake.sh` |
| Back of a card, and its smaller drawings for far away | 72x100, shown at 4 pixels per pixel; a strip of 72x100 cells | `assets/art/cards/` | `features/dungeon/ui/card_back.gd` |
| Card kind symbol | 19x19 | `assets/art/ui/card_kinds/` | `data/ui/card_kind_symbols.tres` |
| Main menu street piece | see `PIECES` in its builder | `assets/art/street/` | `features/main_menu/street/menu_street.tscn` |
| Kind of room, on the map and in gates | 24x24 | `assets/art/ui/icons/` | `tools/ui_set/draw_ui_set.gd` |
| Ingredient, pastry, drink, status icon | 128x128 | `assets/art/<kind>/` | the resource's icon |

- A `SceneryArt` takes three files of one size: `texture`, `infected_1`, `infected_2` (how to draw them all by script:
  `tools/art/README.md`). The owner's floor tiles, boss growths, birds and shadows have only the clean one, and so has whatever
  the witch can use.
- An enemy needs the tags `idle`, `attack`, `hit` and `death`; a character `idle` and `walk`. See
  `tools/art/character_frames/README.md`. Its `frames/` folders are generated: never draw there.
- Keep the `.pxo` beside its PNG. PNGs under `assets/` go through Git LFS (`git lfs status` before committing).

## References: look before drawing

Open these pictures, enlarged, before every drawing:

- For the dungeon, `concept_art/dungeon/`: `pieces.png` (the style and size of each piece) and the scene of its biome
  (`sunken_forest.png`, `caves.png`, `sunlit_depths.png`, `boss_room.png`). They are the target, not sprites to cut out. Do better
  than they do: floor edges less even (the caves' stones look laid by hand), birds less like bats, the mossy floor calmer.
  Obi, the blue snake and the boss in them are stand-ins.
- The witch in the game: `assets/art/characters/witch/frames/idle_front.png` (strip of 24x32), portraits in
  `assets/art/characters/witch/portraits/`.
- Obi: `concept_art/characters/obi/obi-A.png`, 64x80. That is portrait size, not his size in the room.
- An enemy: `assets/art/enemies/strange_creature/strange_creature.png`, 40x56.
- The parasite's eye: `concept_art/parasite_eye/`, exact pixels to copy.
- The star on usable things: `concept_art/interaction_star/`, exact pixels to copy.

What they share: a dark one-pixel outline all round, rounded shapes, three or four shades of one ramp per material with a
light edge on the upper left, big plain areas, few details, a readable outline at true size.
