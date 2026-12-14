class_name CastFx3D
extends Node3D
## Obi's spell effects in the world (placeholder style: tweens and pooled CPU particle bursts, no art; CPU
## particles run on the Compatibility renderer of the web build). A bolt flies from Obi to each target, a rune
## ring blooms around the witch, sparkles spiral up from Obi, and a tier glow / flames / fireworks escalate with
## the sequence length. Every node is built once and reused; each particle burst is at most 30 particles.
## Driven by [WorldCombatStage.play_cast]; tunables are in [CastSettings].

const SOFT_DOT: Texture2D = preload("res://core/ui/juice/soft_dot.tres")
const QUAD_POOL := 10
const PARTICLE_POOL := 10

## One particle burst's look.
class Burst:
	extends RefCounted
	var amount: int = 10
	var color: Color = Color.WHITE
	var lifetime: float = 0.4
	var speed_min: float = 0.5
	var speed_max: float = 1.5
	var direction: Vector3 = Vector3.UP
	var spread: float = 180.0
	var gravity: Vector3 = Vector3.ZERO
	var size: float = 0.12
	var orbit: float = 0.0
	var ring_radius: float = 0.0
	var rainbow: bool = false

var _settings: CastSettings
var _quads: Array[MeshInstance3D] = []
var _next_quad: int = 0
var _particles: Array[CPUParticles3D] = []
var _next_particle: int = 0
var _tweens: Dictionary = {}
var _ring: MeshInstance3D
var _rng := RandomNumberGenerator.new()


func _init(settings: CastSettings = null) -> void:
	_settings = settings if settings != null else CastSettings.load_default()
	name = &"CastFx"
	for i: int in QUAD_POOL:
		var quad := MeshInstance3D.new()
		quad.mesh = _quad_mesh(false)
		quad.material_override = _material(true, false)
		quad.visible = false
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(quad)
		_quads.append(quad)
	_ring = MeshInstance3D.new()
	_ring.mesh = _quad_mesh(true)
	_ring.material_override = _material(false, true)
	_ring.visible = false
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	var particle_material: StandardMaterial3D = _material(true, false, true)
	for i: int in PARTICLE_POOL:
		var p := CPUParticles3D.new()
		var mesh: QuadMesh = _quad_mesh(false)
		mesh.material = particle_material
		p.mesh = mesh
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 0.9
		p.local_coords = false
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
		p.color_ramp = fade
		var shrink := Curve.new()
		shrink.add_point(Vector2(0, 1))
		shrink.add_point(Vector2(1, 0.2))
		p.scale_amount_curve = shrink
		add_child(p)
		_particles.append(p)


## Number of pooled nodes in use right now (tests).
func active_count() -> int:
	var n: int = 0
	for quad: MeshInstance3D in _quads:
		n += int(quad.visible)
	for p: CPUParticles3D in _particles:
		n += int(p.emitting)
	return n + int(_ring.visible)


## Plays one cast. [param caster] is the actor Obi casts from, [param witch] the actor a ward surrounds.
func cast(caster: PlaceholderBillboard, witch: PlaceholderBillboard, kind: int, targets: Array[PlaceholderBillboard],
		tier: int, duration: float) -> void:
	if caster == null or duration <= 0.0:
		return
	var scale_mult: float = _settings.tier_scale(tier)
	var origin: Vector3 = _center(caster)
	_tier_glow(origin, tier, duration)
	match kind:
		CardData.Kind.DEFENSE:
			caster.play_spin(duration)
			_ward(witch if witch != null else caster, tier, scale_mult, duration)
		CardData.Kind.UTILITY:
			caster.play_rise(_settings.rise_height, duration)
			_sparkles(caster, tier, scale_mult)
		_:
			_attack(caster, targets, tier, scale_mult, duration)
	if tier >= 2:
		_flames(caster)
	if tier >= 3:
		_fireworks(origin + Vector3(0, 0.7, 0))


func _attack(caster: PlaceholderBillboard, targets: Array[PlaceholderBillboard], tier: int, scale_mult: float,
		duration: float) -> void:
	var first: PlaceholderBillboard = targets[0] if not targets.is_empty() else null
	var bob := Vector3(0, 0.15, 0)
	if first != null:
		var to: Vector3 = first.global_position - caster.global_position
		to.y = 0.0
		if to.length() > 0.05:
			bob = to.normalized() * _settings.bob_distance + Vector3(0, 0.1, 0)
	caster.play_hop(bob, duration)
	var color: Color = _settings.bolt_color.lerp(_settings.tier_color(tier), 0.35 if tier > 0 else 0.0)
	var launch: float = duration * _settings.bolt_launch
	var travel: float = maxf(duration * _settings.bolt_travel, 0.02)
	var muzzle: Vector3 = _center(caster) + bob * 0.6
	var index: int = 0
	for target: PlaceholderBillboard in targets:
		var end: Vector3 = _center(target)
		var delay: float = launch + 0.02 * index
		index += 1
		var quad: MeshInstance3D = _take_quad()
		_set_quad(quad, muzzle, _settings.bolt_size * scale_mult, color, 0.0)
		var path := _track(quad)
		path.tween_interval(delay)
		path.tween_callback(_set_quad.bind(quad, muzzle, _settings.bolt_size * scale_mult, color, 1.0))
		path.tween_property(quad, ^"global_position", end, travel).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		path.tween_callback(_impact.bind(quad, end, color, scale_mult, duration))


func _impact(quad: MeshInstance3D, at: Vector3, color: Color, scale_mult: float, duration: float) -> void:
	var flash_time: float = maxf(duration * 0.35, 0.05)
	var size: float = _settings.bolt_size * scale_mult
	var fade := _track(quad).set_parallel()
	fade.tween_property(quad, ^"scale", Vector3.ONE * size * 2.6, flash_time)
	fade.tween_property(quad.material_override, ^"albedo_color:a", 0.0, flash_time)
	fade.chain().tween_callback(func() -> void: quad.visible = false)
	var burst := Burst.new()
	burst.amount = _settings.impact_particles
	burst.color = color
	burst.lifetime = 0.35
	burst.speed_min = 0.6
	burst.speed_max = 1.8
	burst.size = 0.1 * scale_mult
	burst.gravity = Vector3(0, -2.0, 0)
	_emit(at, burst)


func _ward(witch: PlaceholderBillboard, tier: int, scale_mult: float, duration: float) -> void:
	var color: Color = _settings.ward_color.lerp(_settings.tier_color(tier), 0.3 if tier > 0 else 0.0)
	var radius: float = _settings.ward_radius * scale_mult
	var base: Vector3 = witch.global_position + Vector3(0, 0.06, 0)
	_ring.visible = true
	_ring.global_position = base
	_ring.scale = Vector3.ONE * radius * 0.5
	var mat: StandardMaterial3D = _ring.material_override as StandardMaterial3D
	mat.albedo_color = Color(color, 0.0)
	var grow := _track(_ring).set_parallel()
	grow.tween_property(_ring, ^"scale", Vector3.ONE * radius * 2.0, duration * 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_property(mat, ^"albedo_color:a", 0.95, duration * 0.3)
	grow.chain().tween_property(mat, ^"albedo_color:a", 0.0, duration * 0.7)
	grow.chain().tween_callback(func() -> void: _ring.visible = false)
	var runes := Burst.new()
	runes.amount = _settings.ward_particles
	runes.color = color
	runes.lifetime = 0.5
	runes.speed_min = 0.3
	runes.speed_max = 0.7
	runes.spread = 20.0
	runes.size = 0.1 * scale_mult
	runes.ring_radius = radius
	_emit(base, runes)


func _sparkles(caster: PlaceholderBillboard, tier: int, scale_mult: float) -> void:
	var burst := Burst.new()
	burst.amount = _settings.sparkle_particles
	burst.color = _settings.sparkle_color.lerp(_settings.tier_color(tier), 0.25 if tier > 0 else 0.0)
	burst.lifetime = 0.7
	burst.speed_min = _settings.sparkle_height * 0.8
	burst.speed_max = _settings.sparkle_height * 1.1
	burst.spread = 8.0
	burst.size = 0.09 * scale_mult
	burst.orbit = 1.2
	burst.ring_radius = 0.3
	_emit(caster.global_position + Vector3(0, 0.2, 0), burst)


func _tier_glow(at: Vector3, tier: int, duration: float) -> void:
	var quad: MeshInstance3D = _take_quad()
	var color: Color = _settings.tier_color(tier)
	_set_quad(quad, at, _settings.tier_glow_size(tier), color, 0.0)
	var mat: StandardMaterial3D = quad.material_override as StandardMaterial3D
	var t := _track(quad)
	t.tween_property(mat, ^"albedo_color:a", 0.75, duration * 0.35)
	t.tween_property(mat, ^"albedo_color:a", 0.0, duration * 0.9)
	t.tween_callback(func() -> void: quad.visible = false)


func _flames(caster: PlaceholderBillboard) -> void:
	var burst := Burst.new()
	burst.amount = _settings.fire_particles
	burst.color = Color(1.0, 0.55, 0.15)
	burst.lifetime = 0.55
	burst.speed_min = 0.8
	burst.speed_max = 1.6
	burst.spread = 25.0
	burst.size = 0.16
	burst.ring_radius = 0.3
	burst.gravity = Vector3(0, 1.0, 0)
	_emit(caster.global_position + Vector3(0, 0.1, 0), burst)


func _fireworks(at: Vector3) -> void:
	var burst := Burst.new()
	burst.amount = _settings.firework_particles
	burst.lifetime = 0.8
	burst.speed_min = 1.4
	burst.speed_max = 2.6
	burst.size = 0.1
	burst.gravity = Vector3(0, -2.5, 0)
	burst.rainbow = true
	_emit(at, burst)


func _emit(at: Vector3, burst: Burst) -> void:
	var p: CPUParticles3D = _particles[_next_particle]
	_next_particle = (_next_particle + 1) % _particles.size()
	p.emitting = false
	p.global_position = at
	p.amount = clampi(burst.amount, 1, 30)
	p.lifetime = burst.lifetime
	p.direction = burst.direction
	p.spread = burst.spread
	p.gravity = burst.gravity
	p.initial_velocity_min = burst.speed_min
	p.initial_velocity_max = burst.speed_max
	p.orbit_velocity_min = burst.orbit
	p.orbit_velocity_max = burst.orbit
	p.scale_amount_min = burst.size * 0.7
	p.scale_amount_max = burst.size * 1.2
	if burst.ring_radius > 0.0:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_height = 0.02
		p.emission_ring_radius = burst.ring_radius
		p.emission_ring_inner_radius = burst.ring_radius * 0.9
	else:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINT
	p.color = Color.from_hsv(_rng.randf(), 0.7, 1.0) if burst.rainbow else burst.color
	p.restart()
	p.emitting = true


func _take_quad() -> MeshInstance3D:
	var quad: MeshInstance3D = _quads[_next_quad]
	_next_quad = (_next_quad + 1) % _quads.size()
	return quad


func _set_quad(quad: MeshInstance3D, at: Vector3, size: float, color: Color, alpha: float) -> void:
	quad.visible = true
	quad.global_position = at
	quad.scale = Vector3.ONE * size
	(quad.material_override as StandardMaterial3D).albedo_color = Color(color, alpha)


## Middle of an actor's body.
func _center(actor: PlaceholderBillboard) -> Vector3:
	return actor.global_position + Vector3(0, actor.get_block_height() * 0.5, 0)


func _quad_mesh(flat: bool) -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	if flat:
		mesh.orientation = PlaneMesh.FACE_Y
	return mesh


func _material(billboard: bool, ring: bool, vertex_color: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = CastSettings.ring_texture() if ring else SOFT_DOT
	mat.no_depth_test = true
	mat.render_priority = 5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if vertex_color:
		mat.vertex_color_use_as_albedo = true
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.billboard_keep_scale = true
	elif billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
	return mat


## A tween owned by a pooled node: the node's previous tween is killed first, so a reused node is never
## hidden or faded by an older cast.
func _track(node: Node) -> Tween:
	var old: Tween = _tweens.get(node)
	if old != null and old.is_valid():
		old.kill()
	var t: Tween = create_tween()
	_tweens[node] = t
	return t
