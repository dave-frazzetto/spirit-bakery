class_name IngredientReveal
extends Control
## The first-time ingredient reveal (PRD ingredient-discovery): the dungeon pauses briefly while the ingredient's icon
## sits large in the centre as a black silhouette under "New ingredient discovered", then lights up with a ring and
## sparkles and its name appears under it. Only the ingredient, no recipe hint. A press during the hold ends it early.
## Pure presentation: which ingredients are new is [member GameState.discovered_ingredients]; the host queues them and
## awaits [method play] one at a time. Every timing and colour is tunable here.

# Onboarding: ingredient_reveal (data/onboarding/catalogue.tres)
## Emitted when a reveal has faded out.
signal finished()

const BURST: PackedScene = preload("res://features/dungeon/ui/reveal_burst.tscn")
const RING: Texture2D = preload("res://features/dungeon/ui/reveal_ring.tres")
const ADDITIVE: Material = preload("res://core/ui/juice/additive.tres")

@export_group("Timing")
## Seconds the overlay takes to fade in.
@export_range(0.0, 2.0, 0.05) var fade_in_seconds: float = 0.25
## Seconds the silhouette waits before it lights up.
@export_range(0.0, 3.0, 0.05) var silhouette_seconds: float = 0.7
## Seconds the silhouette takes to turn into the coloured icon.
@export_range(0.05, 3.0, 0.05) var reveal_seconds: float = 0.45
## Seconds the name takes to fade in.
@export_range(0.0, 2.0, 0.05) var name_seconds: float = 0.3
## Seconds everything stays before fading out (a press ends it early).
@export_range(0.0, 5.0, 0.05) var hold_seconds: float = 1.4
## Seconds the overlay takes to fade out.
@export_range(0.0, 2.0, 0.05) var fade_out_seconds: float = 0.3
@export_group("Look")
## Colour of the silhouette (the icon multiplied by it).
@export var silhouette_color: Color = Color(0, 0, 0, 1)
## How much the icon grows at the moment it lights up (1 = not at all).
@export_range(1.0, 2.0, 0.01) var pop_scale: float = 1.15
@export var sparkle_color: Color = Color(1.0, 0.86, 0.45, 1.0)
@export_range(0, 200) var sparkle_amount: int = 40
@export var ring_color: Color = Color(1.0, 0.9, 0.6, 0.9)
## Width in pixels the ring opens to.
@export_range(50.0, 2000.0, 1.0) var ring_width: float = 620.0
@export_group("")

var _playing: bool = false
var _skip_hold: bool = false
var _tween: Tween = null

@onready var _icon: TextureRect = %Icon
@onready var _placeholder: ColorRect = %Placeholder
@onready var _icon_box: Control = %IconBox
@onready var _name: Label = %IngredientName
@onready var _fx: Control = %Fx


func _ready() -> void:
	hide()
	_icon_box.resized.connect(func() -> void: _icon_box.pivot_offset = _icon_box.size * 0.5)


func is_playing() -> bool:
	return _playing


## Shows [param ingredient]'s reveal and returns when it has faded out. With [param instant] it does nothing.
func play(ingredient: IngredientData, instant: bool = false) -> void:
	if ingredient == null or instant:
		return
	_playing = true
	_skip_hold = false
	_icon.texture = ingredient.icon
	_icon.visible = ingredient.icon != null
	_placeholder.visible = ingredient.icon == null
	_placeholder.color = ingredient.placeholder_color
	_icon_box.modulate = silhouette_color
	_icon_box.scale = Vector2.ONE
	_name.text = ingredient.display_name
	_name.modulate.a = 0.0
	modulate.a = 0.0
	show()
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 1.0, fade_in_seconds)
	_tween.tween_interval(silhouette_seconds)
	await _tween.finished
	if not is_inside_tree():
		return
	_light_up()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_icon_box, ^"modulate", Color.WHITE, reveal_seconds).set_trans(Tween.TRANS_SINE)
	_tween.tween_property(_icon_box, ^"scale", Vector2.ONE * pop_scale, reveal_seconds * 0.4) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_property(_icon_box, ^"scale", Vector2.ONE, reveal_seconds * 0.6).set_trans(Tween.TRANS_SINE)
	_tween.parallel().tween_property(_name, ^"modulate:a", 1.0, name_seconds)
	await _tween.finished
	if not is_inside_tree():
		return
	var left: float = hold_seconds
	while left > 0.0 and not _skip_hold:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		# process_frame still fires while the game menu pauses the tree: the hold waits with the fades.
		if can_process():
			left -= get_process_delta_time()
	_tween = create_tween()
	_tween.tween_property(self, ^"modulate:a", 0.0, fade_out_seconds)
	await _tween.finished
	hide()
	_playing = false
	finished.emit()


## Ends the hold at once (a press, or a test).
func skip() -> void:
	_skip_hold = true


func _gui_input(event: InputEvent) -> void:
	var press: InputEventMouseButton = event as InputEventMouseButton
	if press != null and press.pressed:
		accept_event()
		skip()


func _unhandled_input(event: InputEvent) -> void:
	if _playing and event is InputEventKey and event.is_pressed() and not event.is_echo():
		get_viewport().set_input_as_handled()
		skip()


func _light_up() -> void:
	var centre: Vector2 = _icon_box.global_position - _fx.global_position + _icon_box.size * 0.5
	if sparkle_amount > 0:
		var burst: CPUParticles2D = BURST.instantiate()
		burst.position = centre
		burst.amount = sparkle_amount
		burst.color = sparkle_color
		burst.finished.connect(burst.queue_free)
		_fx.add_child(burst)
		burst.emitting = true
	var ring := Sprite2D.new()
	ring.texture = RING
	ring.material = ADDITIVE
	ring.modulate = ring_color
	ring.position = centre
	ring.scale = Vector2.ONE * 0.2
	_fx.add_child(ring)
	var tween: Tween = ring.create_tween().set_parallel()
	tween.tween_property(ring, ^"scale", Vector2.ONE * ring_width / RING.get_width(), reveal_seconds * 2.0) \
			.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, ^"modulate:a", 0.0, reveal_seconds * 2.0).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.queue_free)
