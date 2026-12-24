class_name ItemIcon
extends Control
## One icon for an ingredient, a pastry (recipe) or a drink, with an optional "xN" count badge. Draws the item's art
## or, when it has none, its placeholder colour block. The tooltip is the display name (and a recipe's description);
## on touch a long press shows it as a bubble. An ingredient with an [IconAnimation] (substance) blinks. A jinxed
## pastry ([member jinxed], PRD pastry-time-timing-bar) wears the one shared wisp of purple smoke over its art.

## The icon was clicked or tapped.
signal pressed

enum IconSize { SMALL, MEDIUM, LARGE }

## Edge in pixels of each size; SMALL stays a finger-sized target.
const EDGES: Dictionary[int, float] = {IconSize.SMALL: 48.0, IconSize.MEDIUM: 72.0, IconSize.LARGE: 112.0}

@export var icon_size: IconSize = IconSize.MEDIUM:
	set(value):
		icon_size = value
		_apply_size()

## What is shown: an [IngredientData], [RecipeData] or [DrinkData].
var item: Resource
## The count in the badge; negative hides it.
var count: int = -1
## Replaces the "xN" badge text when not empty (e.g. "3/2"); set with [method set_badge_text].
var badge_override: String = ""
## Extra tooltip line under the name (e.g. "have 3, need 2"); set with [method set_badge_text].
var tip_suffix: String = ""
## Shows the jinxed wisp over the art and says "Jinxed" in the tooltip. Off by default.
var jinxed: bool = false:
	set(value):
		jinxed = value
		if is_node_ready():
			_refresh()

@onready var _art: ArtView = $Art
@onready var _badge: Label = $Badge
@onready var _blink: BlinkFrames = $Art/Blink
@onready var _wisp: TextureRect = $Wisp


func _ready() -> void:
	_apply_size()
	_refresh()


## Shows [param resource] with an "xN" badge when [param amount] is 0 or more.
func set_item(resource: Resource, amount: int = -1) -> void:
	item = resource
	count = amount
	if is_node_ready():
		_refresh()


## Shows [param text] in the badge instead of "xN" and [param tooltip_extra] as a second tooltip line.
## Call after [method set_item]; passing "" for both restores the default.
func set_badge_text(text: String, tooltip_extra: String = "") -> void:
	badge_override = text
	tip_suffix = tooltip_extra
	if is_node_ready():
		_refresh()


## The badge label, for colouring (the tint of a short ingredient).
func badge() -> Label:
	return _badge


func display_name() -> String:
	if item == null:
		return ""
	var value: Variant = item.get(&"display_name")
	return String(value) if value != null else ""


## Name, then a recipe's description.
func tip_text() -> String:
	var text: String = display_name()
	if jinxed and not text.is_empty():
		text = "Jinxed " + text
	if item is RecipeData and not (item as RecipeData).description.is_empty():
		text += "\n" + (item as RecipeData).description
	if not tip_suffix.is_empty():
		text += "\n" + tip_suffix
	return text


## The blink component, for tests and screenshots.
func blink() -> BlinkFrames:
	return _blink


## Touch mode's hover: a long press shows the name in a bubble.
func touch_long_pressed(at: Vector2) -> bool:
	var text: String = tip_text()
	if text.is_empty():
		return false
	InputMode.show_tooltip(text, at, self)
	return true


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed and not InputMode.gesture_consumed():
		pressed.emit()


func _apply_size() -> void:
	var edge: float = EDGES[icon_size]
	custom_minimum_size = Vector2(edge, edge)
	size = custom_minimum_size


func _refresh() -> void:
	var icon: Texture2D = null
	var color := Color(0.5, 0.5, 0.5)
	if item != null:
		icon = item.get(&"icon") as Texture2D
		var swatch: Variant = item.get(&"placeholder_color")
		if swatch is Color:
			color = swatch
	_art.texture = icon
	_art.color = color
	_art.label_text = display_name().left(1)
	_art.border_width = 2.0
	_blink.animation = (item as IngredientData).icon_animation if item is IngredientData else null
	tooltip_text = tip_text()
	_wisp.visible = jinxed
	_badge.visible = count >= 0 or not badge_override.is_empty()
	_badge.text = badge_override if not badge_override.is_empty() else "x%d" % count
