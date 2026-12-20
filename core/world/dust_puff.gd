class_name DustPuff
extends Node3D
## A one-shot puff of dust where an actor lands after its hop-in. Frees itself when the particles are gone.

## One material per dust colour, shared by every puff: a new one each time made the renderer compile its shader again.
static var _materials: Dictionary[Color, StandardMaterial3D] = {}


## Puffs at [param at] (world position) under [param parent]. Skipped when the settings ask for no particles or 0 s.
static func spawn(parent: Node, at: Vector3, settings: FightCameraSettings) -> DustPuff:
	if parent == null or not parent.is_inside_tree() or settings == null:
		return null
	if settings.dust_particles <= 0 or settings.dust_seconds <= 0.0:
		return null
	var puff := DustPuff.new()
	parent.add_child(puff)
	puff.global_position = at + Vector3(0, 0.05, 0)
	puff._emit(settings)
	return puff


func _emit(settings: FightCameraSettings) -> void:
	var particles := CPUParticles3D.new()
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = settings.dust_particles
	particles.lifetime = settings.dust_seconds
	particles.direction = Vector3.UP
	particles.spread = 80.0
	particles.initial_velocity_min = 0.6
	particles.initial_velocity_max = 1.4
	particles.gravity = Vector3(0, -1.5, 0)
	particles.scale_amount_min = 0.5
	particles.scale_amount_max = 1.0
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	quad.material = _material(settings.dust_color)
	particles.mesh = quad
	add_child(particles)
	particles.emitting = true
	get_tree().create_timer(settings.dust_seconds + 0.2).timeout.connect(queue_free)


static func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.vertex_color_use_as_albedo = true
		mat.albedo_color = color
		_materials[color] = mat
	return _materials[color]
