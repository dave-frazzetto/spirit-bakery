class_name BloodDrops
extends Control
## The sacrificial well's heal, shown: little red drops rise from the well and fly one by one to the HUD's health
## bar. Every drop that lands emits [signal drop_landed] with the health it carries (the HUD fills the bar by it).
## Presents only; the heal is already in the [RunState] ([WellRules]).

## One drop arrived carrying [param value] health.
signal drop_landed(value: int)

## At most this many drops fly (a bigger heal splits its health among them).
@export_range(1, 40) var max_drops: int = 12
## Seconds between two drops leaving the well.
@export_range(0.02, 1.0, 0.01) var stagger_seconds: float = 0.16
## Seconds of one drop's flight.
@export_range(0.1, 3.0, 0.05) var flight_seconds: float = 0.6
@export_range(0.0, 600.0, 1.0) var arc_height: float = 160.0
@export var drop_color: Color = Color(0.8, 0.08, 0.12)

var _in_flight: int = 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_flying() -> bool:
	return _in_flight > 0


## Flies [param amount] health as drops from [param from] to [param target] (screen positions). With
## [param instant] every drop lands at once. Awaitable.
func fly(from: Vector2, amount: int, target: Vector2, instant: bool = false) -> void:
	var count: int = clampi(amount, 0, max_drops)
	if count <= 0:
		return
	for i: int in count:
		var value: int = amount / count + (1 if i < amount % count else 0)
		if instant:
			drop_landed.emit(value)
		else:
			_launch(from, target, i * stagger_seconds, value)
	while _in_flight > 0 and is_inside_tree():
		await get_tree().process_frame


func _launch(from: Vector2, target: Vector2, delay: float, value: int) -> void:
	var drop := _Drop.new()
	drop.color = drop_color
	drop.size = Vector2(26, 36)
	drop.pivot_offset = drop.size * 0.5
	drop.position = from - drop.size * 0.5
	drop.scale = Vector2.ZERO
	add_child(drop)
	_in_flight += 1
	var tween: Tween = drop.create_tween()
	tween.tween_interval(delay)
	tween.tween_property(drop, ^"scale", Vector2.ONE, 0.12)
	tween.tween_method(func(t: float) -> void:
		var control: Vector2 = (from + target) * 0.5 + Vector2(0, -arc_height)
		drop.position = from.lerp(control, t).lerp(control.lerp(target, t), t) - drop.size * 0.5, 0.0, 1.0, flight_seconds) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		drop.queue_free()
		_in_flight -= 1
		drop_landed.emit(value))


## One drawn drop (a circle under a point).
class _Drop extends Control:
	var color: Color = Color.RED

	func _draw() -> void:
		var r: float = size.x * 0.42
		var c := Vector2(size.x * 0.5, size.y - r - 2.0)
		draw_circle(c, r + 2.0, Color(0.2, 0, 0))
		draw_colored_polygon(PackedVector2Array([Vector2(size.x * 0.5, 0), c + Vector2(-r - 2.0, 0), c + Vector2(r + 2.0, 0)]), Color(0.2, 0, 0))
		draw_circle(c, r, color)
		draw_colored_polygon(PackedVector2Array([Vector2(size.x * 0.5, 3), c + Vector2(-r, 0), c + Vector2(r, 0)]), color)
		draw_circle(c + Vector2(-r * 0.35, -r * 0.3), r * 0.25, Color(1, 0.7, 0.7, 0.7))
