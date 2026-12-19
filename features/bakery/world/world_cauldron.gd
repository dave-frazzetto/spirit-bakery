class_name WorldCauldron
extends Node3D
## The bakery's cauldron standing in the room (PRD spell-book-planning FR-1): an iron pot on a stone hearth over a
## fire, the biggest and brightest thing in the kitchen. Hot (tonight's baking is still to do): flames lick the pot,
## its green brew glows and pulses, bubbles rise, a green light warms the room. Cold (today's baking done): no fire,
## a dull dark brew, no light, no bubbles, and a note floating over it ([method set_note]).
## [method set_hint] adds a soft golden pulsing halo to point the player at it (a later slice calls it).
## Pure presentation: the bakery calls [method set_hot]; it reads no game state.

## Lit (hot) or cold.
@export var hot: bool = true:
	set(value):
		hot = value
		_refresh()
@export_group("Look")
## The brew's colour while hot, and while cold.
@export var brew_color: Color = Color(0.4, 0.95, 0.5)
@export var cold_brew_color: Color = Color(0.12, 0.16, 0.14)
## How fast the glow, brew and flames pulse, per second.
@export_range(0.1, 5.0, 0.05) var pulse_speed: float = 1.3
## Glow strength range while hot (alpha of the halo): the pulse moves between the two.
@export_range(0.0, 1.0, 0.01) var glow_min: float = 0.28
@export_range(0.0, 1.0, 0.01) var glow_max: float = 0.5
@export_group("Hint")
## Colour of the hint halo (the game's soft additive glow, as in the combat column and the results banner).
@export var hint_color: Color = Color(1.0, 0.86, 0.4)
## Halo strength range: it breathes between the two.
@export_range(0.0, 1.0, 0.01) var hint_min: float = 0.25
@export_range(0.0, 1.0, 0.01) var hint_max: float = 0.8
## Breaths per second of the hint halo.
@export_range(0.1, 4.0, 0.05) var hint_speed: float = 1.1
@export_group("Pot shape")
## The pot's profile from the bottom centre up to the rim and down the inside: (radius, height) in metres.
@export var profile: PackedVector2Array = PackedVector2Array([
	Vector2(0.0, 0.3), Vector2(0.42, 0.3), Vector2(0.72, 0.42), Vector2(0.97, 0.7), Vector2(1.07, 1.05),
	Vector2(1.0, 1.4), Vector2(0.86, 1.66), Vector2(0.78, 1.78), Vector2(0.82, 1.82), Vector2(0.74, 1.86),
	Vector2(0.7, 1.78), Vector2(0.7, 1.56),
])

var _hint_on: bool = false
var _time: float = 0.0
var _note_text: String = ""

@onready var _pot: MeshInstance3D = %Pot
@onready var _brew: MeshInstance3D = %Brew
@onready var _flames: Node3D = %Flames
@onready var _embers: MeshInstance3D = %Embers
@onready var _glow: MeshInstance3D = %Glow
@onready var _hint_glow: MeshInstance3D = %HintGlow
@onready var _bubbles: CPUParticles3D = %Bubbles
@onready var _light: OmniLight3D = %Light
@onready var _note: Label3D = %Note


func _ready() -> void:
	_pot.mesh = _lathe(profile, 28)
	# Materials are shared by every instance of the scene: this one tints its own copies.
	for item: MeshInstance3D in [_brew, _embers, _glow, _hint_glow]:
		item.material_override = item.material_override.duplicate()
	_refresh()


func _process(delta: float) -> void:
	_time += delta
	if hot:
		var pulse: float = 0.5 + 0.5 * sin(_time * TAU * pulse_speed)
		_set_alpha(_glow, lerpf(glow_min, glow_max, pulse))
		var brew_mat: StandardMaterial3D = _brew.material_override as StandardMaterial3D
		brew_mat.emission_energy_multiplier = lerpf(1.1, 1.8, pulse)
		var i: int = 0
		for flame: Node3D in _flames.get_children():
			var flick: float = 0.75 + 0.25 * sin(_time * TAU * pulse_speed * 1.9 + i * 1.7)
			flame.scale = Vector3(1.0, flick, 1.0)
			i += 1
	if _hint_on:
		var breath: float = 0.5 + 0.5 * sin(_time * TAU * hint_speed)
		_set_alpha(_hint_glow, lerpf(hint_min, hint_max, breath))


## Lights or puts out the fire under the pot.
func set_hot(value: bool) -> void:
	hot = value


func is_hot() -> bool:
	return hot


## A soft pulsing halo round the cauldron that says "come here" (off by default; nothing calls it yet).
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
	var brew_mat: StandardMaterial3D = _brew.material_override as StandardMaterial3D
	brew_mat.albedo_color = brew_color if hot else cold_brew_color
	brew_mat.emission_enabled = hot
	brew_mat.emission = brew_color
	_flames.visible = hot
	_embers.visible = hot
	_glow.visible = hot
	_light.visible = hot
	_bubbles.emitting = hot
	_hint_glow.visible = _hint_on
	var hint_mat: StandardMaterial3D = _hint_glow.material_override as StandardMaterial3D
	hint_mat.albedo_color = Color(hint_color.r, hint_color.g, hint_color.b, hint_mat.albedo_color.a)
	_note.visible = not _note_text.is_empty()
	_note.text = _note_text
	set_process(hot or _hint_on)


func _set_alpha(item: MeshInstance3D, alpha: float) -> void:
	var mat: StandardMaterial3D = item.material_override as StandardMaterial3D
	mat.albedo_color.a = alpha


## A surface of revolution: [param points] (radius, height) turned round the vertical axis. Two-sided, smooth shaded.
static func _lathe(points: PackedVector2Array, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i: int in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		for s: int in segments:
			var t0: float = TAU * float(s) / float(segments)
			var t1: float = TAU * float(s + 1) / float(segments)
			var p00 := Vector3(cos(t0) * a.x, a.y, sin(t0) * a.x)
			var p01 := Vector3(cos(t0) * b.x, b.y, sin(t0) * b.x)
			var p10 := Vector3(cos(t1) * a.x, a.y, sin(t1) * a.x)
			var p11 := Vector3(cos(t1) * b.x, b.y, sin(t1) * b.x)
			for p: Vector3 in [p00, p01, p11, p00, p11, p10]:
				st.add_vertex(p)
	st.generate_normals()
	return st.commit()
