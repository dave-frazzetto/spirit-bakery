class_name GuestBubble
extends SpeechBubble
## A seated cafe guest's order bubble (PRD cafe-and-popularity FR-17): one [BubbleItem] per thing the guest asks for
## (its icon, name and patience clock; one pastry in stage 2, a drink next to it from stage 5) and a short line
## under them ("Thank you!", "Too slow..."). The host places it with [method SpeechBubble.point_at] like any speech
## bubble and feeds the clocks every frame. Presentation only.

## The item row prefab.
@export var item_scene: PackedScene

@onready var _items: HBoxContainer = %Items

var _flash_token: int = 0
var _line: String = ""


## Adds an item row: [param texture] (null for the placeholder), [param color], [param item_name]. Returns it.
func add_item(texture: Texture2D, color: Color, item_name: String) -> BubbleItem:
	if not is_node_ready():
		await ready
	var item := item_scene.instantiate() as BubbleItem
	_items.add_child(item)
	item.setup(texture, color, item_name)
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
