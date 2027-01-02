class_name FirePad
extends BakeTouchPad
## The Fire pad, bottom left in touch mode (SDD 14): every tap is one press of heat, and its little fire flares.

@export var flame_colour: String = "Parasite red base"
@export var flame_mid_colour: String = "Moonlight yellow base"
@export var flame_core_colour: String = "Moonlight yellow light"
## Redraws per second: a flame in hard pixels moves in steps.
@export_range(1.0, 60.0, 1.0) var frames_per_sec: float = 15.0
## Extra height of the flames right after a tap, as a share of their usual height.
@export_range(0.0, 2.0, 0.05) var flare_boost: float = 0.6
## Seconds a tap's flare takes to die down.
@export_range(0.05, 2.0, 0.05) var flare_sec: float = 0.35
## Flickers per second.
@export_range(0.0, 10.0, 0.1) var flicker_hz: float = 2.2

var _flare: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	super()
	finger_pressed.connect(func(_at_point: Vector2) -> void: flare())


func flare() -> void:
	_flare = 1.0


func _process(delta: float) -> void:
	var before: int = floori(_time * frames_per_sec)
	_time += delta
	_flare = maxf(_flare - delta / flare_sec, 0.0)
	if floori(_time * frames_per_sec) != before:
		queue_redraw()


func _draw() -> void:
	_add_face()
	var r: float = radius()
	var base: Vector2 = size * 0.5 + Vector2(0.0, r * 0.24)
	var grow: float = 1.0 + flare_boost * _flare
	if _flare > 0.0:
		_batch.add_disc(base + Vector2(0.0, -r * 0.25), r * 0.7, PixelBatch.colour(flame_mid_colour, 0.25))
	for i: int in 3:
		var side: float = i - 1.0
		var flick: float = 0.85 + 0.15 * sin(_time * TAU * flicker_hz + i * 2.1)
		var height: float = r * (0.68 if i == 1 else 0.46) * flick * grow
		var at: Vector2 = base + Vector2(side * r * 0.22, 0.0)
		_flame(at, r * 0.17, height, PixelBatch.colour(flame_colour))
		_flame(at, r * 0.11, height * 0.66, PixelBatch.colour(flame_mid_colour))
		_flame(at, r * 0.055, height * 0.38, PixelBatch.colour(flame_core_colour))
	_batch.add_line(base + Vector2(-r * 0.44, 0.0), base + Vector2(r * 0.44, r * 0.14), PixelBatch.colour("Bakery warm base"), 4)
	_batch.add_line(base + Vector2(-r * 0.44, r * 0.14), base + Vector2(r * 0.44, 0.0), PixelBatch.colour("Bakery warm shadow"), 4)
	_batch.draw_on(self)


func _flame(base: Vector2, half_width: float, height: float, color: Color) -> void:
	_batch.add_polygon(PackedVector2Array([
		base + Vector2(-half_width, 0.0),
		base + Vector2(-half_width * 0.75, -height * 0.45),
		base + Vector2(0.0, -height),
		base + Vector2(half_width * 0.75, -height * 0.45),
		base + Vector2(half_width, 0.0),
		base + Vector2(0.0, half_width * 0.5),
	]), color)
