class_name CastFx3D
extends Node3D
## Obi's spell effects in the world: pooled sprites and CPU particle bursts (they run on the Compatibility renderer of
## the web build) that play hard-stepped pixel strips in palette colours ([PixelStrip]). The card itself flies in the combat scene's
## [CardFlightLayer]; here Obi keeps his body language (hop, spin, rise), a rune ring blooms around the witch when
## the card lands, and a tier glow / flames / fireworks escalate with the sequence length. Every node is built
## once and reused; each particle burst is at most 30 particles.
## Driven by [WorldCombatStage.play_cast]; tunables are in [CastSettings].

const GLOW_POOL := 10
const PARTICLE_POOL := 10

## One particle burst's look.
class Burst:
	extends RefCounted
	var amount: int = 10
	var strip: Texture2D
	var lifetime: float = 0.4
	var speed_min: float = 0.5
	var speed_max: float = 1.5
	var direction: Vector3 = Vector3.UP
	var spread: float = 180.0
	var gravity: Vector3 = Vector3.ZERO
	var ring_radius: float = 0.0


var _settings: CastSettings
var _glows: Array[Sprite3D] = []
var _next_glow: int = 0
var _particles: Array[CPUParticles3D] = []
var _next_particle: int = 0
var _tweens: Dictionary = {}
var _ring: Sprite3D
var _rng := RandomNumberGenerator.new()


func _init(settings: CastSettings = null) -> void:
	_settings = settings if settings != null else CastSettings.load_default()
	name = &"CastFx"
	for i: int in GLOW_POOL:
		var glow: Sprite3D = PixelStrip.make_sprite()
		add_child(glow)
		_glows.append(glow)
	# On the floor, behind whoever stands in front of it.
	_ring = PixelStrip.make_sprite(true)
	add_child(_ring)
	for i: int in PARTICLE_POOL:
		var p := CPUParticles3D.new()
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 0.9
		p.local_coords = false
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		PixelStrip.play_in_particles(p)
		add_child(p)
		_particles.append(p)


## Number of pooled nodes in use right now (tests).
func active_count() -> int:
	var n: int = 0
	for glow: Sprite3D in _glows:
		n += int(glow.visible)
	for p: CPUParticles3D in _particles:
		n += int(p.emitting)
	return n + int(_ring.visible)


## Shows one of each effect at [param at] so their shaders are compiled before the first cast. Returns their materials:
## a fight frees its [CastFx3D], so the caller keeps them (see [FirstUseWarmUp]). The engine keeps those of the sprites.
func warm_up(at: Vector3) -> Array[Material]:
	if _settings.tier_glow(0) != null:
		var glow: Sprite3D = _take_glow()
		PixelStrip.show_strip(glow, _settings.tier_glow(0))
		glow.global_position = at
	if _settings.ward_strip != null:
		PixelStrip.show_strip(_ring, _settings.ward_strip)
		_ring.global_position = at
	if _settings.flame_strip == null:
		return []
	var burst := Burst.new()
	burst.strip = _settings.flame_strip
	_emit(at, burst)
	return [PixelStrip.particle_mesh(_settings.flame_strip, true, 5).material]


## Plays one cast. [param caster] is the actor Obi casts from, [param witch] the actor a ward surrounds;
## the ward blooms [param landing_delay] seconds in, when the flying card lands.
func cast(caster: PlaceholderBillboard, witch: PlaceholderBillboard, kind: int, targets: Array[PlaceholderBillboard],
		tier: int, duration: float, landing_delay: float = 0.0) -> void:
	if caster == null or duration <= 0.0:
		return
	var scale_mult: float = _settings.tier_scale(tier)
	var origin: Vector3 = _center(caster)
	_show_glow(origin, tier, duration)
	match kind:
		CardData.Kind.DEFENSE:
			caster.play_spin(duration)
			var ward_at: PlaceholderBillboard = witch if witch != null else caster
			if landing_delay <= 0.0:
				_ward(ward_at, scale_mult, duration)
			else:
				var wait: Tween = create_tween()
				wait.tween_interval(landing_delay)
				wait.tween_callback(_ward.bind(ward_at, scale_mult, duration))
		CardData.Kind.UTILITY:
			caster.play_rise(_settings.rise_height, duration)
		_:
			_bob(caster, targets, duration)
	if tier >= 2:
		_flames(caster)
	if tier >= 3:
		_fireworks(origin + Vector3(0, 0.7, 0))


func _bob(caster: PlaceholderBillboard, targets: Array[PlaceholderBillboard], duration: float) -> void:
	var first: PlaceholderBillboard = targets[0] if not targets.is_empty() else null
	var bob := Vector3(0, 0.15, 0)
	if first != null:
		var to: Vector3 = first.global_position - caster.global_position
		to.y = 0.0
		if to.length() > 0.05:
			bob = to.normalized() * _settings.bob_distance + Vector3(0, 0.1, 0)
	caster.play_hop(bob, duration)


func _ward(witch: PlaceholderBillboard, scale_mult: float, duration: float) -> void:
	var radius: float = _settings.ward_radius * scale_mult
	var base: Vector3 = witch.global_position + Vector3(0, 0.06, 0)
	if _settings.ward_strip != null:
		PixelStrip.show_strip(_ring, _settings.ward_strip, PixelStrip.ring_frame(_settings.ward_strip, radius * 0.25))
		_ring.global_position = base
		_set_alpha(0.0, _ring)
		var grow := _track(_ring).set_parallel()
		grow.tween_method(_set_ring_radius, radius * 0.25, radius, duration * 0.8) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		grow.tween_method(_set_alpha.bind(_ring), 0.0, 1.0, duration * 0.3)
		grow.chain().tween_method(_set_alpha.bind(_ring), 1.0, 0.0, duration * 0.7)
		grow.chain().tween_callback(_ring.hide)
	var runes := Burst.new()
	runes.amount = _settings.ward_particles
	runes.strip = _settings.ward_spark_strip
	runes.lifetime = 0.5
	runes.speed_min = 0.3
	runes.speed_max = 0.7
	runes.spread = 20.0
	runes.ring_radius = radius
	_emit(base, runes)


func _set_ring_radius(radius: float) -> void:
	_ring.frame = PixelStrip.ring_frame(_settings.ward_strip, radius)


func _set_alpha(alpha: float, sprite: Sprite3D) -> void:
	sprite.modulate.a = PixelStrip.alpha_step(alpha)


func _show_glow(at: Vector3, tier: int, duration: float) -> void:
	var strip: Texture2D = _settings.tier_glow(tier)
	if strip == null:
		return
	var glow: Sprite3D = _take_glow()
	PixelStrip.show_strip(glow, strip)
	glow.global_position = at
	_set_alpha(0.0, glow)
	var t := _track(glow)
	t.tween_method(_set_alpha.bind(glow), 0.0, 1.0, duration * 0.35)
	t.tween_method(_set_alpha.bind(glow), 1.0, 0.0, duration * 0.9)
	t.tween_callback(glow.hide)


func _flames(caster: PlaceholderBillboard) -> void:
	var burst := Burst.new()
	burst.amount = _settings.fire_particles
	burst.strip = _settings.flame_strip
	burst.lifetime = 0.55
	burst.speed_min = 0.8
	burst.speed_max = 1.6
	burst.spread = 25.0
	burst.ring_radius = 0.3
	burst.gravity = Vector3(0, 1.0, 0)
	_emit(caster.global_position + Vector3(0, 0.1, 0), burst)


func _fireworks(at: Vector3) -> void:
	if _settings.firework_strips.is_empty():
		return
	var burst := Burst.new()
	burst.amount = _settings.firework_particles
	burst.strip = _settings.firework_strips[_rng.randi() % _settings.firework_strips.size()]
	burst.lifetime = 0.8
	burst.speed_min = 1.4
	burst.speed_max = 2.6
	burst.gravity = Vector3(0, -2.5, 0)
	_emit(at, burst)


func _emit(at: Vector3, burst: Burst) -> void:
	if burst.strip == null:
		return
	var p: CPUParticles3D = _particles[_next_particle]
	_next_particle = (_next_particle + 1) % _particles.size()
	p.emitting = false
	p.global_position = at
	p.mesh = PixelStrip.particle_mesh(burst.strip, true, 5)
	p.amount = clampi(burst.amount, 1, 30)
	p.lifetime = burst.lifetime
	p.direction = burst.direction
	p.spread = burst.spread
	p.gravity = burst.gravity
	p.initial_velocity_min = burst.speed_min
	p.initial_velocity_max = burst.speed_max
	if burst.ring_radius > 0.0:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_height = 0.02
		p.emission_ring_radius = burst.ring_radius
		p.emission_ring_inner_radius = burst.ring_radius * 0.9
	else:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINT
	p.restart()
	p.emitting = true


func _take_glow() -> Sprite3D:
	var glow: Sprite3D = _glows[_next_glow]
	_next_glow = (_next_glow + 1) % _glows.size()
	return glow


## Middle of an actor's body.
func _center(actor: PlaceholderBillboard) -> Vector3:
	return actor.global_position + Vector3(0, actor.get_block_height() * 0.5, 0)


## A tween owned by a pooled node: the node's previous tween is killed first, so a reused node is never
## hidden or faded by an older cast.
func _track(node: Node) -> Tween:
	var old: Tween = _tweens.get(node)
	if old != null and old.is_valid():
		old.kill()
	var t: Tween = create_tween()
	_tweens[node] = t
	return t
