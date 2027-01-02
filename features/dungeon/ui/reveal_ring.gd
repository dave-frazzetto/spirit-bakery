class_name RevealRing
extends ColorRect
## A ring of light in hard pixels that opens once and goes (a rare card's landing, a newly found ingredient).

const SCENE_PATH := "res://features/dungeon/ui/reveal_ring.tscn"
## The ring fades in this many hard steps.
const FADE_STEPS := 4.0


## Opens a ring on [param parent] round [param at], up to [param width] pixels wide.
static func open(parent: Node, at: Vector2, colour: Color, width: float, seconds: float) -> void:
	var ring := (load(SCENE_PATH) as PackedScene).instantiate() as RevealRing
	ring.size = Vector2(width, width)
	ring.position = at - ring.size * 0.5
	parent.add_child(ring)
	var look := ring.material as ShaderMaterial
	look.set_shader_parameter(&"centre", ring.size * 0.5)
	look.set_shader_parameter(&"ring_color", colour)
	ring._set_width(width * 0.2)
	var tween: Tween = ring.create_tween().set_parallel()
	tween.tween_method(ring._set_width, width * 0.2, width, seconds).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_method(ring._set_fade, 1.0, 0.0, seconds).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.queue_free)


func _set_width(pixels: float) -> void:
	(material as ShaderMaterial).set_shader_parameter(&"radius", roundf(pixels * 0.5 / LevelRevealSettings.PIXEL))


func _set_fade(amount: float) -> void:
	modulate.a = ceilf(amount * FADE_STEPS) / FADE_STEPS
