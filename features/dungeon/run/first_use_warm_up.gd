class_name FirstUseWarmUp
extends CanvasLayer
## Takes the freezes of the first fight, cast, landing and level-up before play starts, once per launch, under an opaque
## cover (ADR first-use-effects-are-warmed-up-once-under-a-cover-when-the-dungeon-opens). The Compatibility renderer
## compiles a shader, and the fonts draw a glyph, the first time it is really on screen, so everything is drawn for a few
## frames below the cover: a whole combat scene (its load, card face shader and text), the 3D effects in the real room
## ([method RoomWorld.warm_up_effects]: its lights and fog pick the shader variants) and the level-up screen.
## It counts frames, never timers: the game menu may pause the tree meanwhile.

## Frames each step stays on screen: one to enter the tree, one to be drawn, one to spare.
const DRAWN_FRAMES := 3
const COVER_FADE_SECONDS := 0.25
## What the big banners of the dungeon say (their letters are the slowest to draw the first time).
const BANNER_TEXT := "Fight! LEVEL UP! MINIBOSS SLAIN!"
## The payload keys of the combat scene this feature may not name (see [DungeonRun]).
const _KEY_COMBAT_INSTANT := &"combat_instant"
const _KEY_COMBAT_AUTO_RETURN := &"combat_auto_return"
const _GLOW: PackedScene = preload("res://core/ui/juice/glow_fx.tscn")
const _ADDITIVE: CanvasItemMaterial = preload("res://core/ui/juice/additive.tres")
const _SOFT_DOT: Texture2D = preload("res://core/ui/juice/soft_dot.tres")

static var _done: bool = false
## The materials that were drawn. Godot frees a generated shader with the last material that uses it, and the effects
## come and go with the fights, so one of each kind stays alive.
static var _kept: Array[Material] = []

var _stage: Control
var _cover: ColorRect


func _init() -> void:
	name = &"FirstUseWarmUp"
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_cover = ColorRect.new()
	_cover.color = Color.BLACK
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_cover)
	var loading := Label.new()
	loading.theme_type_variation = &"TextHeading"
	loading.text = "Loading..."
	loading.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	loading.grow_horizontal = Control.GROW_DIRECTION_BOTH
	loading.grow_vertical = Control.GROW_DIRECTION_BOTH
	_cover.add_child(loading)


## False once it ran, and where nothing is drawn (headless: tests and sims).
static func is_due() -> bool:
	return not _done and DisplayServer.get_name() != "headless"


## Draws everything. The caller checks afterwards that it still wants to go on (the run may have been abandoned).
func run(world: RoomWorld, level_reveal: LevelReveal) -> void:
	# The cover first: the screen is black, not frozen on a half-built room, while the combat scene loads.
	await _frames(2)
	SceneRouter.preload_scene(&"combat")
	var combat: Node = SceneRouter.instantiate(&"combat", {_KEY_COMBAT_INSTANT: true, _KEY_COMBAT_AUTO_RETURN: false})
	if combat != null:
		_stage.add_child(combat)
		await _frames(DRAWN_FRAMES)
		# Gone before any real fight: it registers itself as the live fight of the debug menu.
		combat.queue_free()
		await _frames(1)
	_add_banner_text()
	_add_juice()
	_kept.append_array(world.warm_up_effects())
	_kept.append_array(level_reveal.warm_up(_stage))
	await _frames(DRAWN_FRAMES)
	world.end_warm_up()
	_done = true


## Fades the cover out and frees this node.
func uncover() -> void:
	_stage.queue_free()
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(_cover, ^"modulate:a", 0.0, COVER_FADE_SECONDS)
	tween.tween_callback(queue_free)


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _add_banner_text() -> void:
	var label := Label.new()
	label.theme_type_variation = &"TextHuge"
	label.text = BANNER_TEXT
	_stage.add_child(label)


## The glow shader and the additive particles the card flights, flames and fireworks share.
func _add_juice() -> void:
	var glow := _GLOW.instantiate() as Control
	_stage.add_child(glow)
	glow.position = Vector2(200, 200)
	glow.size = Vector2(200, 200)
	glow.show()
	glow.modulate.a = 1.0
	var particles := CPUParticles2D.new()
	particles.material = _ADDITIVE
	particles.texture = _SOFT_DOT
	particles.position = Vector2(400, 400)
	_stage.add_child(particles)
