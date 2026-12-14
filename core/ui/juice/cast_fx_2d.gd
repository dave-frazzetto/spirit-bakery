class_name CastFx2D
extends Node2D
## The 2D twin of [CastFx3D] for the standalone Combat Test (no 3D stage, no Obi): the same three spells drawn
## from the witch's position with tweens and pooled CPU particle bursts. Tunables are in [CastSettings]
## (3D metres become pixels through [member CastSettings.pixels_per_metre]).

const SOFT_DOT: Texture2D = preload("res://core/ui/juice/soft_dot.tres")
const ADDITIVE: CanvasItemMaterial = preload("res://core/ui/juice/additive.tres")
const SPRITE_POOL := 10
const PARTICLE_POOL := 10

var _settings: CastSettings
var _sprites: Array[Sprite2D] = []
var _next_sprite: int = 0
var _particles: Array[CPUParticles2D] = []
var _next_particle: int = 0
var _tweens: Dictionary = {}
var _ring: Sprite2D
var _rng := RandomNumberGenerator.new()


func _init(settings: CastSettings = null) -> void:
	_settings = settings if settings != null else CastSettings.load_default()
	z_index = 50
	for i: int in SPRITE_POOL:
		_sprites.append(_make_sprite(SOFT_DOT))
	_ring = _make_sprite(CastSettings.ring_texture())
	for i: int in PARTICLE_POOL:
		var p := CPUParticles2D.new()
		p.material = ADDITIVE
		p.texture = SOFT_DOT
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 0.9
		p.local_coords = false
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
		p.color_ramp = fade
		add_child(p)
		_particles.append(p)


## Number of pooled nodes in use right now (tests).
func active_count() -> int:
	var n: int = int(_ring.visible)
	for s: Sprite2D in _sprites:
		n += int(s.visible)
	for p: CPUParticles2D in _particles:
		n += int(p.emitting)
	return n


## Plays one cast from [param from] (global position of the witch) at [param targets] (global positions).
func cast(from: Vector2, kind: int, targets: Array[Vector2], tier: int, duration: float) -> void:
	if duration <= 0.0:
		return
	var ppm: float = _settings.pixels_per_metre
	var scale_mult: float = _settings.tier_scale(tier)
	var glow_color: Color = _settings.tier_color(tier)
	_glow(from, _settings.tier_glow_size(tier) * ppm, glow_color, duration)
	match kind:
		CardData.Kind.DEFENSE:
			_ward(from, ppm, scale_mult, tier, duration)
		CardData.Kind.UTILITY:
			_burst(from + Vector2(0, 20), _settings.sparkle_particles, _settings.sparkle_color.lerp(glow_color, 0.25),
					0.7, _settings.sparkle_height * ppm * 0.9, 12.0, Vector2.ZERO, 7.0 * scale_mult, Vector2(0, -1), false)
		_:
			_attack(from, targets, ppm, scale_mult, tier, duration)
	if tier >= 2:
		_burst(from + Vector2(0, 30), _settings.fire_particles, Color(1.0, 0.55, 0.15), 0.55, ppm * 1.2, 25.0,
				Vector2(0, -90), 9.0, Vector2(0, -1), false)
	if tier >= 3:
		_burst(from + Vector2(0, -50), _settings.firework_particles, Color.WHITE, 0.8, ppm * 2.0, 180.0,
				Vector2(0, 160), 6.0, Vector2(0, -1), true)


func _attack(from: Vector2, targets: Array[Vector2], ppm: float, scale_mult: float, tier: int, duration: float) -> void:
	var color: Color = _settings.bolt_color.lerp(_settings.tier_color(tier), 0.35 if tier > 0 else 0.0)
	var travel: float = maxf(duration * _settings.bolt_travel, 0.02)
	var size: float = _settings.bolt_size * ppm * scale_mult
	var index: int = 0
	for end: Vector2 in targets:
		var sprite: Sprite2D = _take_sprite()
		_place(sprite, from, size, color, 0.0)
		var path := _track(sprite)
		path.tween_interval(duration * _settings.bolt_launch + 0.02 * index)
		index += 1
		path.tween_callback(_place.bind(sprite, from, size, color, 1.0))
		path.tween_property(sprite, ^"global_position", end, travel).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		path.tween_callback(_impact.bind(sprite, end, size, color, duration))


func _impact(sprite: Sprite2D, at: Vector2, size: float, color: Color, duration: float) -> void:
	var flash: float = maxf(duration * 0.35, 0.05)
	var fade := _track(sprite).set_parallel()
	fade.tween_property(sprite, ^"scale", Vector2.ONE * _sprite_scale(size * 2.6), flash)
	fade.tween_property(sprite, ^"modulate:a", 0.0, flash)
	fade.chain().tween_callback(func() -> void: sprite.visible = false)
	_burst(at, _settings.impact_particles, color, 0.35, 140.0, 180.0, Vector2(0, 220), 6.0, Vector2(0, -1), false)


func _ward(from: Vector2, ppm: float, scale_mult: float, tier: int, duration: float) -> void:
	var color: Color = _settings.ward_color.lerp(_settings.tier_color(tier), 0.3 if tier > 0 else 0.0)
	var diameter: float = _settings.ward_radius * 2.0 * ppm * scale_mult
	_ring.visible = true
	_ring.global_position = from
	_ring.scale = Vector2.ONE * diameter * 0.25 / 128.0
	_ring.modulate = Color(color, 0.0)
	var grow := _track(_ring).set_parallel()
	grow.tween_property(_ring, ^"scale", Vector2.ONE * diameter / 128.0, duration * 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	grow.tween_property(_ring, ^"modulate:a", 0.95, duration * 0.3)
	grow.chain().tween_property(_ring, ^"modulate:a", 0.0, duration * 0.7)
	grow.chain().tween_callback(func() -> void: _ring.visible = false)
	_burst(from, _settings.ward_particles, color, 0.5, 40.0, 20.0, Vector2.ZERO, 6.0, Vector2(0, -1), false)


func _glow(at: Vector2, size: float, color: Color, duration: float) -> void:
	var sprite: Sprite2D = _take_sprite()
	_place(sprite, at, size, color, 0.0)
	var t := _track(sprite)
	t.tween_property(sprite, ^"modulate:a", 0.75, duration * 0.35)
	t.tween_property(sprite, ^"modulate:a", 0.0, duration * 0.9)
	t.tween_callback(func() -> void: sprite.visible = false)


func _burst(at: Vector2, amount: int, color: Color, lifetime: float, speed: float, spread: float, gravity: Vector2,
		size: float, direction: Vector2, rainbow: bool) -> void:
	var p: CPUParticles2D = _particles[_next_particle]
	_next_particle = (_next_particle + 1) % _particles.size()
	p.emitting = false
	p.global_position = at
	p.amount = clampi(amount, 1, 30)
	p.lifetime = lifetime
	p.direction = direction
	p.spread = spread
	p.gravity = gravity
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.scale_amount_min = size * 0.05
	p.scale_amount_max = size * 0.09
	p.color = Color.from_hsv(_rng.randf(), 0.7, 1.0) if rainbow else color
	p.restart()
	p.emitting = true


func _make_sprite(texture: Texture2D) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.material = ADDITIVE
	sprite.visible = false
	add_child(sprite)
	return sprite


func _take_sprite() -> Sprite2D:
	var sprite: Sprite2D = _sprites[_next_sprite]
	_next_sprite = (_next_sprite + 1) % _sprites.size()
	return sprite


func _place(sprite: Sprite2D, at: Vector2, size: float, color: Color, alpha: float) -> void:
	sprite.visible = true
	sprite.global_position = at
	sprite.scale = Vector2.ONE * _sprite_scale(size)
	sprite.modulate = Color(color, alpha)


## Scale that draws a 32 px soft dot (or 128 px ring) about [param size] pixels wide.
func _sprite_scale(size: float) -> float:
	return size / 32.0


## A tween owned by a pooled node: the node's previous tween is killed first, so a reused node is never
## hidden or faded by an older cast.
func _track(node: Node) -> Tween:
	var old: Tween = _tweens.get(node)
	if old != null and old.is_valid():
		old.kill()
	var t: Tween = create_tween()
	_tweens[node] = t
	return t
