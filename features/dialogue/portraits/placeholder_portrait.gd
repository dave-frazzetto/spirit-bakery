@tool
class_name PlaceholderPortrait
extends DialogicPortrait
## Dialogic portrait that draws a labelled coloured block through [ArtView]
## (placeholder art, SDD 11.3), with the features of its [member look] on top. Real art = set [member texture] on a portrait in
## the character's .dch (export override), no logic change.
## The root node is the portrait's bottom-centre pivot, as Dialogic expects.

## Name drawn on the block.
@export var label_text: String = "Character"
## Block colour.
@export var color: Color = Color(0.5, 0.5, 0.7)
## Eyes, hat, hair, ears... drawn on the placeholder block; hidden once [member texture] is set.
@export var look: PortraitFeatures.Look = PortraitFeatures.Look.NONE
## Real portrait art; empty = placeholder block.
@export var texture: Texture2D
## Pixel art: above 0 the texture is drawn at its own size times this whole number, with nearest filtering, and
## [member portrait_size] is ignored (the witch's 64x80 faces at 5). 0 = fit the texture into [member portrait_size].
@export_range(0, 12) var pixel_scale: int = 0
## Size of the portrait in pixels.
@export var portrait_size: Vector2 = Vector2(340, 640)
## Brightness of the portrait when its character is not the one speaking.
@export_range(0.2, 1.0) var dimmed_brightness: float = 0.6

@onready var _art: ArtView = $Art
@onready var _features: PortraitFeatures = $Art/Features


func _ready() -> void:
	_apply()


func _update_portrait(passed_character: DialogicCharacter, passed_portrait: String) -> void:
	apply_character_and_portrait(passed_character, passed_portrait)
	if is_node_ready():
		_apply()


func _get_covered_rect() -> Rect2:
	return Rect2(_art_position(), _art_size())


func _set_mirror(mirror: bool) -> void:
	if is_node_ready():
		_art.flip_h = mirror
		_features.flip_h = mirror


func _highlight() -> void:
	_art.modulate = Color.WHITE


func _unhighlight() -> void:
	_art.modulate = Color(dimmed_brightness, dimmed_brightness, dimmed_brightness, 1.0)


func _is_pixel_art() -> bool:
	return texture != null and pixel_scale > 0


func _art_size() -> Vector2:
	if _is_pixel_art():
		return texture.get_size() * float(pixel_scale)
	return portrait_size


func _art_position() -> Vector2:
	var art_size: Vector2 = _art_size()
	return Vector2(-art_size.x * 0.5, -art_size.y)


func _apply() -> void:
	_art.position = _art_position()
	_art.size = _art_size()
	_art.texture_filter = (
		CanvasItem.TEXTURE_FILTER_NEAREST if _is_pixel_art() else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	)
	_art.color = color
	_art.label_text = label_text
	_art.texture = texture
	_art.font_size = 40
	_features.size = portrait_size
	_features.body_color = color
	_features.look = look
	_features.visible = texture == null
