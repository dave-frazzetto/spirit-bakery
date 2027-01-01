@tool
class_name Cauldron
extends Control
## Placeholder art for the kitchen's cauldron (PRD spell-book-planning FR-1): an iron pot on little legs over a fire,
## its brew glowing and bubbles rising from the surface while it is hot. Cold (today's baking done): no fire, no glow,
## no bubbles, a dull brew. Pure presentation: the kitchen calls [method set_hot]; it reads no game state.
## Everything is drawn in [method _draw] relative to the control's size, so it scales with the spot it sits in. It is
## redrawn every frame, so what moves is collected in two [ShapeBatch]es: the pot with its fire, and the bubbles.
##
## The brew is green, the jinx red (ADR red-marks-the-parasite-and-danger-green-is-the-brew-purple-and-white-are-the-witch-s). Pastry Time drives the rest of it: the ladle from the player's
## stirring ([method drive_ladle]), a red jinx bleeding in ([member jinx_mix]), a ring of light around the rim
## ([member charge_ring], [method flash_ring]) and a harder boil ([member boil]).
##
## With [member animated] off it is drawn once, static: no [method _process], no redraw loop, and [method pulse] /
## [method sputter] do nothing (e.g. a cauldron that only decorates a still screen).

## On: the owner calls [method advance] when it wants a new picture, instead of every frame.
var stepped: bool = false:
	set(value):
		stepped = value
		_refresh_processing()
## Animates (bubbles, flames, glow, ladle, [method pulse], [method sputter]). Off: drawn once, static, and it costs
## nothing per frame.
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

## 0..1: red bleeds into the brew, its glow and bubbles, and red smoke curls up; at 1 the whole pot is red.
var jinx_mix: float = 0.0:
	set(value):
		value = clampf(value, 0.0, 1.0)
		if value != jinx_mix:
			jinx_mix = value
			_refresh_processing()
			queue_redraw()
## 0..1: how much harder than usual the brew bubbles.
var boil: float = 0.0:
	set(value):
		boil = clampf(value, 0.0, 1.0)
## 0..1: the witch's magic spreads through the brew from its middle (the hexes stage's flare); at 1 the brew, the glow
## and the bubbles are [member magic_brew_color] and its kin.
var magic_mix: float = 0.0:
	set(value):
		value = clampf(value, 0.0, 1.0)
		if value != magic_mix:
			magic_mix = value
			queue_redraw()
## True draws the ring's faint track around the rim, so [member charge_ring] has something to fill.
var ring_shown: bool = false:
	set(value):
		ring_shown = value
		queue_redraw()
## 0..1: the fill of the ring of light around the rim, clockwise from the back.
var charge_ring: float = 0.0:
	set(value):
		value = clampf(value, 0.0, 1.0)
		if value != charge_ring:
			charge_ring = value
			queue_redraw()
## True draws the ring in [member ring_drain_color] (it is running back).
var ring_draining: bool = false:
	set(value):
		if value != ring_draining:
			ring_draining = value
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
## Green base.
@export var brew_color: Color = Color(0.561, 0.851, 0.169)
## Green shadow: the dull brew of a cold pot.
@export var cold_brew_color: Color = Color(0.169, 0.541, 0.294)
## Green base, see-through.
@export var glow_color: Color = Color(0.561, 0.851, 0.169, 0.45)
## Green light.
@export var bubble_color: Color = Color(0.882, 0.969, 0.416, 0.9)
@export var flame_color: Color = Color(1.0, 0.55, 0.15)
@export var flame_core_color: Color = Color(1.0, 0.9, 0.4)
@export var log_color: Color = Color(0.38, 0.22, 0.12)
@export var ash_color: Color = Color(0.45, 0.43, 0.42)

@export_group("Jinx")
## What the brew turns to at [member jinx_mix] 1 (Parasite red base).
@export var jinx_brew_color: Color = Color(0.878, 0.251, 0.227)
## The glow of a jinxed brew (Parasite red shadow, see-through).
@export var jinx_glow_color: Color = Color(0.639, 0.122, 0.2, 0.6)
## Bubbles of a jinxed brew (Parasite red light).
@export var jinx_bubble_color: Color = Color(1.0, 0.541, 0.4, 0.9)
## The curls of smoke rising from a jinxed brew (Parasite red base).
@export var jinx_smoke_color: Color = Color(0.878, 0.251, 0.227, 0.55)
## What the iron of the pot turns towards as the jinx fills (Parasite red dark).
@export var jinx_pot_color: Color = Color(0.361, 0.071, 0.157)
## How far the pot turns red at [member jinx_mix] 1 (it starts late: the cube of the mix).
@export_range(0.0, 1.0, 0.05) var jinx_pot_mix: float = 0.85
## Red curls per second at [member jinx_mix] 1.
@export_range(0.0, 40.0, 0.5) var jinx_smoke_rate: float = 14.0

## Where the red blots bleed from, on the brew's surface: x, y (-1..1 from its middle) and z, the size each would
## reach at [member jinx_mix] 1.
@export var bleed_blots: Array[Vector3] = [Vector3(-0.5, 0.1, 0.6), Vector3(0.45, -0.2, 0.62), Vector3(0.1, 0.35, 0.65),
		Vector3(-0.1, -0.3, 0.55), Vector3(0.66, 0.2, 0.4)]

@export_group("Magic")
## Witch purple base.
@export var magic_brew_color: Color = Color(0.541, 0.322, 0.8)
## Witch purple base, see-through.
@export var magic_glow_color: Color = Color(0.541, 0.322, 0.8, 0.45)
## Witch purple light.
@export var magic_bubble_color: Color = Color(0.765, 0.608, 0.941, 0.9)

@export_group("Charge ring")
## Moonlight yellow base.
@export var ring_color: Color = Color(1.0, 0.824, 0.247)
## Moonlight yellow light: the ring's bright core and the flash of a full one.
@export var ring_core_color: Color = Color(1.0, 0.949, 0.651)
## Moonlight yellow shadow: the ring while it drains.
@export var ring_drain_color: Color = Color(0.878, 0.604, 0.122)
## Witch white dark, see-through: the empty part of the ring.
@export var ring_track_color: Color = Color(0.498, 0.478, 0.659, 0.35)
## The ring's size as a multiple of the rim.
@export_range(1.0, 1.6, 0.01) var ring_radius_ratio: float = 1.17
## The ring's thickness as a fraction of the pot's width.
@export_range(0.005, 0.1, 0.005) var ring_width_ratio: float = 0.032
## Seconds the flash of a full ring takes to fade.
@export_range(0.1, 2.0, 0.05) var ring_flash_sec: float = 0.45

@export_group("Boil")
## Extra bubbles at [member boil] 1, as a share of [member bubble_rate].
@export_range(0.0, 6.0, 0.1) var boil_bubble_boost: float = 2.2
## Extra bubble speed and size at [member boil] 1, as a share of the usual.
@export_range(0.0, 2.0, 0.05) var boil_speed_boost: float = 0.6

@export_group("Ladle")
## Stirs back and forth per second.
@export_range(0.1, 4.0, 0.05) var ladle_speed: float = 0.9
## How far the ladle sweeps, as a fraction of the pot width.
@export_range(0.05, 0.6, 0.01) var ladle_sweep: float = 0.22
@export var ladle_color: Color = Color(0.62, 0.42, 0.22)
@export var ladle_bowl_color: Color = Color(0.45, 0.3, 0.15)
## Radius of the driven ladle's circle ([method drive_ladle]), as a fraction of the brew's width and depth.
@export var ladle_orbit_ratio: Vector2 = Vector2(0.55, 0.45)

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

## The pot's outlines as triangles, with a radius (the flame: half width and height) of 1.
static var _round: PackedVector2Array = ShapeBatch.fan(ShapeBatch.circle(40))
static var _shine: PackedVector2Array = ShapeBatch.fan(ShapeBatch.circle(20))
static var _blot: PackedVector2Array = ShapeBatch.fan(ShapeBatch.circle(28))
static var _flame: PackedVector2Array = ShapeBatch.fan([Vector2(-1, 0), Vector2(-0.6, -0.45), Vector2(0, -1),
		Vector2(0.6, -0.45), Vector2(1, 0)])

var _shapes := ShapeBatch.new()
var _bubble_shapes := ShapeBatch.new()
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
## Live red curls of the jinx, like [member _smoke].
var _curls: Array[Vector4] = []
var _curl_debt: float = 0.0
## 1..0 after a [method flash_ring].
var _ring_flash: float = 0.0
var _ladle_driven: bool = false
var _ladle_angle: float = 0.0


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


## The ladle stops its idle back and forth and stands in the pot at [param angle] (radians on screen around the pot's
## centre, 0 = right, PI / 2 = front): call it as the player stirs.
func drive_ladle(angle: float) -> void:
	_ladle_driven = true
	_ladle_angle = angle
	queue_redraw()


## Back to the idle stirring.
func free_ladle() -> void:
	_ladle_driven = false
	queue_redraw()


func is_ladle_driven() -> bool:
	return _ladle_driven


func ladle_angle() -> float:
	return _ladle_angle


## The full ring flashes and a ring of light runs outwards from it.
func flash_ring() -> void:
	if not animated:
		return
	_ring_flash = 1.0
	_refresh_processing()
	queue_redraw()


## True while a pulse, a sputter, a ring flash or the jinx's smoke is still going.
func is_reacting() -> bool:
	return _surge > 0.0 or _sputter > 0.0 or _flash > 0.0 or _ring_flash > 0.0 or not _smoke.is_empty() \
			or not _curls.is_empty()


func _clear_effects() -> void:
	_bubbles.clear()
	_smoke.clear()
	_curls.clear()
	_ring_flash = 0.0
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
	_ring_flash = maxf(_ring_flash - delta / ring_flash_sec, 0.0)
	_advance_curls(delta)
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
	_spawn_debt += bubble_rate * (1.0 + boil_bubble_boost * boil) * delta
	var swell: float = 1.0 + boil_speed_boost * boil
	while _spawn_debt >= 1.0:
		_spawn_debt -= 1.0
		_bubbles.append(Vector4(_rng.randf_range(-0.8, 0.8), 0.0, _rng.randf_range(4.0, 10.0) * swell, _rng.randf() * TAU))
	var rise_step: float = bubble_speed * swell * delta / maxf(bubble_rise, 0.01)
	for i: int in range(_bubbles.size() - 1, -1, -1):
		var b: Vector4 = _bubbles[i]
		b.y += rise_step
		if b.y >= 1.0:
			_bubbles.remove_at(i)
		else:
			_bubbles[i] = b
	queue_redraw()
	_refresh_processing()


func _advance_curls(delta: float) -> void:
	var step: float = smoke_speed * delta / maxf(smoke_rise, 0.01)
	for i: int in range(_curls.size() - 1, -1, -1):
		var p: Vector4 = _curls[i]
		p.y += step
		if p.y >= 1.0:
			_curls.remove_at(i)
		else:
			_curls[i] = p
	_curl_debt = _curl_debt + jinx_smoke_rate * jinx_mix * delta if hot and jinx_mix > 0.0 else 0.0
	while _curl_debt >= 1.0:
		_curl_debt -= 1.0
		_curls.append(Vector4(_rng.randf_range(-0.8, 0.8), 0.0, _rng.randf_range(9.0, 17.0), _rng.randf() * TAU))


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
	var red_pot: float = jinx_mix * jinx_mix * jinx_mix * jinx_pot_mix
	var body_color: Color = pot_color.lerp(flash_color, _flash * flash_mix).lerp(jinx_pot_color, red_pot)
	var body_shine: Color = pot_shine_color.lerp(flash_color, _flash * flash_mix).lerp(jinx_brew_color, red_pot * 0.6)
	var body_rim: Color = rim_color.lerp(flash_color, _flash * flash_mix).lerp(jinx_pot_color, red_pot)

	# Glow behind the pot.
	if hot:
		# One glow fades out before the other grows in: green and red (or purple) laid over each other go brown.
		var other_mix: float = maxf(jinx_mix, magic_mix)
		var other_glow: Color = jinx_glow_color if jinx_mix >= magic_mix else magic_glow_color
		_draw_glow(Vector2(cx, rim_y), pot_w, glow_color, 1.0 - other_mix * 2.5, pulse, surge)
		_draw_glow(Vector2(cx, rim_y), pot_w, other_glow, (other_mix - 0.4) / 0.6, pulse, surge)

	# Fire (or cold ashes) between the legs.
	var fire_y: float = h - base_h * 0.15
	var log_w: float = pot_w * 0.55
	if hot:
		for i: int in 5:
			var fx: float = cx + (i - 2) * log_w * 0.18
			var flick: float = 0.75 + 0.25 * sin(_time * TAU * pulse_speed * 1.7 + i * 1.3)
			var fh: float = base_h * 1.3 * flick * (1.0 - absf(i - 2) * 0.18) * flame_scale
			_shapes.add_fan(_flame, Vector2(fx, fire_y), Vector2(log_w * 0.11, fh), flame_color)
			_shapes.add_fan(_flame, Vector2(fx, fire_y), Vector2(log_w * 0.06, fh * 0.6), flame_core_color)
	else:
		for i: int in 4:
			_shapes.add_disc(Vector2(cx + (i - 1.5) * log_w * 0.16, fire_y - 2.0), log_w * 0.07, ash_color)
	_shapes.add_line(Vector2(cx - log_w * 0.5, fire_y), Vector2(cx + log_w * 0.5, fire_y - base_h * 0.25), log_color, base_h * 0.22)
	_shapes.add_line(Vector2(cx - log_w * 0.5, fire_y - base_h * 0.25), Vector2(cx + log_w * 0.5, fire_y), log_color.darkened(0.2), base_h * 0.22)

	# Legs.
	for side: float in [-1.0, 1.0]:
		var leg_top := Vector2(cx + side * pot_w * 0.32, pot_bottom - pot_h * 0.12)
		var leg_bottom := Vector2(cx + side * pot_w * 0.38, h - 2.0)
		_shapes.add_line(leg_top, leg_bottom, pot_color, maxf(pot_w * 0.05, 3.0))

	# Belly: a squashed circle below the rim.
	var belly_center := Vector2(cx, pot_top + pot_h * 0.55)
	_shapes.add_fan(_round, belly_center, Vector2(pot_w * 0.5, pot_h * 0.47), body_color)
	_shapes.add_fan(_shine, belly_center + Vector2(-pot_w * 0.22, -pot_h * 0.08), Vector2(pot_w * 0.07, pot_h * 0.2), body_shine)

	# Rim and brew surface.
	var rim_r := Vector2(pot_w * 0.47, pot_h * 0.11)
	_shapes.add_fan(_round, Vector2(cx, rim_y), rim_r, body_rim)
	var hot_brew: Color = brew_color
	var brew: Color = hot_brew.lerp(hot_brew.lightened(0.25), pulse * 0.6) if hot else cold_brew_color
	if _surge > 0.0:
		brew = brew.lerp(brew.lightened(0.5), surge * pulse_brew_lighten).lerp(flash_color, _flash * flash_mix * 0.5)
	var brew_r: Vector2 = rim_r * Vector2(0.86, 0.62)
	_shapes.add_fan(_round, Vector2(cx, rim_y + 2.0), brew_r, brew)
	if hot and magic_mix > 0.0:
		var magic: Color = magic_brew_color.lerp(magic_brew_color.lightened(0.25), pulse * 0.6)
		_shapes.add_fan(_round, Vector2(cx, rim_y + 2.0), brew_r * magic_mix, magic)
	_draw_bleed(Vector2(cx, rim_y + 2.0), brew_r)
	_shapes.draw_on(self)
	draw_polyline(_ellipse(Vector2(cx, rim_y), rim_r, 40, true), pot_shine_color, 2.0, true)

	# Bubbles: blobs swelling on the surface, and bubbles rising from it.
	if hot:
		for i: int in 4:
			var phase: float = fmod(_time * pulse_speed * 0.9 + i * 0.27, 1.0)
			var bx: float = cx + (float(i) - 1.5) * rim_r.x * 0.42
			var blob: Color = (jinx_brew_color if float(i) < jinx_mix * 4.0 else magic_brew_color if float(i) < magic_mix * 4.0 else brew).lightened(0.35)
			blob.a = 1.0 - phase
			_shapes.add_disc(Vector2(bx, rim_y + 1.0 - phase * 4.0), 3.0 + phase * 7.0, blob)
		var rise_px: float = h * bubble_rise
		for b: Vector4 in _bubbles:
			# A share of the bubbles as large as the jinx is red (by each bubble's own phase).
			var wobble: float = sin(b.w + b.y * 9.0) * pot_w * 0.03
			var pos := Vector2(cx + b.x * rim_r.x * 0.8 + wobble, rim_y - b.y * rise_px)
			var r: float = b.z * (0.8 + b.y * 0.7)
			var c: Color = jinx_bubble_color if b.w / TAU < jinx_mix else magic_bubble_color if b.w / TAU < magic_mix else bubble_color
			c.a *= 1.0 - b.y * b.y
			var fill: Color = c
			fill.a *= 0.3
			_bubble_shapes.add_bubble(pos, r, 2.5, fill, c, Color(1, 1, 1, c.a))
		_shapes.draw_on(self)
		_bubble_shapes.draw_on(self)

	# Smoke from a sputter: grey puffs swelling and fading as they rise.
	for p: Vector4 in _smoke:
		if p.y < 0.0:
			continue
		var puff := Vector2(cx + p.x * rim_r.x * 0.7 + sin(p.w + p.y * 6.0) * pot_w * 0.04, rim_y - p.y * h * smoke_rise)
		var smoke: Color = smoke_color
		smoke.a *= 1.0 - p.y
		draw_circle(puff, p.z * (0.7 + p.y * 1.3), smoke)

	# The jinx's smoke: red curls winding up out of the brew.
	for p: Vector4 in _curls:
		var at := Vector2(cx + p.x * rim_r.x * 0.8 + sin(p.w + p.y * 9.0) * pot_w * 0.07, rim_y - p.y * h * smoke_rise * 1.2)
		var curl: Color = jinx_smoke_color
		curl.a *= 1.0 - p.y
		draw_circle(at, p.z * (0.6 + p.y * 1.2), curl)
		curl.a = minf(curl.a * 1.5, 1.0)
		draw_arc(at, p.z * (0.9 + p.y), p.w + p.y * 7.0, p.w + p.y * 7.0 + PI * 1.3, 14, curl, 3.0, true)

	_draw_ring(Vector2(cx, rim_y), rim_r * ring_radius_ratio, pot_w)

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
	if _ladle_driven:
		tip = Vector2(cx + cos(_ladle_angle) * rim_r.x * ladle_orbit_ratio.x,
				rim_y + sin(_ladle_angle) * rim_r.y * ladle_orbit_ratio.y)
	draw_line(pivot, tip, ladle_color, maxf(pot_w * 0.035, 3.0), true)
	draw_circle(tip, maxf(pot_w * 0.055, 4.0), ladle_bowl_color)
	draw_circle(tip + Vector2(0.0, -1.0), maxf(pot_w * 0.035, 2.5), ladle_color.darkened(0.15))


## Red bleeding into the brew: blots that grow from a few places until they cover the whole surface.
func _draw_bleed(centre: Vector2, radius: Vector2) -> void:
	if jinx_mix <= 0.0 or not hot:
		return
	if jinx_mix >= 0.999:
		_shapes.add_fan(_round, centre, radius, jinx_brew_color)
		return
	var swirl: float = _time * 0.8
	for i: int in bleed_blots.size():
		# Each blot stays inside the brew: its offset and size (fractions of the surface) never add up past 1.
		var blot: Vector3 = bleed_blots[i]
		var at := Vector2(blot.x, blot.y).rotated(sin(swirl + i * 1.9) * 0.18)
		var size_now: float = minf(blot.z * sqrt(jinx_mix) * (1.0 + 0.07 * sin(swirl * 3.0 + i * 2.3)), 1.0 - at.length())
		if size_now <= 0.02:
			continue
		var middle: Vector2 = centre + at * radius
		_shapes.add_fan(_blot, middle, radius * size_now * 1.12, Color(jinx_glow_color, 0.9))
		_shapes.add_fan(_blot, middle, radius * size_now * 0.9, jinx_brew_color)


## The ring of light around the rim: its track, the filled part (clockwise from the back) and the flash of a full one.
func _draw_ring(centre: Vector2, radius: Vector2, pot_w: float) -> void:
	var width: float = maxf(pot_w * ring_width_ratio, 3.0)
	if ring_shown:
		draw_polyline(_ellipse(centre, radius, 64, true), ring_track_color, width * 0.6, true)
	if charge_ring > 0.001:
		var points := PackedVector2Array()
		var count: int = maxi(2, ceili(64 * charge_ring) + 1)
		for i: int in count:
			var a: float = -PI * 0.5 + TAU * charge_ring * float(i) / float(count - 1)
			points.append(centre + Vector2(cos(a) * radius.x, sin(a) * radius.y))
		var color: Color = ring_drain_color if ring_draining else ring_color
		draw_polyline(points, Color(color, 0.28), width * 2.6, true)
		draw_polyline(points, color, width, true)
		if not ring_draining:
			draw_polyline(points, ring_core_color, width * 0.35, true)
		draw_circle(points[points.size() - 1], width * 0.9, color if ring_draining else ring_core_color)
	if _ring_flash > 0.0:
		var out: float = 1.0 + (1.0 - _ring_flash) * 0.45
		draw_polyline(_ellipse(centre, radius * out, 64, true), Color(ring_core_color, _ring_flash),
				width * (1.0 + 2.5 * _ring_flash), true)


## The soft light behind the pot, from the inside out; [param strength] 0 (or less) draws nothing.
func _draw_glow(centre: Vector2, pot_w: float, color: Color, strength: float, pulse: float, surge: float) -> void:
	if strength <= 0.0:
		return
	for i: int in 5:
		var r: float = pot_w * (0.36 + 0.08 * i) * (0.95 + 0.08 * pulse) * (1.0 + pulse_glow_boost * surge * 0.5)
		var alpha: float = color.a * (1.0 - i / 5.0) * 0.55 * (1.0 + pulse_glow_boost * surge) * minf(strength, 1.0)
		_shapes.add_disc(centre, r, Color(color, minf(alpha, 1.0)))


func _ellipse(center: Vector2, radius: Vector2, points: int, closed: bool = false) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count: int = points + 1 if closed else points
	for i: int in count:
		var a: float = TAU * float(i) / float(points)
		out.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	return out
