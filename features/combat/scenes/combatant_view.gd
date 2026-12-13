class_name CombatantView
extends Control
## The witch or one enemy on the battlefield: placeholder body, health bar, block, traits, status counters
## and (enemies) the intent. It only displays what it is told; the combat scene feeds it values from the
## event playback. Lunge, hit flash, death fade and number popups are its own short tweens.

const POPUP_SCENE: PackedScene = preload("res://features/combat/scenes/number_popup.tscn")

## Intent colours by [enum EnemyActionData.Intent] (placeholder icon colour).
const INTENT_COLORS: Array[Color] = [
	Color(0.9, 0.3, 0.3), Color(0.35, 0.6, 0.95), Color(0.95, 0.75, 0.25),
	Color(0.4, 0.85, 0.5), Color(0.75, 0.4, 0.9), Color(0.6, 0.6, 0.6),
]
const INTENT_LABELS: Array[String] = ["ATK", "DEF", "BUFF", "HEAL", "DEBUFF", "?"]

## Show the intent box above the body (enemies).
@export var shows_intent: bool = true
## Show the health bar and block counter.
@export var shows_health: bool = true
## Colour of the health bar fill.
@export var health_color: Color = Color(0.75, 0.2, 0.2)
## How far (pixels) the body lunges toward its target.
@export_range(0, 400) var lunge_distance: float = 60.0
## Tint of the body while the drag-over preview says this combatant would die.
@export var death_preview_tint: Color = Color(1.0, 0.35, 0.32)
## Width (pixels) of the badge column in badge-only mode (combat overlay over the world).
@export_range(80, 400) var badge_width: float = 200.0
## Label of the permanent attack bonus trait line in the badge list ("Swell +2").
@export var attack_bonus_label: String = "Swell"
## Tooltip text of the attack bonus trait line.
@export var attack_bonus_description: String = "Every hit deals that much more damage for the rest of the fight."
## Colour of the chevron over the enemy the witch's plays aim at (PRD dream-deck "chain aim"); the combat
## scene sets it to its aim arrow colour.
@export var aim_color: Color = Color(1.0, 0.84, 0.3):
	set(value):
		aim_color = value
		if _aim_chevron != null:
			_aim_chevron.color = value

@onready var _intent_box: PanelContainer = %IntentBox
@onready var _intent_art: ArtView = %IntentArt
@onready var _intent_label: Label = %IntentLabel
@onready var _body: ArtView = %Body
@onready var _body_holder: Control = $VBox/BodyHolder
@onready var _vbox: VBoxContainer = $VBox
@onready var _name_label: Label = %NameLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _health_label: Label = %HealthLabel
@onready var _block_label: Label = %BlockLabel
@onready var _traits_label: Label = %TraitsLabel
@onready var _status_label: Label = %StatusLabel
@onready var _popup_layer: Control = %PopupLayer
@onready var _outcome_badge: OutcomeBadge = %OutcomeBadge
@onready var _aim_chevron: CombatIcon = %AimChevron

var _hit_tween: Tween
var _move_tween: Tween
var _badge_only: bool = false
var _dead: bool = false
var _intent_action: EnemyActionData
var _intent_note: String = ""
var _aimed: bool = false


func _ready() -> void:
	_intent_box.visible = shows_intent
	_health_bar.visible = shows_health
	_traits_label.visible = false
	_block_label.visible = false
	_status_label.text = ""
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


## Sets the placeholder body and name.
func set_look(display_name: String, color: Color, texture: Texture2D = null, flip: bool = false) -> void:
	_name_label.text = display_name
	_body.label_text = display_name
	_body.color = color
	_body.texture = texture
	_body.flip_h = flip


func show_health(health: int, max_health: int) -> void:
	_health_bar.max_value = max_health
	_health_bar.value = health
	_health_label.text = "%d / %d" % [health, max_health]


func show_block(block: int) -> void:
	_block_label.visible = block > 0 and shows_health
	_block_label.text = "Block %d" % block


## One line about the enemy's passive traits (empty hides it).
func show_traits(text: String) -> void:
	_traits_label.text = text
	_traits_label.visible = not text.is_empty()


## [param statuses]: dictionaries with name, stacks, shows_stacks, description (see [CombatViewState.Shown]). The badge
## number is the stack count (statuses that do not stack show the name only). [param attack_bonus] above 0 adds the
## permanent attack bonus trait as a line ("Swell +N", see [member attack_bonus_label]).
func show_statuses(statuses: Array[Dictionary], attack_bonus: int = 0) -> void:
	var lines: PackedStringArray = []
	var tips: PackedStringArray = []
	if attack_bonus != 0:
		lines.append("%s %+d" % [attack_bonus_label, attack_bonus])
		tips.append("%s %+d: %s" % [attack_bonus_label, attack_bonus, attack_bonus_description])
	for status: Dictionary in statuses:
		var stacks: int = status.get("stacks", 1)
		if status.get("shows_stacks", true):
			lines.append("%s %d" % [status["name"], stacks])
			tips.append("%s (%d): %s Lasts until the end of its turn." % [status["name"], stacks, status["description"]])
		else:
			lines.append(status["name"])
			tips.append("%s: %s Lasts until the end of its turn." % [status["name"], status["description"]])
	_status_label.text = "\n".join(lines)
	_status_label.tooltip_text = "\n".join(tips)


## The status lines shown right now (test API).
func get_status_text() -> String:
	return _status_label.text


## Shows what the enemy will do on its next turn (null hides it).
func show_intent(action: EnemyActionData) -> void:
	_intent_action = action
	_intent_box.visible = shows_intent and action != null
	if action == null:
		return
	var kind: int = clampi(action.intent, 0, INTENT_COLORS.size() - 1)
	_intent_art.color = INTENT_COLORS[kind]
	_intent_art.texture = action.intent_icon
	_intent_art.label_text = INTENT_LABELS[kind] if action.intent_icon == null else ""
	_intent_label.text = "%s\n%s" % [action.display_name, action.get_rules_text()]
	_intent_box.tooltip_text = "Next turn: %s" % action.get_rules_text()
	if not _intent_note.is_empty():
		_intent_label.text = "%s\n%s" % [_intent_note, _intent_label.text]
		_intent_box.tooltip_text = "%s\n%s" % [_intent_note, _intent_box.tooltip_text]
	_intent_box.modulate = Color(1, 1, 1, 0.55) if _intent_note.begins_with("Asleep") else Color.WHITE


## A note shown over the intent while the enemy is asleep or charmed ("Asleep: skips its turn"); empty clears it.
func set_intent_note(note: String) -> void:
	if note == _intent_note:
		return
	_intent_note = note
	show_intent(_intent_action)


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
func spawn_popup(text: String, color: Color, duration: float) -> void:
	if duration <= 0.0:
		return
	var popup: NumberPopup = POPUP_SCENE.instantiate()
	_popup_layer.add_child(popup)
	popup.position = Vector2(0, 30.0 + 30.0 * (_popup_layer.get_child_count() % 3))
	popup.size = Vector2(_popup_layer.size.x, 40)
	popup.start(text, color, duration)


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


func is_badge_only() -> bool:
	return _badge_only


## True once [method play_death] ran (the view stays hidden for the rest of the fight).
func is_dead() -> bool:
	return _dead


## Places the badge column so its bottom centre sits on [param anchor] (viewport pixels, just above the actor);
## with [param below] its TOP centre sits on the anchor (just under the actor's feet).
## [constant Vector2.INF] (no actor) hides it; a fallen combatant stays hidden.
func place_at_anchor(anchor: Vector2, below: bool = false) -> void:
	if not anchor.is_finite():
		visible = false
		return
	if not _dead:
		visible = true
	var height: float = _vbox.get_combined_minimum_size().y
	size = Vector2(badge_width, height)
	global_position = anchor - Vector2(badge_width * 0.5, 0.0 if below else height)


## Global rect of the body (placeholder portrait); sequence VFX wrap around it.
func get_body_global_rect() -> Rect2:
	return _body_holder.get_global_rect()
