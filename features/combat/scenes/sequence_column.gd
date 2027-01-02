class_name SequenceColumn
extends PanelContainer
## The far-left sequence column (SDD 7.8): a scrollable vertical stack of overlapping entry views, newest
## at the bottom. It is also a drop zone: playing a card means dropping it here, and while a card is held over it its frame
## takes the colour of what would happen. It has no text of its own: the icon on top (three cards, 1, 2 and ...) explains it
## in its tooltip, with what the next card needs to link to the last (played-back) player entry and, readable on touch only,
## what the selected card would do (with a mouse the tag over the card says it). Its [SequenceJuice] overlay glows, burns and fires fireworks as the shown sequence grows, and at the top tier the
## cards shake.

const ENTRY_SCENE: PackedScene = preload("res://features/combat/scenes/sequence_entry_view.tscn")

@onready var _scroll: ScrollContainer = %Scroll
@onready var _stack: VBoxContainer = %Stack
@onready var _help: Control = %Help
@onready var _juice: SequenceJuice = %Juice

## The fight's sequence rules (the scene sets the engine's tracker). Only its rules are read, never its
## entries, so the label stays in step with the playback.
var rules: SequenceTracker = SequenceTracker.new():
	set(value):
		rules = value
		if is_node_ready():
			_refresh_combinations()

# Onboarding: sequence_icon_tooltip (data/onboarding/catalogue.tres)
## What the icon explains, before what fits next.
@export_multiline var help_text: String = "Sequence: a card that costs 1 more than the last one links,\nand then every card in it plays again.\nDrop a card here to play it."

## What the held card would do, and its colour ("" when none is held over the column).
var _hint: String = ""
var _hint_color: Color = Color.WHITE
var _combinations: String = ""
var _ring: StyleBoxTexture
var _views: Dictionary[SequenceEntry, SequenceEntryView] = {}
var _active: SequenceEntryView
var _shake_time: float = 0.0
var _shaking: bool = false


func _ready() -> void:
	_ring = get_theme_stylebox(&"panel", &"PanelRing").duplicate() as StyleBoxTexture
	_refresh_combinations()


## A card is held over the column: the frame takes [param color], the icon's tooltip adds [param text].
func set_hint(text: String, color: Color) -> void:
	_hint = text
	_hint_color = color
	_refresh_help()
	queue_redraw()


func clear_hint() -> void:
	if _hint.is_empty():
		return
	_hint = ""
	_refresh_help()
	queue_redraw()


## What the held card would do ("" when none is held over the column).
func get_hint() -> String:
	return _hint


## The tooltip of the icon on top (tests).
func get_help_text() -> String:
	return _help.tooltip_text


func _refresh_help() -> void:
	_help.tooltip_text = "%s\n%s" % [help_text, _combinations] + ("" if _hint.is_empty() else "\n" + _hint)


func _draw() -> void:
	if _hint.is_empty():
		return
	_ring.modulate_color = _hint_color
	for i: int in 2:
		draw_style_box(_ring, Rect2(Vector2.ZERO, size).grow(-4.0 * (i + 1)))


func add_entry(entry: SequenceEntry) -> void:
	var view: SequenceEntryView = ENTRY_SCENE.instantiate()
	_stack.add_child(view)
	view.bind(entry)
	_views[entry] = view
	_refresh_combinations()
	_juice.set_length(_views.size())
	_scroll_to_end.call_deferred()


func remove_entry(entry: SequenceEntry) -> void:
	var view: SequenceEntryView = _views.get(entry)
	if view == null:
		return
	_views.erase(entry)
	if _active == view:
		_active = null
	_stack.remove_child(view)
	view.queue_free()
	_refresh_combinations()
	_juice.set_length(_views.size())


## Shows the spend gate of [param entry] lit or unlit ([method SequenceEntryView.set_gate]); a lit one pops with
## [param animate].
func set_gate(entry: SequenceEntry, state: int, animate: bool = false) -> void:
	var view: SequenceEntryView = _views.get(entry)
	if view != null:
		view.set_gate(state, animate)


## The gate an entry's view shows (tests): [constant SequenceEntry.GATE_NONE] when it shows none or is not in the column.
func get_gate(entry: SequenceEntry) -> int:
	var view: SequenceEntryView = _views.get(entry)
	return view.get_gate() if view != null else SequenceEntry.GATE_NONE


## Fades the views of [param entries] out over [param seconds] (they stay in the column until removed).
func fade_entries(entries: Array[SequenceEntry], seconds: float) -> void:
	var tween: Tween = create_tween().set_parallel(true)
	var any: bool = false
	for entry: SequenceEntry in entries:
		var view: SequenceEntryView = _views.get(entry)
		if view != null:
			tween.tween_property(view, "modulate:a", 0.0, seconds)
			any = true
	if any:
		await tween.finished
	else:
		tween.kill()


func clear() -> void:
	for entry: SequenceEntry in _views.keys():
		remove_entry(entry)


## The "what fits next" line of the icon's tooltip (tests read this).
func get_combination_text() -> String:
	return _combinations


func _refresh_combinations() -> void:
	_combinations = _next_text()
	_refresh_help()


func _next_text() -> String:
	var shown: Array[SequenceEntry] = []
	for entry: SequenceEntry in _views.keys():
		shown.append(entry)
	var last: SequenceEntry = SequenceTracker.last_player_in(shown)
	if last == null:
		return "Any card starts a sequence"
	var wild: bool = rules.allowed.has(SequenceTracker.Combination.WILDCARD)
	if wild and last.is_wildcard():
		return "Next: any card (Wildcard)"
	var parts: PackedStringArray = []
	var costs: Array[int] = rules.linking_costs(last)
	if not costs.is_empty():
		var numbers: PackedStringArray = []
		for cost: int in costs:
			numbers.append(str(cost))
		parts.append("cost " + ", ".join(numbers))
	if rules.allowed.has(SequenceTracker.Combination.SAME_KIND):
		parts.append(CardKindPalette.get_default().name_of(last.kind()))
	if wild:
		parts.append("a Wildcard")
	if last.card != null and last.card.moon_phase:
		# Moon-phase: any card links after it, but one that would not link by itself pays its Moonlight once when played.
		parts.append("any other card for %d Moonlight" % last.card.moon_phase_cost)
	if parts.is_empty():
		return "Nothing fits: the next card breaks it"
	return "Next: " + " or ".join(parts)


func get_entry_count() -> int:
	return _views.size()


## Where [param entry] sits on the screen (a card flight lifts off from it), its centre kept inside the visible
## part of the column when it is scrolled out of view. An empty [Rect2] for an entry not in the column.
func get_entry_global_rect(entry: SequenceEntry) -> Rect2:
	var view: SequenceEntryView = _views.get(entry)
	if view == null or not is_instance_valid(view):
		return Rect2()
	var rect: Rect2 = view.get_global_rect()
	var visible_rect: Rect2 = _scroll.get_global_rect()
	var centre := Vector2(
		clampf(rect.get_center().x, visible_rect.position.x, visible_rect.end.x),
		clampf(rect.get_center().y, visible_rect.position.y, visible_rect.end.y))
	return Rect2(centre - rect.size * 0.5, rect.size)


func get_juice() -> SequenceJuice:
	return _juice


## Top tier: every card wobbles (rotation only, the stack container owns positions).
func _process(delta: float) -> void:
	if _juice.is_shaking():
		_shaking = true
		_shake_time += delta
		var i: int = 0
		for view: SequenceEntryView in _views.values():
			view.pivot_offset = view.size * 0.5
			view.rotation = _juice.shake_angle(i, _shake_time)
			i += 1
	elif _shaking:
		_shaking = false
		for view: SequenceEntryView in _views.values():
			view.rotation = 0.0


## Lights up the entry that is resolving (null clears the highlight).
func highlight(entry: SequenceEntry) -> void:
	if _active != null and is_instance_valid(_active):
		_active.set_active(false)
	_active = _views.get(entry) if entry != null else null
	if _active != null:
		_active.set_active(true)
		_ensure_active_visible.call_deferred()


func _scroll_to_end() -> void:
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func _ensure_active_visible() -> void:
	if _active != null and is_instance_valid(_active) and _scroll.is_ancestor_of(_active):
		_scroll.ensure_control_visible(_active)
