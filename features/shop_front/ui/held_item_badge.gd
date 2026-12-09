class_name HeldItemBadge
extends PanelContainer
## What the witch carries on the shop front (PRD cafe-and-popularity FR-18): a small badge with the item's icon (an
## [ArtView]: the recipe's texture, else its placeholder colour) and name, floating above her head with a little
## bob. It lives in the HUD above the guests' bubbles so it is never hidden; the shop front places it each frame.

## Seconds of one bob up and down.
@export_range(0.1, 5.0, 0.05) var bob_seconds: float = 1.2
## Pixels of the bob.
@export_range(0.0, 30.0, 0.5) var bob_pixels: float = 5.0

var _time: float = 0.0

@onready var _icon: ArtView = %Icon
@onready var _name: Label = %ItemName


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows the item: [param texture] (null for the placeholder), [param color] and [param item_name]. Pops in when it
## changes.
func show_item(texture: Texture2D, color: Color, item_name: String) -> void:
	if visible and _name.text == item_name and _icon.color == color and _icon.texture == texture:
		return
	_icon.texture = texture
	_icon.color = color
	_name.text = item_name
	reset_size()
	visible = true
	scale = Vector2.ONE * 0.2
	create_tween().tween_property(self, ^"scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)


## Empty hands.
func clear() -> void:
	visible = false


## The item's name shown ("" with empty hands).
func item_name() -> String:
	return _name.text if visible else ""


## Puts the badge's bottom centre on [param screen_point] (above the witch's head).
func place(screen_point: Vector2) -> void:
	pivot_offset = Vector2(size.x * 0.5, size.y)
	var bob: float = (sin(_time * TAU / bob_seconds) * 0.5 + 0.5) * bob_pixels
	position = screen_point - Vector2(size.x * 0.5, size.y + bob)


func _process(delta: float) -> void:
	_time += delta
