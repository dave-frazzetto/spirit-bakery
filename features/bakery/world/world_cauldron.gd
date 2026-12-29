class_name WorldCauldron
extends Node3D
## The bakery's cauldron standing in the room (PRD spell-book-planning FR-1): the animated 2D [Cauldron] (fire, glowing
## brew, rising bubbles) drawn live into a viewport and shown on a flat billboard, like every actor and prop of the game.
## Hot (tonight's baking is still to do) it bubbles and lights the room green; cold (today's baking done) it stands dull
## and still, without its [InteractionStar], with a note floating over it ([method set_note]). [method set_hint] adds a soft golden pulsing halo that
## points the player at it. Pure presentation: the bakery calls [method set_hot]; it reads no game state.

## Lit (hot) or cold.
@export var hot: bool = true:
	set(value):
		hot = value
		_refresh()
@export_group("Hint")
## Colour of the hint halo.
@export var hint_color: Color = Color(1.0, 0.86, 0.4)
## Halo strength range: it breathes between the two.
@export_range(0.0, 1.0, 0.01) var hint_min: float = 0.25
@export_range(0.0, 1.0, 0.01) var hint_max: float = 0.9
## Breaths per second of the hint halo.
@export_range(0.1, 4.0, 0.05) var hint_speed: float = 1.1

var _hint_on: bool = false
var _time: float = 0.0
## Seconds since the last picture of a stepped pot.
var _since_picture: float = 0.0
var _note_text: String = ""
var _hint_material: StandardMaterial3D

@onready var _viewport: SubViewport = %ArtViewport
@onready var _art: Cauldron = %Art
@onready var _hint_glow: PlaceholderBillboard = %HintGlow
@onready var _billboard: PlaceholderBillboard = %Billboard
@onready var _light: OmniLight3D = %Light
@onready var _star: InteractionStar = %Star
@onready var _note: Label3D = %Note


func _ready() -> void:
	# Every instance shows its own viewport and breathes by itself, so it needs its own materials.
	_hint_material = _hint_glow.art_material.duplicate() as StandardMaterial3D
	_hint_glow.art_material = _hint_material
	var material: ShaderMaterial = _billboard.art_material.duplicate() as ShaderMaterial
	material.set_shader_parameter(&"art", _viewport.get_texture())
	_billboard.art_material = material
	_billboard.texture = _viewport.get_texture()
	InputMode.mode_changed.connect(func(_touch: bool) -> void: _refresh())
	_refresh()


func _process(delta: float) -> void:
	if _is_stepped():
		_since_picture += delta
		if _since_picture >= 1.0 / InputMode.settings.cauldron_fps:
			_art.advance(_since_picture)
			_since_picture = 0.0
			_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if not _hint_on:
		return
	_time += delta
	var breath: float = 0.5 + 0.5 * sin(_time * TAU * hint_speed)
	_hint_material.albedo_color = Color(hint_color, lerpf(hint_min, hint_max, breath))


## Lights or puts out the fire under the pot.
func set_hot(value: bool) -> void:
	hot = value


func is_hot() -> bool:
	return hot


## A soft pulsing halo round the cauldron that says "come here" (off by default).
func set_hint(on: bool) -> void:
	_hint_on = on
	_refresh()


func is_hint_on() -> bool:
	return _hint_on


## Floating note over the pot ("" hides it).
func set_note(text: String) -> void:
	_note_text = text
	_refresh()


func note_text() -> String:
	return _note_text


func _refresh() -> void:
	if not is_node_ready():
		return
	_art.set_hot(hot)
	_light.visible = hot
	_star.usable = hot
	_hint_glow.visible = _hint_on
	_note.visible = not _note_text.is_empty()
	_note.text = _note_text
	var stepped: bool = _is_stepped()
	_art.stepped = stepped
	set_process(_hint_on or stepped)
	# A cold pot does not move: one picture is enough.
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if hot and not stepped else SubViewport.UPDATE_ONCE


## Phones draw the bubbling pot a few times a second ([member TouchSettings.cauldron_fps]), not every frame.
func _is_stepped() -> bool:
	return hot and InputMode.is_touch() and InputMode.settings.cauldron_fps > 0.0
