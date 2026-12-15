class_name StarChartView
extends Control
## A familiar's star chart on the spell book's night stage (Familiars section, PRD familiar-constellations): the stars
## of its [StarChartData] at their normalized positions scaled to the chart area, a line between each star and the
## stars it requires, the revealed constellations' names, the Obols at hand and the star currency (header "Stars: U
## unspent · B / CAP owned", the Buy button with the next price, the two-press Reset). Each star is a [StarButton]
## instanced at runtime; the lines are drawn here, under them. Lit lines glow gold; the stars of a hidden
## constellation are faint outlines with no lines and the constellation's hint near them.
##
## Clicking a star that can take one spends an unspent star on it ([method StarChart.spend]): it lights (rank 1) or
## ranks up, flares, the line from the star it grew from glows in and the stars it opens start to pulse. Clicking any
## other star shakes it and says why. The chart follows EventBus.obols_changed and familiar_stars_changed.
## FamiliarStage instances this scene and calls [method set_familiar].

@export var star_scene: PackedScene = preload("res://features/bakery/book/star_button.tscn")
## Space kept free around the chart area (left, top, right, bottom pixels): the top holds the title and the currency,
## the bottom the help line.
@export var chart_margins: Vector4 = Vector4(40.0, 150.0, 40.0, 70.0):
	set(value):
		chart_margins = value
		_layout()

@export_group("Lines")
@export var lit_line_color: Color = Color(1.0, 0.8, 0.36, 0.95)
@export var lit_glow_color: Color = Color(1.0, 0.66, 0.2, 0.2)
## A line from a lit star to a star that can be lit next.
@export var open_line_color: Color = Color(1.0, 0.85, 0.55, 0.38)
@export var dim_line_color: Color = Color(0.62, 0.68, 0.95, 0.22)
@export_range(0.5, 8.0, 0.5) var line_width: float = 2.5
## Seconds the line from the parent star takes to glow in when a star is lit.
@export_range(0.05, 3.0, 0.05) var line_glow_seconds: float = 0.55

@export_group("Text")
## Tooltip state lines.
@export var can_spend_text: String = "Click to spend a star"
@export var can_spend_touch_text: String = "Tap to spend a star"
@export var locked_text: String = "Light the star before it first"
@export var no_stars_text: String = "No unspent star: buy one first"
@export var maxed_text: String = "Fully ranked"
## %d is the rank, %d its maximum.
@export var rank_format: String = "Rank %d / %d"
## %s is the effect now (the current rank), %s the effect of the next rank.
@export var now_format: String = "Now: %s"
@export var next_format: String = "Next: %s"
## %d unspent stars, %d stars bought, %d the cap.
@export var stars_format: String = "Stars: %d unspent · %d / %d owned"
## %d is the price in Obols.
@export var buy_format: String = "Buy a star (%d Obols)"
@export var buy_maxed_text: String = "All stars owned"
@export var buy_poor_tooltip: String = "Not enough Obols"
@export var reset_text: String = "Reset stars"
@export var reset_confirm_text: String = "Press again to reset"
@export var reset_tooltip: String = "Takes every spent star back, for free. Only here, in the bakery."
## Seconds the reset button waits for its second press.
@export_range(0.5, 10.0, 0.5) var reset_confirm_seconds: float = 3.0
## Shown when a familiar has no chart.
@export var no_chart_text: String = "No stars answer yet..."
## Seconds the refusal note stays before fading.
@export_range(0.2, 6.0, 0.1) var whisper_seconds: float = 1.8

var _familiar: FamiliarData = null
var _chart: StarChartData = null
## Star id -> its button.
var _buttons: Dictionary[StringName, StarButton] = {}
## "from>to" line key -> 0..1 glow-in progress of a lit line (missing = fully drawn).
var _line_progress: Dictionary[String, float] = {}
var _hint_labels: Array[Label] = []
var _whisper_tween: Tween = null
var _reset_armed: bool = false
var _reset_timer: SceneTreeTimer = null

@onready var _stars: Control = %Stars
@onready var _hints: Control = %Hints
@onready var _title: Label = %TitleLabel
@onready var _currency_box: Control = %CurrencyBox
@onready var _currency_icon: CoinIcon = %CurrencyIcon
@onready var _currency_label: Label = %CurrencyLabel
@onready var _whisper: Label = %Whisper
@onready var _stars_label: Label = %StarsLabel
@onready var _buy_button: Button = %BuyButton
@onready var _reset_button: Button = %ResetButton


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_whisper.visible = false
	resized.connect(_layout)
	_buy_button.pressed.connect(buy_star)
	_reset_button.pressed.connect(press_reset)
	EventBus.obols_changed.connect(func(_obols: int) -> void: refresh())
	EventBus.familiar_stars_changed.connect(_on_familiar_stars_changed)
	InputMode.mode_changed.connect(func(_touch: bool) -> void: refresh())
	_build()


## Shows the star chart of [param familiar] (null or chartless: an empty sky with a note).
func set_familiar(familiar: FamiliarData) -> void:
	_familiar = familiar
	if is_node_ready():
		_build()


## The button of star [param star_id] (null when not shown; read by checks and screenshots).
func star_button(star_id: StringName) -> StarButton:
	return _buttons.get(star_id) as StarButton


## The state each star is shown in (read by checks and screenshots).
func star_state(star_id: StringName) -> StarButton.State:
	var button: StarButton = star_button(star_id)
	return button.state if button != null else StarButton.State.HIDDEN


## Clicks star [param star_id]: spends an unspent star on it when it can take one, else shakes it and says why.
## True when a star was spent.
func press_star(star_id: StringName) -> bool:
	if _familiar == null or _chart == null:
		return false
	var button: StarButton = star_button(star_id)
	var verdict: StarChart.Verdict = StarChart.can_spend(_familiar.id, star_id)
	if verdict == StarChart.Verdict.OK and StarChart.spend(_familiar.id, star_id):
		SaveGame.save_now(&"star")
		_celebrate(star_id)
		return true
	if button != null:
		button.shake()
		_show_whisper(_reason(verdict), button)
	return false


## Buys one star with Obols (the Buy button). True when bought.
func buy_star() -> bool:
	if _familiar == null or not StarChart.buy(_familiar.id):
		return false
	SaveGame.save_now(&"star")
	return true


## The Reset button: the first press arms it, a second press within [member reset_confirm_seconds] takes every
## spent star back. True when the stars were reset.
func press_reset() -> bool:
	if _familiar == null or StarChart.spent(_familiar.id) == 0:
		_disarm_reset()
		return false
	if not _reset_armed:
		_reset_armed = true
		_reset_timer = get_tree().create_timer(reset_confirm_seconds)
		_reset_timer.timeout.connect(_disarm_reset)
		_refresh_toolbar()
		return false
	_disarm_reset()
	StarChart.respec(_familiar.id)
	SaveGame.save_now(&"star")
	return true


func _disarm_reset() -> void:
	_reset_armed = false
	_reset_timer = null
	if is_node_ready():
		_refresh_toolbar()


## Rebuilds the star buttons and hint labels for the current familiar.
func _build() -> void:
	for button: StarButton in _buttons.values():
		_stars.remove_child(button)
		button.queue_free()
	_buttons.clear()
	for label: Label in _hint_labels:
		_hints.remove_child(label)
		label.queue_free()
	_hint_labels.clear()
	_line_progress.clear()
	_chart = _familiar.star_chart if _familiar != null else null
	if _chart != null:
		for star: StarData in _chart.stars:
			if star == null or _buttons.has(star.id):
				continue
			var button := star_scene.instantiate() as StarButton
			_stars.add_child(button)
			button.pressed.connect(press_star)
			_buttons[star.id] = button
		for constellation: ConstellationData in _chart.constellations:
			if constellation == null or constellation.revealed or constellation.hint.is_empty():
				continue
			var label := Label.new()
			label.theme_type_variation = &"StageNote"
			label.text = constellation.hint
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.modulate = Color(1, 1, 1, 0.75)
			label.set_meta(&"constellation", constellation.id)
			_hints.add_child(label)
			_hint_labels.append(label)
	refresh()
	_layout()


## Updates every star's state and tooltip, the title and the toolbar (after spending, new Obols, a debug change).
func refresh() -> void:
	if not is_node_ready():
		return
	_refresh_currency()
	_refresh_toolbar()
	if _chart == null:
		_title.text = no_chart_text
		queue_redraw()
		return
	var names: PackedStringArray = []
	for constellation: ConstellationData in _chart.constellations:
		if constellation != null and constellation.revealed:
			names.append(constellation.display_name)
	_title.text = " · ".join(names)
	var ranks: Dictionary[StringName, int] = GameState.get_star_ranks(_familiar.id)
	var unspent: int = StarChart.unspent(_familiar.id)
	for star_id: StringName in _buttons:
		var star: StarData = _chart.find_star(star_id)
		var verdict: StarChart.Verdict = StarChart.check(_chart, ranks, star_id, unspent)
		var rank: int = ranks.get(star_id, 0)
		_buttons[star_id].setup(star, _state_for(verdict, rank), _tooltip_for(star, verdict, rank), rank,
				verdict == StarChart.Verdict.OK)
	queue_redraw()


func _state_for(verdict: StarChart.Verdict, rank: int) -> StarButton.State:
	match verdict:
		StarChart.Verdict.HIDDEN, StarChart.Verdict.UNKNOWN:
			return StarButton.State.HIDDEN
		StarChart.Verdict.OK:
			return StarButton.State.LIT if rank > 0 else StarButton.State.LIGHTABLE
	return StarButton.State.LIT if rank > 0 else StarButton.State.BLOCKED


## Name, rank, the effect now and next, and what the click does for [param star].
func _tooltip_for(star: StarData, verdict: StarChart.Verdict, rank: int) -> String:
	if verdict == StarChart.Verdict.HIDDEN or verdict == StarChart.Verdict.UNKNOWN:
		return ""
	var lines: PackedStringArray = [star.display_name]
	if not star.description.is_empty():
		lines.append(star.description)
	if star.max_rank > 1:
		lines.append(rank_format % [rank, star.max_rank])
	var now: String = star.effect_text(rank) if rank > 0 else ""
	if not now.is_empty():
		lines.append(now_format % now)
	if rank < star.max_rank:
		var next: String = star.effect_text(rank + 1)
		if not next.is_empty():
			lines.append(next_format % next)
	if verdict == StarChart.Verdict.OK:
		lines.append(can_spend_touch_text if InputMode.is_touch() else can_spend_text)
	elif not (verdict == StarChart.Verdict.MAXED and star.max_rank == 1):
		lines.append(_reason(verdict))
	return "\n".join(lines)


## Why a star cannot take one more star.
func _reason(verdict: StarChart.Verdict) -> String:
	match verdict:
		StarChart.Verdict.MAXED:
			return maxed_text
		StarChart.Verdict.LOCKED:
			return locked_text
		StarChart.Verdict.NO_STARS:
			return no_stars_text
	return StarChart.verdict_text(verdict)


## The Obol balance (default gold coin).
func _refresh_currency() -> void:
	_currency_box.visible = _chart != null
	if _chart == null:
		return
	_currency_label.text = str(GameState.obols)
	_currency_icon.coin_color = Color(0.98, 0.8, 0.3)
	_currency_icon.rim_color = Color(0.62, 0.42, 0.12)
	_currency_box.tooltip_text = "Obols to buy stars with"


## The stars line, the Buy button (price, cap, too poor) and the two-press Reset.
func _refresh_toolbar() -> void:
	var has_chart: bool = _chart != null and _familiar != null
	_stars_label.visible = has_chart
	_buy_button.visible = has_chart
	_reset_button.visible = has_chart
	if not has_chart:
		return
	var id: StringName = _familiar.id
	_stars_label.text = stars_format % [StarChart.unspent(id), StarChart.bought(id), StarChart.cap(id)]
	if StarChart.at_cap(id):
		_buy_button.text = buy_maxed_text
		_buy_button.disabled = true
		_buy_button.tooltip_text = ""
	else:
		_buy_button.text = buy_format % StarChart.next_price(id)
		_buy_button.disabled = not StarChart.can_buy(id)
		_buy_button.tooltip_text = buy_poor_tooltip if _buy_button.disabled else ""
	var any_spent: bool = StarChart.spent(id) > 0
	if not any_spent:
		_reset_armed = false
	_reset_button.text = reset_confirm_text if _reset_armed else reset_text
	_reset_button.disabled = not any_spent
	_reset_button.tooltip_text = reset_tooltip


## The star just spent on flares; when it just lit, the lines from its lit parents glow in too (refresh() already made
## its children pulse).
func _celebrate(star_id: StringName) -> void:
	var button: StarButton = star_button(star_id)
	if button != null:
		button.flare()
	var star: StarData = _chart.find_star(star_id)
	if star == null or StarChart.rank(_familiar.id, star_id) > 1:
		return  # A rank up only flares the star; the lines glow in when it first lights.
	for required: StringName in star.requires:
		var key: String = _line_key(required, star_id)
		_line_progress[key] = 0.0
		var tween := create_tween()
		tween.tween_method(_set_line_progress.bind(key), 0.0, 1.0, line_glow_seconds) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_callback(func() -> void: _line_progress.erase(key))


func _set_line_progress(value: float, key: String) -> void:
	_line_progress[key] = value
	queue_redraw()


func _show_whisper(text: String, button: StarButton) -> void:
	if text.is_empty():
		return
	if _whisper_tween != null:
		_whisper_tween.kill()
	_whisper.text = text
	_whisper.visible = true
	_whisper.modulate.a = 1.0
	_whisper.reset_size()
	var box: Vector2 = _whisper.get_combined_minimum_size()
	_whisper.size = box
	var at: Vector2 = button.centre() + Vector2(-box.x * 0.5, -box.y - 34.0)
	at.x = clampf(at.x, 8.0, maxf(8.0, size.x - box.x - 8.0))
	at.y = clampf(at.y, 8.0, maxf(8.0, size.y - box.y - 8.0))
	_whisper.position = at
	_whisper_tween = create_tween()
	_whisper_tween.tween_interval(whisper_seconds)
	_whisper_tween.tween_property(_whisper, "modulate:a", 0.0, 0.4)
	_whisper_tween.tween_callback(_whisper.hide)


## The text of the refusal note (empty when hidden; read by checks).
func whisper_text() -> String:
	return _whisper.text if _whisper.visible else ""


func _chart_rect() -> Rect2:
	var m: Vector4 = chart_margins
	return Rect2(Vector2(m.x, m.y), Vector2(maxf(size.x - m.x - m.z, 1.0), maxf(size.y - m.y - m.w, 1.0)))


func _point(star: StarData) -> Vector2:
	var r: Rect2 = _chart_rect()
	return r.position + star.position * r.size


func _layout() -> void:
	if not is_node_ready() or _chart == null:
		queue_redraw()
		return
	for star_id: StringName in _buttons:
		var star: StarData = _chart.find_star(star_id)
		_buttons[star_id].place(_point(star))
		_buttons[star_id].set_label_side(_label_side(star))
	var rect: Rect2 = _chart_rect()
	for label: Label in _hint_labels:
		var stars: Array[StarData] = _chart.stars_of(label.get_meta(&"constellation") as StringName)
		if stars.is_empty():
			continue
		var centroid := Vector2.ZERO
		var lowest: float = -INF
		for star: StarData in stars:
			var p: Vector2 = _point(star)
			centroid += p
			lowest = maxf(lowest, p.y)
		centroid /= float(stars.size())
		var width: float = rect.size.x * 0.42
		label.size = Vector2(width, 0.0)
		label.custom_minimum_size = Vector2(width, 0.0)
		label.reset_size()
		var y: float = minf(lowest + 18.0, size.y - label.size.y - 4.0)
		label.position = Vector2(clampf(centroid.x - width * 0.5, 4.0, maxf(4.0, size.x - width - 4.0)), y)
	queue_redraw()


## The side of [param star] its name label goes on: below unless a line leaves that way, else the side (left,
## right, then above) furthest from every line to the star's revealed neighbours (the stars it requires and the
## stars that require it).
func _label_side(star: StarData) -> StarButton.LabelSide:
	if not _chart.is_star_revealed(star):
		return StarButton.LabelSide.BELOW
	var here: Vector2 = _point(star)
	var directions: Array[Vector2] = []
	for other: StarData in _chart.stars:
		if other == null or other == star or not _chart.is_star_revealed(other):
			continue
		if star.requires.has(other.id) or other.requires.has(star.id):
			var d: Vector2 = _point(other) - here
			if d.length() > 0.001:
				directions.append(d.normalized())
	var sides: Array[StarButton.LabelSide] = [StarButton.LabelSide.BELOW, StarButton.LabelSide.LEFT,
			StarButton.LabelSide.RIGHT, StarButton.LabelSide.ABOVE]
	var vectors: Array[Vector2] = [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]
	# Preference: below first, then a side, then above.
	var bias: Array[float] = [0.0, 0.15, 0.15, 0.3]
	var best: StarButton.LabelSide = StarButton.LabelSide.BELOW
	var best_score: float = INF
	for i: int in sides.size():
		var worst: float = -1.0
		for d: Vector2 in directions:
			worst = maxf(worst, vectors[i].dot(d))
		var score: float = worst + bias[i]
		if score < best_score:
			best_score = score
			best = sides[i]
	return best


func _draw() -> void:
	if _chart == null:
		return
	var lit: Dictionary[StringName, int] = GameState.get_star_ranks(_familiar.id) if _familiar != null else {}
	for star: StarData in _chart.stars:
		if star == null or not _chart.is_star_revealed(star):
			continue
		var to: Vector2 = _point(star)
		for required: StringName in star.requires:
			var parent: StarData = _chart.find_star(required)
			if parent == null or not _chart.is_star_revealed(parent):
				continue
			var from: Vector2 = _point(parent)
			if lit.has(required) and lit.has(star.id):
				var progress: float = _line_progress.get(_line_key(required, star.id), 1.0)
				var end: Vector2 = from.lerp(to, progress)
				draw_line(from, end, lit_glow_color, line_width * 6.0, true)
				draw_line(from, end, Color(lit_glow_color, lit_glow_color.a * 1.6), line_width * 3.0, true)
				draw_line(from, end, lit_line_color, line_width, true)
				if progress < 1.0:
					draw_line(end, to, open_line_color, line_width * 0.6, true)
			elif lit.has(required):
				draw_dashed_line(from, to, open_line_color, line_width * 0.8, 9.0, true, true)
			else:
				draw_dashed_line(from, to, dim_line_color, line_width * 0.6, 6.0, true, true)


static func _line_key(from_id: StringName, to_id: StringName) -> String:
	return "%s>%s" % [from_id, to_id]


func _on_familiar_stars_changed(familiar_id: StringName) -> void:
	if _familiar != null and _familiar.id == familiar_id:
		refresh()
