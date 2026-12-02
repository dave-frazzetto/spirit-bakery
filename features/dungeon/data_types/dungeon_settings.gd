class_name DungeonSettings
extends Resource
## Rule-level tunables of an explorable dungeon run. Edit `data/dungeon/dungeon_settings.tres`.
## World-feel numbers (speeds, camera) are exports on the world scenes instead.

## Seconds after entering a room, and after each fight, during which enemies cannot start a fight.
@export_range(0.0, 10.0, 0.1) var grace_seconds: float = 1.0
## The non-spoiling ingredient awarded by won fights and shown in the HUD and summary.
@export var substance: IngredientData
## Bones (run currency, spent in the shop) awarded for every enemy of a won encounter.
@export_range(0, 99) var bones_per_enemy: int = 5
