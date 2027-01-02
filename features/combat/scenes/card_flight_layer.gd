class_name CardFlightLayer
extends Control
## The flights of played witch cards (SDD 9, card flights), drawn in the combat scene's own 2D layer: a small copy
## of the card lifts off its place in the sequence column and streaks to the enemy it hits (shrinking, with a
## trail), flies to the witch, or loops above the party; a sparkle burst fires on landing. The target's screen
## point is read from [member _point_of] every frame. Everything is pooled (at most [constant POOL] flights and
## bursts, each burst at most [constant CardFlightSettings.MAX_BURST_PARTICLES] particles: web Compatibility
## renderer). Purely cosmetic: it never decides when the hit lands, the scene waits for [method CardFlightPlan.land_time].
## Not [CardFlight] (the dungeon's reward flight).

## A flying spell page as plain blocks, on a grid of this size.
const SMALL_PAGE := Vector2(18, 25)
const SMALL_ART := Rect2(2, 4, 14, 10)
const SMALL_RIBBON := Rect2(1, 1, 3, 7)
const SMALL_PANEL := Rect2(2, 15, 14, 8)
const SOFT_DOT: Texture2D = preload("res://core/ui/juice/soft_dot.tres")
const ADDITIVE: CanvasItemMaterial = preload("res://core/ui/juice/additive.tres")
const POOL := 12
const CORNER := 8.0

class Flight:
	extends RefCounted
	var slot: int = CardFlightPlan.NO_SLOT
	var shape: int = CardFlightPlan.Shape.STREAK
	var seconds: float = 0.2
	var age: float = 0.0
	var start: Vector2
	var target: Vector2 = Vector2.INF
	var pos: Vector2
	var size: Vector2
	var start_size: Vector2
	var end_size: Vector2
	var colors: Array[Color] = []
	## The spell page look of the card, null for a card drawn in its colours.
	var page: CardPageLook
	## The card's kind, for the page's ribbon.
	var role: CardKindPalette.Role = CardKindPalette.Role.UTILITY
	var replay: bool = false
	var tier: int = 0
	var trail: Array[Vector2] = []
	## Seconds of the flight at which each trail point was laid.
	var trail_at: Array[float] = []
	var trail_max: int = 8
	var loop_centre: Vector2 = Vector2.ZERO
	var order: int = 0
	var emitter: int = -1

var _point_of: Callable
var _settings: CardFlightSettings
var _flights: Array[Flight] = []
var _emitters: Array[CPUParticles2D] = []
var _next_emitter: int = 0
var _order: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	for i: int in POOL:
		var p := CPUParticles2D.new()
		p.material = ADDITIVE
		p.texture = SOFT_DOT
		p.emitting = false
		p.one_shot = true
		p.explosiveness = 0.9
		p.local_coords = false
		p.spread = 180.0
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
		p.color_ramp = fade
		add_child(p)
		_emitters.append(p)


## [param point_of] is a Callable(slot) -> global Vector2 ([constant Vector2.INF] when unknown).
func setup(point_of: Callable, settings: CardFlightSettings) -> void:
	_point_of = point_of
	_settings = settings


func active_count() -> int:
	return _flights.size()


## Starts one card flight from [param from] (global rect of the card's entry) along every leg of [param plan].
func launch(plan: CardFlightPlan, from: Rect2, colors: Array[Color], tier: int,
		page: CardPageLook = null, role: CardKindPalette.Role = CardKindPalette.Role.UTILITY) -> void:
	if plan == null or plan.is_empty() or _settings == null or colors.is_empty():
		return
	var card_size: Vector2 = Vector2(CardView.SIZE)
	var first: float = _settings.start_scale(plan.replay, tier)
	var start_size: Vector2 = card_size * first
	var end_size: Vector2 = card_size * _settings.end_scale
	for leg: CardFlightPlan.Leg in plan.legs:
		if _flights.size() >= POOL:
			_finish(_flights[0])
		var f := Flight.new()
		f.slot = leg.slot
		f.shape = leg.shape
		f.seconds = maxf(leg.seconds, 0.001)
		f.start = from.get_center() if from.has_area() else _to_global(size * 0.5)
		f.pos = f.start
		f.start_size = start_size
		f.size = start_size
		f.end_size = end_size
		f.colors = colors
		f.page = page
		f.role = role
		f.replay = plan.replay
		f.tier = tier
		f.trail_max = maxi(_settings.trail_points(plan.replay, tier), 0)
		f.order = _order
		_order += 1
		f.target = _read(leg.slot, Vector2.INF)
		if leg.shape == CardFlightPlan.Shape.LOOP:
			f.loop_centre = _loop_centre()
		_flights.append(f)
	set_process(true)
	queue_redraw()


## Drops every flight and burst at once (scene exit, instant mode).
func clear() -> void:
	_flights.clear()
	for p: CPUParticles2D in _emitters:
		p.emitting = false
	queue_redraw()


func _process(delta: float) -> void:
	if _flights.is_empty():
		return
	var done: Array[Flight] = []
	for f: Flight in _flights:
		f.age += delta
		if f.shape != CardFlightPlan.Shape.LOOP:
			f.target = _read(f.slot, f.target)
			if not f.target.is_finite():
				done.append(f)
				continue
		var t: float = clampf(f.age / f.seconds, 0.0, 1.0)
		f.pos = _position_at(f, t)
		f.size = f.start_size.lerp(f.end_size, t)
		f.trail.append(f.pos)
		f.trail_at.append(f.age)
		# A trail is at most `trail_points` long and never older than half the flight, whatever the frame rate.
		while f.trail.size() > maxi(f.trail_max, 1) or (f.trail.size() > 1 and f.age - f.trail_at[0] > f.seconds * 0.5):
			f.trail.pop_front()
			f.trail_at.pop_front()
		if t >= 1.0:
			done.append(f)
	for f: Flight in done:
		if f.target.is_finite() or f.shape == CardFlightPlan.Shape.LOOP:
			_finish(f)
		else:
			_flights.erase(f)
	queue_redraw()


func _position_at(f: Flight, t: float) -> Vector2:
	if f.shape == CardFlightPlan.Shape.LOOP:
		return _loop_position(f, t)
	var end: Vector2 = f.target
	var mid: Vector2 = (f.start + end) * 0.5
	var lift: float = f.start.distance_to(end) * _settings.arc_height
	var control: Vector2 = mid + Vector2(0, -lift * 2.0)
	var e: float = t * t * (3.0 - 2.0 * t) if f.shape == CardFlightPlan.Shape.FLY_TO else t * t * 0.6 + t * 0.4
	return f.start.lerp(control, e).lerp(control.lerp(end, e), e)


## Utility: up to the loop centre, one full circle round it, a last glide back to the centre.
func _loop_position(f: Flight, t: float) -> Vector2:
	var radius: float = _settings.loop_radius * float(CardView.SIZE.y)
	var rise_end: float = 0.3
	if t < rise_end:
		var k: float = t / rise_end
		k = 1.0 - (1.0 - k) * (1.0 - k)
		var from_circle: Vector2 = f.loop_centre + Vector2(0, radius)
		return f.start.lerp(from_circle, k)
	var angle: float = (t - rise_end) / (1.0 - rise_end) * TAU
	return f.loop_centre + Vector2(sin(angle), cos(angle)) * radius


func _loop_centre() -> Vector2:
	var witch: Vector2 = _read(CombatStage.WITCH, Vector2.INF)
	var familiar: Vector2 = _read(CombatStage.FAMILIAR, Vector2.INF)
	var centre: Vector2 = size * 0.5
	if witch.is_finite() and familiar.is_finite():
		centre = (witch + familiar) * 0.5
	elif witch.is_finite():
		centre = witch
	elif familiar.is_finite():
		centre = familiar
	else:
		centre = _to_global(size * 0.5)
	return centre + Vector2(0, -_settings.loop_lift * float(CardView.SIZE.y))


## The global screen point of [param slot], or [param fallback] when the stage does not know it (any more).
func _read(slot: int, fallback: Vector2) -> Vector2:
	if slot == CardFlightPlan.NO_SLOT or not _point_of.is_valid():
		return fallback
	var point: Vector2 = _point_of.call(slot)
	return point if point.is_finite() else fallback


func _to_global(local: Vector2) -> Vector2:
	return get_global_transform_with_canvas() * local


func _to_local_point(global: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * global


## The flight lands (or dissolves): its burst fires and it leaves the pool.
func _finish(f: Flight) -> void:
	_flights.erase(f)
	var point: Vector2 = f.pos
	var n: int = _settings.burst_particles(f.replay, f.tier)
	if n <= 0:
		return
	var tint: Color = _settings.tier_tint(f.tier)
	var amount: float = _settings.tier_tint_amount if f.tier > 0 else 0.0
	var colours: Array[Color] = f.colors.slice(0, 2)
	var each: int = maxi(n / colours.size(), 1)
	for i: int in colours.size():
		_emit(point, each, colours[i].lerp(tint, amount).lightened(0.25), _settings.burst_size(f.replay, f.tier))


func _emit(at: Vector2, amount: int, color: Color, size_mult: float) -> void:
	var p: CPUParticles2D = _emitters[_next_emitter]
	_next_emitter = (_next_emitter + 1) % _emitters.size()
	p.emitting = false
	p.global_position = at
	p.amount = clampi(amount, 1, CardFlightSettings.MAX_BURST_PARTICLES)
	p.lifetime = _settings.burst_lifetime
	p.direction = Vector2(0, -1)
	p.gravity = Vector2(0, 220)
	p.initial_velocity_min = _settings.burst_speed * 0.4
	p.initial_velocity_max = _settings.burst_speed
	p.scale_amount_min = 0.5 * size_mult
	p.scale_amount_max = 0.9 * size_mult
	p.color = color
	p.restart()
	p.emitting = true


func _draw() -> void:
	for f: Flight in _flights:
		_draw_trail(f)
	for f: Flight in _flights:
		var rect := Rect2(_to_local_point(f.pos) - f.size * 0.5, f.size)
		if f.page != null:
			_draw_small_page(rect, f.page, f.role)
			continue
		CardFill.draw(self, rect, f.colors.slice(0, 2), CORNER * f.size.x / float(CardView.SIZE.x) * 2.0)
		draw_rect(rect, Color(1, 1, 1, 0.85), false, 2.0)


## A spell page too small for its face: white paper with the ribbon, the art and the text panel as plain blocks.
func _draw_small_page(rect: Rect2, page: CardPageLook, role: CardKindPalette.Role) -> void:
	var px: Vector2 = rect.size / SMALL_PAGE
	draw_rect(rect, page.small_outline)
	draw_rect(rect.grow(-maxf(px.x, 1.0)), page.small_paper)
	draw_rect(Rect2(rect.position + SMALL_ART.position * px, SMALL_ART.size * px), page.small_frame)
	page.draw_ribbon(self, Rect2(rect.position + SMALL_RIBBON.position * px, SMALL_RIBBON.size * px), role)
	draw_rect(Rect2(rect.position + SMALL_PANEL.position * px, SMALL_PANEL.size * px), page.small_panel)


func _draw_trail(f: Flight) -> void:
	var n: int = f.trail.size()
	if n < 2:
		return
	var width: float = f.start_size.x * _settings.trail_width
	for i: int in range(1, n):
		var k: float = float(i) / float(n - 1)
		var colour: Color = f.colors[(i % f.colors.size())] if f.colors.size() > 1 else f.colors[0]
		colour = colour.lightened(0.3)
		colour.a = k * 0.55
		draw_line(_to_local_point(f.trail[i - 1]), _to_local_point(f.trail[i]), colour, maxf(width * k, 1.0))
