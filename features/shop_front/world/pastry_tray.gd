class_name PastryTray
extends Node3D
## One tray on the shop front's counter (ADR the-cafe-shift-is-two-hands-trays-and-a-two-minute-clock): one pastry
## stack of today's stock, its recipe icon piled by how many are left (the same icon as the guests' bubbles) with the
## exact count as a small number. A jinxed stack (PRD pastry-time-timing-bar) is its own tray under drifting red
## smoke. The witch takes from it with the interact action (or a click) within [member reach]; the shop front decides
## what that means. Presentation only.

## The billboard prefab one pastry of the pile is drawn with.
@export var pastry_scene: PackedScene
## Size of one pastry of the pile, in metres.
@export var pastry_size: Vector2 = Vector2(0.4, 0.34)
## At most this many pastries are piled (a bigger stack shows a full pile; the number says how many).
@export_range(1, 10) var max_piled: int = 6
## Metres above the tray top the pile stands on.
@export_range(0.0, 1.0, 0.01) var pile_base: float = 0.04
## The red smoke over a jinxed tray (the same art as [member ItemIcon.jinxed]).
@export var jinx_wisp: Texture2D
## Seconds of one rise and fall of the smoke.
@export_range(0.2, 10.0, 0.1) var smoke_seconds: float = 2.4
## Ground distance (metres) within which the witch can use the tray.
@export_range(0.3, 3.0, 0.05) var reach: float = 1.3
## Metres above the tray where the floating prompt hangs.
@export_range(0.0, 3.0, 0.05) var prompt_height: float = 1.3
## Colour of the count once the tray is empty.
@export var empty_color: Color = Color(0.75, 0.65, 0.6, 0.7)

## The pastry (recipe id) of this tray.
var recipe_id: StringName = &""
## True for the jinxed stack of [member recipe_id].
var jinxed: bool = false

var _recipe: RecipeData
var _count: int = -1
var _time: float = 0.0
var _smoke: Array[Sprite3D] = []

@onready var _pile: Node3D = %Pile
@onready var _label: Label3D = %Count
@onready var _star: InteractionStar = %Star


func _ready() -> void:
	_build_smoke()
	_rebuild_pile()


## Shows [param recipe] (its icon, or its placeholder colour) from the jinxed stack when [param is_jinxed].
func setup(recipe: RecipeData, id: StringName, is_jinxed: bool) -> void:
	_recipe = recipe
	recipe_id = id
	jinxed = is_jinxed
	if is_node_ready():
		_build_smoke()
		_rebuild_pile()


## Pastries left on the tray.
func count() -> int:
	return maxi(_count, 0)


## Shows [param value] pastries left (pile and number).
func set_count(value: int) -> void:
	value = maxi(value, 0)
	if value == _count:
		return
	_count = value
	if is_node_ready():
		_rebuild_pile()


## Shows the "you can use this" star while the witch could take from it or put back on it.
func set_usable(on: bool) -> void:
	_star.usable = on


## Ground distance from [param body] to the tray.
func ground_distance(body: Node3D) -> float:
	return Vector2(global_position.x, global_position.z).distance_to(Vector2(body.global_position.x,
			body.global_position.z))


func is_in_reach(body: Node3D) -> bool:
	return body != null and ground_distance(body) <= reach


func prompt_position() -> Vector3:
	return global_position + Vector3.UP * prompt_height


## Where the pile's middle is (clicks and the tour's highlight aim here).
func pile_center() -> Vector3:
	return global_position + Vector3.UP * (pile_base + pastry_size.y)


## Pastries drawn in the pile (tests and screenshots).
func piled_count() -> int:
	var n: int = 0
	for child: Node in _pile.get_children():
		if not child.is_queued_for_deletion():
			n += 1
	return n


func _rebuild_pile() -> void:
	for child: Node in _pile.get_children():
		_pile.remove_child(child)
		child.queue_free()
	var shown: int = mini(count(), max_piled)
	_label.text = "x%d" % count()
	_label.modulate = empty_color if count() == 0 else Color.WHITE
	if pastry_scene == null:
		return
	# A small pyramid: rows of 3, 2, 1 from the bottom, each row a little behind and higher.
	var rows: Array[int] = []
	var left: int = shown
	var width: int = 3
	while left > 0:
		var in_row: int = mini(left, maxi(width, 1))
		rows.append(in_row)
		left -= in_row
		width -= 1
	for r: int in rows.size():
		for c: int in rows[r]:
			var pastry := pastry_scene.instantiate() as PlaceholderBillboard
			pastry.block_size = pastry_size
			pastry.texture = _recipe.icon if _recipe != null else null
			pastry.color = _recipe.placeholder_color if _recipe != null else Color(0.9, 0.8, 0.6)
			pastry.eyes = false
			pastry.label_text = ""
			var x: float = (c - (rows[r] - 1) * 0.5) * pastry_size.x * 0.55
			pastry.position = Vector3(x, pile_base + r * pastry_size.y * 0.5, -r * 0.06 + c * 0.001)
			_pile.add_child(pastry)


func _build_smoke() -> void:
	for wisp: Sprite3D in _smoke:
		wisp.queue_free()
	_smoke.clear()
	if not jinxed or jinx_wisp == null:
		return
	for i: int in 2:
		var wisp := Sprite3D.new()
		wisp.texture = jinx_wisp
		wisp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		wisp.shaded = false
		wisp.no_depth_test = false
		wisp.pixel_size = pastry_size.x * (1.4 - i * 0.3) / maxf(jinx_wisp.get_width(), 1.0)
		add_child(wisp)
		_smoke.append(wisp)
	_place_smoke()


func _place_smoke() -> void:
	for i: int in _smoke.size():
		var phase: float = fmod(_time / smoke_seconds + i * 0.5, 1.0)
		# Each wisp rises from the pile and fades out at the top, then starts again.
		_smoke[i].position = Vector3((i - 0.5) * pastry_size.x * 0.6, pile_base + 0.2 + phase * 0.45, 0.08)
		_smoke[i].modulate = Color(1, 1, 1, sin(phase * PI))
		_smoke[i].scale = Vector3.ONE * (0.8 + phase * 0.5)


func _process(delta: float) -> void:
	if _smoke.is_empty():
		return
	_time += delta
	_place_smoke()
