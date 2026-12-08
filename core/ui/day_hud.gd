class_name DayHud
extends PanelContainer
## Top-right day HUD for the kitchen and the shop front (PRD bakery-day-loop FR-9): "Day N", the Obols counter
## (a placeholder coin) and the Go to sleep moon. Reads GameState and follows EventBus.obols_changed; no logic.
## Hosts may fly coins to [method coin_global_center].

## Text of the day label; %d is the day.
@export var day_format: String = "Day %d"
## Tooltip of the Obols counter.
@export var obols_tooltip: String = "Obols: the bakery's savings"

@onready var _day_label: Label = %DayLabel
@onready var _obols_label: Label = %ObolsLabel
@onready var _coin: CoinIcon = %Coin
@onready var _sleep_button: SleepButton = %SleepButton


func _ready() -> void:
	EventBus.obols_changed.connect(_on_obols_changed)
	%ObolsBox.tooltip_text = obols_tooltip
	refresh()


## Re-reads the day and the Obols from GameState.
func refresh() -> void:
	_day_label.text = day_format % GameState.day
	_obols_label.text = str(GameState.obols)


## The moon button (hosts may disable it).
func sleep_button() -> SleepButton:
	return _sleep_button


func obols_text() -> String:
	return _obols_label.text


func day_text() -> String:
	return _day_label.text


## Screen position of the coin icon's centre: where flying coins land.
func coin_global_center() -> Vector2:
	return _coin.get_global_rect().get_center()


func _on_obols_changed(_obols: int) -> void:
	refresh()
