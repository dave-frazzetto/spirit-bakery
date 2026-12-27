class_name PixelStrip
extends RefCounted
## Hard-stepped pixel effects in the world (ADR `platform-effects-are-hard-stepped-pixel-strips`): a strip is a texture
## of square frames side by side, drawn at 32 px per metre in palette colours. An effect changes frame to grow or fade; it
## is never scaled, blurred or tinted. Used by [CastFx3D] and [GatherFx].

const PIXELS_PER_METRE := 32

## One particle mesh (and material) per strip, shared by every emitter: a new material compiles its shader again.
static var _meshes: Dictionary[Array, QuadMesh] = {}


## How many frames [param strip] holds.
static func frames(strip: Texture2D) -> int:
	return maxi(roundi(float(strip.get_width()) / maxi(strip.get_height(), 1)), 1)


## The frame showing at [param progress] (0 to 1) of [param count] frames.
static func frame_at(progress: float, count: int) -> int:
	return clampi(floori(progress * count), 0, maxi(count - 1, 0))


## The frame of a ring strip (frame k of n is k + 1 n-ths as wide as its square) nearest to [param radius] metres.
static func ring_frame(strip: Texture2D, radius: float) -> int:
	var count: int = frames(strip)
	var step: float = strip.get_height() * 0.5 / count
	return clampi(roundi(radius * PIXELS_PER_METRE / step) - 1, 0, count - 1)


## [param alpha] in thirds: a see-through drawing fades in hard steps too.
static func alpha_step(alpha: float) -> float:
	return ceilf(clampf(alpha, 0.0, 1.0) * 3.0 - 0.01) / 3.0


## A hidden, unlit sprite for strips: facing the camera and drawn over everything, or lying [param flat] on the floor.
static func make_sprite(flat: bool = false) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.pixel_size = 1.0 / PIXELS_PER_METRE
	sprite.shaded = false
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.render_priority = 5
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if flat:
		sprite.axis = Vector3.AXIS_Y
	else:
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.no_depth_test = true
	sprite.visible = false
	return sprite


static func show_strip(sprite: Sprite3D, strip: Texture2D, frame: int = 0) -> void:
	sprite.frame = 0
	sprite.texture = strip
	sprite.hframes = frames(strip)
	sprite.frame = frame
	sprite.modulate = Color.WHITE
	sprite.visible = true


## The mesh of particles that play [param strip] once in their life (see [method play_in_particles]).
static func particle_mesh(strip: Texture2D, over_everything: bool, priority: int) -> QuadMesh:
	var key: Array = [strip, over_everything, priority]
	if _meshes.has(key):
		return _meshes[key]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = strip
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.particles_anim_h_frames = frames(strip)
	mat.particles_anim_v_frames = 1
	mat.particles_anim_loop = false
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = over_everything
	mat.render_priority = priority
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * strip.get_height() / PIXELS_PER_METRE
	mesh.material = mat
	_meshes[key] = mesh
	return mesh


## Sets [param particles] up to play their strip once in their life, each starting a little further on.
static func play_in_particles(particles: CPUParticles3D) -> void:
	particles.anim_speed_min = 1.0
	particles.anim_speed_max = 1.0
	particles.anim_offset_min = 0.0
	particles.anim_offset_max = 0.2
