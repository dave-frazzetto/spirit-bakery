class_name HandCard
extends Control
## One card in the hand. Wraps a [CardView]; reports a press (start of a drag), a double click (play), the
## hover starting and ending, and a sacrifice request (right click, or the skull button that shows at the
## bottom right while hovered) upward. It never acts on the card. The hand peeks (FR-35): at rest the card sits low
## with only its top band on screen; hovering, focusing ([method set_focused], a click) or dragging raises it fully
## and grows it from its bottom edge ([method configure_peek] sets how far and how much, the scene owns the numbers).
## The scene can put a link hint above it ([method show_link_hint]) and allow the skull
## ([method set_sacrifice_available]).
## Touch mode ([InputMode]) has no hover and the card reports no presses: the combat scene reads the finger itself
## (overlapping cards are picked in tree order, not in the order they are drawn) and selects the tapped card, which
## then looks hovered and grows to be readable ([method set_touch_selected]); a long press opens the card inspector
## (CardView).
## The hand is fanned ([method set_fan]): at rest the card leans by its fan angle and sits a little lower toward the
## hand's ends; raised, it stands straight.

signal pressed(hand_card: HandCard)
signal double_clicked(hand_card: HandCard)
## The pointer entered ([param hovered] true) or left the card (its skull button counts as the card).
signal hover_changed(hand_card: HandCard, hovered: bool)
## Right click on the card or a click on its skull button.
signal sacrifice_requested(hand_card: HandCard)

## Tint of the card while it is dragged (above 1 brightens).
@export var drag_tint: Color = Color(1.18, 1.18, 1.1)
## How far (pixels) below the card's top edge the aim arrow starts (negative: above it, so the arrow's origin dot
## sits on the edge and leaves the card's name readable).
@export_range(-60, 100) var drag_arrow_inset: float = -4.0

@onready var _view: CardView = %CardView
@onready var _sacrifice_button: Button = %SacrificeButton
@onready var _link_hint: Label = %LinkHint

## Position in the hand (kept up to date by the combat scene).
var index: int = -1
var card: CardData

var _hovered: bool = false
var _dragging: bool = false
var _sacrifice_available: bool = false
## The pointer is over the card body / over the skull button (moving between them is not a hover end).
var _over_view: bool = false
var _over_button: bool = false
## Touch mode: the scene selected this card (a tap).
var _touch_selected: bool = false
## Mouse mode: a click keeps the card raised until the next click elsewhere (the scene decides).
var _focused: bool = false
## How far (pixels) the card rises when raised, its scale then (mouse; touch uses the touch settings' selected
## scale) and the seconds the move takes (0 = at once). Set by the scene with [method configure_peek].
var _raise_height: float = 36.0
var _raised_scale: float = 1.0
var _raise_seconds: float = 0.0
var _lift_tween: Tween
## The card's place in the fanned hand at rest: its lean (radians) and how far (pixels) it sits lower.
var _fan_rotation: float = 0.0
var _fan_drop: float = 0.0
## How far (pixels) a raised neighbour pushes the card sideways (negative: left), see [method set_spread].
var _spread_x: float = 0.0
## True while the card flies in from the draw pile or out to the discard pile: the card owns its pose then and
## [method _refresh_lift] leaves it alone (the pose settles when the flight ends).
var _flying: bool = false


func _ready() -> void:
	_link_hint.add_theme_stylebox_override(&"normal", get_theme_stylebox(&"panel", &"PanelBadge"))
	custom_minimum_size = CardView.SIZE
	_view.clicked.connect(func(_v: CardView) -> void:
		if not InputMode.is_touch():
			pressed.emit(self))
	_view.double_clicked.connect(func(_v: CardView) -> void:
		if not InputMode.is_touch():
			double_clicked.emit(self))
	_view.hovered_changed.connect(func(_v: CardView, over: bool) -> void:
		_over_view = over
		_settle_hover.call_deferred())
	_sacrifice_button.mouse_entered.connect(func() -> void:
		if InputMode.is_touch():
			return
		_over_button = true
		_settle_hover.call_deferred())
	_sacrifice_button.mouse_exited.connect(func() -> void:
		if InputMode.is_touch():
			return
		_over_button = false
		_settle_hover.call_deferred())
	_view.gui_input.connect(_on_view_gui_input)
	_sacrifice_button.pressed.connect(func() -> void: sacrifice_requested.emit(self))
	_sacrifice_button.visible = false
	_link_hint.visible = false
	_view.card = card
	_fit_view.call_deferred()
	set_process(false)


func bind(hand_index: int, data: CardData) -> void:
	index = hand_index
	card = data
	if is_node_ready():
		_view.card = data
		_fit_view.call_deferred()


## The card face's wrapping labels can report a tall minimum size before their width settles, and a free Control
## never shrinks back by itself: put the drawn card back to its real size so it rises, grows and is hit where it
## is drawn.
func _fit_view() -> void:
	_view.size = Vector2.ZERO
	_view.pivot_offset = Vector2(_view.size.x * 0.5, _view.size.y)


## The peeking hand (FR-35): raised, the card rises [param raise_height] pixels and grows to [param raised_scale]
## (from its bottom edge) over [param seconds].
func configure_peek(raise_height: float, raised_scale: float, seconds: float) -> void:
	_raise_height = raise_height
	_raised_scale = raised_scale
	_raise_seconds = seconds
	_refresh_lift(true)


## The fanned hand: at rest the card leans [param degrees] (around its bottom centre) and sits [param drop] pixels
## lower; raised it stands straight.
func set_fan(degrees: float, drop: float) -> void:
	var fan_rotation: float = deg_to_rad(degrees)
	if is_equal_approx(fan_rotation, _fan_rotation) and is_equal_approx(drop, _fan_drop):
		return
	_fan_rotation = fan_rotation
	_fan_drop = drop
	_refresh_lift()


## A raised neighbour makes room: the drawn card slides [param offset] pixels sideways (negative: left), tweened
## like a rise. It composes with the fan pose.
func set_spread(offset: float) -> void:
	if is_equal_approx(offset, _spread_x):
		return
	_spread_x = offset
	_refresh_lift()


## Dealing: hides the card (it is in its slot already, the hand row has placed it) until [method fly_in] plays.
func prepare_deal() -> void:
	_flying = true
	if _lift_tween != null:
		_lift_tween.kill()
		_lift_tween = null
	_view.visible = false


## Dealing: after [param delay] seconds the card appears at [param from_global] (global pixels, where the bottom
## centre of the card starts) at [param start_scale] and flies into its place in the fan, growing to full size over
## [param seconds]. Needs [method prepare_deal] first, and the hand row's layout to be settled.
func fly_in(from_global: Vector2, start_scale: float, seconds: float, delay: float) -> void:
	_flying = true
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	if not is_inside_tree():
		return
	_view.size = Vector2.ZERO
	_view.pivot_offset = Vector2(_view.size.x * 0.5, _view.size.y)
	z_index = 8
	var rest: Vector2 = Vector2(_spread_x, _fan_drop)
	var start: Vector2 = get_global_transform().affine_inverse() * from_global - _view.pivot_offset
	_view.position = start
	_view.rotation = 0.0
	_view.scale = Vector2.ONE * start_scale
	_view.visible = true
	var tween: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(_view, "position", rest, seconds)
	tween.tween_property(_view, "rotation", _fan_rotation, seconds)
	tween.tween_property(_view, "scale", Vector2.ONE, seconds)
	await tween.finished
	_flying = false
	_refresh_lift()


## Discarding: after [param delay] seconds the card flies from where it is to [param to_global] (global pixels,
## where the bottom centre of the card ends), shrinking to [param end_scale] over [param seconds], and hides. The
## scene removes it afterwards.
func fly_out(to_global: Vector2, end_scale: float, seconds: float, delay: float) -> void:
	_flying = true
	if _lift_tween != null:
		_lift_tween.kill()
		_lift_tween = null
	if delay > 0.0:
		await get_tree().create_timer(delay, false).timeout
	if not is_inside_tree():
		return
	z_index = 8
	var target: Vector2 = get_global_transform().affine_inverse() * to_global - _view.pivot_offset
	var tween: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(_view, "position", target, seconds)
	tween.tween_property(_view, "rotation", 0.0, seconds)
	tween.tween_property(_view, "scale", Vector2.ONE * end_scale, seconds)
	await tween.finished
	_view.visible = false


## Mouse mode: a clicked card stays raised (focused) until the scene puts it back.
func set_focused(focused: bool) -> void:
	_focused = focused
	_refresh_lift()


func is_focused() -> bool:
	return _focused


## Raised: hovered, focused, selected by a tap or dragged (fully on screen, grown).
func is_raised() -> bool:
	return _dragging or _hovered or _focused or _touch_selected


## The drawn card (it rises above the card's slot; the drag controller treats it as part of the hand).
func get_card_control() -> Control:
	return _view


## The live cost and numbers of the fight on the card (see [member CardView.cost_override], [member CardView.live_info]).
func set_live(cost: int, info: Dictionary) -> void:
	if _view.cost_override == cost and _view.live_info == info:
		return
	_view.cost_override = cost
	_view.live_info = info


## The Moonlight pool the card's spend clause reads while a play is being shown (its live numbers stay as they were).
## Cards that have no live numbers yet keep their plain text.
func set_moonlight(moonlight: int) -> void:
	if _view.live_info.is_empty() or int(_view.live_info.get("moonlight", -1)) == moonlight:
		return
	var info: Dictionary = _view.live_info.duplicate()
	info["moonlight"] = moonlight
	_view.live_info = info


## Oni's Fear the card's spend clause reads while a play is being shown (see [method set_moonlight]).
func set_fear(fear: int) -> void:
	if _view.live_info.is_empty() or int(_view.live_info.get("fear", -1)) == fear:
		return
	var info: Dictionary = _view.live_info.duplicate()
	info["fear"] = fear
	_view.live_info = info


## Whether the shown familiar is swallowed, so no spend clause is lit (see [method set_moonlight]).
func set_spend_locked(locked: bool) -> void:
	if _view.live_info.is_empty() or bool(_view.live_info.get("spend_locked", false)) == locked:
		return
	var info: Dictionary = _view.live_info.duplicate()
	info["spend_locked"] = locked
	_view.live_info = info


## While the card is held over the sequence column: whether its spend gate would light ([constant SequenceEntry.GATE_LIT]),
## stay unlit ([constant SequenceEntry.GATE_UNLIT]) or neither ([constant SequenceEntry.GATE_NONE]: plain badge).
func set_spend_preview(state: int) -> void:
	if _view.spend_preview != state:
		_view.spend_preview = state


## The spend preview the card shows (tests).
func get_spend_preview() -> int:
	return _view.spend_preview


## Dimmed look for cards that cannot be afforded right now.
func set_affordable(affordable: bool) -> void:
	_view.dimmed = not affordable


## While the card is dragged it stays in its slot, raised and brightened; the scene's aim arrow leaves from it.
func set_dragging(dragging: bool) -> void:
	_dragging = dragging
	if dragging and InputMode.is_touch():
		_view.simulate_hover(false)
	_refresh_lift()


## Where the aim arrow leaves the card (global pixels): the top centre of the (lifted) card.
func get_arrow_origin() -> Vector2:
	var rect: Rect2 = _view.get_global_rect()
	return Vector2(rect.get_center().x, rect.position.y + drag_arrow_inset)


func is_hovered() -> bool:
	return _hovered


## Whether the skull button may show while the card is hovered (the scene says when sacrificing is allowed).
func set_sacrifice_available(available: bool) -> void:
	_sacrifice_available = available
	_sacrifice_button.visible = _hovered and available


func is_sacrifice_button_visible() -> bool:
	return _sacrifice_button.visible


## The hover link preview above the card ("EXTENDS", "BREAKS", ..., with the reason on a second line) in [param color].
func show_link_hint(text: String, color: Color) -> void:
	_link_hint.text = text
	_link_hint.add_theme_color_override(&"font_color", color)
	_link_hint.visible = true


func clear_link_hint() -> void:
	_link_hint.visible = false
	_link_hint.text = ""


## The link hint shown above the card ("" when none; tests read this).
func get_link_hint() -> String:
	return _link_hint.text if _link_hint.visible else ""


## Whether the card takes the pointer at all. The scene turns it off for the cards overlapping a hovered card
## in a squeezed hand: controls are picked by tree order, not z_index, so the later card would otherwise steal
## the hovered card's right edge (and its skull button).
func set_pointer_enabled(enabled: bool) -> void:
	_view.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


## Touch mode's hover: the tapped card is selected (raised, grown from its bottom edge so it is readable, link hint
## and skull button as when hovered). False puts it back.
func set_touch_selected(selected: bool) -> void:
	_touch_selected = selected
	simulate_hover(selected)
	# Touch has no pointer hover: the selected card shows its keyword box ("Damage now") until deselected.
	if InputMode.is_touch():
		_view.simulate_hover(selected and not _dragging)
	_refresh_lift()


func is_touch_selected() -> bool:
	return _touch_selected


## The card's on-screen rect (global pixels, grown while selected).
func get_card_rect() -> Rect2:
	return _view.get_global_rect()


## True when [param point] (global pixels) is on the card as drawn (leaning, raised or grown).
func has_card_point(point: Vector2) -> bool:
	var local: Vector2 = _view.get_global_transform().affine_inverse() * point
	return Rect2(Vector2.ZERO, _view.size).has_point(local)


## True when [param point] (global pixels) is on the visible skull button.
func is_on_sacrifice_button(point: Vector2) -> bool:
	return _sacrifice_button.is_visible_in_tree() and _sacrifice_button.get_global_rect().has_point(point)


## Test hook: acts as if the pointer entered or left the card.
func simulate_hover(hovered: bool) -> void:
	_over_view = hovered
	_over_button = false
	_set_hovered(hovered)


func _on_view_gui_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	# A double right click is two presses, the second flagged double_click: only the first sacrifices.
	if mb != null and mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and not mb.double_click:
		_view.accept_event()
		sacrifice_requested.emit(self)


## Deferred so leaving the card for its skull button (exit then enter in the same frame) keeps the hover.
func _settle_hover() -> void:
	if _hovered and not _over_view and not _over_button and not InputMode.is_touch() and _on_rest_pose(get_global_mouse_position()):
		# The raised card straightened out from under the pointer, which still sits on its leaning rest pose:
		# keep the hover (no flicker) until the pointer leaves that area.
		set_process(true)
		return
	set_process(false)
	_set_hovered(_over_view or _over_button)


func _process(_delta: float) -> void:
	if not _hovered or _over_view or _over_button or not _on_rest_pose(get_global_mouse_position()):
		set_process(false)
		_set_hovered(_over_view or _over_button)


## True when [param point] (global pixels) is on the card as it leans at rest (the stable hit area of a raised card).
func _on_rest_pose(point: Vector2) -> bool:
	var pivot: Vector2 = Vector2(_view.size.x * 0.5, _view.size.y)
	var rest: Transform2D = get_global_transform() * Transform2D(_fan_rotation, Vector2(_spread_x, _fan_drop) + pivot) \
			* Transform2D(0.0, -pivot)
	return Rect2(Vector2.ZERO, _view.size).has_point(rest.affine_inverse() * point)


func _set_hovered(hovered: bool) -> void:
	if hovered == _hovered:
		return
	_hovered = hovered
	_refresh_lift()
	_sacrifice_button.visible = hovered and _sacrifice_available
	if not hovered:
		clear_link_hint()
	hover_changed.emit(self, hovered)


## Raised or at rest (see [method is_raised]), tweened unless [param at_once]. The hovered card draws over a
## focused one, the selected and the dragged card over everything.
func _refresh_lift(at_once: bool = false) -> void:
	if _flying:
		return
	_view.size = Vector2.ZERO
	var raised: bool = is_raised()
	var grow: float = 1.0
	if raised:
		grow = InputMode.settings.selected_card_scale if InputMode.is_touch() else _raised_scale
	_view.pivot_offset = Vector2(_view.size.x * 0.5, _view.size.y)
	z_index = 7 if _dragging else (6 if _touch_selected or _hovered else (5 if _focused else 0))
	modulate = drag_tint if _dragging else Color.WHITE
	var target_y: float = -_raise_height if raised else _fan_drop
	var target_position: Vector2 = Vector2(_spread_x, target_y)
	var target_rotation: float = 0.0 if raised else _fan_rotation
	if _lift_tween != null:
		_lift_tween.kill()
		_lift_tween = null
	if at_once or _raise_seconds <= 0.0 or not is_inside_tree():
		_view.position = target_position
		_view.rotation = target_rotation
		_view.scale = Vector2.ONE * grow
		return
	_lift_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_lift_tween.tween_property(_view, "position", target_position, _raise_seconds)
	_lift_tween.tween_property(_view, "rotation", target_rotation, _raise_seconds)
	_lift_tween.tween_property(_view, "scale", Vector2.ONE * grow, _raise_seconds)
