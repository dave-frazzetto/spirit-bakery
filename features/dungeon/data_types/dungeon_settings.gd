class_name DungeonSettings
extends Resource
## Rule-level tunables of an explorable dungeon run. Edit `data/dungeon/dungeon_settings.tres`.
## World-feel numbers (speeds, camera) are exports on the world scenes instead.

## Seconds after entering a room, and after each fight, during which enemies cannot start a fight.
@export_range(0.0, 10.0, 0.1) var grace_seconds: float = 1.0
## The non-spoiling ingredient awarded by won fights and shown in the HUD and summary.
@export var substance: IngredientData
## What gathering spots give by depth and the Substance won fights drop (empty: the shared
## `data/dungeon/ingredient_drop_settings.tres`).
@export var ingredient_drops: IngredientDropSettings
## Bones (run currency, spent in the shop) awarded for every enemy of a won encounter.
@export_range(0, 99) var bones_per_enemy: int = 5
## From this map level on, a small pentagram where the witch arrives takes her home with everything ([WayHome]). The final
## room never has one, nor do the first room and the prologue (level 1).
@export_range(2, 99) var way_home_from_level: int = 2
@export_group("Obi level")
## Obi's EXP is the bones earned this run ([member RunState.bones_gained]). Level 1 costs this many enemies' bones
## ([code]first_level_enemies * bones_per_enemy[/code]); see [ObiLevel].
@export_range(1, 20) var first_level_enemies: int = 1
## Each next level costs this many times the previous one (geometric, uncapped; every step rounded up).
@export_range(1.0, 4.0, 0.05) var level_growth: float = 1.6


## The ingredient drops in use: [member ingredient_drops], else the shared file.
func drops() -> IngredientDropSettings:
	return ingredient_drops if ingredient_drops != null else IngredientDropSettings.load_default()
