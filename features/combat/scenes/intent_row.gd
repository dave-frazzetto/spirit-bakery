class_name IntentRow
extends HFlowContainer
## The icons of an enemy's next action, one [BadgeIcon] per effect (SDD 6 FR-30), centred and wrapping (no limit).
## It only displays the [IntentForecast] parts it is given.

const ICON_SCENE: PackedScene = preload("res://features/combat/scenes/badge_icon.tscn")
## Placeholder shape per icon kind; every other kind is an orb.
const SHAPES: Dictionary[StringName, CombatIcon.Shape] = {
	IntentIconSet.ATTACK: CombatIcon.Shape.SWORD,
	IntentIconSet.BLOCK: CombatIcon.Shape.SHIELD,
	IntentIconSet.HEAL: CombatIcon.Shape.HEART,
	IntentIconSet.SPORES: CombatIcon.Shape.SKULL,
	IntentIconSet.SHIELD: CombatIcon.Shape.SHIELD,
	IntentIconSet.ON_DEATH: CombatIcon.Shape.SKULL,
}

## Art and placeholder colours per kind.
@export var icon_set: IntentIconSet
## The status row: badges widen for counts of two or more digits ([member BadgeIcon.widens_for_count]).
@export var widens_for_count: bool = false

var _icons: Array[BadgeIcon] = []
var _suppressed: bool = false
var _style_outline: Color = Color.BLACK
var _style_outline_size: int = 0
var _style_plate: StyleBox


## One icon per part (reusing the old ones, hiding extras); every icon carries [param tip], the whole action
## (an empty tip gives each icon its own [member IntentForecast.Part.text], as the status row does).
func show_parts(parts: Array[IntentForecast.Part], tip: String) -> void:
	var grey: Color = Color(0.6, 0.6, 0.6)
	for i: int in parts.size():
		if i >= _icons.size():
			var icon: BadgeIcon = ICON_SCENE.instantiate()
			icon.widens_for_count = widens_for_count
			add_child(icon)
			_icons.append(icon)
			icon.tooltips_suppressed = _suppressed
			if _style_plate != null:
				icon.apply_badge_style(_style_outline, _style_outline_size, _style_plate)
		var part: IntentForecast.Part = parts[i]
		var texture: Texture2D = part.texture
		var color: Color = grey
		if icon_set != null:
			if texture == null:
				texture = icon_set.texture_for(part.kind, part.fallback_kind)
			color = part.color if part.color.a > 0.0 else icon_set.color_for(part.kind, part.fallback_kind, grey)
		elif part.color.a > 0.0:
			color = part.color
		var shape: CombatIcon.Shape = SHAPES.get(part.kind, CombatIcon.Shape.ORB)
		var badge: BadgeIcon = _icons[i]
		badge.visible = true
		badge.show_icon(texture, shape, color)
		badge.set_count(part.amount)
		badge.set_tip(tip if not tip.is_empty() else part.text)
	for i: int in range(parts.size(), _icons.size()):
		_icons[i].visible = false


func set_tooltips_suppressed(on: bool) -> void:
	_suppressed = on
	for icon: BadgeIcon in _icons:
		icon.tooltips_suppressed = on


## Styles the icons now and the ones added later.
func apply_badge_style(outline_color: Color, outline_size: int, plate: StyleBox) -> void:
	_style_outline = outline_color
	_style_outline_size = outline_size
	_style_plate = plate
	for icon: BadgeIcon in _icons:
		icon.apply_badge_style(outline_color, outline_size, plate)


## Number of visible icons.
func get_icon_count() -> int:
	var n: int = 0
	for icon: BadgeIcon in _icons:
		if icon.visible:
			n += 1
	return n


## The [param i]th visible icon (null when out of range).
func get_icon(i: int) -> BadgeIcon:
	var n: int = 0
	for icon: BadgeIcon in _icons:
		if icon.visible:
			if n == i:
				return icon
			n += 1
	return null


## The tip of the visible icon under [param global_point] ("" when none).
func tooltip_at(global_point: Vector2) -> String:
	for icon: BadgeIcon in _icons:
		if icon.visible and icon.get_global_rect().has_point(global_point):
			return icon.tooltip_text
	return ""
