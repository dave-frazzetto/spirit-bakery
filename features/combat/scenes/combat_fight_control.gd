class_name CombatFightControl
extends LiveFightControl
## The combat scene's end of the debug contract ([LiveSession]): sets the witch's health in the live fight.

var _scene: CombatScene


func _init(scene: CombatScene) -> void:
	_scene = scene


func is_active() -> bool:
	return is_instance_valid(_scene) and _scene.can_debug_set_health()


func get_health() -> int:
	return _scene.get_engine().witch.health if is_active() else 0


func get_max_health() -> int:
	return _scene.get_engine().witch.max_health if is_active() else 0


func set_health(value: int) -> void:
	if is_active():
		_scene.debug_set_witch_health(value)
