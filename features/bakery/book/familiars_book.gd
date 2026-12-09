class_name FamiliarsBook
extends VBoxContainer
## The spell book's Familiars page: the roster as a grid of round medallions ([FamiliarMedallion]), the selected one
## ringed in gold, and under the grid what is known about it (name, flavour, stars lit; an unknown one says so).
## Selecting one reports [signal familiar_selected] so the overlay shows its stage. Reads only the roster resource.

signal familiar_selected(familiar: FamiliarData)

@export var roster: FamiliarRoster = preload("res://data/familiars/familiar_roster.tres")
@export var medallion_scene: PackedScene = preload("res://features/bakery/book/familiar_medallion.tscn")
## Stars line of a revealed familiar; %d lit, %d total. The star chart arrives later: none is lit yet.
@export var stars_format: String = "Stars lit: %d/%d"
## Stars of the placeholder chart, until familiars carry their own charts.
@export_range(1, 24) var placeholder_star_total: int = 6
## Name line of an unrevealed familiar.
@export var unknown_text: String = "Unknown familiar"

## One medallion per roster entry, in roster order.
var medallions: Array[FamiliarMedallion] = []
var _selected: FamiliarData = null

@onready var _grid: GridContainer = %MedallionGrid
@onready var _name_label: Label = %InfoName
@onready var _flavour_label: Label = %InfoFlavour
@onready var _stars_label: Label = %InfoStars


func _ready() -> void:
	if roster != null:
		for familiar: FamiliarData in roster.familiars:
			if familiar == null:
				continue
			var medallion := medallion_scene.instantiate() as FamiliarMedallion
			medallion.familiar = familiar
			medallion.pressed.connect(select.bind(familiar))
			_grid.add_child(medallion)
			medallions.append(medallion)
	select_default()


## Selects the roster's default familiar (Obi).
func select_default() -> void:
	select(roster.default_familiar() if roster != null else null)


## Selects [param familiar]: gold ring, info lines, [signal familiar_selected].
func select(familiar: FamiliarData) -> void:
	_selected = familiar
	for medallion: FamiliarMedallion in medallions:
		medallion.selected = medallion.familiar == familiar
	var revealed: bool = familiar != null and familiar.revealed
	_name_label.text = familiar.display_name if revealed else unknown_text
	_flavour_label.text = familiar.flavour if revealed else (familiar.hint if familiar != null else "")
	_flavour_label.visible = not _flavour_label.text.is_empty()
	_stars_label.visible = revealed
	_stars_label.text = stars_format % [0, placeholder_star_total]
	familiar_selected.emit(familiar)


func selected() -> FamiliarData:
	return _selected


## Info lines shown under the grid (read by checks and screenshots).
func info_text() -> String:
	var parts: PackedStringArray = [_name_label.text]
	if _flavour_label.visible:
		parts.append(_flavour_label.text)
	if _stars_label.visible:
		parts.append(_stars_label.text)
	return "\n".join(parts)
