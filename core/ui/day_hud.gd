class_name DayHud
extends PanelContainer
## Top-right day HUD for the kitchen and the shop front (PRD bakery-day-loop FR-9): "Day N", the Obols counter
## (a placeholder coin), the Go to sleep moon and, under them, the shop's popularity and a bar
## (PRD cafe-and-popularity FR-6); a "+N" / "-N" floats under it when popularity moves. Reads GameState and follows
## EventBus.obols_changed and popularity_changed; no logic. Hosts may fly coins to [method coin_global_center].
## Its [SleepIdleRing] child lights the moon's ring when the day is spent and the player idles (ADR
## go-to-sleep-is-taught-once-after-the-first-cafe-then-only-a-quiet-ring-when-the-day-is-spent-and-idle); hosts call
## [method set_sleep_hint_blocked] while a panel, tour or dialogue covers the room.

## Text of the day label; %d is the day.
@export var day_format: String = "Day %d"
## Tooltip of the Obols counter.
@export var obols_tooltip: String = "Obols: the bakery's savings"
## Popularity line: {value} the popularity.
@export var popularity_format: String = "Popularity {value}"
## Tooltip of the popularity row.
@export var popularity_tooltip: String = "Popularity: served guests raise it, failures lower it. Higher popularity brings more cafe guests, arriving faster, but never more than the pastries you have to sell."

@export_group("Popularity float")
## Colour of the "+N" float.
@export var gain_color: Color = Color(0.6, 1.0, 0.6)
## Colour of the "-N" float.
@export var loss_color: Color = Color(1.0, 0.5, 0.45)
## Pixels the float drifts down, from under the popularity row.
@export_range(0.0, 200.0) var float_drift: float = 36.0
## Seconds the float stays.
@export_range(0.1, 5.0, 0.05) var float_seconds: float = 1.2

@onready var _day_label: Label = %DayLabel
@onready var _obols_label: Label = %ObolsLabel
@onready var _coin: CoinIcon = %Coin
@onready var _sleep_button: SleepButton = %SleepButton
@onready var _popularity_box: Control = %PopularityBox
@onready var _popularity_label: Label = %PopularityLabel
@onready var _popularity_bar: ProgressBar = %PopularityBar
@onready var _idle_ring: SleepIdleRing = %SleepIdleRing


func _ready() -> void:
	EventBus.obols_changed.connect(_on_obols_changed)
	EventBus.popularity_changed.connect(_on_popularity_changed)
	%ObolsBox.tooltip_text = obols_tooltip
	_popularity_box.tooltip_text = popularity_tooltip
	refresh()


## Re-reads the day, the Obols and the popularity from GameState.
func refresh() -> void:
	_day_label.text = day_format % GameState.day
	_obols_label.text = str(GameState.obols)
	var settings: BakerySettings = DayCycle.bakery_settings()
	_popularity_label.text = popularity_format.format({"value": GameState.popularity})
	_popularity_bar.min_value = settings.popularity_min
	_popularity_bar.max_value = maxi(settings.popularity_max, settings.popularity_min + 1)
	_popularity_bar.value = GameState.popularity


## The moon button (hosts may disable it).
func sleep_button() -> SleepButton:
	return _sleep_button


## While true (a panel, a tour, a dialogue is up) the idle count for the moon's quiet ring stops and restarts.
func set_sleep_hint_blocked(on: bool) -> void:
	_idle_ring.blocked = on


## The node that counts idle time for the moon's quiet ring.
func sleep_idle_ring() -> SleepIdleRing:
	return _idle_ring


func obols_text() -> String:
	return _obols_label.text


func popularity_text() -> String:
	return _popularity_label.text


func day_text() -> String:
	return _day_label.text


## Screen position of the coin icon's centre: where flying coins land.
func coin_global_center() -> Vector2:
	return _coin.get_global_rect().get_center()


func _on_obols_changed(_obols: int) -> void:
	refresh()


func _on_popularity_changed(_popularity: int, delta: int) -> void:
	refresh()
	if delta != 0 and is_inside_tree():
		_float_delta(delta)


## A "+N" / "-N" label drifting down and fading under the popularity row.
func _float_delta(delta: int) -> void:
	var label := Label.new()
	label.text = ("+%d" % delta) if delta > 0 else str(delta)
	label.add_theme_color_override(&"font_color", gain_color if delta > 0 else loss_color)
	label.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override(&"outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.top_level = true
	add_child(label)
	var start: Vector2 = _popularity_box.global_position + Vector2(_popularity_label.size.x + 8.0,
			_popularity_box.size.y)
	label.global_position = start
	var tween: Tween = label.create_tween().set_parallel(true)
	tween.tween_property(label, "global_position", start + Vector2(0, float_drift), float_seconds) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, float_seconds).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(label.queue_free)
