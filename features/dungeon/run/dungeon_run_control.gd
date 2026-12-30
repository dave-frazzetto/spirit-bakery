class_name DungeonRunControl
extends LiveRunControl
## The dungeon host's end of the debug contract ([LiveSession], ADR debug-menu-reaches-the-live-run-through-a-core-
## contract): edits the live [RunState] on behalf of the debug menu. Rules sit in [RunState]; the host only learns
## about changes (HUD refresh) and a health set to 0 (the run is lost once the game menu closes).

var _host: DungeonRun
var _run: RunState


func _init(host: DungeonRun, run: RunState) -> void:
	_host = host
	_run = run


func get_deck() -> Array[CardData]:
	return _run.deck.duplicate()


func set_deck(cards: Array[CardData]) -> void:
	_run.deck = cards.duplicate()
	_host.on_run_edited()


func get_health() -> int:
	return _run.health


func get_max_health() -> int:
	return _run.max_health


func can_set_health() -> bool:
	return _host.can_edit_run_health()


func set_health(value: int) -> void:
	if not can_set_health():
		return
	_run.set_health(value)
	_host.on_run_edited()


func get_base_max_health() -> int:
	return _run.base_max_health


func set_base_max_health(value: int) -> void:
	_run.set_base_max_health(value)
	_host.on_run_edited()


func refresh_familiar_modifiers() -> void:
	_run.apply_familiar_modifiers(FamiliarModifiers.current())
	_host.on_run_edited()


func get_bones() -> int:
	return _run.bones


func get_level() -> int:
	return _run.obi_level(_host.settings) if _host.settings != null else 0


func add_bones(amount: int) -> void:
	_run.add_bones(amount)
	_host.on_run_edited()


func add_level() -> void:
	if _host.settings == null:
		return
	_run.add_bones_to_next_level(_host.settings)
	_host.on_run_edited()


func get_forced_rarities() -> Array[int]:
	return _host.forced_rarities.duplicate()


func set_forced_rarities(rarities: Array[int]) -> void:
	_host.forced_rarities = rarities.duplicate()


func get_map_seed() -> int:
	return _host.get_map_seed()


func get_room_seed() -> int:
	return _host.get_room_seed()


func rebuild_room(seed_value: int) -> bool:
	return _host.rebuild_room(seed_value)


func remove_room_enemies() -> int:
	return _host.remove_room_enemies()
