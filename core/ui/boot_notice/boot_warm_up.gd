class_name BootWarmUp
extends Node
## Loads and draws once, behind the boot notice, whatever would stop the game the first time it shows (ADR
## first-use-effects-are-warmed-up-once-under-a-cover-when-the-dungeon-opens): every screen's files, the letters of every
## text role, one bare copy of each screen and a whole fight. The Compatibility renderer compiles a shader, and the fonts
## draw a letter, only when it is really on screen, so loading the files is not enough. What depends on a dungeon room's
## own lights is drawn when the first run opens (FirstUseWarmUp of the dungeon).
##
## A bare copy is the scene without its root script: the root is what saves, registers, sets flags and starts story
## beats, so the copy only shows its nodes. The caller keeps something opaque above canvas layer 100 meanwhile.

## [param fraction] of the work that is done, 0 to 1.
signal progressed(fraction: float)

## Screens loaded and kept; the ones below are drawn too.
const LOADED: Array[StringName] = [&"main_menu", &"bakery", &"shop_front", &"pastry_time", &"shift_results",
		&"first_pastry_story", &"grimoire", &"intro", &"combat", &"prologue", &"dungeon"]
## Screens drawn as bare copies (the dungeon builds its rooms itself and is not one).
const DRAWN: Array[StringName] = [&"main_menu", &"bakery", &"shop_front", &"pastry_time", &"shift_results",
		&"first_pastry_story", &"grimoire", &"intro"]
## Text roles drawn with every letter. The huge one is not: the dungeon draws the few letters its banners need.
const LETTER_ROLES: Array[TextStyle.Role] = [TextStyle.Role.SMALL, TextStyle.Role.BODY, TextStyle.Role.BUTTON,
		TextStyle.Role.HEADING, TextStyle.Role.TITLE, TextStyle.Role.BANNER]
## Frames each step stays on screen: one to enter the tree, one to be drawn, one to spare.
const DRAWN_FRAMES := 3
const FIRST_LETTER := 33
const LAST_LETTER := 126
## Payload keys of the combat scene, which core may not name.
const _KEY_COMBAT_INSTANT := &"combat_instant"
const _KEY_COMBAT_AUTO_RETURN := &"combat_auto_return"

static var _done: bool = false
## Materials made in code by the drawn copies. Godot frees a generated shader with the last material that uses it.
static var _kept: Array[Material] = []

var _steps_done: int = 0


## False once it ran, and where nothing is drawn (headless: tests and sims).
static func is_due() -> bool:
	return not _done and DisplayServer.get_name() != "headless"


func run() -> void:
	# The notice first: the player reads it while the files load.
	await _frames(2)
	for id: StringName in LOADED:
		SceneRouter.preload_scene(id)
		await _step()
	DialogueManager.preload_assets()
	await _step()
	for role: TextStyle.Role in LETTER_ROLES:
		await _draw_letters(role)
		await _step()
	for id: StringName in DRAWN:
		var copy: Node = SceneRouter.instantiate_bare(id)
		if copy != null:
			await _draw_copy(copy)
		await _step()
	await _draw_fight()
	await _step()
	_done = true


func _step() -> void:
	_steps_done += 1
	progressed.emit(float(_steps_done) / (LOADED.size() + LETTER_ROLES.size() + DRAWN.size() + 2))
	await _frames(1)


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _draw_letters(role: TextStyle.Role) -> void:
	var letters: String = ""
	for code: int in range(FIRST_LETTER, LAST_LETTER + 1):
		letters += char(code)
	var labels: Array[Label] = []
	for face: TextStyle.Face in TextStyle.Face.values():
		# Bold is already the default face of the big roles.
		if face == TextStyle.Face.BOLD and role >= TextStyle.FIRST_BOLD_ROLE:
			continue
		var label := Label.new()
		label.theme_type_variation = TextStyle.label_type(role, face)
		label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		label.size = get_viewport().get_visible_rect().size
		label.text = letters
		add_child(label)
		labels.append(label)
	await _frames(DRAWN_FRAMES)
	for label: Label in labels:
		label.queue_free()


func _draw_copy(copy: Node) -> void:
	add_child(copy)
	await _frames(1)
	# Panels that wait hidden for their moment are drawn too.
	for node: Node in copy.find_children("*", "CanvasItem", true, false):
		(node as CanvasItem).show()
	# A star flashes only now and then: its glow is drawn too.
	for node: Node in copy.find_children("*", "Node3D", true, false):
		var star := node as InteractionStar
		if star != null:
			star.usable = true
			star.flash()
	await _frames(DRAWN_FRAMES)
	_keep_materials(copy)
	copy.queue_free()
	await _frames(1)


func _keep_materials(copy: Node) -> void:
	for node: Node in copy.find_children("*", "GeometryInstance3D", true, false):
		_keep((node as GeometryInstance3D).material_override)
		var mesh_node := node as MeshInstance3D
		if mesh_node != null and mesh_node.mesh != null:
			for surface: int in mesh_node.mesh.get_surface_count():
				_keep(mesh_node.get_active_material(surface))
	for node: Node in copy.find_children("*", "CanvasItem", true, false):
		_keep((node as CanvasItem).material)


func _keep(material: Material) -> void:
	if material != null and not _kept.has(material):
		_kept.append(material)


## A real fight with its root script: it deals cards and fills every label, and has no side effects of its own.
func _draw_fight() -> void:
	var fight: Node = SceneRouter.instantiate(&"combat", {_KEY_COMBAT_INSTANT: true, _KEY_COMBAT_AUTO_RETURN: false})
	if fight == null:
		return
	add_child(fight)
	await _frames(DRAWN_FRAMES)
	fight.queue_free()
	await _frames(1)
