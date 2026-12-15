class_name CombatResult
extends RefCounted
## Output contract of the combat scene. Delivered to the return scene in the
## payload under [constant SceneRouter.KEY_COMBAT_RESULT].

var won: bool = false
## Witch health at the end of the fight (0 on a loss).
var health: int = 0
var turns: int = 0
## Second Wind saved the witch in this fight (the dungeon run spends it for the rest of the run).
var second_wind_used: bool = false
