class_name MoonlightMeter
extends PanelContainer
## The witch's Moonlight reserve meter (ADR moonlight-is-a-reserve-meter-with-locked-room-reset-on-every-break, its break
## rule amended by ADR moonlight-break-frees-the-locked-room-and-keeps-the-free-moonlight, PRD new-moonlight-meter), standing upright beside the sequence column: a moon icon, the FREE Moonlight as the big number,
## "/ N" the most the meter can hold now (the cap minus locked), a lock with the LOCKED amount (only when something is
## locked) and a bar with a notch per unit and three zones, bottom to top: free (glowing yellow), empty (the dark
## track), locked (matte silver, a lock glyph): what is locked hangs from the top as a lower ceiling (ADR
## moonlight-locks-from-the-top-of-a-meter-of-6-and-spenders-cost-1-3-6-by-card-cost). It shows only what the scene tells it ([method show_meter]: the event
## playback, never the live engine). Changes made in one frame (a payment is a free drop plus a locked rise) are read
## together at the end of the frame: a payment drops the yellow and brings the silver ceiling down with a clunk
## ([signal moonlight_locked]); a break that frees the locked room draws the silver back up, the yellow stays where it is; the end of the turn drains the whole bar; a gain pulses the top.
## [method shake_room] wobbles "/ N" (a gain lost at a full meter). While a card is held over the column the scene shows
## its play ([method show_play_preview]): the slice it would lock hatched in silver under the ceiling, the yellow it would pay in red and "→ free / room" after the
## payment, or a line at the height it needs and "needs N", or for a card that spends nothing the ghost of the level
## after the play and "→ N"; a play that would break the sequence also fades the silver zone with a red edge and the
## lock reads "N → 0" (the locked room frees, the free Moonlight stays). Tweens are fire and
## forget, so the playback never waits on the meter.

## A payment was shown (the silver ceiling came down): the scene plays the clunk.
signal moonlight_locked(amount: int)

## Free Moonlight: fill of the bar, and while the meter is full.
@export var fill_color: Color = Color(1.0, 0.86, 0.4)
@export var full_color: Color = Color(1.0, 0.95, 0.7)
## Locked Moonlight: matte metallic silver, flat (no glow), clearly apart from the empty track.
@export var locked_color: Color = Color(0.66, 0.68, 0.72)
## The thin darker edge under the locked zone, and the lock glyph's outline.
@export var locked_edge_color: Color = Color(0.36, 0.37, 0.42)
## The lock glyph on the silver zone (drawn when the zone is at least [member lock_min_height] tall).
@export var lock_glyph_color: Color = Color(0.4, 0.41, 0.46)
@export_range(4.0, 60.0) var lock_min_height: float = 18.0
## The empty part of the bar.
@export var track_color: Color = Color(0.08, 0.07, 0.13, 0.9)
@export var track_border_color: Color = Color(0.55, 0.5, 0.7)
## Notches, one per unit of the cap: on the empty track, and over a filled zone.
@export var notch_color: Color = Color(0.45, 0.43, 0.58, 0.9)
@export var notch_filled_color: Color = Color(0.2, 0.14, 0.06, 0.45)
@export_range(1.0, 6.0) var notch_width: float = 2.0
## How far (pixels) a notch reaches beyond the bar on each side.
@export_range(0.0, 20.0) var notch_overhang: float = 4.0
## Number colour with free Moonlight, and at 0.
@export var value_color: Color = Color(1.0, 0.9, 0.55)
@export var empty_color: Color = Color(0.5, 0.52, 0.62)
## The locked amount beside the lock.
@export var locked_text_color: Color = Color(0.8, 0.82, 0.86)
@export_group("Preview")
## The ghost level of a play that would raise the meter, and the band a play would drain.
@export var ghost_color: Color = Color(1.0, 0.92, 0.6, 0.45)
@export var drain_color: Color = Color(0.85, 0.3, 0.35, 0.6)
## The hatching over the slice a held spender would lock.
@export var hatch_color: Color = Color(0.85, 0.87, 0.92, 0.95)
@export_range(3.0, 20.0) var hatch_spacing: float = 7.0
## The line at the height a held spender needs, and its "needs N".
@export var need_color: Color = Color(1.0, 0.45, 0.45)
## Opacity of the LOCKED zone while the held card would break the sequence (its room is about to free).
@export_range(0.0, 1.0) var break_fade: float = 0.3
## The predicted numbers' colour.
@export var prediction_color: Color = Color(0.7, 1.0, 0.75)
## The big padlock while the Moonlight cannot be spent ([method set_spend_lock]), and its outline and veil.
@export var spend_lock_color: Color = Color8(224, 64, 58)
@export var spend_lock_outline: Color = Color8(20, 16, 31)
@export_group("Feedback")
## The glow on top of the fill when a resolution adds Moonlight, and how long it lasts.
@export var pulse_color: Color = Color(1.0, 1.0, 1.0, 0.85)
@export_range(0.05, 2.0) var pulse_seconds: float = 0.3
## Scale of the number on a gain (1.0 = none).
@export_range(1.0, 2.0) var pulse_scale: float = 1.25
## The newly locked slice flashes this colour and settles to silver, and the fill dips by [member clunk_dip] pixels.
@export var clunk_color: Color = Color(1.0, 1.0, 1.0, 0.9)
@export_range(0.05, 2.0) var clunk_seconds: float = 0.4
@export_range(0.0, 12.0) var clunk_dip: float = 3.0
## The end of the turn drains the whole bar to empty in this time.
@export_range(0.05, 2.0) var drain_seconds: float = 0.35
## A break frees the locked room: the silver draws back up in this time.
@export_range(0.05, 2.0) var unlock_seconds: float = 0.4
## The "/ N" wobble on a gain lost at a full meter: angle (degrees) and time.
@export_range(0.0, 30.0) var shake_degrees: float = 9.0
@export_range(0.05, 1.0) var shake_seconds: float = 0.3
@export_group("")

@onready var _icon: MoonIcon = %Icon
@onready var _value_label: Label = %ValueLabel
@onready var _cap_label: Label = %CapLabel
@onready var _lock_row: Control = %LockRow
@onready var _locked_label: Label = %LockedLabel
@onready var _prediction_label: Label = %PredictionLabel
@onready var _bar: Control = %Bar

## What the meter shows (the target of the last [method show_meter]) and what the last settle read.
var _value: int = 0
var _locked: int = 0
var _settled_value: int = 0
var _settled_locked: int = 0
var _settle_pending: bool = false
var _settle_animate: bool = false
## Most Moonlight the meter holds, free plus locked (0 = no cap: the bar is scaled to [method _scale_max]).
var _cap: int = 6
## The held card's play: the free value after it (-1 = none) and how the bar previews it.
var _predicted: int = -1
var _preview_lock: int = 0
var _preview_need: int = 0
## Locked Moonlight the held card's break would free (0 = no break, or nothing locked).
var _preview_frees: int = 0
## 0..1 glows, eased out by tweens.
var _pulse: float = 0.0:
	set(v):
		_pulse = v
		_redraw_bar()
var _clunk: float = 0.0:
	set(v):
		_clunk = v
		_redraw_bar()
var _clunk_from: int = 0
var _clunk_to: int = 0
## The reset drain: the zones before it, shrinking to nothing as [member _drain] goes 1 -> 0.
var _drain: float = 0.0:
	set(v):
		_drain = v
		_redraw_bar()
var _drain_value: int = 0
var _drain_locked: int = 0
## The break's unlock: the locked zone shrinks from [member _unlock_from] to the shown locked as [member _unlock] goes
## 1 -> 0.
var _unlock: float = 0.0:
	set(v):
		_unlock = v
		_redraw_bar()
var _unlock_from: int = 0
var _unlock_tween: Tween
var _pulse_tween: Tween
var _clunk_tween: Tween
var _drain_tween: Tween
var _shake_tween: Tween
var _concealed: bool = false
## Why no card can spend from the meter now; empty = it can.
var _spend_lock: String = ""
var _shown_mouse_filter: Control.MouseFilter = Control.MOUSE_FILTER_PASS


func _ready() -> void:
	_shown_mouse_filter = mouse_filter
	_bar.draw.connect(_draw_bar)
	_value_label.resized.connect(func() -> void: _value_label.pivot_offset = _value_label.size * 0.5)
	_cap_label.resized.connect(func() -> void: _cap_label.pivot_offset = _cap_label.size * 0.5)
	_refresh()


## The cap shown and the bar's full height ([method CombatEngine.moonlight_cap], star bonus included; 0 = none).
func set_cap(cap: int) -> void:
	_cap = maxi(0, cap)
	_refresh()


## Shows [param value] free and [param locked] locked Moonlight. With [param animate] the change is read at the end of
## the frame together with any other change of that frame: a payment clunks, a reset drains, a gain pulses.
func show_meter(value: int, locked: int, animate: bool = false) -> void:
	_value = maxi(0, value)
	_locked = maxi(0, locked)
	_refresh()
	if not animate or not is_inside_tree():
		if not _settle_pending:
			_cancel_feedback()
			_settled_value = _value
			_settled_locked = _locked
		return
	_settle_animate = true
	if not _settle_pending:
		_settle_pending = true
		_settle.call_deferred()


## Shows [param value] free Moonlight, the locked amount unchanged.
func show_value(value: int, animate: bool = false) -> void:
	show_meter(value, _locked, animate)


## A spend gate just paid: the moon pops. Nothing when [param animate] is false.
func flash_paid(animate: bool = true) -> void:
	if animate and is_inside_tree():
		_icon.pop(clunk_seconds * 0.9)


## A gain was lost at a full meter: "/ N" gives a small shake.
func shake_room(animate: bool = true) -> void:
	if not animate or not is_inside_tree() or _cap <= 0:
		return
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	var step: float = shake_seconds / 4.0
	var angle: float = deg_to_rad(shake_degrees)
	_shake_tween = create_tween()
	_shake_tween.tween_property(_cap_label, "rotation", angle, step)
	_shake_tween.tween_property(_cap_label, "rotation", -angle, step * 2.0)
	_shake_tween.tween_property(_cap_label, "rotation", 0.0, step)


## The value the meter would read after the held card's play (the ghost level and "→ N"); -1 clears every preview.
func show_prediction(value: int) -> void:
	_predicted = value
	_preview_lock = 0
	_preview_need = 0
	_preview_frees = 0
	_refresh()


## The held card's play ([PlayOutcomePreview]): what it would lock (hatched, "→ free / room"), what it needs and cannot
## pay (a line, "needs N"), or the level after the play; a break also shows the locked room about to free. Null clears it.
func show_play_preview(preview: PlayOutcomePreview) -> void:
	if preview == null:
		clear_prediction()
		return
	_predicted = preview.moonlight_after
	_preview_frees = preview.locked_freed if preview.breaks_sequence else 0
	_preview_lock = preview.moonlight_locked_by_play
	_preview_need = 0 if _preview_lock > 0 else preview.moonlight_needed
	_refresh()


func clear_prediction() -> void:
	show_prediction(-1)


## Locks the whole meter while no card can spend from it (the familiar is swallowed): it still fills, a big padlock hangs
## over it and [param reason] opens its tooltip. Empty unlocks it.
func set_spend_lock(reason: String) -> void:
	if reason != _spend_lock:
		_spend_lock = reason
		_refresh()


func is_spend_locked() -> bool:
	return not _spend_lock.is_empty()


## Hides the meter (no draw, no tooltip) or shows it again; its place in the layout stays. While hidden every call
## ([method show_meter], [method show_prediction], [method flash_paid]) is harmless.
func set_concealed(concealed: bool) -> void:
	_concealed = concealed
	modulate.a = 0.0 if concealed else 1.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE if concealed else _shown_mouse_filter


func is_concealed() -> bool:
	return _concealed


## The moon icon's global rectangle (the reveal pops it when the growth reaches it).
func get_icon_global_rect() -> Rect2:
	return _icon.get_global_rect()


## The moon icon pops.
func pop_icon(seconds: float, grow: float) -> void:
	_icon.pop(seconds, grow)


## The free value shown (tests).
func get_shown_value() -> int:
	return _value


## The locked value shown (tests).
func get_shown_locked() -> int:
	return _locked


## The predicted free value shown, -1 when none (tests).
func get_prediction() -> int:
	return _predicted


## The text beside the numbers while a card is held ("→ 1 / 4", "needs 6", "→ 5"), empty when none (tests).
func get_prediction_text() -> String:
	return _prediction_label.text if is_node_ready() else ""


## The locked amount's text: "3", or "3 → 0" while a held card's break would free it (tests).
func get_locked_text() -> String:
	return _locked_label.text if is_node_ready() else ""


## The most the meter can hold now: the cap minus locked (0 when there is no cap).
func room() -> int:
	return maxi(0, _cap - _locked) if _cap > 0 else 0


func _settle() -> void:
	_settle_pending = false
	if not _settle_animate or not is_inside_tree():
		_settled_value = _value
		_settled_locked = _locked
		return
	_settle_animate = false
	var before_total: int = _settled_value + _settled_locked
	var total: int = _value + _locked
	if total == 0 and before_total > 0:
		_start_drain(_settled_value, _settled_locked)
	elif _locked > _settled_locked:
		_start_clunk(_settled_locked, _locked)
		if total > before_total:
			_start_pulse()
	elif _locked < _settled_locked:
		# A break freed the locked room: the silver draws back up, the free Moonlight stays.
		_start_unlock(_settled_locked)
		if _value > _settled_value:
			_start_pulse()
	elif _value > _settled_value:
		_start_pulse()
	_settled_value = _value
	_settled_locked = _locked


func _start_pulse() -> void:
	if _drain_tween != null and _drain_tween.is_valid():
		_drain_tween.kill()
		_drain = 0.0
	if _pulse_tween != null and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse = 1.0
	_value_label.scale = Vector2.ONE * pulse_scale
	_pulse_tween = create_tween().set_parallel(true)
	_pulse_tween.tween_property(self, "_pulse", 0.0, pulse_seconds)
	_pulse_tween.tween_property(_value_label, "scale", Vector2.ONE, pulse_seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _start_clunk(from_locked: int, to_locked: int) -> void:
	if _clunk_tween != null and _clunk_tween.is_valid():
		_clunk_tween.kill()
	# A lock right after a break's unlock: the unlock is over, the silver starts from the new lock.
	if _unlock_tween != null and _unlock_tween.is_valid():
		_unlock_tween.kill()
	_unlock = 0.0
	_clunk_from = from_locked
	_clunk_to = to_locked
	_clunk = 1.0
	_clunk_tween = create_tween()
	_clunk_tween.tween_property(self, "_clunk", 0.0, clunk_seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	moonlight_locked.emit(to_locked - from_locked)


func _start_drain(from_value: int, from_locked: int) -> void:
	_cancel_feedback()
	_drain_value = from_value
	_drain_locked = from_locked
	_drain = 1.0
	_drain_tween = create_tween()
	_drain_tween.tween_property(self, "_drain", 0.0, drain_seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)


func _start_unlock(from_locked: int) -> void:
	if _clunk_tween != null and _clunk_tween.is_valid():
		_clunk_tween.kill()
		_clunk = 0.0
	if _unlock_tween != null and _unlock_tween.is_valid():
		_unlock_tween.kill()
	_unlock_from = from_locked
	_unlock = 1.0
	_unlock_tween = create_tween()
	_unlock_tween.tween_property(self, "_unlock", 0.0, unlock_seconds).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_QUAD)


func _cancel_feedback() -> void:
	for tween: Tween in [_pulse_tween, _clunk_tween, _drain_tween, _unlock_tween]:
		if tween != null and tween.is_valid():
			tween.kill()
	_pulse = 0.0
	_clunk = 0.0
	_drain = 0.0
	_unlock = 0.0
	if _value_label != null:
		_value_label.scale = Vector2.ONE


func _redraw_bar() -> void:
	if _bar != null:
		_bar.queue_redraw()


func _scale_max() -> int:
	if _cap > 0:
		return _cap
	return maxi(maxi(_value, _predicted) + _locked, 1)


func _refresh() -> void:
	if not is_node_ready():
		return
	var full: bool = _cap > 0 and _value + _locked >= _cap
	var tint: Color = empty_color if _value <= 0 else (full_color if full else value_color)
	_value_label.text = str(_value)
	_value_label.add_theme_color_override(&"font_color", tint)
	_cap_label.text = "/ %d" % room() if _cap > 0 else ""
	_cap_label.visible = _cap > 0
	_lock_row.visible = _locked > 0
	var frees: bool = _predicted >= 0 and _preview_frees > 0
	_locked_label.text = "%d → 0" % _locked if frees else str(_locked)
	_locked_label.add_theme_color_override(&"font_color", drain_color.lightened(0.3) if frees else locked_text_color)
	_icon.state = MoonIcon.State.PLAIN if _value > 0 and _spend_lock.is_empty() else MoonIcon.State.UNLIT
	var text: String = ""
	var colour: Color = prediction_color
	if _predicted >= 0:
		if _preview_lock > 0:
			# After a break the freed room counts again: the room left is the cap minus what stays locked.
			var free_left: int = maxi(0, _value - _preview_lock)
			var locked_left: int = _locked - _preview_frees
			text = "→ %d / %d" % [free_left, maxi(0, _cap - locked_left - _preview_lock)] if _cap > 0 else "→ %d" % free_left
		elif _preview_need > 0:
			text = "needs %d" % _preview_need
			colour = need_color
		else:
			text = "→ %d" % _predicted
			if _predicted < _value:
				colour = drain_color.lightened(0.3)
	_prediction_label.text = text
	_prediction_label.add_theme_color_override(&"font_color", colour)
	tooltip_text = _tooltip()
	_bar.queue_redraw()


# Onboarding: moonlight_meter_tooltip (data/onboarding/catalogue.tres)
func _tooltip() -> String:
	var cap_text: String = "The meter holds %d, free plus locked. " % _cap if _cap > 0 else ""
	return _spend_lock + ("\n" if is_spend_locked() else "") + ("Moonlight: +1 each time one of your cards resolves, replays included. %sA Spend card pays its cost once, when it is played, from FREE Moonlight: what it paid stays LOCKED at the top while its card is in the sequence, so the meter holds less. A break frees the locked room and keeps the free Moonlight. The end of the turn empties the meter."
			% cap_text)


## The bar's y for a meter level [param value] (0 at the bottom).
func _level_y(value: float, h: float) -> float:
	return h - clampf(value / float(_scale_max()), 0.0, 1.0) * h


## The bar's y of the locked zone's lower edge with [param locked] Moonlight locked (0 = nothing locked, at the top).
func _locked_edge_y(locked: float, h: float) -> float:
	return clampf(locked / float(_scale_max()), 0.0, 1.0) * h


func _draw_bar() -> void:
	var w: float = _bar.size.x
	var h: float = _bar.size.y
	if w <= 0.0 or h <= 0.0:
		return
	var track := Rect2(Vector2.ZERO, _bar.size)
	_bar.draw_rect(track, track_color)
	var dip: float = clunk_dip * _clunk
	var frees: bool = _predicted >= 0 and _preview_frees > 0
	var fade: float = break_fade if frees else 1.0
	var full: bool = _cap > 0 and _value + _locked >= _cap
	# The locked zone hangs from the top (a lower ceiling); during a break's unlock it draws back up from what was locked.
	var shown_locked: float = lerpf(float(_locked), float(_unlock_from), _unlock) if _unlock > 0.0 else float(_locked)
	var ceiling: float = _locked_edge_y(shown_locked, h)
	var top: float = _level_y(_value, h)
	if _drain > 0.0:
		# A reset: the free zone sinks to the bottom and the locked one draws back up.
		var d_top: float = _level_y(_drain_value * _drain, h)
		_bar.draw_rect(Rect2(0.0, d_top, w, h - d_top), fill_color)
		_bar.draw_rect(Rect2(0.0, 0.0, w, _locked_edge_y(_drain_locked * _drain, h)), locked_color)
	if _value > 0:
		_bar.draw_rect(Rect2(0.0, top + dip, w, h - top - dip), full_color if full else fill_color)
	if _unlock > 0.0 and _locked <= 0:
		_bar.draw_rect(Rect2(0.0, 0.0, w, ceiling), Color(locked_color, _unlock))
	if _locked > 0:
		_bar.draw_rect(Rect2(0.0, 0.0, w, ceiling), Color(locked_color, fade))
		if frees:
			_bar.draw_rect(Rect2(1.5, 1.5, w - 3.0, ceiling - 3.0), Color(drain_color, 1.0), false, 3.0)
		if _clunk > 0.0 and _clunk_to > _clunk_from:
			var slice_top: float = _locked_edge_y(_clunk_from, h)
			_bar.draw_rect(Rect2(0.0, slice_top, w, _locked_edge_y(_clunk_to, h) - slice_top), Color(clunk_color, clunk_color.a * _clunk))
		_bar.draw_line(Vector2(0.0, ceiling), Vector2(w, ceiling), Color(locked_edge_color, fade), 2.0)
		if ceiling >= lock_min_height:
			var glyph: float = minf(w * 0.7, ceiling - 4.0)
			var centre := Vector2(w * 0.5, ceiling * 0.5)
			LockGlyph.draw_lock(_bar, Rect2(centre - Vector2(glyph, glyph) * 0.5, Vector2(glyph, glyph)),
					Color(lock_glyph_color, fade), Color(locked_edge_color, fade))
	if _predicted >= 0:
		_draw_preview(w, h, top)
	if _pulse > 0.0 and _value > 0:
		var band: float = minf(18.0, h - top)
		_bar.draw_rect(Rect2(0.0, top, w, band), Color(pulse_color, pulse_color.a * _pulse))
	var units: int = _scale_max()
	if units <= 40:
		for unit: int in range(1, units):
			var y: float = _level_y(unit, h)
			var filled: bool = unit < _value or unit > units - _locked
			_bar.draw_line(Vector2(-notch_overhang, y), Vector2(w + notch_overhang, y), notch_filled_color if filled else notch_color, notch_width)
	_bar.draw_rect(track, track_border_color, false, 2.0)
	if is_spend_locked():
		LockGlyph.draw_spend_lock(_bar, track, spend_lock_color, spend_lock_outline)


## The held card's play on the bar: the hatched slice it would lock under the ceiling and the free Moonlight it would
## pay, the line at the height it needs, or the ghost.
func _draw_preview(w: float, h: float, top: float) -> void:
	if _preview_lock > 0:
		var paid_bottom: float = _level_y(_value - _preview_lock, h)
		_bar.draw_rect(Rect2(0.0, top, w, paid_bottom - top), drain_color)
		# After a break the locked room is free again: the new lock starts from what stays locked.
		var slice_top: float = _locked_edge_y(_locked - _preview_frees, h)
		_draw_hatch(Rect2(0.0, slice_top, w, _locked_edge_y(_preview_lock, h)))
	elif _preview_need > 0:
		var need_y: float = _level_y(_preview_need, h)
		_bar.draw_line(Vector2(-notch_overhang * 2.0, need_y), Vector2(w + notch_overhang * 2.0, need_y), need_color, 5.0)
	elif _predicted != _value:
		var ghost_top: float = _level_y(_predicted, h)
		if ghost_top < top:
			_bar.draw_rect(Rect2(0.0, ghost_top, w, top - ghost_top), ghost_color)
		else:
			_bar.draw_rect(Rect2(0.0, top, w, ghost_top - top), drain_color)
		_bar.draw_line(Vector2(-notch_overhang, ghost_top), Vector2(w + notch_overhang, ghost_top), prediction_color, 3.0)


## Silver diagonal hatching inside [param rect]: lines x = c + y, clipped to the rectangle.
func _draw_hatch(rect: Rect2) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	_bar.draw_rect(rect, Color(locked_color, 0.6))
	var c: float = rect.position.x - rect.end.y
	while c <= rect.end.x - rect.position.y:
		var y_start: float = maxf(rect.position.y, rect.position.x - c)
		var y_end: float = minf(rect.end.y, rect.end.x - c)
		if y_end > y_start:
			_bar.draw_line(Vector2(c + y_start, y_start), Vector2(c + y_end, y_end), hatch_color, 2.0, true)
		c += hatch_spacing
	_bar.draw_rect(rect, hatch_color, false, 1.5)
