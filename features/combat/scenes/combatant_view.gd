class_name CombatantView
extends Control
## The witch or one enemy on the battlefield: placeholder body, health bar, block, traits, status counters
## and (enemies) the intent. It only displays what it is told; the combat scene feeds it values from the
## event playback. Lunge, hit flash, death fade and number popups are its own short tweens.

const POPUP_SCENE: PackedScene = preload("res://features/combat/scenes/number_popup.tscn")

## Show the intent box above the body (enemies).
@export var shows_intent: bool = true
## Show the health bar and block counter.
@export var shows_health: bool = true
## Colour of the health bar fill.
@export var health_color: Color = Color(0.75, 0.2, 0.2)
## How far (pixels) the body lunges toward its target.
@export_range(0, 400) var lunge_distance: float = 60.0
## How high (pixels) the body hops when it leaves or comes back ([method show_present]).
@export_range(0, 200) var leave_hop: float = 50.0
## Tint of the body while the drag-over preview says this combatant would die.
@export var death_preview_tint: Color = Color(1.0, 0.35, 0.32)
## Width (pixels) of the badge column in badge-only mode (combat overlay over the world).
@export_range(80, 400) var badge_width: float = 200.0
## Width (pixels) of the foot column of split badges (block, traits, statuses): narrower than the head column so
## that, in a depth formation, a back-row enemy's feet column fits in the gap between two front-row bodies; the
## status icons wrap to its width.
@export_range(60, 400) var feet_width: float = 150.0
## Label of the permanent attack bonus trait line in the badge list ("Swell +2").
@export var attack_bonus_label: String = "Swell"
## Tooltip text of the attack bonus trait line.
@export var attack_bonus_description: String = "Deals that much more damage for the rest of the fight."
## Label and tooltip of the shield charges trait ("Shield 2").
@export var shield_label: String = "Shield"
@export var shield_description: String = "each charge negates one hit."
## Label of the on-death trait tooltip ("On death: Splits into two").
@export var on_death_label: String = "On death"
## Over the stun symbol, and its tooltip.
@export var stunned_label: String = "Stunned"
@export var stunned_description: String = "it does nothing now and changes on its next turn."
## Placeholder colours of the shield and on-death icons.
@export var shield_color: Color = Color(0.55, 0.78, 1.0)
@export var on_death_color: Color = Color(0.85, 0.45, 0.35)
## Placeholder colour of the passive traits icon.
@export var traits_color: Color = Color(0.95, 0.75, 0.55)
## Placeholder colour of the attack bonus icon.
@export var attack_bonus_color: Color = Color(0.95, 0.55, 0.25)
## Colour of the chevron over the enemy the witch's plays aim at (PRD dream-deck "chain aim"); the combat
## scene sets it to its aim arrow colour.
@export var aim_color: Color = Color(1.0, 0.84, 0.3):
	set(value):
		aim_color = value
		if _aim_chevron != null:
			_aim_chevron.color = value

@onready var _hover_area: TooltipArea = %HoverArea
@onready var _intent_box: PanelContainer = %IntentBox
@onready var _intent_note_label: Label = %IntentNote
@onready var _intent_row: IntentRow = %IntentRow
@onready var _body: ArtView = %Body
@onready var _body_holder: Control = $VBox/BodyHolder
@onready var _vbox: VBoxContainer = $VBox
@onready var _name_label: Label = %NameLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _health_label: Label = %HealthLabel
@onready var _grey_part: ColorRect = %GreyPart
@onready var _block_label: Label = %BlockLabel
@onready var _status_row: IntentRow = %StatusRow
@onready var _foot_box: VBoxContainer = %FootBox
@onready var _zone_area: Control = %ZoneArea
@onready var _popup_layer: Control = %PopupLayer
@onready var _outcome_badge: OutcomeBadge = %OutcomeBadge
@onready var _aim_chevron: CombatIcon = %AimChevron

var _hit_tween: Tween
var _move_tween: Tween
var _badge_only: bool = false
## Split badges (an enemy over a world stage): this view is the HEAD column (intent, health bar); block, traits and
## statuses live in the FOOT column ([member _foot_box]) that hangs under the actor's feet. See [method set_split_badges].
var _split: bool = false
var _dead: bool = false
var _intent_action: EnemyActionData
var _intent_parts: Array[IntentForecast.Part] = []
var _intent_note: String = ""
## Shows the stun symbol in place of the intent ([method set_stunned]).
var _stunned: bool = false
var _traits_text: String = ""
var _on_death_text: String = ""
var _shield_charges: int = 0
var _status_text: String = ""
var _statuses: Array[Dictionary] = []
var _attack_bonus: int = 0
@export_group("Badges")
## Outline colour of the badge texts (name, health, block, traits, statuses).
@export var badge_outline_color: Color = Color(0.02, 0.01, 0.04, 1)
## Outline thickness of the badge texts, in pixels.
@export_range(0, 16) var badge_outline_size: int = 4
## Colour of the dark plate behind block, traits, statuses and the intent.
@export var badge_plate_color: Color = Color(0.04, 0.03, 0.07, 0.78)
## Plate content margins (x: left and right, y: top and bottom).
@export var badge_plate_margin: Vector2 = Vector2(8, 2)
## Corner radius of the badge plate.
@export_range(0, 24) var badge_plate_corner: int = 6
@export_group("")

var _aimed: bool = false
var _hover_margins: Vector4 = Vector4.ZERO


func _ready() -> void:
	_intent_box.visible = shows_intent
	_health_bar.visible = shows_health
	_block_label.visible = false
	_style_badges()
	_intent_row.apply_badge_style(badge_outline_color, badge_outline_size, make_badge_plate())
	_status_row.apply_badge_style(badge_outline_color, badge_outline_size, make_badge_plate())
	var fill := StyleBoxFlat.new()
	fill.bg_color = health_color
	fill.set_corner_radius_all(4)
	_health_bar.add_theme_stylebox_override(&"fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.2, 0.08, 0.08)
	back.set_corner_radius_all(4)
	_health_bar.add_theme_stylebox_override(&"background", back)
	_aim_chevron.color = aim_color
	_refresh_aim()
	_hover_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# item_rect_changed fires on moves as well as resizes: the body slides when the intent box above it grows.
	item_rect_changed.connect(_layout_hover_area)
	_body_holder.item_rect_changed.connect(_layout_hover_area)


## A new dark plate under badge text, from the Badges exports (also for icon + number widgets).
func make_badge_plate() -> StyleBoxFlat:
	var plate := StyleBoxFlat.new()
	plate.bg_color = badge_plate_color
	plate.set_corner_radius_all(badge_plate_corner)
	plate.content_margin_left = badge_plate_margin.x
	plate.content_margin_right = badge_plate_margin.x
	plate.content_margin_top = badge_plate_margin.y
	plate.content_margin_bottom = badge_plate_margin.y
	return plate


func _style_badges() -> void:
	for label: Label in [_intent_note_label, _name_label, _health_label, _block_label]:
		label.add_theme_color_override(&"font_outline_color", badge_outline_color)
		label.add_theme_constant_override(&"outline_size", badge_outline_size)
	_block_label.add_theme_stylebox_override(&"normal", make_badge_plate())
	_intent_box.add_theme_stylebox_override(&"panel", make_badge_plate())


## Sets the placeholder body and name.
func set_look(display_name: String, color: Color, texture: Texture2D = null) -> void:
	_name_label.text = display_name
	_body.label_text = display_name
	_body.color = color
	_body.texture = texture
	# Enemy art is pixel art: drawn sharp.
	_body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if texture != null else CanvasItem.TEXTURE_FILTER_PARENT_NODE


## [param grey] (the witch under Oni's rules): health lost that a heal can still give back, shown after the fill.
func show_health(health: int, max_health: int, grey: int = 0) -> void:
	_grey_part.visible = grey > 0 and max_health > 0
	if _grey_part.visible:
		_grey_part.anchor_left = float(health) / max_health
		_grey_part.anchor_right = float(mini(health + grey, max_health)) / max_health
		_grey_part.tooltip_text = "Grey part (%d): health lost since you last ended a turn. Healing only refills this." % grey
	_health_bar.max_value = max_health
	_health_bar.value = health
	_health_label.text = "%d / %d" % [health, max_health]


func show_block(block: int) -> void:
	_block_label.visible = block > 0 and shows_health
	_block_label.text = "Block %d" % block


## The passive traits as one icon whose tooltip is [param text] (empty hides it).
func show_traits(text: String) -> void:
	_traits_text = text
	_refresh_status_row()


## [param statuses]: dictionaries with name, stacks, shows_stacks, icon (the status's texture), description (see [CombatViewState.Shown]).
## One [BadgeIcon] each, its number the stack count (none for statuses that do not stack). [param attack_bonus]
## other than 0 adds the permanent attack bonus trait (Swell) with its total.
func show_statuses(statuses: Array[Dictionary], attack_bonus: int = 0, shield_charges: int = 0) -> void:
	_statuses = statuses
	_attack_bonus = attack_bonus
	_shield_charges = shield_charges
	_refresh_status_row()


## The on-death trait as one icon whose tooltip is [param text] (empty hides it).
func show_on_death(text: String) -> void:
	_on_death_text = text
	_refresh_status_row()


func _refresh_status_row() -> void:
	var parts: Array[IntentForecast.Part] = []
	var lines: PackedStringArray = []
	if not _traits_text.is_empty():
		var trait_part := IntentForecast.Part.new()
		trait_part.kind = &"trait"
		trait_part.fallback_kind = IntentIconSet.BUFF
		trait_part.color = traits_color
		trait_part.text = "Traits: %s" % _traits_text
		parts.append(trait_part)
	if not _on_death_text.is_empty():
		var death_part := IntentForecast.Part.new()
		death_part.kind = IntentIconSet.ON_DEATH
		death_part.fallback_kind = IntentIconSet.BUFF
		death_part.color = on_death_color
		death_part.text = "%s: %s" % [on_death_label, _on_death_text]
		parts.append(death_part)
	if _shield_charges > 0:
		var shield_part := IntentForecast.Part.new()
		shield_part.kind = IntentIconSet.SHIELD
		shield_part.fallback_kind = IntentIconSet.BUFF
		shield_part.color = shield_color
		shield_part.amount = _shield_charges
		shield_part.text = "%s (%d): %s" % [shield_label, _shield_charges, shield_description]
		parts.append(shield_part)
		lines.append("%s %d" % [shield_label, _shield_charges])
	if _attack_bonus != 0:
		var bonus := IntentForecast.Part.new()
		bonus.kind = &"attack_bonus"
		bonus.fallback_kind = IntentIconSet.BUFF
		bonus.color = attack_bonus_color
		bonus.amount = absi(_attack_bonus)
		bonus.text = "%s %+d: %s" % [attack_bonus_label, _attack_bonus, attack_bonus_description]
		parts.append(bonus)
		lines.append("%s %+d" % [attack_bonus_label, _attack_bonus])
	for status: Dictionary in _statuses:
		var part := IntentForecast.Part.new()
		part.kind = status["id"]
		part.fallback_kind = IntentIconSet.BUFF
		part.texture = status.get("icon")
		var stacks: int = status.get("stacks", 1)
		if status.get("shows_stacks", true):
			part.amount = stacks
			part.text = "%s (%d): %s%s" % [status["name"], stacks, status["description"], _lasts_text(status)]
			lines.append("%s %d" % [status["name"], stacks])
		else:
			part.text = "%s: %s%s" % [status["name"], status["description"], _lasts_text(status)]
			lines.append(status["name"])
		parts.append(part)
	_status_text = "\n".join(lines)
	_status_row.show_parts(parts, "")
	_status_row.visible = not parts.is_empty()


static func _lasts_text(status: Dictionary) -> String:
	return "" if status.get("persists", false) else " Lasts until the end of its turn."


## The status lines shown right now (test API).
func get_status_text() -> String:
	return _status_text


## The status icons (test API).
func get_status_row() -> IntentRow:
	return _status_row


## Shows what the enemy will do on its next turn as icons with numbers ([param parts] from [IntentForecast]);
## null hides it. A stunned enemy shows the stun symbol instead ([method set_stunned]).
func show_intent(action: EnemyActionData, parts: Array[IntentForecast.Part] = []) -> void:
	_intent_action = action
	_intent_parts = parts
	if _stunned and shows_intent:
		_show_stun()
		return
	_intent_box.visible = shows_intent and action != null
	if action == null or not shows_intent:
		_set_hover_tip("")
		return
	var tip: String = IntentForecast.tooltip(action)
	_intent_note_label.text = _intent_note
	_intent_note_label.visible = not _intent_note.is_empty()
	if not _intent_note.is_empty():
		tip = "%s\n%s" % [_intent_note, tip]
	_intent_row.show_parts(parts, tip)
	_set_hover_tip(tip)
	_intent_box.modulate = Color(1, 1, 1, 0.55) if _intent_note.begins_with("Asleep") else Color.WHITE


## The stun symbol stands in place of the intent until this is called with false.
func set_stunned(on: bool) -> void:
	if on == _stunned:
		return
	_stunned = on
	show_intent(_intent_action, _intent_parts)


func _show_stun() -> void:
	var part := IntentForecast.Part.new()
	part.kind = IntentIconSet.STUNNED
	var tip: String = "%s: %s" % [stunned_label, stunned_description]
	_intent_box.visible = true
	_intent_box.modulate = Color.WHITE
	_intent_note_label.text = stunned_label
	_intent_note_label.visible = true
	_intent_row.show_parts([part] as Array[IntentForecast.Part], tip)
	_set_hover_tip(tip)


## True while the stun symbol shows (tests).
func is_stun_shown() -> bool:
	return _stunned and _intent_box.visible


## A note shown over the intent while the enemy is asleep or Tempted ("Asleep: skips its turn"); empty clears it.
func set_intent_note(note: String) -> void:
	if note == _intent_note:
		return
	_intent_note = note
	show_intent(_intent_action, _intent_parts)


## Body lunges [param direction] (+1 right, -1 left) and returns. [param duration] <= 0 does nothing.
func play_lunge(direction: float, duration: float) -> void:
	if duration <= 0.0:
		return
	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()
	_body.position.x = 0.0
	_move_tween = create_tween()
	_move_tween.tween_property(_body, "position:x", direction * lunge_distance, duration * 0.4).set_ease(Tween.EASE_OUT)
	_move_tween.tween_property(_body, "position:x", 0.0, duration * 0.6).set_ease(Tween.EASE_IN)


## The combatant leaves the battlefield (a hop, then it fades) or comes back (it fades in with a hop); the view keeps its
## place. [param duration] <= 0 does it at once.
func show_present(present: bool, duration: float) -> void:
	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()
	_body.position = Vector2.ZERO
	var alpha: float = 1.0 if present else 0.0
	if duration <= 0.0:
		modulate.a = alpha
		return
	_move_tween = create_tween()
	if present:
		_move_tween.tween_property(self, "modulate:a", 1.0, duration * 0.3)
	_move_tween.tween_property(_body, "position:y", -leave_hop, duration * 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_move_tween.tween_property(_body, "position:y", 0.0, duration * 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if not present:
		_move_tween.parallel().tween_property(self, "modulate:a", 0.0, duration * 0.4)


## White-red flash when hit; [param color] tints the flash (green heal, blue block).
func play_flash(color: Color, duration: float) -> void:
	if duration <= 0.0:
		return
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	_body.modulate = color
	_hit_tween = create_tween()
	_hit_tween.tween_property(_body, "modulate", Color.WHITE, duration)


## Fades the view out and hides it (it leaves the row so the others shift forward).
func play_death(duration: float) -> void:
	_dead = true
	_aimed = false
	_refresh_aim()
	if duration <= 0.0:
		visible = false
		return
	var tween: Tween = create_tween()
	tween.tween_property(self, "modulate:a", 0.0, duration)
	tween.tween_callback(func() -> void: visible = false)


## Spawns a floating number above the body. [param duration] <= 0 spawns nothing.
func spawn_popup(text: String, color: Color, duration: float, outline: Color = NumberPopup.DEFAULT_OUTLINE) -> void:
	if duration <= 0.0:
		return
	var popup: NumberPopup = POPUP_SCENE.instantiate()
	_popup_layer.add_child(popup)
	popup.position = Vector2(0, 30.0 + 30.0 * (_popup_layer.get_child_count() % 3))
	popup.size = Vector2(_popup_layer.size.x, 40)
	popup.start(text, color, duration, outline)


## Shows the drag-over play preview on this combatant (see [OutcomeBadge]); [param dies] also tints the body red.
func show_outcome_preview(damage: int, dies: bool, block: int, heal: int) -> void:
	_outcome_badge.show_outcome(damage, dies, block, heal)
	if _hit_tween != null and _hit_tween.is_valid():
		_hit_tween.kill()
	_body.modulate = death_preview_tint if dies else Color.WHITE


func clear_outcome_preview() -> void:
	_outcome_badge.clear()
	if _hit_tween == null or not _hit_tween.is_valid():
		_body.modulate = Color.WHITE


## Marks this enemy as the one the witch's plays aim at (the chevron over it).
func set_aimed(aimed: bool) -> void:
	_aimed = aimed
	_refresh_aim()


func is_aimed() -> bool:
	return _aimed


## True while the aim chevron shows (tests and screenshots).
func is_aim_chevron_visible() -> bool:
	return _aim_chevron.visible


func _refresh_aim() -> void:
	if _aim_chevron != null:
		_aim_chevron.visible = _aimed and not _dead


func get_outcome_badge() -> OutcomeBadge:
	return _outcome_badge


## True while the body carries the death preview tint (tests).
func is_death_previewed() -> bool:
	return _outcome_badge.dies_shown and _body.modulate == death_preview_tint


## Badge-only mode (combat overlay, Explorable Abyss SDD 7): no body, portrait or name, only the badges
## (intent, health bar, block, statuses, popups, outcome preview); the actor itself stands in the world
## and the combat scene moves this view to its screen anchor with [method place_at_anchor].
func set_badge_only(enabled: bool) -> void:
	_badge_only = enabled
	_body.visible = not enabled
	_name_label.visible = not enabled
	_body_holder.custom_minimum_size = Vector2.ZERO if enabled else Vector2(0, 190)
	if enabled:
		custom_minimum_size = Vector2(badge_width, 0.0)
		size = Vector2(badge_width, _vbox.get_combined_minimum_size().y)
	_layout_hover_area()


func is_badge_only() -> bool:
	return _badge_only


## Splits the badges in two columns (badge-only mode, enemies): the intent and the health bar stay in this view, the
## block, the traits and the statuses move to a foot column that [method place_split] hangs under the actor's feet.
## Off puts them back in the one column.
func set_split_badges(enabled: bool) -> void:
	if enabled == _split:
		return
	_split = enabled
	var target: Control = _foot_box if enabled else _vbox
	for node: Control in [_block_label, _status_row]:
		node.reparent(target, false)
	# In the narrow foot column the block plate shrinks to its text and stays in the middle.
	_block_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if enabled else Control.SIZE_FILL
	_foot_box.custom_minimum_size = Vector2(feet_width, 0.0)
	_foot_box.visible = enabled
	_layout_hover_area()


func is_split() -> bool:
	return _split


## True once [method play_death] ran (the view stays hidden for the rest of the fight).
func is_dead() -> bool:
	return _dead


## The badge's size (pixels) as [method place_at_anchor] lays it out: the badge width and the column's height (with
## split badges, the head column's).
func get_badge_size() -> Vector2:
	return Vector2(badge_width, _vbox.get_combined_minimum_size().y)


## Places the badge column so its bottom centre sits on [param anchor] (viewport pixels, just above the actor);
## with [param below] its TOP centre sits on the anchor (just under the actor's feet).
## [constant Vector2.INF] (no actor) hides it; a fallen combatant stays hidden.
func place_at_anchor(anchor: Vector2, below: bool = false) -> void:
	if not anchor.is_finite():
		visible = false
		return
	if not _dead:
		visible = true
	_order_for_anchor(below)
	var height: float = _vbox.get_combined_minimum_size().y
	size = Vector2(badge_width, height)
	global_position = anchor - Vector2(badge_width * 0.5, 0.0 if below else height)
	_layout_hover_area()


## Split badges: the head column stands on [param head_anchor] (bottom centre, just above the actor's head), the foot
## column hangs from [param feet_anchor] (top centre, just under its feet). [constant Vector2.INF] as the head anchor
## (no actor) hides the view; as the feet anchor only the foot column.
func place_split(head_anchor: Vector2, feet_anchor: Vector2) -> void:
	if not head_anchor.is_finite():
		visible = false
		return
	if not _dead:
		visible = true
	_order_for_anchor(false)
	var head_height: float = _vbox.get_combined_minimum_size().y
	size = Vector2(badge_width, head_height)
	global_position = head_anchor - Vector2(badge_width * 0.5, head_height)
	_foot_box.visible = feet_anchor.is_finite()
	if feet_anchor.is_finite():
		_foot_box.size = get_feet_size()
		_foot_box.global_position = feet_anchor - Vector2(feet_width * 0.5, 0.0)
	_layout_drop_area()
	_layout_hover_area()


## The size (pixels) of the foot column as [method place_split] lays it out; zero high with nothing to carry.
func get_feet_size() -> Vector2:
	return Vector2(feet_width, _foot_box.get_combined_minimum_size().y)


## Global rect of the foot column (empty unless the badges are split and the column shows).
func get_feet_global_rect() -> Rect2:
	if not _split or not _foot_box.visible:
		return Rect2()
	return Rect2(_foot_box.global_position, get_feet_size())


## The control a dropped card is tested against: this view, or, with split badges, an invisible area spanning from the
## top of the head column to the bottom of the foot column (the actor stands between them).
func get_drop_area() -> Control:
	return _zone_area if _split else self


func _layout_drop_area() -> void:
	var head: Rect2 = get_global_rect()
	var feet: Rect2 = get_feet_global_rect()
	if not _foot_box.visible:
		_zone_area.size = head.size
		_zone_area.global_position = head.position
		return
	var bounds: Rect2 = head.expand(feet.position).expand(feet.end)
	_zone_area.global_position = bounds.position
	_zone_area.size = bounds.size


## Hanging below the actor, the health bar comes first and the intent right under it; above the actor (or
## standalone) the intent stays on top, nearest the enemy's head.
func _order_for_anchor(below: bool) -> void:
	var intent_box: Control = _vbox.get_node(^"IntentBox")
	var health_bar: Control = _vbox.get_node(^"HealthBar")
	if below and intent_box.get_index() < health_bar.get_index():
		_vbox.move_child(intent_box, health_bar.get_index())  # lands right after the health bar
	elif not below and intent_box.get_index() != 0:
		_vbox.move_child(intent_box, 0)


## Global rect of the body (placeholder portrait); sequence VFX wrap around it.
func get_body_global_rect() -> Rect2:
	return _body_holder.get_global_rect()


## How far (left, top, right, bottom pixels) the hover area reaches past the badge column in badge-only mode,
## so it covers the actor standing in the world (the same margins as the enemy's drop zone).
func set_hover_margins(margins: Vector4) -> void:
	_hover_margins = margins
	_layout_hover_area()


## The hover area covers the body (standalone) or the badge column grown by the hover margins (badge-only).
func _layout_hover_area() -> void:
	if _hover_area == null:
		return
	if _split:
		# The actor stands between the head column and the foot column: that band, wider by the reach margins.
		var feet: Rect2 = get_feet_global_rect()
		var shown: bool = _foot_box.visible
		var top: float = size.y
		var bottom: float = feet.position.y - global_position.y if shown else top
		var left: float = minf(0.0, feet.position.x - global_position.x) if shown else 0.0
		var right: float = maxf(size.x, feet.end.x - global_position.x) if shown else size.x
		_hover_area.position = Vector2(left - _hover_margins.x, top)
		_hover_area.size = Vector2(right - left + _hover_margins.x + _hover_margins.z, maxf(bottom - top, 0.0))
	elif _badge_only:
		# Only the actor's side of the column (the reach margin), never the badge column itself, so a neighbour's
		# hover area cannot cover this view's own badge icons and steal their tooltips.
		var width: float = size.x + _hover_margins.x + _hover_margins.z
		if _hover_margins.y >= _hover_margins.w:
			_hover_area.position = Vector2(-_hover_margins.x, -_hover_margins.y)
			_hover_area.size = Vector2(width, _hover_margins.y)
		else:
			_hover_area.position = Vector2(-_hover_margins.x, size.y)
			_hover_area.size = Vector2(width, _hover_margins.w)
	else:
		var rect: Rect2 = _body_holder.get_global_rect()
		_hover_area.global_position = rect.position
		_hover_area.size = rect.size


## The intent tip lives on the hover area; empty (no intent) makes it ignore the pointer.
func _set_hover_tip(tip: String) -> void:
	_hover_area.tooltip_text = tip
	_hover_area.mouse_filter = Control.MOUSE_FILTER_PASS if not tip.is_empty() else Control.MOUSE_FILTER_IGNORE
	_layout_hover_area()
	_layout_hover_area.call_deferred()


## Hides the intent tooltips (icons and hover area) while a card is dragged.
func set_tooltips_suppressed(on: bool) -> void:
	_hover_area.suppressed = on
	_intent_row.set_tooltips_suppressed(on)
	_status_row.set_tooltips_suppressed(on)


## The intent tip of the icon under [param global_point] with the note in front ("" when no icon is there).
func intent_tooltip_at(global_point: Vector2) -> String:
	if _dead:
		return ""
	if _status_row.visible:
		var status_tip: String = _status_row.tooltip_at(global_point)
		if not status_tip.is_empty():
			return status_tip
	if not _intent_box.visible:
		return ""
	return _intent_row.tooltip_at(global_point)
