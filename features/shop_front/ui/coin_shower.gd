class_name CoinShower
extends Control
## The Obols juice of the shop front: coins pop out of a paying customer and fly in arcs to the Obols counter, with
## a floating "+N". Presentation only: the Obols are already in GameState when it plays.

## Every coin of a burst has landed.
signal landed

## At most this many coins fly; a bigger amount is shared out among them.
@export_range(1, 40) var max_icons: int = 8
@export_range(8.0, 96.0, 1.0) var coin_size: float = 30.0
## Seconds of the outward pop before the flight.
@export_range(0.0, 1.0, 0.01) var pop_seconds: float = 0.2
## Pixels the coins scatter before flying.
@export_range(0.0, 200.0, 1.0) var pop_radius: float = 60.0
## Seconds of each coin's flight.
@export_range(0.05, 3.0, 0.01) var flight_seconds: float = 0.6
## Seconds between two coins leaving.
@export_range(0.0, 0.5, 0.005) var stagger_seconds: float = 0.05
@export var gain_color: Color = Color(1.0, 0.86, 0.35)
## Where the floating "+N" starts, from the paying customer (below the head, so it stays clear of the speech bubble).
@export var gain_offset: Vector2 = Vector2(-24, 36)
## Pixels the "+N" rises while it fades.
@export_range(0.0, 200.0, 1.0) var gain_rise: float = 24.0

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Pops coins for [param amount] Obols at [param from] (screen) that fly to [param to]. [param speed] > 1 plays it
## faster.
func burst(from: Vector2, to: Vector2, amount: int, speed: float = 1.0) -> void:
	if amount <= 0:
		return
	var s: float = maxf(speed, 0.01)
	_float_gain(from, amount, s)
	var count: int = clampi(amount, 1, max_icons)
	var flying: Array[int] = [count]
	for i: int in count:
		var coin := CoinIcon.new()
		coin.size = Vector2.ONE * coin_size
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.position = from - coin.size * 0.5
		add_child(coin)
		var out: Vector2 = from + Vector2.from_angle(_rng.randf_range(-PI, 0.0)) * _rng.randf_range(0.4, 1.0) \
				* pop_radius - coin.size * 0.5
		var end: Vector2 = to - coin.size * 0.5
		var tween: Tween = coin.create_tween()
		tween.tween_property(coin, ^"position", out, pop_seconds / s).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_interval(stagger_seconds * i / s)
		tween.tween_method(_arc.bind(coin, out, end), 0.0, 1.0, flight_seconds / s).set_trans(Tween.TRANS_SINE) \
				.set_ease(Tween.EASE_IN)
		tween.tween_callback(func() -> void:
			coin.queue_free()
			flying[0] -= 1
			if flying[0] == 0:
				landed.emit())


func _arc(t: float, coin: CoinIcon, from: Vector2, to: Vector2) -> void:
	var lift: float = sin(t * PI) * 120.0
	coin.position = from.lerp(to, t) + Vector2(0, -lift)
	coin.scale = Vector2.ONE * lerpf(1.0, 0.7, t)


func _float_gain(at: Vector2, amount: int, speed: float) -> void:
	var label := Label.new()
	label.text = "+%d" % amount
	label.theme_type_variation = TextStyle.label_type(TextStyle.Role.HEADING)
	label.add_theme_color_override(&"font_color", gain_color)
	label.add_theme_color_override(&"font_outline_color", Color(0.15, 0.08, 0.02))
	label.add_theme_constant_override(&"outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = at + gain_offset
	add_child(label)
	var tween: Tween = label.create_tween().set_parallel()
	tween.tween_property(label, ^"position", label.position + Vector2(0, -gain_rise), 0.9 / speed)
	tween.tween_property(label, ^"modulate:a", 0.0, 0.9 / speed).set_delay(0.4 / speed)
	tween.chain().tween_callback(label.queue_free)
