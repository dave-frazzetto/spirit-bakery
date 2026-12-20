@tool
class_name Cauldron
extends Control
## Placeholder art for the kitchen's cauldron (PRD spell-book-planning FR-1): an iron pot on little legs over a fire,
## its brew glowing and bubbles rising from the surface while it is hot. Cold (today's baking done): no fire, no glow,
## no bubbles, a dull brew. Pure presentation: the kitchen calls [method set_hot]; it reads no game state.
## Everything is drawn in [method _draw] relative to the control's size, so it scales with the spot it sits in.
## With [member animated] off it is drawn once, static: no [method _process], no redraw loop, and [method pulse] /
## [method sputter] do nothing (Pastry Time's rhythm target, where any per-frame cost lags the beat).

## On: the owner calls [method advance] when it wants a new picture, instead of every frame.
var stepped: bool = false:
	set(value):
		stepped = value
		_refresh_processing()
## Animates (bubbles, flames, glow, ladle, [method pulse], [method sputter]). Off: drawn once, static, and it costs
## nothing per frame (the rhythm game's target cauldron).
@export var animated: bool = true:
	set(value):
		animated = value
		if not animated:
			_bubbles.clear()
			_clear_effects()
			_time = 0.0
			_ladle_phase = 0.0
		_refresh_processing()
		queue_redraw()
## Hot (bubbling) or cold.
@export var hot: bool = true:
	set(value):
		hot = value
		if not hot:
			_bubbles.clear()
		if not hot:
			_clear_effects()
		_refresh_processing()
		queue_redraw()
## A wooden ladle stirring the brew (the save indicator and the boot notice); the bakery's pot has none.
@export var ladle: bool = false:
	set(value):
		ladle = value
		_refresh_processing()
		queue_redraw()
## Text drawn on the pot's belly.
@export var label_text: String = "Cauldron":
	set(value):
		label_text = value
		queue_redraw()
@export var label_color: Color = Color(1.0, 0.9, 0.7):
	set(value):
		label_color = value
		queue_redraw()

@export_group("Shape")
## Pot width as a fraction of the control's height-limited size.
@export_range(0.3, 1.0, 0.01) var pot_width_ratio: float = 0.62
## Pot height as a fraction of the control's height.
@export_range(0.3, 1.0, 0.01) var pot_height_ratio: float = 0.72
## Fire / legs height as a fraction of the control's height.
@export_range(0.0, 0.4, 0.01) var base_height_ratio: float = 0.14

@export_group("Colours")
@export var pot_color: Color = Color(0.16, 0.14, 0.17)
@export var pot_shine_color: Color = Color(0.36, 0.33, 0.4)
@export var rim_color: Color = Color(0.26, 0.24, 0.28)
@export var brew_color: Color = Color(0.45, 0.95, 0.5)
@export var cold_brew_color: Color = Color(0.22, 0.3, 0.25)
@export var glow_color: Color = Color(0.5, 1.0, 0.55, 0.35)
@export var bubble_color: Color = Color(0.7, 1.0, 0.72, 0.85)
@export var flame_color: Color = Color(1.0, 0.55, 0.15)
@export var flame_core_color: Color = Color(1.0, 0.9, 0.4)
@export var log_color: Color = Color(0.38, 0.22, 0.12)
@export var ash_color: Color = Color(0.45, 0.43, 0.42)

@export_group("Ladle")
## Stirs back and forth per second.
@export_range(0.1, 4.0, 0.05) var ladle_speed: float = 0.9
## How far the ladle sweeps, as a fraction of the pot width.
@export_range(0.05, 0.6, 0.01) var ladle_sweep: float = 0.22
@export var ladle_color: Color = Color(0.62, 0.42, 0.22)
@export var ladle_bowl_color: Color = Color(0.45, 0.3, 0.15)

@export_group("Motion")
## Bubbles spawned per second while hot.
@export_range(0.0, 30.0, 0.5) var bubble_rate: float = 9.0
## Rise speed of a bubble, in control heights per second.
@export_range(0.05, 2.0, 0.01) var bubble_speed: float = 0.35
## How high bubbles rise above the brew, in control heights, before they pop.
@export_range(0.1, 2.0, 0.01) var bubble_rise: float = 0.7
## Glow and flame pulses per second.
@export_range(0.0, 5.0, 0.05) var pulse_speed: float = 1.2

@export_group("Pulse")
## Bubbles thrown up by one [method pulse] at strength 1.
@export_range(0, 60) var pulse_bubble_count: int = 12
## How fast the surge (glow, flames, lighter brew) and the flash fade after a pulse, per second.
@export_range(0.5, 20.0, 0.1) var pulse_decay: float = 3.5
## Extra glow radius and alpha at full surge, as a fraction of the normal glow.
@export_range(0.0, 3.0, 0.05) var pulse_glow_boost: float = 0.7
## Extra flame height at full surge, as a fraction of the normal height.
@export_range(0.0, 3.0, 0.05) var pulse_flame_boost: float = 0.7
## How much lighter the brew gets at full surge (0..1).
@export_range(0.0, 1.0, 0.05) var pulse_brew_lighten: float = 0.5
## Colour the pot and brew flash towards on a pulse.
@export var flash_color: Color = Color(1.0, 0.97, 0.8)
## How far the pot flashes towards [member flash_color] at full flash (0..1).
@export_range(0.0, 1.0, 0.05) var flash_mix: float = 0.3

@export_group("Sputter")
## Grey smoke puffs released by one [method sputter].
@export_range(0, 20) var sputter_puff_count: int = 4
## How much the flames shrink at the start of a sputter (0..1; 1 puts them out for an instant).
@export_range(0.0, 1.0, 0.05) var sputter_dip: float = 0.7
## How fast the flames recover, per second (a sputter lasts 1 / this).
@export_range(0.5, 20.0, 0.1) var sputter_decay: float = 3.0
@export var smoke_color: Color = Color(0.7, 0.68, 0.74, 0.75)
## Smoke rise speed in control heights per second, and how high it climbs before it fades.
@export_range(0.05, 2.0, 0.01) var smoke_speed: float = 0.3
@export_range(0.1, 2.0, 0.01) var smoke_rise: float = 0.55

## Live bubbles: x (fraction of the brew width, -1..1), rise (0..1), radius (px), wobble phase.
var _bubbles: Array[Vector4] = []
var _spawn_debt: float = 0.0
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _ladle_phase: float = 0.0
## 0..1 after a [method pulse]: boosts glow, flames and the brew, fades by itself.
var _surge: float = 0.0
## 0..1 after a [method sputter]: dips the flames, fades by itself.
var _sputter: float = 0.0
## 0..1 pot flash after a [method pulse].
var _flash: float = 0.0
## Live smoke puffs: x (fraction of the brew width, -1..1), rise (0..1), radius (px), wobble phase.
var _smoke: Array[Vector4] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_refresh_processing()


## Lights or puts out the fire under the pot.
func set_hot(value: bool) -> void:
	hot = value


func is_hot() -> bool:
	return hot


## Number of bubbles in the air right now (read by screenshots / checks).
func bubble_count() -> int:
	return _bubbles.size()


## A hit: bursts bubbles from the brew and flares the glow and flames for a moment while the pot flashes.
## Does nothing while cold. [param strength] scales the burst (1 = normal).
func pulse(strength: float = 1.0) -> void:
	if not hot or not animated:
		return
	strength = maxf(strength, 0.0)
	_surge = minf(maxf(_surge, strength), 2.0)
	_flash = minf(maxf(_flash, strength), 1.0)
	for i: int in roundi(pulse_bubble_count * strength):
		_bubbles.append(Vector4(_rng.randf_range(-0.8, 0.8), _rng.randf_range(0.0, 0.2), _rng.randf_range(6.0, 13.0),
				_rng.randf() * TAU))
	_refresh_processing()
	queue_redraw()


## A miss: the flames dip for a moment and a small puff of grey smoke rises from the brew. Does nothing while cold.
func sputter() -> void:
	if not hot or not animated:
		return
	_sputter = 1.0
	for i: int in sputter_puff_count:
		_smoke.append(Vector4(_rng.randf_range(-0.6, 0.6), -_rng.randf_range(0.0, 0.12), _rng.randf_range(14.0, 24.0),
				_rng.randf() * TAU))
	_refresh_processing()
	queue_redraw()


## True while a pulse or a sputter is still fading out.
func is_reacting() -> bool:
	return _surge > 0.0 or _sputter > 0.0 or _flash > 0.0 or not _smoke.is_empty()


func _clear_effects() -> void:
	_bubbles.clear()
	_smoke.clear()
	_surge = 0.0
	_sputter = 0.0
	_flash = 0.0


func _refresh_processing() -> void:
	set_process(animated and not stepped and (hot or ladle or is_reacting()))


func _process(delta: float) -> void:
	advance(delta)


## Moves the animation on by [param delta] seconds and redraws (by itself every frame, or by the owner: [member stepped]).
func advance(delta: float) -> void:
	_time += delta
	_ladle_phase += delta * TAU * ladle_speed
	_surge = maxf(_surge - pulse_decay * delta, 0.0)
	_flash = maxf(_flash - pulse_decay * delta, 0.0)
	_sputter = maxf(_sputter - sputter_decay * delta, 0.0)
	var smoke_step: float = smoke_speed * delta / maxf(smoke_rise, 0.01)
	for i: int in range(_smoke.size() - 1, -1, -1):
		var p: Vector4 = _smoke[i]
		p.y += smoke_step
		if p.y >= 1.0:
			_smoke.remove_at(i)
		else:
			_smoke[i] = p
	if not hot:
		queue_redraw()
		_refresh_processing()
		return
	_spawn_debt += bubble_rate * delta
	while _spawn_debt >= 1.0:
		_spawn_debt -= 1.0
		_bubbles.append(Vector4(_rng.randf_range(-0.8, 0.8), 0.0, _rng.randf_range(4.0, 10.0), _rng.randf() * TAU))
	var rise_step: float = bubble_speed * delta / maxf(bubble_rise, 0.01)
	for i: int in range(_bubbles.size() - 1, -1, -1):
		var b: Vector4 = _bubbles[i]
		b.y += rise_step
		if b.y >= 1.0:
			_bubbles.remove_at(i)
		else:
			_bubbles[i] = b
	queue_redraw()
	_refresh_processing()


func _draw() -> void:
	var h: float = size.y
	var pot_w: float = minf(size.x * 0.95, h * pot_width_ratio * 1.6)
	var pot_h: float = h * pot_height_ratio
	var base_h: float = h * base_height_ratio
	var cx: float = size.x * 0.5
	var pot_bottom: float = h - base_h
	var pot_top: float = pot_bottom - pot_h
	var rim_y: float = pot_top + pot_h * 0.12
	var pulse: float = 0.5 + 0.5 * sin(_time * TAU * pulse_speed)
	var surge: float = minf(_surge, 1.0)
	var flame_scale: float = (1.0 + pulse_flame_boost * _surge) * (1.0 - sputter_dip * _sputter)
	var body_color: Color = pot_color.lerp(flash_color, _flash * flash_mix)
	var body_shine: Color = pot_shine_color.lerp(flash_color, _flash * flash_mix)
	var body_rim: Color = rim_color.lerp(flash_color, _flash * flash_mix)

	# Glow behind the pot.
	if hot:
		var glow: Color = glow_color
		for i: int in 5:
			var r: float = pot_w * (0.36 + 0.08 * i) * (0.95 + 0.08 * pulse) * (1.0 + pulse_glow_boost * surge * 0.5)
			glow.a = minf(glow_color.a * (1.0 - i / 5.0) * 0.55 * (1.0 + pulse_glow_boost * surge), 1.0)
			draw_circle(Vector2(cx, rim_y), r, glow)

	# Fire (or cold ashes) between the legs.
	var fire_y: float = h - base_h * 0.15
	var log_w: float = pot_w * 0.55
	if hot:
		for i: int in 5:
			var fx: float = cx + (i - 2) * log_w * 0.18
			var flick: float = 0.75 + 0.25 * sin(_time * TAU * pulse_speed * 1.7 + i * 1.3)
			var fh: float = base_h * 1.3 * flick * (1.0 - absf(i - 2) * 0.18) * flame_scale
			_draw_flame(Vector2(fx, fire_y), log_w * 0.11, fh, flame_color)
			_draw_flame(Vector2(fx, fire_y), log_w * 0.06, fh * 0.6, flame_core_color)
	else:
		for i: int in 4:
			draw_circle(Vector2(cx + (i - 1.5) * log_w * 0.16, fire_y - 2.0), log_w * 0.07, ash_color)
	draw_line(Vector2(cx - log_w * 0.5, fire_y), Vector2(cx + log_w * 0.5, fire_y - base_h * 0.25), log_color, base_h * 0.22)
	draw_line(Vector2(cx - log_w * 0.5, fire_y - base_h * 0.25), Vector2(cx + log_w * 0.5, fire_y), log_color.darkened(0.2), base_h * 0.22)

	# Legs.
	for side: float in [-1.0, 1.0]:
		var leg_top := Vector2(cx + side * pot_w * 0.32, pot_bottom - pot_h * 0.12)
		var leg_bottom := Vector2(cx + side * pot_w * 0.38, h - 2.0)
		draw_line(leg_top, leg_bottom, pot_color, maxf(pot_w * 0.05, 3.0))

	# Belly: a squashed circle below the rim.
	var belly_center := Vector2(cx, pot_top + pot_h * 0.55)
	var belly := _ellipse(belly_center, Vector2(pot_w * 0.5, pot_h * 0.47), 40)
	draw_colored_polygon(belly, body_color)
	var shine := _ellipse(belly_center + Vector2(-pot_w * 0.22, -pot_h * 0.08), Vector2(pot_w * 0.07, pot_h * 0.2), 20)
	draw_colored_polygon(shine, body_shine)

	# Rim and brew surface.
	var rim_r := Vector2(pot_w * 0.47, pot_h * 0.11)
	draw_colored_polygon(_ellipse(Vector2(cx, rim_y), rim_r, 40), body_rim)
	var brew: Color = brew_color.lerp(brew_color.lightened(0.25), pulse * 0.6) if hot else cold_brew_color
	if _surge > 0.0:
		brew = brew.lerp(brew.lightened(0.5), surge * pulse_brew_lighten).lerp(flash_color, _flash * flash_mix * 0.5)
	draw_colored_polygon(_ellipse(Vector2(cx, rim_y + 2.0), rim_r * Vector2(0.86, 0.62), 40), brew)
	draw_polyline(_ellipse(Vector2(cx, rim_y), rim_r, 40, true), pot_shine_color, 2.0, true)

	# Bubbles: blobs swelling on the surface, and bubbles rising from it.
	if hot:
		for i: int in 4:
			var phase: float = fmod(_time * pulse_speed * 0.9 + i * 0.27, 1.0)
			var bx: float = cx + (float(i) - 1.5) * rim_r.x * 0.42
			var blob: Color = brew.lightened(0.35)
			blob.a = 1.0 - phase
			draw_circle(Vector2(bx, rim_y + 1.0 - phase * 4.0), 3.0 + phase * 7.0, blob)
		var rise_px: float = h * bubble_rise
		for b: Vector4 in _bubbles:
			var wobble: float = sin(b.w + b.y * 9.0) * pot_w * 0.03
			var pos := Vector2(cx + b.x * rim_r.x * 0.8 + wobble, rim_y - b.y * rise_px)
			var r: float = b.z * (0.8 + b.y * 0.7)
			var c: Color = bubble_color
			c.a *= 1.0 - b.y * b.y
			var fill: Color = c
			fill.a *= 0.3
			draw_circle(pos, r, fill)
			draw_arc(pos, r, 0.0, TAU, 20, c, 2.5, true)
			draw_circle(pos + Vector2(-r * 0.35, -r * 0.35), maxf(r * 0.22, 1.0), Color(1, 1, 1, c.a))

	# Smoke from a sputter: grey puffs swelling and fading as they rise.
	for p: Vector4 in _smoke:
		if p.y < 0.0:
			continue
		var puff := Vector2(cx + p.x * rim_r.x * 0.7 + sin(p.w + p.y * 6.0) * pot_w * 0.04, rim_y - p.y * h * smoke_rise)
		var smoke: Color = smoke_color
		smoke.a *= 1.0 - p.y
		draw_circle(puff, p.z * (0.7 + p.y * 1.3), smoke)

	if ladle:
		_draw_ladle(cx, rim_y, pot_w, rim_r)

	# Label on the belly.
	if not label_text.is_empty():
		var font: Font = get_theme_default_font()
		var y: float = belly_center.y + font.get_ascent(TextStyle.px(TextStyle.Role.BUTTON)) * 0.5
		draw_string(font, Vector2(0.0, y), label_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, TextStyle.px(TextStyle.Role.BUTTON), label_color)


## The handle runs from a pivot above and right of the pot to a tip that sweeps across the brew surface.
func _draw_ladle(cx: float, rim_y: float, pot_w: float, rim_r: Vector2) -> void:
	var pivot := Vector2(cx + pot_w * 0.42, rim_y - size.y * 0.35)
	var tip := Vector2(cx + sin(_ladle_phase) * ladle_sweep * pot_w,
			rim_y + rim_r.y * 0.1 + cos(_ladle_phase) * rim_r.y * 0.25)
	draw_line(pivot, tip, ladle_color, maxf(pot_w * 0.035, 3.0), true)
	draw_circle(tip, maxf(pot_w * 0.055, 4.0), ladle_bowl_color)
	draw_circle(tip + Vector2(0.0, -1.0), maxf(pot_w * 0.035, 2.5), ladle_color.darkened(0.15))


func _draw_flame(base: Vector2, half_width: float, height: float, color: Color) -> void:
	var pts := PackedVector2Array([
		base + Vector2(-half_width, 0.0),
		base + Vector2(-half_width * 0.6, -height * 0.45),
		base + Vector2(0.0, -height),
		base + Vector2(half_width * 0.6, -height * 0.45),
		base + Vector2(half_width, 0.0),
	])
	draw_colored_polygon(pts, color)


func _ellipse(center: Vector2, radius: Vector2, points: int, closed: bool = false) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count: int = points + 1 if closed else points
	for i: int in count:
		var a: float = TAU * float(i) / float(points)
		out.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	return out
