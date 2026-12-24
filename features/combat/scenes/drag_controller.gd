class_name DragController
extends Node
## The one drag system of the combat scene. It owns the drag state (which hand card, where the pointer is,
## which drop zone is under it) and reports upward with signals; it decides nothing about game rules and
## draws nothing (the scene points its aim arrow from the card to the pointer). Zones are registered by id with a Control whose global rect (grown by optional margins) is
## the hit area; the first registered zone under the pointer wins, and hidden zones never take a drop. A zone
## registered as [i]resolvable[/i] (the enemies) gives way to the per-drag [member resolver] (the nearest-enemy aim of an
## aiming card): fixed zones (sequence, sacrifice) and the excluded hand still win over it.

## The pointer moved into or out of a zone ([param zone_id] is empty outside every zone).
signal hovered_zone_changed(hand_index: int, zone_id: StringName)
signal drag_started(hand_index: int)
## The pointer moved during the drag (global pixels).
signal moved(hand_index: int, pointer: Vector2)
## The card was released over [param zone_id] (empty = no zone, the card goes back to the hand).
signal dropped(hand_index: int, zone_id: StringName)

## True when the last [signal dropped] came from [method cancel], not a real release.
var was_cancelled: bool = false

var _zones: Dictionary[StringName, Control] = {}
## Per zone: how far the hit area reaches beyond its Control (left, top, right, bottom pixels).
var _margins: Dictionary[StringName, Vector4] = {}
## Zones whose rect only decides while no [member resolver] answers (the enemies of an aiming card).
var _resolvable: Dictionary[StringName, bool] = {}
## Areas where no drop happens even if a zone's (padded) area reaches them (the hand: releasing a card where it
## was picked up never plays it).
var _excluded: Array[Control] = []
## Areas where a release cancels the drag (the HUD buttons: End Turn, the piles) unless a fixed zone covers the
## spot; they win over [member resolver] and [member fallback_zone], so the nearest-enemy aim never fires from them.
var _cancel_areas: Array[Control] = []
## The zone of every spot outside the excluded areas that no registered zone covers (empty = none). The scene sets
## it per drag: a card that targets no enemy plays wherever it is released outside the hand.
var fallback_zone: StringName = &""
## Set per drag (cleared with it): called with the pointer once the hand and the fixed zones did not take it; a
## non-empty zone id it returns wins over the resolvable zones and [member fallback_zone]. The scene's nearest-enemy
## aim for a card that hits one enemy.
var resolver: Callable = Callable()
## The dragged card itself (drawn raised above the hand row by the peeking hand): releasing over it never plays,
## as over the hand. Set per drag by [method begin].
var _held: Control
var _hand_index: int = -1
var _hover_zone: StringName = &""
var _pointer: Vector2 = Vector2.ZERO


## [param margins] (left, top, right, bottom pixels) grows the hit area beyond [param area], for small areas
## such as the overlay badges (reaching down over the actor under them). A [param resolvable] zone gives way to
## [member resolver] while one is set.
func register_zone(zone_id: StringName, area: Control, margins: Vector4 = Vector4.ZERO, resolvable: bool = false) -> void:
	_zones[zone_id] = area
	_margins[zone_id] = margins
	if resolvable:
		_resolvable[zone_id] = true
	else:
		_resolvable.erase(zone_id)


## No zone takes a drop while the pointer is over [param area].
func exclude_area(area: Control) -> void:
	_excluded.append(area)


## A release over [param area] cancels the drag, unless a fixed (not resolvable) zone covers the spot.
func cancel_area(area: Control) -> void:
	_cancel_areas.append(area)


## True while [param pointer] is over a cancel area (see [method cancel_area]).
func is_cancel_area(pointer: Vector2) -> bool:
	for area: Control in _cancel_areas:
		if is_instance_valid(area) and area.is_visible_in_tree() and area.get_global_rect().has_point(pointer):
			return true
	return false


func unregister_zone(zone_id: StringName) -> void:
	_zones.erase(zone_id)
	_margins.erase(zone_id)
	_resolvable.erase(zone_id)


## The hit area of [param zone_id] right now (global pixels; empty when unknown).
func get_zone_rect(zone_id: StringName) -> Rect2:
	var area: Control = _zones.get(zone_id)
	if area == null or not is_instance_valid(area):
		return Rect2()
	var m: Vector4 = _margins.get(zone_id, Vector4.ZERO)
	return area.get_global_rect().grow_individual(m.x, m.y, m.z, m.w)


func is_dragging() -> bool:
	return _hand_index >= 0


func get_hand_index() -> int:
	return _hand_index


func get_hover_zone() -> StringName:
	return _hover_zone


## Starts dragging hand slot [param hand_index] with the pointer at [param pointer]; [param held] is the drawn
## card (an excluded area for this drag).
func begin(hand_index: int, pointer: Vector2, held: Control = null) -> void:
	cancel()
	_hand_index = hand_index
	_held = held
	_hover_zone = &""
	drag_started.emit(hand_index)
	move_to(pointer)


## The pointer position of the drag (global pixels).
func get_pointer() -> Vector2:
	return _pointer


func move_to(pointer: Vector2) -> void:
	if not is_dragging():
		return
	_pointer = pointer
	var zone: StringName = zone_at(pointer)
	if zone != _hover_zone:
		_hover_zone = zone
		hovered_zone_changed.emit(_hand_index, zone)
	moved.emit(_hand_index, pointer)


## Re-evaluates the zone under the unmoved pointer (the zones moved: the fight camera reframed, an enemy joined);
## emits [signal hovered_zone_changed] when it changed.
func refresh() -> void:
	if not is_dragging():
		return
	var zone: StringName = zone_at(_pointer)
	if zone != _hover_zone:
		_hover_zone = zone
		hovered_zone_changed.emit(_hand_index, zone)


## Releases the card at [param pointer]; emits [signal dropped] with the zone under it.
func drop_at(pointer: Vector2) -> void:
	if not is_dragging():
		return
	var index: int = _hand_index
	var zone: StringName = zone_at(pointer)
	_clear()
	if _hover_zone != &"":
		hovered_zone_changed.emit(index, &"")
	_hover_zone = &""
	was_cancelled = false
	dropped.emit(index, zone)


## Abandons the drag without dropping.
func cancel() -> void:
	if not is_dragging():
		return
	var index: int = _hand_index
	var had_zone: bool = _hover_zone != &""
	_clear()
	_hover_zone = &""
	if had_zone:
		hovered_zone_changed.emit(index, &"")
	was_cancelled = true
	dropped.emit(index, &"")


## True while [param pointer] is over an excluded area (the hand).
func is_excluded(pointer: Vector2) -> bool:
	if _held != null and is_instance_valid(_held) and _held.is_visible_in_tree() and _held.get_global_rect().has_point(pointer):
		return true
	for area: Control in _excluded:
		if is_instance_valid(area) and area.is_visible_in_tree() and area.get_global_rect().has_point(pointer):
			return true
	return false


func zone_at(pointer: Vector2) -> StringName:
	if is_excluded(pointer):
		return &""
	for zone_id: StringName in _zones:
		if not _resolvable.has(zone_id) and _zone_has(zone_id, pointer):
			return zone_id
	if is_cancel_area(pointer):
		return &""
	if resolver.is_valid():
		var resolved: StringName = resolver.call(pointer)
		if resolved != &"":
			return resolved
	for zone_id: StringName in _zones:
		if _resolvable.has(zone_id) and _zone_has(zone_id, pointer):
			return zone_id
	return fallback_zone


func _zone_has(zone_id: StringName, pointer: Vector2) -> bool:
	var area: Control = _zones[zone_id]
	return is_instance_valid(area) and area.is_visible_in_tree() and get_zone_rect(zone_id).has_point(pointer)


func _clear() -> void:
	_hand_index = -1
	_held = null
	fallback_zone = &""
	resolver = Callable()


func _input(event: InputEvent) -> void:
	if not is_dragging():
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		move_to(motion.position)
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
		drop_at(button.position)
	elif button != null and button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
		# Consumed: the right click that cancels a drag must not also reach the hand card under the pointer
		# (a right click on a hand card sacrifices it).
		get_viewport().set_input_as_handled()
		cancel()
