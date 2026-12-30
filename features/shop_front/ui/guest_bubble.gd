class_name GuestBubble
extends SpeechBubble
## A seated cafe guest's order bubble (PRD cafe-and-popularity FR-17): one [BubbleItem] per thing the guest asks for
## (its icon and patience clock: a pastry, a drink or both) and a short line
## under them ("Thank you!", "Too slow..."). The host places it with [method SpeechBubble.point_at] like any speech
## bubble and feeds the clocks every frame. A counter guest shows one too as it leaves: what it bought with a tick, or a
## sold out pastry with a cross ([method show_counter_result]). Presentation only.

## The item row prefab.
@export var item_scene: PackedScene

@onready var _items: HBoxContainer = %Items

var _flash_token: int = 0
var _line: String = ""


## Adds an item row for [param item] (a [RecipeData] or [DrinkData]). Returns it.
func add_item(item_data: Resource) -> BubbleItem:
	if not is_node_ready():
		await ready
	var item := item_scene.instantiate() as BubbleItem
	_items.add_child(item)
	item.setup(item_data)
	_set_text("")
	return item


## The item rows, in the order they were added.
func items() -> Array[BubbleItem]:
	var out: Array[BubbleItem] = []
	if not is_node_ready():
		return out
	for child: Node in _items.get_children():
		if child is BubbleItem:
			out.append(child as BubbleItem)
	return out


## Sets item [param index]'s clock (see [method BubbleItem.set_patience]).
func set_item_patience(index: int, ratio: float, mark: PatienceClock.Mark) -> void:
	var rows: Array[BubbleItem] = items()
	if index >= 0 and index < rows.size():
		rows[index].set_patience(ratio, mark)


## A counter guest's result: [param item] bought (a tick), or nothing left to buy (the item greyed at x0, a cross).
func show_counter_result(item: Resource, bought: bool) -> void:
	var row: BubbleItem = await add_item(item)
	if not bought:
		row.set_sold_out()
	row.set_patience(1.0, PatienceClock.Mark.CHECK if bought else PatienceClock.Mark.CROSS)
	set_line("", SpeechBubble.Mood.HAPPY if bought else SpeechBubble.Mood.SAD)


## Pops the bubble in (call once it is in the tree).
func pop_in() -> void:
	scale = Vector2.ONE * 0.2
	create_tween().tween_property(self, ^"scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## The line under the items now.
func line_text() -> String:
	return _label.text if is_node_ready() else ""


## The line under the items ("" hides it), in the colours of [param mood].
func set_line(line: String, mood: SpeechBubble.Mood = SpeechBubble.Mood.NEUTRAL) -> void:
	if not is_node_ready():
		await ready
	_line = line
	_flash_token += 1
	_set_text(line)
	_style.bg_color = _mood_color(mood)


## Shows [param line] for [param seconds], then the previous line again.
func flash_line(line: String, seconds: float) -> void:
	_flash_token += 1
	var token: int = _flash_token
	_set_text(line)
	# A tween, not a timer: it dies with the bubble.
	create_tween().tween_interval(seconds).finished.connect(func() -> void:
		if token == _flash_token:
			_set_text(_line))


## Fades out after [param seconds] (the guest walks away with it meanwhile).
func dismiss_after(seconds: float) -> void:
	if seconds <= 0.0 or not is_inside_tree():
		dismiss()
		return
	var tween: Tween = create_tween()
	tween.tween_interval(seconds)
	tween.tween_property(self, ^"modulate:a", 0.0, 0.25)
	tween.tween_callback(queue_free)


func _set_text(line: String) -> void:
	if not is_node_ready():
		return
	_label.text = line
	_label.visible = not line.is_empty()
	reset_size()
	queue_redraw()
