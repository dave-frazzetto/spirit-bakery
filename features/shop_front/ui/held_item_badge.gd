class_name HeldItemBadge
extends PanelContainer
## What the witch carries in one hand on the shop front (PRD cafe-and-popularity FR-18, ADR
## the-cafe-shift-is-two-hands-trays-and-a-two-minute-clock): a small badge with the item's icon (an [ItemIcon], no
## name text), floating at her right or left side with a little bob. The HUD has one per hand; it lives above the
## guests' bubbles so it is never hidden; the shop front places it each frame.

## Seconds of one bob up and down.
@export_range(0.1, 5.0, 0.05) var bob_seconds: float = 1.2
## Pixels of the bob.
@export_range(0.0, 30.0, 0.5) var bob_pixels: float = 5.0

var _time: float = 0.0

@onready var _icon: ItemIcon = %Icon


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.mouse_filter = Control.MOUSE_FILTER_STOP  # hover / long press reads the name


## Shows [param item] (a [RecipeData] or [DrinkData]); [param jinxed] puts the jinxed wisp on it. Pops in when it changes.
func show_item(item: Resource, jinxed: bool = false) -> void:
	if visible and _icon.item == item and _icon.jinxed == jinxed:
		return
	_icon.jinxed = jinxed
	_icon.set_item(item)
	reset_size()
	visible = true
	scale = Vector2.ONE * 0.2
	create_tween().tween_property(self, ^"scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)


## Empty hands.
func clear() -> void:
	visible = false


## True when the carried pastry is a jinxed one.
func is_jinxed() -> bool:
	return visible and _icon.jinxed


## The item's name shown ("" with empty hands).
func item_name() -> String:
	return _icon.display_name() if visible else ""


## Puts the badge's centre on [param screen_point] (beside the witch's body).
func place(screen_point: Vector2) -> void:
	pivot_offset = size * 0.5
	var bob: float = (sin(_time * TAU / bob_seconds) * 0.5 + 0.5) * bob_pixels
	position = screen_point - Vector2(size.x * 0.5, size.y * 0.5 + bob)


func _process(delta: float) -> void:
	_time += delta
