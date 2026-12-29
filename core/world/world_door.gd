@tool
class_name WorldDoor
extends WorldSpot
## A placeholder door of a walkable room (the shop front's way back to the kitchen, the bakery's doors to the shop and
## the Abyss): a panel in a timber frame with a sign above it. The witch uses it with the interact action when she
## stands within [member WorldSpot.reach]; the room's host decides what using it means. A door may glow (a soft light
## and a bright plate round the panel), carry a small note over its sign ("Come back tomorrow") and be locked
## (dimmed, no glow). An open door carries the [InteractionStar] unless [member shows_star] is off. Presentation only.

## The word on the sign over the door ("" hides the sign).
@export var sign_text: String = "Kitchen":
	set(value):
		sign_text = value
		_refresh()
@export var sign_color: Color = Color(1.0, 0.93, 0.78):
	set(value):
		sign_color = value
		_refresh()
@export var panel_color: Color = Color(0.55, 0.34, 0.18):
	set(value):
		panel_color = value
		_refresh()
@export var frame_color: Color = Color(0.3, 0.2, 0.14):
	set(value):
		frame_color = value
		_refresh()
## The colour of the door's glow (its light and the plate round the panel); transparent = no glow.
@export var glow_color: Color = Color(0, 0, 0, 0):
	set(value):
		glow_color = value
		_refresh()
## Strength of the glow's light.
@export_range(0.0, 4.0, 0.05) var glow_energy: float = 1.0:
	set(value):
		glow_energy = value
		_refresh()
## How far the glow's light reaches, in metres.
@export_range(1.0, 12.0, 0.5) var glow_range: float = 4.0:
	set(value):
		glow_range = value
		_refresh()

## Shows the "you can use this" star while the door is open.
@export var shows_star: bool = true:
	set(value):
		shows_star = value
		_refresh()

@export_group("Hint")
## Colour of the plate and the light while the door is hinted ([method set_hint]).
@export var hint_color: Color = Color(1.0, 0.82, 0.35)
## Plate strength range: it breathes between the two.
@export_range(0.0, 1.0, 0.01) var hint_min: float = 0.3
@export_range(0.0, 1.0, 0.01) var hint_max: float = 0.95
## The light's strength at the top of a breath.
@export_range(0.0, 8.0, 0.1) var hint_energy: float = 3.5
## Breaths per second.
@export_range(0.1, 4.0, 0.05) var hint_speed: float = 1.1

var _hint_on: bool = false
var _time: float = 0.0
var _locked: bool = false
var _note_text: String = ""

@onready var _panel: MeshInstance3D = $Panel
@onready var _plate: MeshInstance3D = $Plate
@onready var _posts: Array[MeshInstance3D] = [$PostLeft, $PostRight, $Lintel]
@onready var _sign: Label3D = $Sign
@onready var _note: Label3D = $Note
@onready var _light: OmniLight3D = $Light
@onready var _star: InteractionStar = $Star


func _ready() -> void:
	# Materials are shared by every instance of the scene: each door tints its own copies.
	_panel.material_override = _panel.material_override.duplicate()
	_plate.material_override = _plate.material_override.duplicate()
	for post: MeshInstance3D in _posts:
		post.material_override = post.material_override.duplicate()
	_refresh()


func _process(delta: float) -> void:
	_time += delta
	var breath: float = 0.5 + 0.5 * sin(_time * TAU * hint_speed)
	(_plate.material_override as StandardMaterial3D).albedo_color = Color(hint_color, lerpf(hint_min, hint_max, breath))
	_light.light_energy = lerpf(hint_energy * 0.3, hint_energy, breath)
	(_panel.material_override as StandardMaterial3D).emission_energy_multiplier = lerpf(hint_min, hint_max, breath)


## A strong breathing golden glow that says "come here" (off by default; a locked door never shows it).
func set_hint(on: bool) -> void:
	if on == _hint_on:
		return
	_hint_on = on
	_refresh()


func is_hint_on() -> bool:
	return _hint_on


## Locks the door (dimmed, no glow) or opens it again.
func set_locked(locked: bool) -> void:
	_locked = locked
	_refresh()


func is_locked() -> bool:
	return _locked


## Shows [param text] floating over the door ("" hides it).
func set_note(text: String) -> void:
	_note_text = text
	_refresh()


func note_text() -> String:
	return _note_text


func _refresh() -> void:
	if not is_node_ready():
		return
	var dim: float = 0.45 if _locked else 1.0
	var tone := Color(dim, dim, dim, 1.0)
	(_panel.material_override as StandardMaterial3D).albedo_color = panel_color * tone
	for post: MeshInstance3D in _posts:
		(post.material_override as StandardMaterial3D).albedo_color = frame_color * tone
	var glows: bool = glow_color.a > 0.0 and not _locked
	_plate.visible = glows
	if glows:
		(_plate.material_override as StandardMaterial3D).albedo_color = glow_color
	_light.visible = glows and glow_energy > 0.0
	_light.light_color = Color(glow_color.r, glow_color.g, glow_color.b)
	_light.light_energy = glow_energy
	_light.omni_range = glow_range
	var hinted: bool = _hint_on and not _locked
	if hinted:
		_plate.visible = true
		_light.visible = true
		_light.light_color = hint_color
	# The plate hides behind a wall the door stands in, so the panel itself lights up too.
	(_panel.material_override as StandardMaterial3D).emission_enabled = hinted
	(_panel.material_override as StandardMaterial3D).emission = hint_color
	set_process(hinted)
	_star.usable = shows_star and not _locked
	_sign.visible = not sign_text.is_empty()
	_sign.text = sign_text
	_sign.modulate = sign_color * tone
	_note.visible = not _note_text.is_empty()
	_note.text = _note_text
