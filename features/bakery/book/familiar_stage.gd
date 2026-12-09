class_name FamiliarStage
extends Control
## The spell book's stage for the Familiars section: the selected familiar's star chart under the night sky
## ([member chart_scene], a [StarChartView], instanced at runtime), or, for an unknown familiar, the display-only
## summoning altar. Presentation only: the overlay calls [method show_familiar].

## The star chart shown for a revealed familiar (needs a set_familiar(FamiliarData) method).
@export var chart_scene: PackedScene = preload("res://features/bakery/book/star_chart_view.tscn")
## Line under the altar of an unknown familiar.
@export var unanswered_text: String = "This circle has not answered yet..."

var _chart: Control = null
var _familiar: FamiliarData = null
var _reserved: Dictionary[StringName, int] = {}

@onready var _chart_holder: Control = %ChartHolder
@onready var _altar_view: Control = %AltarView
@onready var _altar_label: Label = %AltarLabel


func _ready() -> void:
	_altar_label.text = unanswered_text
	if chart_scene != null:
		_chart = chart_scene.instantiate() as Control
		_chart_holder.add_child(_chart)
		_chart.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show_familiar(_familiar)
	set_reserved(_reserved)


## Shows [param familiar]'s chart (revealed) or the summoning altar (unknown or null).
func show_familiar(familiar: FamiliarData) -> void:
	_familiar = familiar
	if not is_node_ready():
		return
	var revealed: bool = familiar != null and familiar.revealed
	_chart_holder.visible = revealed
	_altar_view.visible = not revealed
	if revealed and _chart != null and _chart.has_method(&"set_familiar"):
		_chart.call(&"set_familiar", familiar)


## Passes the ingredients tonight's plan sets aside to the chart (stars never spend them).
func set_reserved(reserved: Dictionary[StringName, int]) -> void:
	_reserved = reserved.duplicate()
	if _chart != null and _chart.has_method(&"set_reserved"):
		_chart.call(&"set_reserved", _reserved)


## True while the star chart (not the altar) is shown (read by checks and screenshots).
func is_showing_chart() -> bool:
	return _chart_holder.visible
