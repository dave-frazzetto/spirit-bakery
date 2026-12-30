class_name LiveFightControl
extends RefCounted
## What the debug menu may do to the fight that is live right now (the combat scene registers a subclass in
## [LiveSession] while a fight runs, in the dungeon overlay or in the Combat Test). See [LiveRunControl].


## True while the fight still takes health changes (not over).
func is_active() -> bool:
	return false


func get_health() -> int:
	return 0


func get_max_health() -> int:
	return 0


## Sets the witch's health in the live fight at once; 0 kills her and the fight is lost through the engine's
## normal loss path when play resumes.
func set_health(_value: int) -> void:
	pass


## Every enemy falls and the fight is won through the normal victory path (rewards included) when play resumes.
func win() -> void:
	pass
