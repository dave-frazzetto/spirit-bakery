class_name DragController
extends Node
## The one drag system of the combat scene. It owns the drag state (which hand card, the ghost that follows
## the pointer, which drop zone is under it) and reports upward with signals; it decides nothing about
## game rules. Zones are registered by id with a Control whose global rect (grown by optional margins) is
## the hit area; the first registered zone under the pointer wins, and hidden zones never take a drop.

## The ghost followed the pointer into or out of a zone ([param zone_id] is empty outside every zone).
signal hovered_zone_changed(hand_index: int, zone_id: StringName)
signal drag_started(hand_index: int)
## The card was released over [param zone_id] (empty = no zone, the card goes back to the hand).
signal dropped(hand_index: int, zone_id: StringName)

const CARD_SCENE: PackedScene = preload("res://core/ui/card_view.tscn")

## Opacity of the ghost card while it hovers a drop zone, so the zone's preview under it stays readable.
@export_range(0.0, 1.0) var ghost_alpha_over_zone: float = 0.25
## Opacity of the ghost card elsewhere.
@export_range(0.0, 1.0) var ghost_alpha: float = 0.92

## Node the ghost card is added to (a top-most overlay Control).
var ghost_layer: Control

var _zones: Dictionary[StringName, Control] = {}
## Per zone: how far the hit area reaches beyond its Control (left, top, right, bottom pixels).
var _margins: Dictionary[StringName, Vector4] = {}
## Areas where no drop happens even if a zone's (padded) area reaches them (the hand: releasing a card where it
## was picked up never plays it).
var _excluded: Array[Control] = []
var _ghost: CardView
var _hand_index: int = -1
var _hover_zone: StringName = &""
var _grab_offset: Vector2 = Vector2.ZERO


## [param margins] (left, top, right, bottom pixels) grows the hit area beyond [param area], for small areas
## such as the overlay badges (reaching down over the actor under them).
func register_zone(zone_id: StringName, area: Control, margins: Vector4 = Vector4.ZERO) -> void:
	_zones[zone_id] = area
	_margins[zone_id] = margins


## No zone takes a drop while the pointer is over [param area].
func exclude_area(area: Control) -> void:
	_excluded.append(area)


func unregister_zone(zone_id: StringName) -> void:
	_zones.erase(zone_id)
	_margins.erase(zone_id)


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


## Starts dragging [param card] from hand slot [param hand_index]; the ghost is centred on [param pointer].
func begin(hand_index: int, card: CardData, pointer: Vector2) -> void:
	cancel()
	_hand_index = hand_index
	_hover_zone = &""
	_ghost = CARD_SCENE.instantiate()
	_ghost.card = card
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.modulate = Color(1, 1, 1, ghost_alpha)
	_ghost.z_index = 50
	if ghost_layer != null:
		ghost_layer.add_child(_ghost)
	else:
		add_child(_ghost)
	_ghost.size = CardView.SIZE
	_shrink_ghost.call_deferred(_ghost)
	_grab_offset = -CardView.SIZE * 0.5
	move_to(pointer)
	drag_started.emit(hand_index)


## A freshly added card view lays out its wrapping labels at width 0 first and reports a huge minimum
## height; resetting the size one frame later lets it settle at the card size.
func _shrink_ghost(ghost: CardView) -> void:
	if is_instance_valid(ghost):
		ghost.reset_size()


func move_to(pointer: Vector2) -> void:
	if not is_dragging():
		return
	if _ghost != null:
		_ghost.global_position = pointer + _grab_offset
	var zone: StringName = zone_at(pointer)
	if zone != _hover_zone:
		_hover_zone = zone
		if _ghost != null:
			_ghost.modulate.a = ghost_alpha if zone == &"" else ghost_alpha_over_zone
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
	dropped.emit(index, &"")


func zone_at(pointer: Vector2) -> StringName:
	for area: Control in _excluded:
		if is_instance_valid(area) and area.is_visible_in_tree() and area.get_global_rect().has_point(pointer):
			return &""
	for zone_id: StringName in _zones:
		var area: Control = _zones[zone_id]
		if is_instance_valid(area) and area.is_visible_in_tree() and get_zone_rect(zone_id).has_point(pointer):
			return zone_id
	return &""


func _clear() -> void:
	_hand_index = -1
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null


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
