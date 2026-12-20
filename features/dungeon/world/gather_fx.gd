class_name GatherFx
extends Node3D
## The effects of a gathering press (ADR gather-reactions-per-spot-kind-grant-when-the-animation-ends-flush-on-every-exit): Obi's magic bolt, the spot's particles
## (leaves, falling leaves, wood chips) and the poof when it vanishes, and their sounds. Everything is pooled and small
## (CPUParticles3D: the Compatibility renderer of the web and phone builds), so several presses may overlap. Tunables
## in [GatherFxSettings]. The [RoomWorld] makes one when its gathering is animated; it never plays in instant mode.

const SOFT_DOT: Texture2D = preload("res://core/ui/juice/soft_dot.tres")
const BOLT_POOL := 4
const PARTICLE_POOL := 6
const POOF_POOL := 4

var settings: GatherFxSettings

var _bolts: Array[MeshInstance3D] = []
var _bolt_tweens: Dictionary[MeshInstance3D, Tween] = {}
var _next_bolt: int = 0
var _chunks: Array[CPUParticles3D] = []
var _next_chunk: int = 0
var _poofs: Array[CPUParticles3D] = []
var _next_poof: int = 0
var _players: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _rng := RandomNumberGenerator.new()


func _init(fx_settings: GatherFxSettings = null) -> void:
	settings = fx_settings if fx_settings != null else GatherFxSettings.load_default()


func _ready() -> void:
	_rng.randomize()
	for i: int in BOLT_POOL:
		var bolt := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2.ONE
		bolt.mesh = quad
		bolt.material_override = _glow_material()
		bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bolt.visible = false
		add_child(bolt)
		_bolts.append(bolt)
	for i: int in PARTICLE_POOL:
		_chunks.append(_make_particles(false))
	for i: int in POOF_POOL:
		_poofs.append(_make_particles(true))
	var bus: StringName = settings.bus if AudioServer.get_bus_index(settings.bus) >= 0 else &"Master"
	for i: int in maxi(settings.voices, 1):
		var player := AudioStreamPlayer.new()
		player.bus = bus
		add_child(player)
		_players.append(player)


## A glowing bolt flies from [param from] to [param to] (world positions) in [param seconds], on an arc.
func bolt(from: Vector3, to: Vector3, fx: GatherKindFx, seconds: float) -> void:
	if _bolts.is_empty() or seconds <= 0.0:
		return
	var node: MeshInstance3D = _bolts[_next_bolt]
	_next_bolt = (_next_bolt + 1) % _bolts.size()
	var old: Tween = _bolt_tweens.get(node)
	if old != null and old.is_valid():
		old.kill()
	(node.material_override as StandardMaterial3D).albedo_color = fx.bolt_color
	node.scale = Vector3.ONE * fx.bolt_size
	node.global_position = from
	node.visible = true
	var tween: Tween = node.create_tween()
	_bolt_tweens[node] = tween
	tween.tween_method(_bolt_step.bind(node, from, to, fx.bolt_arc), 0.0, 1.0, seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(node, ^"scale", Vector3.ONE * fx.bolt_size * 2.2, 0.08)
	tween.tween_callback(node.hide)


## The spot's particles, from [param base] (the spot's foot, world) up to [param height] metres, tinted by [param tint].
func burst(base: Vector3, height: float, fx: GatherKindFx, tint: Color) -> void:
	if fx.particles <= 0 or _chunks.is_empty():
		return
	var p: CPUParticles3D = _chunks[_next_chunk]
	_next_chunk = (_next_chunk + 1) % _chunks.size()
	p.emitting = false
	p.global_position = base + Vector3(0, height * fx.particle_height, 0.15)
	p.amount = clampi(fx.particles, 1, 30)
	p.lifetime = fx.particle_seconds
	p.spread = fx.particle_spread
	p.gravity = fx.particle_gravity
	p.initial_velocity_min = fx.particle_speed.x
	p.initial_velocity_max = maxf(fx.particle_speed.y, fx.particle_speed.x)
	p.emission_box_extents = fx.particle_box
	p.scale_amount_min = fx.particle_size * 0.7
	p.scale_amount_max = fx.particle_size * 1.3
	p.color = fx.particle_color.lerp(tint, fx.tint_weight)
	p.restart()
	p.emitting = true


## The poof of a vanishing spot at [param base] (its foot), [param height] metres tall.
func poof(base: Vector3, height: float) -> void:
	if settings.poof_particles <= 0 or _poofs.is_empty():
		return
	var p: CPUParticles3D = _poofs[_next_poof]
	_next_poof = (_next_poof + 1) % _poofs.size()
	p.emitting = false
	p.global_position = base + Vector3(0, height * 0.45, 0.2)
	p.amount = clampi(settings.poof_particles, 1, 30)
	p.lifetime = settings.poof_seconds
	p.emission_box_extents = Vector3(0.25, height * 0.3, 0.1)
	p.scale_amount_min = settings.poof_size * 0.8
	p.scale_amount_max = settings.poof_size * 1.6
	p.color = settings.poof_color
	p.restart()
	p.emitting = true


## Plays [param stream] on a free voice of the SFX bus; [param jitter] changes the pitch at random, up or down.
func play(stream: AudioStream, volume_db: float, pitch: float = 1.0, jitter: float = 0.0) -> void:
	if stream == null or _players.is_empty():
		return
	var player: AudioStreamPlayer = _players[_next_voice]
	_next_voice = (_next_voice + 1) % _players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = maxf(pitch * (1.0 + _rng.randf_range(-jitter, jitter)), 0.05)
	player.play()


## Shows one of each effect at [param at] so their shaders are compiled before the first press; [method stop_all] ends
## it. Returns their materials (the next run's [GatherFx] needs the same shaders).
func warm_up(at: Vector3) -> Array[Material]:
	var kept: Array[Material] = [_bolts[0].material_override]
	_bolts[0].global_position = at
	_bolts[0].visible = true
	for p: CPUParticles3D in [_chunks[0], _poofs[0]]:
		p.global_position = at
		p.restart()
		p.emitting = true
		kept.append((p.mesh as QuadMesh).material)
	return kept


## Stops every bolt and particle at once (the room is cleared).
func stop_all() -> void:
	for node: MeshInstance3D in _bolts:
		var tween: Tween = _bolt_tweens.get(node)
		if tween != null and tween.is_valid():
			tween.kill()
		node.visible = false
	_bolt_tweens.clear()
	for p: CPUParticles3D in _chunks:
		p.emitting = false
	for p: CPUParticles3D in _poofs:
		p.emitting = false


func _bolt_step(t: float, node: MeshInstance3D, from: Vector3, to: Vector3, arc: float) -> void:
	node.global_position = from.lerp(to, t) + Vector3(0, sin(PI * t) * arc, 0)


func _make_particles(soft: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9 if not soft else 1.0
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3.UP
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if soft:
		p.spread = 180.0
		p.gravity = Vector3(0, 0.6, 0)
		p.initial_velocity_min = 0.3
		p.initial_velocity_max = 0.9
		p.damping_min = 1.0
		p.damping_max = 2.0
	else:
		# Leaves and chips tumble.
		p.angle_min = -180.0
		p.angle_max = 180.0
		p.angular_velocity_min = -360.0
		p.angular_velocity_max = 360.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.6, Color(1, 1, 1, 0.9))
	p.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE if soft else Vector2(1.0, 0.6)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = 3
	if soft:
		mat.albedo_texture = SOFT_DOT
	quad.material = mat
	p.mesh = quad
	add_child(p)
	return p


func _glow_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = SOFT_DOT
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.no_depth_test = true
	mat.render_priority = 5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat
