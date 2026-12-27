class_name GatherFx
extends Node3D
## The effects of a gathering press (ADR gather-reactions-per-spot-kind-grant-when-the-animation-ends-flush-on-every-exit): Obi's magic bolt, the spot's particles
## (leaves, falling leaves, wood chips) and the poof when it vanishes, all hard-stepped pixel strips ([PixelStrip]), and
## their sounds. Everything is pooled and small (CPUParticles3D: the Compatibility renderer of the web and phone builds), so several presses may overlap. Tunables
## in [GatherFxSettings]. The [RoomWorld] makes one when its gathering is animated; it never plays in instant mode.

const BOLT_POOL := 4
const PARTICLE_POOL := 6
const POOF_POOL := 4
const PARTICLE_PRIORITY := 3
## Seconds of a bolt's burst, and how many times it changes frame on its way.
const BURST_SECONDS := 0.08
const FLIGHT_STEPS := 6

var settings: GatherFxSettings

var _bolts: Array[Sprite3D] = []
var _bolt_tweens: Dictionary[Sprite3D, Tween] = {}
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
		var bolt: Sprite3D = PixelStrip.make_sprite()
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


## A bolt flies from [param from] to [param to] (world positions) in [param seconds], on an arc, and bursts.
func bolt(from: Vector3, to: Vector3, fx: GatherKindFx, seconds: float) -> void:
	if _bolts.is_empty() or seconds <= 0.0 or fx.bolt_strip == null:
		return
	var node: Sprite3D = _bolts[_next_bolt]
	_next_bolt = (_next_bolt + 1) % _bolts.size()
	var old: Tween = _bolt_tweens.get(node)
	if old != null and old.is_valid():
		old.kill()
	PixelStrip.show_strip(node, fx.bolt_strip)
	node.global_position = from
	var tween: Tween = node.create_tween()
	_bolt_tweens[node] = tween
	tween.tween_method(_bolt_step.bind(node, from, to, fx.bolt_arc), 0.0, 1.0, seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_method(_burst_step.bind(node), 0.0, 1.0, BURST_SECONDS)
	tween.tween_callback(node.hide)


## The spot's particles, from [param base] (the spot's foot, world) up to [param height] metres.
func burst(base: Vector3, height: float, fx: GatherKindFx) -> void:
	if fx.particles <= 0 or fx.particle_strip == null or _chunks.is_empty():
		return
	var p: CPUParticles3D = _chunks[_next_chunk]
	_next_chunk = (_next_chunk + 1) % _chunks.size()
	p.emitting = false
	p.global_position = base + Vector3(0, height * fx.particle_height, 0.15)
	p.mesh = PixelStrip.particle_mesh(fx.particle_strip, false, PARTICLE_PRIORITY)
	p.amount = clampi(fx.particles, 1, 30)
	p.lifetime = fx.particle_seconds
	p.spread = fx.particle_spread
	p.gravity = fx.particle_gravity
	p.initial_velocity_min = fx.particle_speed.x
	p.initial_velocity_max = maxf(fx.particle_speed.y, fx.particle_speed.x)
	p.emission_box_extents = fx.particle_box
	p.restart()
	p.emitting = true


## The poof of a vanishing spot at [param base] (its foot), [param height] metres tall.
func poof(base: Vector3, height: float) -> void:
	if settings.poof_particles <= 0 or settings.poof_strip == null or _poofs.is_empty():
		return
	var p: CPUParticles3D = _poofs[_next_poof]
	_next_poof = (_next_poof + 1) % _poofs.size()
	p.emitting = false
	p.global_position = base + Vector3(0, height * 0.45, 0.2)
	p.mesh = PixelStrip.particle_mesh(settings.poof_strip, false, PARTICLE_PRIORITY)
	p.amount = clampi(settings.poof_particles, 1, 30)
	p.lifetime = settings.poof_seconds
	p.emission_box_extents = Vector3(0.25, height * 0.3, 0.1)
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
	if settings.tree != null and settings.tree.bolt_strip != null:
		PixelStrip.show_strip(_bolts[0], settings.tree.bolt_strip)
		_bolts[0].global_position = at
	if settings.poof_strip == null:
		return []
	# Leaves, chips and the poof share one shader.
	var mesh: QuadMesh = PixelStrip.particle_mesh(settings.poof_strip, false, PARTICLE_PRIORITY)
	_poofs[0].mesh = mesh
	_poofs[0].global_position = at
	_poofs[0].restart()
	_poofs[0].emitting = true
	return [mesh.material]


## Stops every bolt and particle at once (the room is cleared).
func stop_all() -> void:
	for node: Sprite3D in _bolts:
		var tween: Tween = _bolt_tweens.get(node)
		if tween != null and tween.is_valid():
			tween.kill()
		node.visible = false
	_bolt_tweens.clear()
	for p: CPUParticles3D in _chunks:
		p.emitting = false
	for p: CPUParticles3D in _poofs:
		p.emitting = false


func _bolt_step(t: float, node: Sprite3D, from: Vector3, to: Vector3, arc: float) -> void:
	node.global_position = from.lerp(to, t) + Vector3(0, sin(PI * t) * arc, 0)
	node.frame = PixelStrip.frame_at(t, FLIGHT_STEPS) % maxi(_flight_frames(node), 1)


func _burst_step(t: float, node: Sprite3D) -> void:
	var flying: int = _flight_frames(node)
	node.frame = flying + PixelStrip.frame_at(t, node.hframes - flying)


## The first half of a bolt's frames; the others are its burst.
func _flight_frames(node: Sprite3D) -> int:
	return floori(node.hframes * 0.5)


func _make_particles(puff: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9 if not puff else 1.0
	p.emitting = false
	p.local_coords = false
	p.direction = Vector3.UP
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if puff:
		p.spread = 180.0
		p.gravity = Vector3(0, 0.6, 0)
		p.initial_velocity_min = 0.3
		p.initial_velocity_max = 0.9
		p.damping_min = 1.0
		p.damping_max = 2.0
	PixelStrip.play_in_particles(p)
	add_child(p)
	return p
