# Dungeon (explorable abyss)

Scene id `dungeon` (`run/dungeon_run.tscn`, class `DungeonRun`). One scene hosts the whole run: it owns the `RunState`,
swaps rooms inside itself and talks to the world only through `RoomWorld`. Decisions: ADRs
`dungeon-rooms-as-3d-scenes-with-billboard-placeholders`, `combat-overlay-through-combatstage-and-scenerouter-instantiate`,
`dungeonrun-host-owns-the-run-state-for-the-whole-run`; scope in PRD `explorable-abyss`. The generic world pieces
(`WorldWitch`, `WorldObi`, `FollowCamera`, `PlaceholderBillboard`, `PlaceholderPainter`, `WallBlock`, `GroundPatch`,
`WorldLayers`) live in `core/world/`, shared with other walkable rooms (ADR `shared-3d-world-pieces-in-core-world`).

## Folders

- Scene ids (`SceneRouter.SCENES`): `dungeon`, `prologue`.
- `run/`: the `DungeonRun` host; it owns `RunState` for the whole run and swaps 3D rooms inside itself.
- `world/`: `RoomWorld`, enemies, gathering spots, doors, pentagram, centrepieces, walk-in finds and the flat scenery
  (`FloorDressing`, `FloorEdge`, `InnerWalls`, `GateView`, `EdgeFog`, `ClusterField`, `BiomeAir`,
  `BossGloom`, `SceneryLook`).
- `logic/` (node-free): `RoomRules`, `GatherSpotState`, `RewardGenerator`, `RunState`, `ShopSession`, `RunSave`.
- `data_types/`: `DungeonBiome` and what it names (`AbyssLook`, `FloorTileSet`, `InnerWallSet`, `GateSet`, `ClusterSet`,
  `EdgeFogSettings`, `BossRoomSettings`), `SceneryArt`, `FindData` and the other settings types.
- `perks/`: campfire, cauldron, altar and shop overlays. `ui/`: HUD, read-only overview map, `LevelReveal` with the reward
  picker and its `RewardCard`s, `BoneBurst`.
- Fights in the world: `FightFader`, `FightOcclusion`, `AbyssBackdrop`, `BadgeSlide` / `BadgeSlider` (sections below).
  `WorldCombatStage` builds actors for enemies spawned mid-fight (`add_enemy_actor`), freed by `RoomWorld.finish_fight`.
  One that appears in front of another (a phase-two partner) stands beside it, nearer the camera, on the side with the
  clearer view. `show_familiar` hides Obi while he is swallowed; every end of the fight brings him back.
- Obi's level is `ObiLevel` (geometric level costs in `DungeonSettings`, reset with the run); the sacrificial well's rules
  are `WellRules`.
- Offers: `RewardGenerator.generate_offer(level, rng, size, forced, pity)`; the pity counters are `RunState.rarity_pity`.
- A scenery drawing is a placeholder while it has no `texture`; 32 px per metre.
- The witch, Obi, camera, walls, ground and billboard placeholders come from `core/world/`.

## Perks: the cauldron merge

- It brews ONE new card: both cards' effects, the summed cost; the two sources stay.
- Only two cards of different single kinds (`CardKindPalette.role_of`, their symbols): never a double kind, a Linker or a
  Legendary (`CardMerger.can_merge_card` / `can_pair` / `has_valid_pair`).
- Colliding deck cards are greyed with "Needs a different kind", refused ones with their reason ("Already a double kind",
  "Linkers cannot be brewed", "Legendary cards cannot be brewed"): `CardView.blocked_reason`, hover or touch long press.
- A deck with no valid pair cannot brew. `merge` itself stays loose so saved recipes rebuild (`CardMerger`,
  `CauldronSession`; ADR `the-cauldron-merges-only-two-cards-of-different-types`).
- The result is Legendary, see [docs/game-loop.md](../../docs/game-loop.md), "Card rarity".

## Rooms

Only two rooms are hand-made, the unique rooms in `data/dungeon/unique_rooms/`: `abyss_edge_room` (the first node) and
`prologue_room`. A unique room is a layout scene a node names in its `MapNodeData.room` (PRD `combat-rooms-with-hidden-features`
describes the rules they and the stitched rooms share). Every other node has a `recipe` and its room is stitched at run
time (next section), the final room too: it is built around the one boss section (below). There is no hand-made fallback
and no room catalog.

As built: each room has its own silhouette (fork, ring, serpentine, hub, bridge, spiral, cross, comb, cavern, bazaar,
terraced hall), one door per link each with exactly one guard (`door_slot`), optional enemies (up to six), one `FeatureSpot` hidden deep (a perk or shop
node; `RoomWorld.load_room` instances the `Centrepiece` of the node's kind there), at times an optional enemy as a
blocker of the feature or the exit, a special `GatheringSpot` near the feature, a bush or barrel near the spawn, and a
well spot (`RoomLayout.well_spot`) in the rooms with a well. The node name of a `WorldEnemy` is its enemy id, so names must be
unique within a room. The node-free checker (doors and guards per link, feature depth, well, unique enemy node names, nothing important in view
at the spawn) is `tests/support/room_layout_check.gd` (run it with
`tests/support/run_layout_check.gd`, or `test_room_layouts` for the whole map); `tools/rooms/shoot_room.tscn` takes the
overview and spawn screenshots.

- Middle nodes are campfire, cauldron, altar, shop or miniboss: there are no plain combat rooms.
- All middle nodes are large combat rooms too (PRD `combat-rooms-with-hidden-features`).
- The promised feature (campfire, cauldron, altar, the shop's chained spirit) stands hidden deep inside, often behind an
  optional enemy that blocks the way; the map's gate icon is the only hint.
- Each room has several fights that grow with depth: the guards of its doors plus up to six optional enemies. The final
  room has optionals too (`RoomRules.has_fights`).
- Each room has a small gathering spot near the feature.
- About half the rooms have a sacrificial well.
- Touch an enemy to fight it as an overlay. Each enemy's intent shows one icon per effect of its next action with the
  final number; the tooltip comes on hover, long press or a tap on the icon.
- A guarded door opens when its guard falls and leads to the next room. `M` shows a read-only overview map, drawn top to bottom.
- A gathering spot's prompt is only the plain "E: gather".
- From the second room to the last one before the boss, a small pentagram where she arrives takes her home with everything (see "The way home").
- After the final room (the pentagram summons the boss, then leads home, see "The boss is summoned"): summary, then the bakery. Ingredients and Substance go
  to `GameState` as they are gathered or won, the deck is unchanged, Substance never spoils (PRD `explorable-abyss`).

## Biomes

ADR `the-dungeon-look-is-one-biome-resource-per-depth-drawn-as-flat-unlit-cut-outs` (how
it is built); the art direction is in `.claude/rules/art.md`.

How a room looks is its **biome** (`DungeonBiome`, `data/dungeon/biomes/{forest,caves,sunlit,boss}.tres`): the abyss look, floor
tiles and edge, edge fog, low walls and columns, gates, clusters, birds, brightness. The list is `data/dungeon/biomes/biome_library.tres` (`RoomWorld.biome_library`; `RoomPlanner` reads the same one); `logic/DungeonBiomes` picks one from the map node when a room loads: by level (forest
1-3, caves 4-5, sunlit 6-7), the final room is the boss room, no node (F6, probes) and the prologue are the forest. A plan knows only
its `kind` (for the decorations), a recipe and a save nothing. The low walls and columns are each biome's own (the boss room takes the sunlit depths').

- **Infected drawings.** A `SceneryArt` holds three textures: clean, `infected_1` (light) and `infected_2` (heavy); a missing one
  shows the clean drawing. `logic/InfectionPick` decides which from the place, the room's seed and the shares there. The
  shares are one function of depth, `InfectionSettings` (`data/dungeon/infection.tres`), times the biome's `infection_multiplier`
  (0.5 in the forest and the caves, 1 elsewhere; eyes follow, the floor's squares do not: `SceneryContext.floor_infection_at`): from the first map level to the last, and in the boss section on from there to the shares beside the boss, over `boss_radius`, reached at `boss_full_radius` (his whole
  arena); the floor's squares climb with it (`floor_beside_boss`), generated rooms beside the corridor do not, and no square under the pentagram shows any (`SceneryContext.PENTAGRAM_FLOOR_CLEAR`). The prologue is level
  1; its boss does not count. Use `SceneryContext.infection_at(point)`, then `SceneryArt.texture_at(infection)`.
- **Never infected:** what the witch can use, and every gate. `SceneryArt.usable` is the one switch: such a drawing always shows clean
  and may hold no infected drawing or eye (`test_parasite_eyes` checks the data, and that spots, centrepieces, well, pentagram and gates
  are all ticked). `BossGloom` leaves out a growth that would stand on or in front of one.
- **Eyes** (`world/ParasiteEyes`, ADR `the-parasite-has-one-eye-in-three-sizes-that-blinks-from-the-sides`): the open eye is in the
  drawing, `SceneryArt.eyes` says where (written by `tools/art/scenery/write_eyes.gd`). Whatever builds a mesh of scenery adds its
  eyes to one mesh of quads, a child of it, so they fade, sink and leave with it. `parasite_eyes.gdshader` blinks them by the
  clock, each at its own moment; an open eye shrinks to nothing and costs no pixels. Times: `data/dungeon/scenery/parasite_eye.tres`.
- **Dressing parts.** Once a room stands, `RoomWorld` hands a `SceneryContext` (biome, seed, floors, walls, doors, spots, enemies,
  spawn, boss) to `BiomeAir`, `ClusterField`, `FloorEdge` and `BossGloom` in `world/`: each has `build(context)`,
  `clear()` and a static `warm_up(holder, at, facing)`. They are children of the world, not of the layout.
- **Clusters** (`ClusterSet`, `logic/ClusterPlan`, `world/ClusterField`): grass, mushrooms, ferns, pebbles and roots at most
  12 px high, in seeded groups (more beside walls and the floor's edge), clear of doors, spawn, spots, enemies, props and
  features; no collision. One MultiMesh per drawing (its three infections side by side on one sheet) and one for the
  shadows (only under drawings at least `MIN_SHADOW_WIDTH` px wide). `cluster_sway.gdshader` sways the tips by whole pixels and bends them away from the witch within `push_radius` of her; everything else stands still, stones always. `ClusterField` tells the shaders where she is only while she moves or a rustle dies away.
  Density and movement: `data/dungeon/scenery/{forest,caves,sunlit,boss}/*_clusters.tres` (the boss room draws the sunlit set, thinner).
  They leave in a fight. A drawing over the height is left out with a warning.
- **Tall grass** (`TallGrassSet`, `logic/TallGrassPlan`, drawn by `ClusterField`; only a biome with `tall_grass`, the sunken
  forest, the edge room too; a room switches it off with `RoomLayout.tall_grass`, as the prologue does, and moves its patches with `tall_grass_seed`, as the edge room does so that an ingredient can lie hidden there): patches of blades (about 1.9 in a square metre) up to `MAX_TALL_HEIGHT` px (about 70% of the witch) with
  low grass round them. Blades in front of the witch cover about half of her body, never the hat, by plain depth, and bend away from her.
  No collision, and enemies see her in it as before. Patches keep `clear` metres (`clear_camera_side` where the blades would
  stand in front) from posts, spots, doors, features, finds and props, on top of a low cluster's distance; roaming enemies and
  Obi may still pass through. `RoomWorld.get_tall_grass()` gives a room's patches (`center`, always free ground; `contains(point)`,
  `bounds()`, `blades`), the same every time the room is built, so not different per run: what hides there is rolled from the run's seed
  (next point).
  Cost: up to 8 patches and about 120 blades in a room, in 4 draw calls (one mesh per drawing, one for the shadows). Tuning:
  `data/dungeon/scenery/forest/forest_tall_grass.tres` (a drawing listed twice comes up twice as often). Look at it:
  `dungeon_scenery_probe.gd "?part=grass&level=1"` (1-3).
- **The hidden ingredient** (`logic/HiddenIngredientPlan`, node-free; `world/HiddenIngredient`): in about half of the rooms with tall grass
  one unit of one ingredient lies in a patch, unseen: no drawing, star or prompt. Walking onto it picks it up
  (`RoomWorld.take_hidden_ingredient()`), with the bush's rustle and leaves, a hard shake of the blades and its icon flying to the
  bag; it is granted and flushed like a press ("Gathering reactions") and gets the Lucky Basket's bonus, but Obi does nothing.
  Whether, where and which come from `gather_seed`; the rarity from the room's depth row. It lies in the inner part of a patch, where
  the witch can go, and off the shortest ways to the doors. It is on top of the room's `gather_total`. Numbers: `grass_share`,
  `grass_inside`, `grass_off_way`, `grass_reach` in `data/dungeon/ingredient_drop_settings.tres`; the reaction: `tall_grass` in
  `gather_fx_settings.tres`. Found, the saved room holds `hidden_taken` (optional: `RunSave._room` reads a save without it as not found).
  The gathering report and the sims do not count it. Look at it: `dungeon_scenery_probe.gd "?part=hidden&level=2"` (1-3).

### Fog and birds

- **Forest and caves** lie over the dark abyss: the caves' look is `data/dungeon/abyss_look.tres`, the forest's (prologue and
  edge room too) `data/dungeon/biomes/forest_look.tres`, where more shows: `round_platform` sets red glows along the floor's own
  edge with rocks dark against them, and spires in its gaps (`logic/AbyssPlan`; group "Round the platform" of `AbyssLook`:
  `glow_every`, `glow_depth`, `glow_off`, `glow_rocks`). They stay below and beside the floor. **Sunlit depths and boss room** are the same 3D
  cave wrapped in pale fog (`data/dungeon/biomes/{sunlit,boss}_look.tres`, `pale_edge_fog.tres`): `cave_haze` 1 draws the rock
  unlit, as vague flat shapes, with a cheaper shader of its own (`cave_rock_flat.gdshader`);
  no eyes, pit glows or motes; the fight mist takes the void's colour as everywhere.
  No painted background. `cliff_fade_depth` above 0 draws their cliffs in the void's colour with that short fade, so
  they are no flat boxes against the fog.
- **Boss room** (`world/boss_gloom.gd`, `data/dungeon/biomes/boss_room.tres`, only the biome with `boss_room`): from the
  start a mass lies round his place with long roots over the floor (`growths_flat`: the mass first, then the roots, each
  with its cut end at `SceneryArt.anchor_px`; cut to the floor, they stay in fights), growths stand round
  him (`growths_standing` at `standing_at`; fight decoration), each root once more farther out under a mass of its own (`outer_distance`) and from the summon on the dark closes in: hard ragged steps over floor, lip,
  gates (`world/gloom.gdshaderinc`) and walls (vertex colours, a step per drawing), and round the platform the dark abyss
  against the pale fog (`boss_void.gdshader` on a sphere, ending `void_beyond` metres north of him, past his floor;
  pale rock before it is not drawn, with a torn border where only sky is behind; rock and edge fog
  too). The fight mist and the depth fog stay pale: darkened they stand as hard boxes. Characters and decoration are
  never darkened. The mass and the roots that would touch the pentagram are left out: he stands on it, so only the outer ring shows. `close_in` brings the dark, beating him pulls it back over `lift_seconds`; a resumed room with him beaten is light at once
  (from the saved defeated list). Look at it: `dungeon_scenery_probe.gd "?part=boss"` and `"?part=biomes&level=7"`.
- **Small birds** (`BiomeAir`, sunlit depths only): `bird_*` fields of the biome. Two in three glide deep below the floor
  round the witch, the third beyond the room's far side. Faint (`bird_alpha`, `bird_fog_tint`) and far away: they go along
  with only part of her walk (`bird_follow`), so they lag behind her less than the platform does. They stay in a fight.
- **Huge creatures** (`BiomeAir`, `huge_*` fields): one at a time, every `huge_every_seconds` of exploring on average (60; from
  40% to 160% of it, `huge_spread`). `logic/FlyoverPlan` keeps the time across rooms and stops it in fights; one under way when
  a fight starts fades out in `huge_fade_seconds`. `huge_over_share` of them glide over the platform, drawn over everything in
  the room at `huge_alpha`; the others fly beside it when an edge is near the witch. A walking witch may outrun one: it
  waits off the screen. Send one by hand: `world.get_air().send_huge(true)`. Cost: one draw call while it flies (about 10
  seconds), up to a third of the screen see-through; its four strips take 3.5 MB of texture memory. No phone was measured.

## Walk-in finds

The rare ruined church (sunken forest), gravestones and a small shrine (caves) and a giant nest (sunlit depths): `world/finds/*.tscn`
(`WalkInFind` with `FindPiece` drawings and small `Solid` boxes; a piece with `casts_shadow` off adds no ground shadow,
so a find of near pieces reads as one object), one `FindData` each in `data/dungeon/finds` (`biomes`,
weight: where a biome's weights add up to less than 1, the rest of its rooms go without, where it stands off the spot) listed in `find_library.tres` (chance, search reach, clearances). `FindPicker`
puts at most one round a gathering spot after `RoomPlanCheck`, keeps it clear of doors, enemies, walls, the well and the
way in and out from behind giant columns, never stands it in a shopkeeper's chamber, and drops it where it does not fit (never the seed). Cosmetic props and clusters
keep clear of it; in a fight it leaves with the decorations and formations ignore its boxes. Walking up to one fires
`find_approached` (Obi's placeholder lines, once per kind and save). Never in the final room. ADR
`walk-in-finds-stand-round-a-gathering-spot-and-are-left-out-where-they-do-not-fit`.

## Drawing the dungeon

ADR `dungeon-scenery-is-flat-pixel-drawings-on-the-3d-ground-with-the-walls-kept-as-invisible-collision`. The ground is
3D, everything on it a flat drawing. Walls (`WallBlock`) are still authored and still stop the witch. A wall at the
floor's edge is not drawn (`drawn = false`): the far, left and right edges sink into **fog** in the void's colour, black in
the forest and the caves (`data/dungeon/scenery/edge_fog_settings.tres`), pale in the sunlit depths and the boss room
(`pale_edge_fog.tres`); on the near side the floor ends at the drop. `logic/EdgeFogPlan` works out, for a grid of points,
how far each is from the nearest fogged border and from the floor; `world/EdgeFog` makes one mesh of the points in reach
and draws it as a few layers above each other (4, in touch mode 2) in two draw calls: the lowest layer, and the upper ones,
which have no mesh over the floor (they would be clear there, and clear fog costs as much as thick fog). The shader turns the
distances into drifting wisps, so the fog has no corners or ends: it thins out over the floor and melts away over the pit and the near
corners. Only the lowest layer lies over the floor, and a gate's opening stays clear.
Where an edge wall runs on into the room, floor on both sides, that stretch is drawn like an inner wall
(`EdgeFogPlan.parts_on_floor`). `at_sides = false` gives a biome its drawn side drops back.

**The floor edge** (`logic/FloorEdgePlan`, `world/FloorEdge`; drawings and spacing in the biome's `FloorTileSet`): below
the near and side borders of the floor hang seeded pieces (front ones side by side, side ones with their inner side held
to the floor and overlapping along z, a corner outside each front corner), one mesh that stays in a fight. Side pieces and
corners are partly tucked under the floor (`edge_side_tuck`) and drawn darker (`edge_side_shade`), so they do not read as
a row of teeth; they stand in uneven bunches. Past the near and side
borders the floor's own drawing runs out in a ragged lip with a dark outline and a lighter rim (`edge_lip_near`,
`edge_lip_side`; `FloorEdgePlan.lip_widths`, `FloorEdge.lay_lip`), only to look at. On the edge
walls' strip, which the witch cannot enter, stand small plants and stones with ground shadows; they are fight
decoration. **A thick platform** (the sunlit depths and the boss room): with `edge_thickness` above 0 the near border shows a
band of ground that many metres deep (`edge_band`: grass on top, soil in hard steps, whole pieces from the run's start so
they join) with `edge_foot` ragged below it instead of `edge_front`; both are in the hanging mesh, so there is no extra
draw call and the boss's dark covers them. Towards a corner in side fog the underside rises (`edge_band_rise`,
`edge_band_end`; `FloorEdgePlan.band_spans`, `band_share`), so the end is lost in the fog. The abyss look's rock teeth
(`underhang_per_metre`) are off there: they would poke through the band. A biome with open sides has no band there.
**With side fog** only the near side has a lip and hanging pieces, its corners under the fog, and a few of the same plants and stones stand along
the left, right and far side at the fog's inner edge, sticking out of it onto the floor (`FloorEdgePlan.through_fog`;
`plant_spacing`, `plant_chance`, `plant_inward` of the fog settings), clear of doors, spots, enemies and props. Nothing hangs in front of a gate in use. A wall
with floor on every side (a pillar, the wall between two joined sections) is drawn as flat pieces, see "Low walls and
giant columns" below. Doors are **gates**
(`world/GateView`): each biome names a `GateSet` (closed, open, glow, `data/dungeon/scenery/gates/`; the boss room takes the
sunlit depths'), never infected. An open drawing whose opening is off its middle is
moved back with `open_shift_px` (the caves' rolled boulder). The next room's icon sits in the opening on a dark plate
(`ExitDoor.icon_height`, up the drawing; `icon_width`), with the room's name under it and no caption beside it (only the overview map says "GO" or "YOU ARE HERE"). Its viewport draws one picture each time `ExitDoor._refresh` runs, never by itself: an icon that moves would need more. On a closed gate it has no plate and is dimmed
(`closed_icon_tint`); in a fight it leaves with the decoration. Every door stands on the far wall and faces the camera, so there is
one view (ADR `dungeon-doors-stand-on-the-far-wall-and-face-the-camera`; the section lint, the plan check and the layout
check reject any other).

**The floor** (`logic/FloorTilePlan`, `world/FloorDressing`, `floor_tiles.gdshader`) is one unlit surface per room, from the
biome's `FloorTileSet` (`data/dungeon/scenery/floor/tiles_{forest,caves,sunlit,boss}.tres`), seeded from the floor's shape:
a room takes one group and `tiles_per_room` of its 1 m tiles; over them lie hard-edged patches of other ground (`patch_a`,
`patch_b`: two darker or lighter earths in the forest, pale blue stone in the caves, light moss and soil in the sunlit depths), small single drawings (`overlays`, never
two side by side) and light shafts slanting from the top left (`shaft_slant` below 0) blended over it all. Of the squares the parasite takes, `infection_share` shows
an infected tile (more of them towards the boss). With nothing drawn the floor is the flagstones.

**Unlit, with a brightness.** Floor, gates and walls show their own colours whatever the light. What dims them is the
biome's `floor_brightness` / `wall_brightness` times the room's (`RoomLayout`, the prologue is darker):
`SceneryContext.floor_brightness()` / `wall_brightness()`, and `SceneryLook.set_brightness(node, value)` for drawn meshes.
`scenery.gdshader` also has `fade` (1 drawn, 0 gone, dithered) for a `FightFader`. Characters are never dimmed; the room's
`light_scale` reaches only what is still lit (the cave rock).

**Ground shadows** (`core/world/GroundShadow`): `GroundShadow.attach(thing, width_m, back_m)` puts the closest of five hard-edged
drawings under anything whose origin is at its foot; it stays on the ground while the thing hops, and hides and fades with
it. The witch, Obi, enemies, gathering spots, props, the centrepiece and the well have one. A wide round thing seen from
above (the well, the giant nest) touches the ground only with its front edge: `SceneryArt.shadow_back_px` moves its shadow
behind that edge, or it seems to float. `attach` also takes a shadow drawing of the thing's own (the floating shopkeeper's, in two steps).

**The star** (`core/world/InteractionStar`, ADR `usable-things-carry-one-white-star-that-flashes-now-and-then`): gathering spots,
centrepieces and the well carry one until they are used up, the pentagram while it is yellow, the small one at the entrance always. Gates have none. A new usable
thing of the dungeon gets one too (the bakery and the cafe have none). It is a child of its thing, so it leaves for a fight with it; the pentagram's is in `fight_decor` itself.

**Low walls and giant columns:** every drawing is a flat cut-out facing the camera
(`world/InnerWalls`), laid out by the node-free `logic/InnerWallPlan`. A wall inside the room is a row of pieces along x
(seeded variants, overlapping) and one narrow piece per 0.5 m along z; two walls back to back are one row; walls on the
**far edge** of the floor get a row too (side and near edges stay open), with gaps at gates. A block 1.5 m or more wide
and deep is a giant column: foot, shafts stacked on it to past the view, a second trunk behind, one infection for
the whole column, and a round collision inside the block's square (the 2 m blocks take the wide drawings). The four round the shopkeeper
are never the short ones of `short_share`. A column is a
screen-facing cut-out about its foot (the material's billboard), so it stands straight up in every camera and lies wholly at
its foot's depth; what it hides is tested in the screen's axes (`SeeThroughRule`). In a fight a column that hides a
fighter leaves completely, in every formation; in a depth fight also one that stands between the camera and them
(`column_fight_margin`). The second
trunk is its own mesh and is hidden while the column is see-through (two drawings through each other read as a lattice).
A set's `jitter_side`,
`jitter_depth`, `sink_px`, `low_wall_brightness` and `shade_jitter` keep a row of low walls uneven. Stretches of
wall (about 2 m) and whole columns turn see-through while they hide the witch, a fighter, or a near enemy, gathering spot,
feature or door (`logic/SeeThroughRule`, `world/PillarSight`, `data/dungeon/see_through_settings.tres`); the look is skipped while the camera and all of them stand still. A gathering spot
standing in front of the witch fades to `spot_alpha` while it covers her (`spot_reach`). Each biome names
its drawings and placement numbers in an `InnerWallSet` (`data/dungeon/scenery/*/*_walls.tres`).
`tools/rooms/inner_walls_probe.gd` photographs them (`?part=rooms`, `walls`, `sight`, `fights`, `one`, `short`, `other`).

The twelve stone and earth floor tiles are the owner's. Whose each drawing is comes from `tools/art/claude_art.txt`, and how to swap
one is in [tools/art/README.md](../../tools/art/README.md). Every drawing uses only the palette
`concept_art/color_palette/spirit-bakery.gpl` (the report warns otherwise).

To replace a drawing:

1. List what is left, with each drawing's size, file and property:
   `$GODOT --headless --path . -s tools/art/art_report.gd -- --missing`
2. Draw at 32 pixels per metre and save the PNG over the listed file (a `missing` one: at the listed path,
   under `assets/art/dungeon/`).
3. Only for a `missing` one: set it as `texture` on the listed resource in the Inspector. No code.

A drawing keeps its own pixel size (it is never scaled, floor tiles excepted). Art on the platform is a flat, unlit pixel sprite in the 3D
world: light painted from the top left, no mirroring once each side is drawn, glows are sprites, characters never tinted
to fit a room (ADR `dungeon-art-on-the-platform-is-flat-unlit-pixel-sprites-in-the-3d-world`, which also lists what is exempt). `tools/rooms/dungeon_scenery_probe.gd`
photographs it all (tools/web_shots, `?part=biomes&level=` 1, 2, 4, 6 or 7, `boss`, `room`, `edge`, `gates`, `gatefights`,
`floors`, `one`, `misc`).

**Glows** (ADR `glows-are-stepped-additive-sprites-that-skip-shielded-drawings`): a `GlowSprite` (`core/world`) with a `GlowLook` of
`data/dungeon/scenery/glows/`: a halo, and a pool on the floor when `show_pool` is on. A prop takes its own from `CosmeticProp.glow` (only a real flame or lamp has one: iron lantern, candle stubs, soul flames), the gates from their `GateSet`, the campfire, the cauldron and
the pentagram from their scripts; the edge room's lamps carry theirs in the scene. Sprites with `glow_proof` (characters,
lamps, centrepieces) are never tinted. The strips are drawn by `tools/art/build_glows.gd`. Screenshots: `tools/rooms/glow_probe.gd`
(`?part=edge`, `rooms`, `final`, `prologue`, `home`).

## The dungeon map

The map is generated, not authored (PRD `generated-dungeon-map`, ADR `dungeon-maps-are-generated-from-the-run-seed`): `DungeonRun` picks a seed when a run starts, `MapBuilder.build(settings, seed)` returns the `DungeonMapData` (a layered graph: the hand-made edge, 1 to 3 nodes per middle level, the stitched final room; every route the same length; 1 or 2 doors per room; a campfire before the final room, at most one shop and none on level 2 (`shop_from_level`, ADR `shops-never-stand-on-the-first-middle-level-of-the-map`), no perk twice in a row, siblings of a level differ), and `RunState.start` takes the same seed. Every number and rule is in `data/dungeon/map_generation_settings.tres` (`MapGenerationSettings`: rows by level in `MapStage`, weights, rules, the edge and final templates). `tools/rooms/map_report.gd -- [maps]` prints what it produces, `tools/rooms/shoot_map.tscn` photographs maps with the overview. The prologue is a one-node map built by `PrologueSettings.build_map()`. The payload key `DungeonRun.KEY_MAP_SEED` (debug, tests) generates the map from a given seed; the debug menu's Dungeon tab shows the seed.

**The abyss look** (ADR `the-abyss-look-is-one-resource-roomworld-applies-to-every-room-at-load`): `data/dungeon/abyss_look.tres` (`AbyssLook`) is every number of how the abyss looks in the caves; the forest, the sunlit depths and the boss room have their own (`data/dungeon/biomes/*_look.tres`). `RoomWorld` applies the biome's on every room load: world light, depth fog, glow, moonlight and one vignette; floor-level ground patches turn to flagstones, seen only where a biome has no floor drawings, walls are not drawn (see "Drawing the dungeon"), and `world/CaveBackdrop` builds the cavern round the floor (cliffs, spires kept low on the camera side, far walls, pit glows, blinking eyes, motes; one rock mesh, one MultiMesh for all glows). Cosmetic props carry a placeholder `color`, an optional `glow` and an optional light for the cave rock (`light_energy` > 0), capped per room by `max_prop_lights`. `tools/rooms/abyss_look_probe.gd` photographs the edge room, a stitched room and a fight (tools/web_shots).

**The overview map** (`ui/DungeonOverview`, ADR `the-dungeon-map-runs-top-to-bottom-and-scrolls`) runs top to bottom, one row per level (`DungeonMapData.position_of`), two to three levels on the screen. The host calls `open(run)` once it is visible (the current room near the top); `show_run(run)` only refreshes and keeps the player's scrolling. The wheel or a trackpad scrolls; in touch mode a drag scrolls, a tap or the Close button sends `close_requested`. Icon size, bands and the height the rows are laid out for are exports on its scene. `tools/rooms/map_overview_probe.gd` photographs it (tools/web_shots).
A room is a `MapNodeView`, the same one as on a gate: a slot of the UI set with the small drawing of its kind (`data/ui/ui_set/icons/room_*.tres`),
its name, and a golden ring where the witch is or may go. The ways are rows of square steps (`ui/map_lines.gd`): grey, golden when open, brown once walked.
The perk screens show the same drawings as the room itself, four times enlarged; Obi at the campfire is still a labelled box.

**Map travel.** Walking through a door plays `ui/MapTravel` (state `TRAVEL`): the overview map covers the room, the witch's token hops down the line from the room she left to the next one, the view scrolling along with it, and the new room fades in. The run enters the node and the room loads only once the map covers the screen, so a save mid-trip sees a whole room. Any key, click or tap hurries it; timings are exports on `map_travel.tscn`. Instant runs (tests) and the prologue skip it. `tools/rooms/map_travel_probe.gd` photographs it (tools/web_shots).

## Stitched rooms

A node with `MapNodeData.recipe` (set by `MapGenerator` from the map settings: every node but the edge)
plays a room assembled at run time (it sets no `room`); PRD `stitched-room-interiors`, ADR
`room-interiors-are-stitched-from-socketed-sections-by-a-seeded-recipe`, section authoring guide `data/dungeon/sections/README.md`; the generator's numbers (fights, gathering spots, wells, shape, checks) are the one table `data/dungeon/generation_settings.tres` by room kind and map level, see "Tuning the generator" there.
`DungeonRun._load_node` asks `RoomBuilder.build(node, doors, run.rng.seed)`: the room seed is `RoomSeed.for_node(run seed, node id,
attempt)`, so a run keeps one layout per node (Continue rebuilds it) and a new run gets a new one. `RoomGenerator` (node-free) walks
the `RoomRecipe`: the entry section, then legs (connectors, then a door bay, the feature chamber or a chamber) joined at sockets, then
the door slots, which optional enemies stay (gates with a blocker first), encounters from the `EncounterRamp`, the gathering spots kept
and the well; `RoomPlanCheck` must pass (reachability on a `WalkGrid`, feature depth and branch, fights, nothing in the first view, open
floor around enemies); `RoomAssembler` builds the `RoomLayout`, which `RoomWorld.load_layout` takes. If every one of the recipe's `max_attempts`
(400) seeds fails (practically never) there is no room to play: the host logs an error and ends the run. `RoomPlanner` (node-free)
finds the plan, `RoomBuilder` assembles it, and the route sim reads the same plans. A saved run stores `library` (the sections' version): a changed library
drops the run. Debug: the debug menu's Dungeon tab (room seed, rebuild), its bottom bar button "Skip to first generated room" (a fresh game with the intro seen, then the dungeon payload key `SceneRouter.KEY_SKIP_TO_GENERATED` starts the run past `n0_edge` in the first stitched room), the Dungeon tab's "New run at" buttons (the same with `SceneRouter.KEY_SKIP_TO_LEVEL`: a room of level 2 forest, 4 caves, 6 sunlit depths or 7 boss), `tools/rooms/shoot_room.tscn -- stitch <out_dir> <node> [seed]` (also writes `_propN.png` close-ups of the first cosmetic props).
The final room (`n6_final`, `is_final`): the same pipeline with one more leg kind. `RoomGenerator.generate(..., final)` offers the
boss section (`data/dungeon/sections/boss_sanctum.tscn`, role `boss` only: the final boss (the Abyss Devourer, `abyss_devourer`, same colour and actor size as the prologue's) as a `WorldEnemy` BOSS carrying its own
encounter, the `Pentagram`) to the final node and to no other room; the way to it is a leg of connectors with a hub on it,
at least `GenerationSettings.boss_min_depth` sections deep and hidden from the first view, and the rows of `final_scenario` rule
the fights (the boss is one, the rest optional enemies), spots, the well (certain: 1.0) and the shape. `RoomPlanCheck` reports a boss
section in any other room, a final room without exactly one, a boss or pentagram that is unreachable or in view, and
`SectionLint` keeps the role exclusive (ADR `the-final-room-is-stitched-around-one-boss-section-only-the-final-node-may-hold`).
`RoomPlan.boss_encounter` is what the route sim fights as guard 0. The final node is a SHOP node too: the final room always
has a last shop (one of the shopkeeper's chambers) and a well besides the boss section (`test_every_final_room_has_a_shop_a_well_and_a_boss`).
The boss section is made by hand: a 60 m corridor running north into a round arena 28 m across (how to edit it:
`data/dungeon/sections/README.md`). It is built first and keeps `SectionData.margin` metres to other rooms. **Round floor:** plan, fights and
lint read the 1 m rows and wall blocks of `RoundArena` (`logic/RoundFloor` works them out); the drawn ground, lip, band, edge plants, fog
and far wall row follow the circle (`SceneryContext.rounds`; `FloorEdgePlan.without_rows` drops the rows' own borders), and a smooth
`RoundWall` lets the witch slide along it. `CameraPullBack` moves the exploring camera back in the arena, by where she stands.
`BossPlaces` marks the corridor's ends and the arena; `RoomWorld.get_boss_progress()` is how far along she is, 0 (also in the rooms before and beside it) to 1 (its end and the arena; `logic/BossApproach`).
Hand-placed decorations are `SceneryPiece`s (`scenery_piece.tscn`: a prop or a drawing, seen in the editor; `parasite` names its infected version, or leaves it to the place). In a section `SectionLint` checks that the solid ones leave the ways, the boss and the pentagram free.
Cosmetic props: sections hold `CosmeticSlot` markers; `CosmeticPicker` (node-free, from the room seed, after the plan passed `RoomPlanCheck`) fills them with `CosmeticProp`s of `data/dungeon/props/` (`RoomRecipe.props`, `RoomPlan.cosmetics`); `RoomAssembler._cosmetics` stands each as a billboard; never saved (ADR `cosmetic-props-dress-stitched-rooms-from-seeded-slots-after-the-plan-check`).
Solid props (ADR `heavy-decorations-are-solid-at-the-foot-and-left-out-where-they-are-in-the-way`): `CosmeticProp.foot` is the size of the box at the foot that stops the witch and the enemies (0 = walk through: mushrooms, soul flames, hanging bones), `foot_offset` moves it under a post that is not in the middle, `blocks_sight` makes it tall enough to hide her from enemies. `SolidPropCheck` (node-free, after the picks) leaves out a solid prop that stands too near a gate, enemy, spot, well, centrepiece, pentagram, spawn or find (`clear_*` in `prop_library.tres`) or closes a way on the `WalkGrid`, never the seed; one a little too near is moved aside first. The box is a `SolidFoot` under the billboard; a hand-placed decoration gets one by hand, with its `prop` or its own `foot`. Fights ignore the boxes, and `FootPush` moves the witch and Obi out of one afterwards.
A prop's drawing is its `CosmeticProp.art` (a `SceneryArt`, clean and infected, drawn at its own size; no art = the named box), the biomes it stands in are ticked in `biomes` (`DungeonBiome.Kind`; ADR `each-decoration-names-the-biomes-it-may-stand-in`; at least one, the boss room is one of its own, `RoomPlan.biome` is what the pickers compare). Two of the same prop never stand within `repeat_distance` of `prop_library.tres`: the slot takes another kind or stays empty. The slot nearest each used exit takes a `lights_exits` prop (iron lantern in the forest, candle stubs in the caves, none elsewhere) when one fits, whatever its fill chance; `light_offset` moves the glow onto a lamp that hangs beside its pole.

**Drawings of things** (spots, well, the centrepieces' parts, pentagram, props, the hand-placed rocks and trees): `SceneryLook.show_on(billboard, art)` puts a `SceneryArt` on a billboard at 32 px per metre; once the room stands, `SceneryLook.dress` gives each its infection (none for a `usable` one) and the room's `wall_brightness` (props are built before the `SceneryContext` exists). A spot takes `bush_art` / `tree_art` / `barrel_art` by its kind (`block_size` stays its collision), a `Centrepiece` and the `SacrificialWell` export theirs, the `Pentagram` swaps `dormant_art` / `active_art` (white tint). A hand-placed billboard sets `texture` (for the editor) and `metadata/scenery_art`. A spent campfire shows `campfire_spent_art`; the shopkeeper (`spirit_art`) floats `SPIRIT_HEIGHT` over his own shadow, and his fan of chains (`spirit_chains_art`) is a second billboard behind him, placed along the lean and darker towards the top.
Tests: `test_room_generator`, `test_room_plan_check`, `test_walk_grid`, `test_section_lint`, `test_section_library`,
`test_encounter_ramp`, `test_stitched_run_save`, and `test_stitched_rooms` (real data through `RoomLayoutCheck.check_stitched`);
the older flow tests walk stitched rooms too (`DungeonTestSupport.load_map()` keeps the recipes).

### The way home

ADR `a-small-pentagram-at-the-entrance-of-rooms-2-to-6-takes-the-witch-home`. `RoomWorld` lays `world/way_home.tscn` (a small `Pentagram` with its
own drawing and glow) where she arrives, in every room from `DungeonSettings.way_home_from_level` on but the final one. It is in no
layout and no save. "E: go home" opens the question (`DungeonRun`, state `ASK_HOME`, a `ConfirmPanel`, text `way_home_note`); yes ends the
run with everything kept (`run.won` false, no story trigger), the summary, then the bakery; no, Esc or the pause menu go back.

- **Rules:** `logic/way_home.gd` (`WayHome`), node-free: which rooms, when a press counts (no fight, no grace, the key let go since
  she could last act), and the free ground it needs (`problems`), which `SectionLint`, `RoomPlanCheck` and `RoomLayoutCheck` all use.
- **In a fight** the drawing stays like the floor; star and glow are in `fight_decor`. It is no obstacle for the formation.
- **Scenery:** `SceneryContext.way_home_at` keeps clusters, tall grass and infected floor squares off it.
- **Tests:** `test_way_home` in `unit` and `integration`.

### The boss is summoned

ADR `the-boss-is-summoned-by-pressing-the-pentagram`. The arena is silent and empty, the pentagram is yellow with its star and says
"E: go home". It is pressed, never stepped on (`Pentagram.is_in_reach`). The first press is a trap (`DungeonRun._summon_boss`,
state `SUMMON`, input locked, about 6 s): it turns red, the witch and Obi hop back to their fight places and the camera
takes in the whole scene below the HUD, `SummonCircle` opens under it, the boss floats up out of the floor (`WorldEnemy.rise`; the ground hides what is still below, so it works for any
drawing) until he floats about 3 m above it, `BossGloom.close_in` brings the dark, then he screams, the view shakes (camera only), his music starts and the fight opens like any other.
He fights where he rose (`FightPlanRequest.enemy_stays_at`: the formation never widens in depth round him) and floats the whole time with a slow bob
(`WorldEnemy.set_floating`, set as the room loads, so a resumed fight has it too): his actor is up there, so badges, aim, hits and camera follow; shadow, body and spawned allies stay on
the floor. He dives at the witch when he attacks and falls as he fades. Beaten, the pentagram is yellow again and the same press goes home.

- **Rule:** `RoomRules.hide_boss` / `is_boss_waiting` / `summon_boss`, node-free. A waiting boss is alive and not beaten; he cannot be touched.
- **Numbers and drawing:** `data/dungeon/boss_summon.tres` (`BossSummonSettings`: every time, `float_height` and the bob, the shake's size, the scream and its volume, the circle's frames).
- **Scream:** `assets/audio/sfx/boss_scream.wav`, a placeholder from `tools/sfx/generate_boss_sfx.py`, on the SFX bus.
- **Saves:** nothing about the summon is saved. Quit before or during it: back at the entrance, not summoned. Quit in the fight: the
  fight goes on at once, him up there, in his dark, the witch before him (`begin_fight_now` brings her from the entrance).
- Pictures: `dungeon_scenery_probe.gd "?part=summon"`, and `"?part=summonbutton&touch=1"` for the touch button.

## The edge of the abyss (start node)

The map opens with `n0_edge`, the one START node (every middle node is a perk or a miniboss; the `edge` template of `map_generation_settings.tres`) whose `room` is `abyss_edge_room`: a long corridor over the void with the witch at one end and, out of her first view, the
two abyss entrances side by side (doors 0 and 1, to the two level 2 rooms: `edge_doors = 2` in the map settings, ADR `the-abyss-edge-has-two-doors-behind-its-one-guard`) both guarded by the one Strange Creature (`WorldEnemy.also_blocks`: one fight opens both; `data/encounters/abyss_edge.tres`). Before
it, the room always holds enough ingredients for one batch of the cheapest recipe in the spell book (the fewest ingredients
among the recipes that fit the night): `RecipeSupplySpots` (`world/`, rules in the node-free `logic/recipe_supply.gd`) reads
the live recipe book each time the room loads and splits that recipe over gathering spots at its `Marker3D`
children (one spot per ingredient kind, rounded up to a multiple of 3; three presses each, as every spot), except its Substance (fights only): the guard's win drops at least what that recipe needs
(`RoomWorld.get_supply_substance`, `DungeonRun.substance_for`), so a won first room always bakes a first Plain Bun (a lost guard fight or an abandoned run brings no Substance home: nothing to bake that day). ADR `edge-room-gathering-spots-are-generated-from-the-live-recipe-book`. Change the recipes and the spots follow; move, add or delete markers to change where they stand. The fight is mandatory because the guard holds both doors. Obi's intro to it is the story beat
`data/story/obi_strange_creature.tres` (trigger `fight_starting`, condition `encounter == abyss_edge`, once per game
through the story flag `obi_strange_creature_seen`). Every dungeon fight hands the combat overlay its story context
(`CombatScene.KEY_STORY_CONTEXT`), so combat announces `sequence_linked`: the first time the witch links two cards the
beat `obi_first_sequence` plays (story flag `first_sequence_seen`, not in the prologue). That tip is the first
combat onboarding; the Moonlight meter's reveal and the first locked Moonlight come next (see "Bones and the shop").

Winning that fight the first time frees Obi's friend: the beat `data/story/obi_friend_freed.tres` (trigger `fight_won`)
names a `StoryBeat.stage_prop`, and the host stages it where the guard stood (`world/freed_friend.tscn`, through
`RoomWorld.stage_friend`): the friend hops in, the lines play, then they wave and hop away while the bones fly.

## Story triggers

`DungeonRun` never names a timeline: it announces moments to the `StoryDirector` autoload with `story_context()`
(`run_mode`, `node_id`, `touch`, and `encounter` for fights) and waits in the `DIALOGUE` state while the beats play:
`room_entered` (after loading a room; in the prologue after the fall-in), `fight_starting` (after the camera frames a
fight, before the banner), `fight_lost` (before the run ends; the default beat in slot `defeat_line` is `obi_defeat`) and
`fight_won` (before bones and the level-up offers). The campfire announces `campfire_rested`, the shop `shop_opened` (the
greeting beat is once per run; every later talk plays only "…"). Beats live in `data/story` (designer guide `data/story/README.md`, ADR
`story-beats-selected-from-data-by-a-story-director`).

## Prologue

Scene id `prologue` (`run/prologue_run.tscn`): an inherited `dungeon_run.tscn` whose `prologue` field holds
`data/dungeon/prologue.tres` (`PrologueSettings`: map, deck, start health, fall, ambush, flashback text and fade,
next scene: structure only). New Game routes there, every time. The witch and Obi fall into the abyss edge room and talk as "...". The hidden
Abyss Devourer only attacks, harder every turn, and kills her around turn 3 or 4; it ambushes her near the door. The map is one final stop with no links (`PrologueSettings.build_map()`, built in code from `room`),
played in its own room `data/dungeon/unique_rooms/prologue_room.tscn`: a dark copy of the abyss edge (`light_scale` 0.35) whose
door is a dead end (`ExitDoor.dead_end`: looks closed, never opens, leads nowhere, keeps its guard) and whose guard is
`data/encounters/abyss_devourer_prologue.tres` (the Abyss Devourer alone: 5000 HP, used only here, four attacks that grow until the last one kills through any block). It is not connected to the dungeon map. The deck is `data/decks/intro.tres` (its own hidden cost-1 cards `data/cards/prologue_*.tres`, never in the reward pool: no sequence can
form). Its lines are story beats with the condition `run_mode == prologue` (`data/story/prologue_*.tres`); the host
only fires the same triggers as a run. Flow: `RoomWorld.play_fall_in` -> `room_entered` (beat `prologue_arrival`) ->
exploring; the guard is set as an ambush (`RoomWorld.set_ambush`) and appears when the witch comes within
`ambush_radius`; once the camera frames the fight `fight_starting` plays beat `prologue_ambush` (the monster "???" roars,
the witch answers) before the banner (the prologue's encounter has no intro beat, and `obi_first_sequence` excludes the
prologue). Music (`PrologueSettings.combat_music`, node `FightMusic`) loops from the ambush and fades out on the combat scene's
`witch_fell` (the killing hit lands), else when the fight ends or is skipped. Lost -> `fight_lost` picks the more specific `prologue_defeat` beat over the default `obi_defeat` in slot
`defeat_line`: the StoryDirector's fade to black (canvas layer 15, under the dialogue at 20) then the witch's line over the
black. Then (won or lost, or the Skip button at any time, which calls `StoryDirector.cancel()`) the flashback on canvas
layer 50: already black after a defeat (`StoryDirector.is_faded_to_black()`), so only its text fades in; then
`SceneRouter.goto(next_scene_id)` (the intro), which clears the director's fade. No run events, rewards, bones or
substance; the HUD is walk-only (`DungeonHud.set_walk_only`). ADR `prologue-is-a-mode-of-dungeonrun`, PRD `prologue`.

## RoomWorld API (`world/room_world.gd`)

Signals: `encounter_triggered(enemy)`, `door_entered(slot)`, `pentagram_used`, `way_home_used`, `centrepiece_used(kind)`,
`gathered(bundle, source, animated)` (a `GatheringSpot` or the `HiddenIngredient`). Calls: `load_room(layout, node, next_nodes, settings)`, `set_exploring(bool)`, `play_fall_in(height, seconds)`, `set_ambush(enemy, radius, pop_seconds)`, `frame_fight`,
`release_camera`, `make_combat_stage(enemy)`, `finish_fight(enemy, won)`, `plan_fight(enemy)`, `end_fight_staging(reset_camera)`. Test calls: `get_fight_variant`, `get_fight_plan`, `is_party_turned`, `get_witch`, `get_enemies`,
`get_gathering_spots`, `get_hidden_ingredient`, `take_hidden_ingredient`, `get_doors`, `trigger_encounter`, `harvest`, `enter_door`, `use_centrepiece`, `use_pentagram`, `use_way_home`, `get_way_home`, `begin_summon`, `play_summon`, `shake_for_summon`, `is_boss_waiting`,
`teleport_witch`, `get_rules`, `flush_gathering`, `pending_gathers`, `gather_screen_point(source)`. Rules are node-free:
`logic/room_rules.gd`, `logic/gather_spot_state.gd`, `logic/hidden_ingredient_plan.gd`, `logic/gather_grants.gd`.

## First-time ingredient reveal

`GameState.add_ingredient(s)` emits `EventBus.ingredient_discovered(id)` the first time an ingredient enters the
pantry in a save (PRD `ingredient-discovery`). `DungeonRun` queues it (not in instant mode, not in the prologue) and,
in `_process`, plays the queue once the state is `EXPLORING`, the deck overlay is closed and `GatherFlight` has
landed every icon: state `DISCOVERY` (the room is paused), `ui/IngredientReveal.play(ingredient)` one at a time
("New ingredient discovered", a black silhouette, then lit with a ring and sparkles, and its name; a press or a key ends the hold), then `EXPLORING`. Every timing and colour is
an export of `ingredient_reveal.tscn`. The reveals still owed (the one on screen, then the queue) are saved in the
RunSave as `pending_discoveries` and queued again on Continue. A discovery in a fight that ends the run keeps the
ingredient but skips the reveal.

## Gathering reactions

ADR `gather-reactions-per-spot-kind-grant-when-the-animation-ends-flush-on-every-exit`. A spot's kind comes from its
`decoration` (`GatherFxSettings.kind_of`: tree, barrel hoops = barrel, anything else = bush). With
`RoomWorld.animate_gathering` on (real play: `DungeonRun` sets it, off in instant mode, the prologue and headless) a press
uses one of the spot's presses at once and takes one ingredient, then plays the kind's reaction: Obi hops and shoots a small bolt
(bush), rises and shoots a bigger one (tree), or hops over, stomps and hops back (barrel); the spot shakes (a tree sways),
throws leaves, falling leaves or wood chips, and sounds (`world/gather_fx.gd`: pooled particles, bolts and voices; every
effect is a strip of pixel frames, `core/world/pixel_strip.gd`, ADR `platform-effects-are-hard-stepped-pixel-strips`). Only the last press ends in a poof and a shrink; the spot is then hidden and walkable,
the node kept (gone = `presses_left == 0`, restored hidden on Continue). The ingredient is granted when the reaction
ends (`GatherGrants`, `gathered(bundle, spot, true)`): `DungeonRun` holds the bag count, adds them (Lucky Basket included)
and flies their `ItemIcon`s into the HUD's bag (`ui/gather_flight.gd`), each landing counting in. Every pending grant is
flushed at once (`gathered(..., false)`, no flight) when a fight starts, exploring stops, the room is cleared, the world
leaves the tree, the run ends, and before every save (`_save_provider`). Unanimated, `harvest()` grants at once as
before. Tunables: `data/dungeon/gather_fx_settings.tres` (`GatherFxSettings` + one `GatherKindFx` per kind); sounds from
`tools/sfx/generate_gather_sfx.py`; screenshots: `tools/rooms/gather_fx_probe.gd` (a `tools/web_shots` probe).

## Fight staging (SDD 9)

When a fight starts, `frame_fight` stages it: `plan_fight` asks the node-free `FightFormation.plan` (`logic/`) for the
first formation that fits the open floor (ground patches minus walls, solid room features, doors, other enemies and triggers; the witch
must reach her slot without crossing a solid), in this order: `DEPTH` (the party on a line south, the camera behind it
looking north; the enemies in two rows north of it, at most two in front and two behind, front row first in encounter
order, the back row half a step sideways; the footprint is an L: party rect, enemy rows rect and a bridge), `DEPTH_MIRRORED`
(the exact x-mirror, for floors only that side fits), `ROW` (the old flat row: allies left, enemies right) and `NONE`
(nobody moves). No compressed variant: tight corridors fall back. Everyone hops in (`PlaceholderBillboard.play_hop_to`, a
squash and a `DustPuff`; the whole thing inside `fight_glide_seconds`). In every variant the witch turns to the middle of
the enemy group (`WorldWitch.face_vector`, the nearest of 8 drawn directions; she keeps it after the fight). In a depth
variant Obi faces away (`facing_away`: no eyes) and the separate `FightCameraRig` (`core/world/`, the shop and the editor
previews never use it) glides the camera to the still home shot (`data/world/fight_camera_settings.tres`: tilt, fov,
side offset, hop tunables). In `ROW` and `NONE` the camera is exactly the old follow-lens framing for the whole fight.
Enemy badges stand above their heads in depth (`FightLayoutSettings.enemy_badges_above`), below the feet in the row; the
witch's and Obi's are always below (`WorldCombatStage.is_anchor_below`). An enemy spawned mid-fight takes the first free
`FightPlan.places` entry (front before back; nobody standing moves), else the old fan.
`finish_fight` ends hops and the plan but keeps the party facing away until `release_camera` glides the camera, tilt and
field of view back; every other exit (`abandon()`, a resumed fight, a new room) calls `end_fight_staging(true)`, which
snaps the lens back and turns the party round. Enemy-turn shots (SDD 9 slice 3): `FightCameraRig.push_in(point, strength, seconds, keep_in_frame)` moves the camera from the STORED home (never the current pose) a fraction of the way to the acting enemy's chest and turns it a few degrees, halving the advance until the witch's and Obi's feet and heads stay inside `push_in_edge_margin` of the viewport (enforced in code); `ease_home` returns to the stored home (a non-empty point list re-frames it first, after a spawn or a death: the camera pulls back until every living enemy, feet, head and badge anchor, fits `CameraSettings.frame_rect`, or comes back in; actors never move; past `FightCameraSettings.max_distance`, a safety net at 80 m, `push_warning` names the room and encounter, `fit_warning_context`); the flat row and the nobody-moves fallback hold the camera too (`go_flat`: the follow lens framing the actors, exactly the old flat-row framing), so they re-frame through the same `ease_home`; a spawn with no spawn place takes a fallen enemy's free spot, else one row spacing (`spawn_row_step`) past the enemy at the far end of the row, away from the witch; `kick` is an additive decaying `h_offset` / `v_offset` shake (works in the flat row too; `FollowCamera.snap()` zeroes it, so the shop front stays exact). Live screen reads use `unproject_position`; the pose-based `screen_point` ignores the kick offsets. `WorldCombatStage` forwards `play_shot` to the rig (`rig`, `depth`, `mirrored`, `living_frame_points()`: living actors only, spawned ones included, with each enemy's badge anchor; `play_death` marks the frame dirty while enemies are left) and `RoomWorld.is_camera_at_home()` is the test hook. Every exit (`finish_fight`, `release_camera`, `end_fight_staging(true)`) calls `clear_shots()` first; `rig.reset()` / `release()` also clear a kick in flight. Pure geometry: `logic/fight_formation.gd`, `fight_plan.gd`,
`fight_plan_request.gd`; tunables: `data/dungeon/fight_layout.tres` (`FightLayoutSettings`: spacing, gaps, margins, search,
badge width, the depth switches). Fit report: `$GODOT --headless --path . -s tests/support/run_fight_fit_report.gd` (which
formation each enemy group of the map gets, from 3 m south of it and from the room spawn; not in the test suites). ADRs
`fight-line-up-repositions-actors-on-open-floor`, `fights-are-staged-in-depth-with-a-still-home-shot-...`; PRD
`behind-the-party-combat-camera-and-card-flights` (all four slices).

## Fades and the backdrop (SDD 9, D7)

Staged fights (`RoomWorld.frame_fight`) fade what is in the way, visually only (collision, monitoring and visibility never change; bystanders are inert anyway because `RoomWorld._step` runs only while exploring):

- **Decorations** leave completely (`decor_alpha` 0, with their shadows, glows and lights) for the whole fight, in every formation: whatever is in the group `fight_decor` (`FightFader.DECOR_GROUP`) under the `RoomWorld`. In it: cosmetic props, the hand-placed billboards of the two unique rooms, `GatheringSpot`, `Centrepiece`, `SacrificialWell`, `WalkInFind`, `ClusterField`, the edge plants, the boss's standing growths, a gate's icon. **A new decoration puts its topmost node in the group** (in a scene file: `groups=["fight_decor"]`), its shadow and glow as children. Their collision stays, and formations keep avoiding it (the boxes of walk-in finds and of props, `SolidFoot`, excepted).
- **Bystander** enemy groups (every visible, undefeated `WorldEnemy` except the fight's own) fade to `bystander_alpha` (0) in every formation, also when nobody moves.
- **Walls and gates** (a door's gate drawing, any other plain mesh or billboard outside the group) fade to `prop_alpha` only when they hide an actor, and only in a depth fight (the fallback camera is the one of exploring). The drawn low walls and giant columns are not among them: `PillarSight` fades them with a fader of its own, in every formation and while exploring. The floor, the edge and its fog, the `Pentagram` and the boss's flat growths never fade; a door's map icon leaves with the decorations.
- **Occlusion** (`logic/fight_occlusion.gd`, node-free): a prop is tested in its own local space (oriented box, so a rotated wall is not an inflated world box); a hit counts only when the sight line enters the prop at least the actor's half width plus `occlusion_inflate` before the sample point; flat things (box lower than `occlusion_min_height`) and props an actor stands on or against never block; a prop must hide `occlusion_min_samples` of an actor's nine sample points; a broad phase drops far props. The camera set is the home pose, an approximate push-in pose per enemy and the victory pose (kicks ignored); the props and their boxes are cached per room (`RoomWorld.refresh_fade_cache()` forgets them). It is computed at staging and again after a spawn or death re-frame (depth fights only) (`WorldCombatStage.on_reframed`, which also un-fades walls that stopped blocking; decorations stay away).
- **Fader** (`world/fight_fader.gd`): per-instance overrides only. A mesh with a `material_override` gets a duplicated `BaseMaterial3D` as its override; otherwise every surface gets a duplicated override; a `ShaderMaterial` override fades through its stand-in (`FADE_STAND_IN_META`) or through a copy with its own float uniform `fade` (1 = as drawn, 0 = gone), on meshes and MultiMeshes, and any other shader stays as it is until 0; sprites and labels get their `modulate` multiplied with `alpha_cut` disabled; lights their energy; 2D shapes (a `CanvasLayer` unit) their topmost `modulate`. At 0 the render layers of everything in the unit are off, so nothing is drawn, glow shields included; `visible` is never touched (a used-up spot stays hidden). Originals (including "no override") are put back exactly; a value someone else changed meanwhile is left alone; shared resources are never touched. Faded copies get a render priority by distance from the camera, and one tiny transparent mesh, sprite and label is drawn at room load (`FightFader.prewarm`) so the transparent shaders are compiled before the first fight.
- **Backdrop** (`world/abyss_backdrop.gd`, `data/dungeon/abyss_backdrop_settings.tres`): up to four unshaded mist quads (north, west, east, optionally south) round the united ground patches, opaque at the bottom and clear at the top, a little lighter than the room's dark background so the low camera sees a haze on the far side and not a void. Shown only in a depth fight, so exploring and the shop front are unchanged. No fog, no depth of field: it works on the compatibility renderer and the web.
- **Exits** (`RoomWorld._end_fade_staging(seconds)`, the one place that restores fades and hides the mist): won then `release_camera` fades everything back over `fade_in_seconds` beside the camera glide (the fight look stays through the banner, bones and reveals); a lost fight, `end_fight_staging(true)` (abandon, resume, a failed combat scene), `frame_fight` again, `_exit_tree` and `load_room` restore at once; instant play has no tweens; `finish_fight` of another enemy changes nothing.
- **Victory ease.** `FightCameraRig.ease_toward(point, fraction, seconds, keep_in_frame, position_ok)` moves the camera a fraction of the way from the home shot to the party's chest under the banner (`victory_*` in `data/world/fight_camera_settings.tres`), halving the advance until the party stays in frame and the camera is not inside a prop (`RoomWorld._camera_clear`). `WorldCombatStage` holds that pose (`is_victory_held()`) until `release_camera`.

## First-use warm-up

The first time something is drawn, the Compatibility renderer compiles its shader and the fonts draw its letters, and
the game stops meanwhile (on the web over a second for the first fight). `FirstUseWarmUp` (`run/first_use_warm_up.gd`)
takes what needs a room once per launch, under a black cover, when the first `DungeonRun` opens (prologue or run), after the room
is built and before its music, lines and walking: one of every effect in the real room
(`RoomWorld.warm_up_effects`), then the level-up screen (`LevelReveal.warm_up`). The combat scene itself and the letters
are drawn at launch behind the boot notice (`BootWarmUp` in `core/ui/boot_notice/`). Skipped when instant or headless.

The Compatibility renderer also compiles a second shader for a thing an `OmniLight3D` reaches, and another for every
thing when bloom (`AbyssLook.glow_enabled`) is the other way, so the 3D warm-up is drawn with the room lamps off and with
one warm-up lamp on, and both again with the other bloom if the biomes differ in it (`RoomWorld.vary_warm_up`,
`glow_varies`; today no biome has bloom). The cave's eye, mote and pit glow materials are kept
too (`CaveBackdrop.warm_up`): the looks without pit glows would free their shader. So is the flat rock of the bright fog,
which no room before the sunlit depths draws.

**Adding an effect that first appears in the middle of play?** Draw it in one of those two methods, with the real
effect's own node or material, and return its material: Godot frees a generated shader with its last material, so one of
each kind is kept. Long sounds (music, loops) use `playback_type` Stream: the web build converts a whole sample at its
first play. ADR `first-use-effects-are-warmed-up-once-under-a-cover-when-the-dungeon-opens`.

## Room load time

A room is built at once, in the frame the map covers the screen. What does not depend on the room is made once per
launch and kept in `static` caches; keep new scenery to that:

- never call `Texture2D.get_image()` while building a room (in an export it reads back from the GPU): use
  `SceneryLook.image_of`;
- never append a new `PrimitiveMesh` per piece with `SurfaceTool.append_from` (it uploads and reads back): take
  `get_mesh_arrays()` once and stretch copies (`CaveBackdrop`);
- kept: the floor's tile layers and arrays (`FloorDressing`), the cluster sheets, the cave's cones,
  the find library (`FindLibrary.load_default`).

## Badge sliding (SDD 9, D8)

In a depth fight the badges that would overlap on screen slide apart, every frame, as the camera moves. `logic/badge_slide.gd` (node-free) places badges in priority order (witch, Obi, enemies by slot) against the displayed rectangles of the ones placed before; an overlapped badge tries to move straight away from its actor (up for badges above, down for badges below) and sideways, and the shortest free move within `badge_slide_max_px` and the viewport wins (vertical on a near tie); two badges in one column far enough apart vertically do not move; when nothing fits it eases back to zero. `world/badge_slider.gd` keeps the eased offsets (hysteresis keeps a chosen direction while it stays valid) and is owned by `WorldCombatStage.resolve_badge_anchors`, so the combat scene never knows about it. The flat-row fallback keeps raw anchors. Tunables: the Fades and Badge sliding groups of `data/dungeon/fight_layout.tres`. Tests: `test_fight_occlusion`, `test_badge_slide`, `test_fight_fader` (unit), the fade cases of `test_room_world`.

## Add or edit a room (designer, no code)

1. Open a unique room scene in `data/dungeon/unique_rooms/` (or a section in `data/dungeon/sections/`, see its README) and move, add or delete the entity prefabs from
   `features/dungeon/world/` (`WorldEnemy`, `GatheringSpot`, `ExitDoor`, `Pentagram`, `Centrepiece`) and `core/world/`
   (`WallBlock`, `GroundPatch`, `PlaceholderBillboard`).
2. `WorldEnemy`: set `encounter` (the default fight), `role` (OPTIONAL, GUARD or BOSS), `door_slot` (guard: which exit door
   it blocks, 0..n-1; optional enemies need neither). A guard blocks its door until it is defeated; the boss is hidden
   until the pentagram is used.
3. `GatheringSpot`: label (bush, tree, barrel); every press gives one ingredient (ADR
   `one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total`); its `decoration` picks how it
   reacts to a press (see "Gathering reactions"). What kind it holds is rolled by the room's depth when the room is
   built, how many is its `uses` (1 to 3; a stitched room sets it) (`roll_by_depth`, on by default; see "Ingredients by depth"); only the edge's recipe supply keeps authored `yields`.
4. `ExitDoor`: its `slot` is the index into the node's `next` links; doors beyond the number of links draw no gate (the edge fog covers them), unless
   `dead_end` is set (a prop door: looks closed, never opens, keeps its guard). `RoomLayout.light_scale` dims or brightens a room.
5. A unique room is named in its node's `room` field (the edge and the prologue: the templates in `data/dungeon/map_generation_settings.tres` and `data/dungeon/prologue.tres`); a stitched room needs a section instead (see `data/dungeon/sections/README.md`).

## Ingredients by depth

ADR `ingredients-have-a-rarity-and-gathering-spots-roll-them-by-room-depth`. Every ingredient has a rarity
(`IngredientData.rarity`: common, uncommon, rare, legendary; separate from card rarity) and a `gather_weight` among those
of its rarity. `data/dungeon/ingredient_drop_settings.tres` (`IngredientDropSettings`, named by
`DungeonSettings.ingredient_drops`) holds the pool spots may give (never Substance), the rarity weights by map level
(`IngredientDepthRow`, one row per level band): deeper is rarer, not more. When a room is built `RoomWorld` gives every `GatheringSpot` with
`roll_by_depth` its yield, one ingredient kind with a unit for each of its `uses` (`IngredientDrops.roll_spot`, node-free in `logic/`), seeded by `RoomWorld.gather_seed` (the host's hash of the run seed, the node id and the room seed) and the
spot's path in the layout, so Continue rebuilds the same yields; the section scenes carry none. Substance comes from fights
only: every enemy of a won encounter (spawned ones are not in it) drops `substance_optional` / `_guard` / `_miniboss` /
`_boss` by its fight's role (`IngredientDrops.substance_for`, `DungeonRun.substance_for`). The numbers are placeholders
until the economy simulation tunes them.

How many (ADR `one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total`): a stitched room has a total
(`RoomStage.gather_total`) and a number of spots (`gather_spots`) by its row of `generation_settings.tres`. `GatherPlanner`
(node-free, `logic/`) keeps one spot at the entrance, the feature's, and then the places most worth a detour (off the way to
the doors, dead ends, far from each other), and deals the total out as 1 to 3 uses each. A layout with too few places says so
(`RoomPlan.gather_shortfall()`, a warning when the room is built). Count what a run gives with
`$GODOT --headless --path . -s tools/rooms/gathering_report.gd -- 300`.

## Encounters

The ramp by map level (`data/dungeon/encounter_ramp.tres`; the edge's and the boss's are authored in their room and section):
level 2 has one to two enemies testing damage and protection; level 3 two; level 5 three to four mixed archetypes and
kill-order puzzles; the final node's optionals have four. Optional fights use their node's tier; at most 4 enemies.

Encounters ramp with the node level (PRD `dreams-card-pool` slice 3, SDD 6 FR-33): a stitched room takes each guard and optional enemy from `data/dungeon/encounter_ramp.tres` (`EncounterRamp`, by map level) and the boss from the boss section; a hand-made room (the edge, the prologue) carries its encounters on its own `WorldEnemy` nodes. There are no per-node encounter lists. The Substance a win gives is per enemy by the fight's role (see "Ingredients by depth"). Rewards (SDD 6 FR-25): there is no guard tier. Every
Obi level-up (ADR `obi-levels-trigger-card-offers`: bones earned are Obi's EXP, `logic/obi_level.gd`, one offer per level gained, queued in `DungeonRun`) offers cards through `RewardGenerator.generate_offer(level, rng, -1, forced, run.rarity_pity)` with `level` = the node's
`MapNodeData.level` (the first node is 1, "room N"). Rarity (ADR `reward-rarity-is-a-base-plus-two-pity-counters-clamped-by-a-per-room-ceiling`):
each chance is `RewardPool`'s base (`uncommon_base`, `rare_base`) plus a step (`uncommon_pity_step`, `rare_pity_step`)
per count of the run's `RarityPity` (`logic/rarity_pity.gd`: settled offers in a row with no uncommon-or-better / no
rare; an uncommon or better resets the first, a rare both), clamped by the room's ceiling (`uncommon_ceiling_by_level`,
`rare_ceiling_by_level`, entry 0 = level 1, the last holds deeper: room 1 commons only, room 2 no rare, rares from room 3;
Obi's level never affects rarity). The ceiling
always clamps but the counters keep growing, so the first room whose ceiling opens is boosted. Only the offer finally
taken or skipped is recorded (`DungeonRun._mark_offered` -> `RunState.mark_level_offered(offer)`): Keen Eye rerolls, the
bone shop stock (no pity), the miniboss rare pick and the forced Moonlight first offer never move them; saved with the run
(`uncommon_pity`, `rare_pity`, missing = 0). Each offer slot rolls its rarity on its own (common takes the rest, empty
buckets fall back down, then up), tokens are never offered. The school weight is kept but has no effect while every card is Dreams.

## Bones and the shop

A won fight gives `DungeonSettings.bones_per_enemy` bones per enemy of the encounter (`RunState.bones`, lost when the
run ends). `ui/bone_burst.tscn` (`BoneBurst`) flies them from the vanished group to the HUD's bones target (`DungeonHud.get_bones_target()`: the ankh of Obi's EXP bar, which fills as they land (a level reached opens the crystal ball at once); the spendable count is shown beside the health bar, also held back until they land, and as "Bones: N" at the top of the inventory); each landing bone
plays `assets/audio/sfx/bone_dlin.wav` (built by `tools/sfx/generate_bone_sfx.py`) a step higher. Flight and sound
tunables are exports on that scene. The level-up offers wait until the bones land.

Moonlight onboarding (ADR `moonlight-meter-is-revealed-once-per-save-by-a-flag-the-dungeon-host-reads`, PRD `new-moonlight-meter` FR-12): while the story flag `moonlight_meter_revealed` is unset (`MoonlightOnboarding`, `core/onboarding/`), `DungeonRun._make_offer` returns the fixed list of `data/dungeon/moonlight_first_offer.tres` (Dream Shield, Moonstruck Glance, Alarm Clock) for the first offer of a run (`levels_offered == 0`; inactive cards filtered, empty falls back to the random offer), shown through `RewardPicker` / `LevelReveal` with `skippable = false` (no Skip, no Reroll; the Keen Eye reroll handler does nothing while forced). The same helper covers new offers, the resume of an offer on screen, a pending offer recomputed on resume and the debug +1 level / +10 bones. `_start_combat` passes `MoonlightOnboarding.meter_mode(run.deck, is_prologue())` as the combat payload key `KEY_METER`.
So the meter is hidden in every dungeon fight, the prologue included, until the first non-prologue fight whose run deck holds
a Moonlight card plays the reveal: the meter grows upward with sparkles while input is blocked, then Obi's lines through the
`moonlight_revealed` trigger (+1 per card incl. replays, only so much room, a Spend card pays from the glowing part, the end of
the turn empties it), then the flag is set, so a quit mid-reveal replays it. Locking and freeing are taught when they happen:
the first play that really locks Moonlight fires `moonlight_spent`, and the beat `obi_first_moonlight_spent` has the witch ask
and Obi answer (story flag `first_moonlight_spent_seen`, not in the prologue).

Fights give no offers themselves; only Obi's levels do.

The offer is shown by `ui/level_reveal.tscn` (`LevelReveal`, PRD `level-up-crystal-ball-reveal`), which covers the dungeon for the whole batch of levels
and contains the `RewardPicker`. The picker owns the cards (`ui/reward_card.tscn`: a `CardView` and a `card_back.tscn` in one slot), dealt face
down and closed; the reveal turns those same nodes over in ascending rarity and then opens the picker. `DungeonRun` calls `play` per
level, `redeal` after a reroll, `show_ready` for an offer restored from a save, `close` after the last and `cancel` on abandon. Order and steps
are node-free in `logic/level_reveal_plan.gd`, every number is in `data/dungeon/level_reveal_settings.tres`. `instant` skips the reveal.
The first offer of a batch opens with the ritual: `Ball`, one full-screen quad behind the cards (`crystal_ball.gdshader`: night,
rim, thin mist, stars, cushion), and `Mist` in front of them (`crystal_mist.gdshader`). Both draw in whole pixels of 4 screen pixels at the radius they are
given, so the ball grows without a pixel being stretched, and the picker comes closer with it in the steps the card backs are drawn in (`CardBack`; ADR
`the-crystal-ball-is-drawn-by-a-shader-in-whole-pixels-at-every-size`). `Ball` is opaque: once it is fully there the
3D behind it is off (`_cover_room`), and it is back before the screen fades out and when the scene is left. Three taps on the screen skip it
(`logic/level_reveal_skip.gd`: never the first ritual of a save, story flag `level_reveal_seen`). Art: `tools/art/build_reveal_art.gd` draws
the card backs (`assets/art/cards/`) and, in `assets/art/reveal/`, the sparkle, the stars, the mist's noise and the strip of palette colours; the ball and cushion themselves are in
`ui/crystal_ball.gdshaderinc`.
What each flip plays comes from `LevelRevealPlan.Step`: the shake and the glow are on `RewardCard`, bursts, rings (`RevealRing`, also the ingredient reveal's) and the flash are 2D in `ui/reveal_fx.gd` (one
layer over the cards, one under them), and a rare card flies round the viewer in `ui/card_flight.tscn`, a small 3D world (drawn at a quarter of the size, for large pixels) that renders only while a card is in
the air. The card's sides are drawn one z step above the glows, so a glow never lies over the next card.
Sounds: `ui/reveal_audio.gd` (`RevealAudio`) plays `data/dungeon/level_reveal_sounds.tres`, the ambient loop on the Music bus and the rest on SFX; they pause
with the tree and stop on abandon. `tools/sfx/generate_reveal_sfx.py` writes the placeholder WAVs. Debug menu, Dungeon tab: "Reset level reveal" and "Force
rarities" (the live run's next offers, through `LiveRunControl`).
Look at it with `$GODOT --path . res://tools/reveal/shoot_reveal.tscn -- <out_dir> cur 2,4,open` (rarities c / u / r, moments in seconds).

Sacrificial wells (PRD `obi-level-and-sacrificial-well`): a well takes bones once each. A stitched room's generation row decides whether it has
one (`RoomStage.well_chance`; the final room always has one). Triggers `well_approached` / `well_answered`. A stitched room's `RoomLayout.well_spot` names a gathering spot of its room
that `RoomWorld` replaces with `world/sacrificial_well.tscn` (id = node id). Approaching it fires `well_approached`,
then `ui/WellPanel` ("Feed N bones" / "Leave"); `logic/well_rules.gd` prices (8 + 4 per earlier well), refuses the
poor (greyed Feed) and the healthy (nothing spent), heals (15% of max HP) and spends the well; replies are `well_answered` beats and
the heal flies as `ui/BloodDrops` into the HP bar. Tunables `data/dungeon/well_settings.tres`.

The shop is map kind `SHOP` (`shop_room`: the blind spirit centrepiece, floating in his chains). Its overlay `perks/shop.tscn`
(`ShopScene`) runs `logic/shop_session.gd`: a stock drawn once per shop per run from the reward pool with the same depth curve (`ShopSession` takes the shop node's level), prices by
rarity and an escalating removal price from `data/dungeon/shop_settings.tres`. It is never spent. The prompt at
the spirit says "talk". He greets once per run, not once per shop (story beat `blind_spirit_shop`, trigger
`shop_opened`, slot `shop_talk`; the greeting also says what he trades), and every later talk in that run, at a second
shop too, plays only "…" (`blind_spirit_silent`, lower priority). The panel opens with "…". PRD `bone-shop`, ADR `bones-as-run-currency-and-shop-as-a-perk-node`.

## Obi's stars in the run

The lit stars are summed once into `RunState.familiar_mods` (`FamiliarModifiers`) when a run starts. Besides max HP and the
heal after a won fight, the run reads: Bone Hoard (`bones_per_enemy_bonus()`, added per enemy of the encounter by
`RunState.bones_for_encounter`; spawned enemies are not in the encounter, so they give none), Lucky Basket
(`with_gather_bonus(bundle)`: +N on the first ingredient of every press, applied in `DungeonRun._on_gathered` before the pantry and the summary),
Keen Eye (`rerolls_left()` / `use_reroll()`: one count shared by the level-up offers, where `RewardPicker` shows "Reroll (N left)", the reveal deals the new cards with quick plain flips and
`DungeonRun._on_reward_rerolled` draws a new offer of the same depth, and the bone shop, where `ShopSession.reroll()` redraws
the stock) and Second Wind (`witch_passives()` leaves it out once `second_wind_used`; a fight result with
`CombatResult.second_wind_used` calls `spend_second_wind()`). `rerolls_used` and `second_wind_used` are saved in the run
block (`SaveFile.SAVE_VERSION`). Fight effects (Obi's Paw, Moonlight, damage percents) are in `features/combat/README.md`.

## Keyboard

`move_left/right/up/down` (A D W S, arrows), `interact` (E, Space), `toggle_map` (M, Tab), `inventory` (I; I or Esc closes it). No controller support yet.

The inventory is the shared `core/ui/inventory_view.tscn` (`InventoryView`, also the bakery pantry). It shows everything
in `GameState` and marks this run's gains (`RunState.gains_by_ingredient`) with "+N this run", and the run's bones ("Bones: N", `InventoryView.set_run_bones`). It opens with `I` or the HUD's bag
button (bottom right; in touch mode it is the only on-screen way). Like the map it opens only
while exploring (not during a fight, reward, perk overlay, the map or the deck overlay) and exploring pauses while it is open.

HUD (`run/dungeon_hud.tscn`, in the UI set of `core/ui/UI_SET.md`): bottom left Obi's EXP above health; bottom right the bone
counter (the spendable `RunState.bones`, held back while bones fly like the EXP bar and bumped on landing) beside the bag button
(`ui/hud_bag_button.gd`: the units of every ingredient owned, `GameState.total_ingredient_count()`; it opens the inventory;
`get_bag_target()`, `hold_ingredients` / `land_ingredients` let ingredients fly into it); top right Deck, left of the pause button.
The top left stays empty, it is kept for quests. The bottom corners hide while a dialogue plays. In touch mode the action buttons
stand above the bag and the meters take no touches, so the stick also works over them (ADR `one-pause-button-at-one-place-top-right`).
Abandoning is the pause menu's "Abandon run" action (it says what is lost and asks first), not in the prologue, nor once the run is
lost or won: `DungeonRun.abandon()` works from any state (exploring, map, inventory, dialogue, mid-fight, reward, perk), frees a
running fight or perk overlay, brings back GameState from before the run (`logic/run_undo.gd`, a snapshot in the save's own shape taken
at the start and saved with the run; only story flags stay), announces `run_abandoned` and goes to the bakery, whose door is open again (ADRs
`abandon-run-lives-in-the-pause-menu-and-works-from-any-state`, `a-lost-run-brings-home-three-kinds-and-an-abandoned-run-never-happened`).
A new player's first abandoned run gets Obi's lines and the
cauldron glow at home (ADR `abandoning-the-first-run-teaches-the-cauldron-through-a-flag-only-story-beat-fired-at-once`).

**A lost run** is final the moment the fight's rules settle it (`CombatScene.fight_lost`, before the killing blow and the DEFEAT banner
show): from then on a save leads to the bring-home screen and Abandon run is gone. `DungeonRun._lose_run` then plays its closing lines, then opens the scene `bring_home` (`bring_home/`): the inventory's grid
with what this run gathered, where she picks up to `GameState.carry_home_kinds` kinds, each in full (`logic/bring_home.gd`, node-free).
Substance is always kept and the pantry from before is not at risk. Obi's line is the trigger `bring_home_opened`. Skipped when
nothing but Substance was gathered.

- The route sim (`tests/support/route_sim.gd`, CLI `run_route_sim.gd`) plays a generated map per run seed (`MapBuilder`), the unique rooms and the stitched plans of each node (`RoomPlanner`), so map, room and encounter edits are reflected in it; re-run it after such edits (`tools/rooms/map_report.gd` and `generation_report.gd` print what the settings produce).

## Saving and resuming

A run is saved at room level (PRD `save-game` FR-13, ADR `dungeon-resume-is-room-level-and-fights-restart-from-turn-1`). `DungeonRun` registers `_save_provider` with `SaveScenes` when the run walks a generated map (injected `map_data`, as in tests, and the prologue are not saved). The data (`RunSave`, node-free): the map seed and the map settings fingerprint (the map is rebuilt, never stored; a changed rule or number drops the run), `RunState.to_dict()`, the room's changing state (`RoomWorld.snapshot_state()`: presses left per gathering spot by its path inside the layout, names of beaten enemies), the Obi offer on screen, `announced` (the room's arrival lines finished; false replays them), the fight checkpoint, the once-per-run story records and `before`, the GameState from before the run.

- Autosaves: room entered, fight start, fight won (after substance and bones are in the run, so the save holds the win).
- A fight is never saved mid-turn. At fight start `_fight_checkpoint` keeps the run, the room and the fight seed; every save until the fight is won or lost (manual, focus-out, main menu) writes it, and Continue starts that fight again at once from turn 1 with the same seed.
- Open overlays (perk, shop, well, inventory, map, deck) are not restored: their effects are already in the run. A pending Obi offer comes back with the same three cards (the level counts as offered only once chosen or skipped).
- A lost run saves as the bring-home screen with what was gathered (`SaveScenes.KEY_CONTINUE_DATA`), from the moment the fight is lost.
- An ended run, or one that cannot be described (a card without a path or merge recipe), saves as the bakery (`SaveScenes.KEY_CONTINUE_AS`).
- Layout edits: gathering spot paths and enemy names in the room block are matched against the layout and unknown ones ignored; an unknown map node, a map whose settings changed or a card that no longer exists makes the saved run invalid, and Continue then opens the bakery with the rest of the save kept.

## Enemy patrol and chase

While the witch explores, enemy groups are alive (`WorldEnemy.tick_patrol`, driven by `RoomWorld._tick_enemies`; rules in the node-free `EnemyPatrol`, numbers in `data/dungeon/patrol_settings.tres` / `PatrolSettings`):

- `WorldEnemy.behavior` AUTO resolves to ROAM for an optional enemy (idles, strays up to `roam_radius` from its authored home, notices the witch from `roam_aggro_radius`), POST for a guard (stays at its door, only goes for her from `post_aggro_radius`), STILL for the boss and for a gate blocker (group `blocker`: it closes a lane and must not leave it).
- A chase needs a clear ray to the witch (walls and closed doors hide her), is off during the grace period, ends when she is beyond `roam_aggro_radius * release_factor`, out of sight for `lose_sight_seconds`, or the enemy is `leash` metres from home; it then walks home. Touching her starts the fight through the same trigger as walking into it.
- Movement is checked against the SOLID layer with a box query, so enemies never walk through walls, doors or each other. A guard walks straight home; blocked on the way (a decoration's foot box), it goes back along the way it came, so it always gets to its door again. Hidden (ambush) and defeated groups do not move; nothing moves during a fight or an overlay.
- The authored position stays the canonical one for every check (`SectionInfo`, `RoomPlanCheck`, the layout and fight-fit checks and the route sim read plans, not live nodes). `RoomWorld.enemies_move` is switched on by `DungeonRun` outside the instant test mode and the prologue; a room hosted alone stands still unless it is set.
- `tools/rooms/shoot_patrol.tscn -- <out_dir> [node] [seed]` photographs a chase.


## Miniboss rooms

Every node between the edge and the final room holds a perk (cauldron, campfire, altar, shop) or the miniboss (PRD `miniboss-rooms`,
ADR `miniboss-rooms-replace-plain-combat-rooms-and-pay-a-rare-pick`). A miniboss room is stitched like a combat room used to be (the
MINIBOSS scenario of `generation_settings.tres`: guards, optional enemies, gathering spots, a well by chance) plus one leg that ends in a
den section (role `miniboss`), deep and out of the first view. The den's `WorldEnemy` has role `MINIBOSS` (a bigger, still enemy like the
boss); its fight is picked from the ramp's `as_miniboss` entries by the room's level (`EncounterRamp.pick_miniboss`) and the assembler
sets it. The fight is optional. Winning it gives the bones of any fight and owes one pick of three rare cards
(`RunState.rare_offers_pending`, saved; `DungeonRun` opens it after the level offers with the headline "MINIBOSS SLAIN!").
The map generator places `miniboss_count` (1) of them on `miniboss_levels` (3 to 5) and a second by `miniboss_extra_chance` (25%), never
on linked nodes or in one level; the rest of the middle nodes roll among the four perk kinds by weight (`tools/rooms/map_report.gd`).

## Music

A real run (never the prologue) plays two loops of the same length together from its start: `dungeon_exploration.ogg`
and `dungeon_combat.ogg` in one `AudioStreamSynchronized` on the `DungeonMusic` node (`run/dungeon_music.gd`). Only
their volumes change: `DungeonRun` calls `start_fight()` when an enemy is touched, `end_fight()` when the
fight is won and `fade_out()` when it is lost. Volumes and fade times: `data/dungeon/dungeon_music_settings.tres`
(`DungeonMusicSettings`); the rules are `logic/dungeon_music_levels.gd`, the crossfade maths `logic/music_mix.gd`.

The way to the boss: the exploration loop follows her place in the corridor (`follow_room()` every frame), full at its
start, silent from `silent_at` (0.5 = halfway) on, and back when she walks back. The arena is silent until the fight: `start_boss_fight()`
plays the track `boss` of the settings from its beginning on a second player (the child `Boss`), any length. The summon
calls it as the view shakes; a second call changes nothing. Once he is beaten (`RoomWorld.is_boss_beaten()`) the track fades and nothing
plays until the bakery, not even in a common fight left in that room. Tests: `test_dungeon_music_levels`, `test_boss_music`. ADR
`dungeon-music-is-two-synced-loops-crossfaded-by-one-player`.
