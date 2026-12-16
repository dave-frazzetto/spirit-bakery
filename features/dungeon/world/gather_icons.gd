class_name GatherIcons
extends Node3D
## A centred row of ingredient icons, each with a small "+N" or "xN" next to it, drawn in the 3D world (billboards when
## their parent is). Used for the gathering prompt and the float that rises when a press gives something. Icons come from
## the [IngredientData]; an ingredient with an [IconAnimation] blinks through [BlinkFrames]. No names: the data is the icon.

const ICON_HEIGHT := 0.42
const ENTRY_WIDTH := 0.95
const TEXT_COLOR := Color(1, 0.95, 0.7)

var _fallbacks: Dictionary[Color, Texture2D] = {}


## Shows one entry per ingredient: [param ingredients] and [param texts] go together ("+2", "x3").
func show_entries(ingredients: Array[IngredientData], texts: PackedStringArray) -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	var count: int = ingredients.size()
	for i: int in count:
		var x: float = (float(i) - (count - 1) * 0.5) * ENTRY_WIDTH
		_add_entry(ingredients[i], texts[i] if i < texts.size() else "", x)


func _add_entry(ingredient: IngredientData, text: String, x: float) -> void:
	var sprite := Sprite3D.new()
	sprite.texture = ingredient.icon if ingredient.icon != null else _fallback(ingredient.placeholder_color)
	sprite.pixel_size = ICON_HEIGHT / maxf(float(sprite.texture.get_height()), 1.0)
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.no_depth_test = true
	sprite.shaded = false
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.render_priority = 2
	sprite.position = Vector3(x - 0.2, 0, 0)
	add_child(sprite)
	if ingredient.icon_animation != null:
		var blink := BlinkFrames.new()
		blink.animation = ingredient.icon_animation
		sprite.add_child(blink)
	if text.is_empty():
		return
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.render_priority = 3
	label.modulate = TEXT_COLOR
	label.outline_size = 12
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.position = Vector3(x + 0.08, -0.04, 0)
	add_child(label)


func _fallback(color: Color) -> Texture2D:
	if not _fallbacks.has(color):
		var image := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
		image.fill(color)
		_fallbacks[color] = ImageTexture.create_from_image(image)
	return _fallbacks[color]
