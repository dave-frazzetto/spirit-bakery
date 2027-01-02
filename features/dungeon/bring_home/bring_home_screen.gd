class_name BringHomeScreen
extends Control
## After a lost run: today's inventory, large and on a covered background, where the witch picks which kinds of ingredient
## she carries home (scene id `bring_home`; rules: [BringHome]). Obi says a line first ([constant
## StoryTriggers.BRING_HOME_OPENED]), then a press picks or unpicks a kind, "Go home" asks once more, and only "Yes" leaves.
## Nothing closes it otherwise: Esc opens the pause menu as everywhere, and a save made here comes back here with the same
## ingredients and a fresh pick.
##
## The pantry still holds everything until "Yes", so what it holds of a kind beside this run is never touched.

const CELL: PackedScene = preload("res://features/dungeon/bring_home/carry_cell.tscn")
const BAKERY_SCENE := &"bakery"

## The same list, in the same order, as the inventory.
@export var book: RecipeBook = preload("res://data/recipe_book.tres")
## The panel leaves this much of the screen free beside it, and is never narrower or wider than these.
@export var side_space: float = 336.0
@export var panel_width := Vector2(1104, 1456)
@export_group("Words")
@export var limit_text: String = "You can bring up to %d (%d / %d)"
@export var rest_lost_text: String = "Everything else is lost."
@export var more_text: String = "You can still bring %d more. Everything else is lost."
@export var nothing_lost_text: String = "Nothing stays behind."

var _data: Dictionary = {}
var _choice: BringHome
var _cells: Dictionary[StringName, CarryCell] = {}
var _leaving: bool = false

@onready var _panel: PanelContainer = %Panel
@onready var _limit_label: Label = %LimitLabel
@onready var _grid: GridContainer = %Grid
@onready var _go_button: Button = %GoHomeButton
@onready var _blocker: Control = %InputBlocker
@onready var _confirm: ConfirmPanel = %ConfirmPanel


func receive_payload(payload: Dictionary) -> void:
	_data = payload.get(SaveScenes.KEY_RESUME, {})


func _ready() -> void:
	_choice = BringHome.from_data(_data, GameState.carry_home_kinds)
	if _choice == null:
		# Opened without a lost run (F6): nothing to pick.
		_choice = BringHome.new({} as Dictionary[StringName, int], {} as Dictionary[StringName, int], GameState.carry_home_kinds)
	SaveScenes.register(self, &"bring_home", _save_provider)
	for ingredient: IngredientData in book.ingredients:
		var cell: CarryCell = CELL.instantiate()
		_grid.add_child(cell)
		cell.set_item(ingredient, _choice.gathered.get(ingredient.id, _choice.kept.get(ingredient.id, 0)))
		cell.pressed.connect(toggle.bind(ingredient.id))
		_cells[ingredient.id] = cell
	_go_button.pressed.connect(ask_to_go)
	_confirm.confirmed.connect(go_home)
	_confirm.declined.connect(_go_button.grab_focus)
	resized.connect(_fit)
	_fit()
	_refresh()
	_play_line()


func _exit_tree() -> void:
	SaveScenes.unregister(&"bring_home", self)


#region API
func choice() -> BringHome:
	return _choice


func cell(id: StringName) -> CarryCell:
	return _cells.get(id)


func confirm_panel() -> ConfirmPanel:
	return _confirm


## False while Obi speaks, while "Are you sure?" is open (it says what these picks lose), and once she is on her way.
func is_ready_to_pick() -> bool:
	return not _blocker.visible and not _confirm.visible and not _leaving


## Picks or unpicks the kind [param id].
func toggle(id: StringName) -> void:
	if is_ready_to_pick() and _choice.toggle(id):
		_refresh()


## "Go home": asks once more.
func ask_to_go() -> void:
	if is_ready_to_pick():
		_confirm.ask(question())


## What the question says with the picks as they are.
func question() -> String:
	if _choice.lost().is_empty():
		return nothing_lost_text
	return more_text % _choice.picks_left() if _choice.can_pick_more() else rest_lost_text


## "Yes": what was not picked is gone, and she goes home.
func go_home() -> void:
	if _leaving:
		return
	_leaving = true
	GameState.remove_ingredients(_choice.to_remove(GameState.ingredients))
	SaveGame.save_now(&"bring_home", false)
	SceneRouter.goto(BAKERY_SCENE)
#endregion


## Until "Yes" the same choice; from then on the bakery.
func _save_provider() -> Dictionary:
	return {SaveScenes.KEY_CONTINUE_AS: BAKERY_SCENE} if _leaving else _data


func _play_line() -> void:
	_blocker.show()
	await StoryDirector.fire(StoryTriggers.BRING_HOME_OPENED, {StoryTriggers.TOUCH: InputMode.is_touch()})
	if not is_inside_tree():
		return
	_blocker.hide()
	if not GameMenu.is_open():
		_go_button.grab_focus()


func _refresh() -> void:
	_limit_label.text = limit_text % [_choice.limit, _choice.picked_count(), _choice.limit]
	for id: StringName in _cells:
		_cells[id].set_look(_look_of(id))


func _look_of(id: StringName) -> CarryCell.Look:
	if _choice.kept.has(id):
		return CarryCell.Look.KEPT
	if not _choice.gathered.has(id):
		return CarryCell.Look.NONE
	if _choice.is_picked(id):
		return CarryCell.Look.PICKED
	return CarryCell.Look.FREE if _choice.can_pick_more() else CarryCell.Look.BLOCKED


func _fit() -> void:
	_panel.custom_minimum_size.x = clampf(size.x - side_space, panel_width.x, panel_width.y)
