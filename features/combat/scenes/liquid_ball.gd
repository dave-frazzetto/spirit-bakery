class_name LiquidBall
extends Control
## A glass ball of the fight ([HealthBall], [ManaPool]): a rim in the familiar's colours, a liquid that stands as high as its
## share and the number in the middle. Drawn from pieces of the UI set (theme type "FightBall", tools/ui_set) laid over each
## other, all out of one picture, and drawn again only when its level moves by a drawn pixel.

const THEME_TYPE := &"FightBall"
const POPUP_SCENE: PackedScene = preload("res://features/combat/scenes/number_popup.tscn")
## Screen pixels per drawn pixel, and the drawn rows of the ball: its width, the surface when empty, and how far it rises.
const PIXEL := 4
const BALL := 52
const EMPTY_ROW := 46
const DEPTH := 40
## The drawn columns where the surface stands one pixel higher (a still wave), and how wide each is.
const WAVES: Array[int] = [4, 20, 36]
const WAVE_WIDTH := 4

## Which liquid: "health" or "mana" (pieces "ball_<liquid>" of the set).
@export var liquid: StringName = &"health"
## Seconds the liquid takes to its new level; 0 at once.
@export_range(0.0, 2.0, 0.05) var level_seconds: float = 0.3
## How bright the ball gets in the colour of a hit, a heal or a gain before it settles.
@export_range(1.0, 3.0, 0.1) var flash_strength: float = 1.6

@onready var _number: Label = %Number
@onready var _popups: Control = %Popups

## The liquid's share (0 to 1) as drawn now and where it is going.
var _level: float = 0.0
var _target: float = 0.0
## A second liquid standing on the first up to this share (0 = none): health that can come back, mana about to come in.
var _extra_level: float = 0.0
var _extra_piece: StringName = &""
## Lines that part the liquid in this many equal parts (0 = none).
var _parts: int = 0
var _level_tween: Tween
var _flash_tween: Tween


## The ball's liquid goes to [param share]; [param animate] false puts it there at once.
func _set_level(share: float, animate: bool) -> void:
	share = clampf(share, 0.0, 1.0)
	if is_equal_approx(share, _target) and (animate or is_equal_approx(_level, _target)):
		return
	_target = share
	if _level_tween != null and _level_tween.is_valid():
		_level_tween.kill()
	if not animate or level_seconds <= 0.0 or not is_inside_tree():
		_pour(share)
		return
	_level_tween = create_tween()
	_level_tween.tween_method(_pour, _level, share, level_seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _pour(share: float) -> void:
	var moved: bool = _row(share) != _row(_level)
	_level = share
	if moved:
		queue_redraw()


func _set_extra(piece: StringName, share: float) -> void:
	share = clampf(share, 0.0, 1.0)
	if piece == _extra_piece and is_equal_approx(share, _extra_level):
		return
	_extra_piece = piece
	_extra_level = share
	queue_redraw()


func _set_parts(parts: int) -> void:
	if parts != _parts:
		_parts = parts
		queue_redraw()


## The share the liquid stands at, or is on its way to (tests).
func get_level() -> float:
	return _target


## Lights the ball up in [param color] and lets it settle. Nothing when [param seconds] is 0.
func flash(color: Color, seconds: float) -> void:
	if seconds <= 0.0 or not is_inside_tree():
		return
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	self_modulate = Color(color.r * flash_strength, color.g * flash_strength, color.b * flash_strength)
	_flash_tween = create_tween()
	_flash_tween.tween_property(self, "self_modulate", Color.WHITE, seconds)


## A number that rises out of the ball. [param seconds] <= 0 spawns nothing.
func spawn_popup(text: String, color: Color, seconds: float, outline: Color = NumberPopup.DEFAULT_OUTLINE) -> void:
	if seconds <= 0.0:
		return
	var popup: NumberPopup = POPUP_SCENE.instantiate()
	_popups.add_child(popup)
	popup.position = Vector2(0.0, 30.0 * ((_popups.get_child_count() - 1) % 3))
	popup.size = Vector2(_popups.size.x, 40.0)
	popup.start(text, color, seconds, outline)


## The drawn row the surface stands on for [param share]; anything above nothing shows at least one row.
static func _row(share: float) -> int:
	return EMPTY_ROW - maxi(roundi(share * DEPTH), 1 if share > 0.0 else 0)


func _draw() -> void:
	draw_texture(get_theme_icon(&"rim", THEME_TYPE), Vector2.ZERO)
	var top: int = _row(_level)
	if _extra_level > _level and _extra_piece != &"":
		_draw_rows(_extra_piece, _row(_extra_level), top if _level > 0.0 else BALL)
	if _level > 0.0:
		_draw_rows(liquid, top, BALL)
		var light := StringName(liquid + "_light")
		_draw_rows(light, top, top + 2)
		for column: int in WAVES:
			_draw_piece(light, Rect2i(column, top - 1, WAVE_WIDTH, 1))
	for part: int in range(1, _parts):
		var row: int = _row(float(part) / _parts)
		if row > mini(top, _row(_extra_level)) + 1:
			_draw_rows(&"mark", row, row + 1)
	draw_texture(get_theme_icon(&"gloss", THEME_TYPE), Vector2.ZERO)


func _draw_rows(piece: StringName, from: int, to: int) -> void:
	_draw_piece(piece, Rect2i(0, from, BALL, to - from))


func _draw_piece(piece: StringName, part: Rect2i) -> void:
	var rect := Rect2(part.position * PIXEL, part.size * PIXEL)
	draw_texture_rect_region(get_theme_icon(piece, THEME_TYPE), rect, rect)
