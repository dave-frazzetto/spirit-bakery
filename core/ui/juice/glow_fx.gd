class_name GlowFx
extends ColorRect
## A soft pulsing glow hugging the border of a rect (shared juice: combat sequence column, baking meter, results
## banner). Add it as a child of the control to glow around and call [method fit_around] with that control's size;
## the glow spills [code]margin[/code] px (a shader parameter) outside it. Each instance owns its material.


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Own copy: looks and sizes write shader parameters, and the scene's material is shared by every instance.
	material = material.duplicate()


func shader() -> ShaderMaterial:
	return material as ShaderMaterial


## Glow colour, strength and pulse speed (radians per second of the sine pulse).
func set_look(color: Color, intensity: float, pulse_speed: float) -> void:
	var mat: ShaderMaterial = shader()
	mat.set_shader_parameter(&"glow_color", color)
	mat.set_shader_parameter(&"intensity", intensity)
	mat.set_shader_parameter(&"pulse_speed", pulse_speed)


## Places the glow around a rect of [param target_size] whose top-left is this node's parent origin
## (or [param origin] inside the parent).
func fit_around(target_size: Vector2, origin: Vector2 = Vector2.ZERO) -> void:
	var margin: float = margin_px()
	position = origin - Vector2(margin, margin)
	size = target_size + Vector2(margin, margin) * 2.0
	shader().set_shader_parameter(&"size_px", size)


func margin_px() -> float:
	var value: Variant = shader().get_shader_parameter(&"margin") if material != null else null
	return float(value) if value != null else 26.0
