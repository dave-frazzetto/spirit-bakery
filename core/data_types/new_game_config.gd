class_name NewGameConfig
extends Resource
## Starting values applied by GameState.start_new_game(). Edit `data/new_game.tres`.

@export var starting_deck: Array[CardData] = []
@export_range(1, 999) var max_health: int = 40
@export var starting_gold: int = 0
## Familiars the player starts with, as id -> bond level.
@export var starting_familiars: Dictionary[StringName, int] = {&"obi": 1}
