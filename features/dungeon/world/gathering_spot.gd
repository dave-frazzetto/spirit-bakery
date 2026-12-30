@tool
class_name GatheringSpot
extends Node3D
## A prop the witch harvests with the interact button (SDD 9): it holds [member yields] (one ingredient kind, rolled by the
## room's depth, [member roll_by_depth]) and every press gives exactly one unit of it (ADR
## one-press-gives-one-ingredient-and-a-room-s-spots-share-its-total); after the last one it is
## gone: hidden and walkable, the node kept (the save names it by its path). Rules live in [GatherSpotState]; this node only shows them. Its kind (bush, tree, barrel: how it
## reacts to a press, [GatherFxSettings]) comes from its [member decoration]. [method play_reaction] shakes it and, on
## its last press only, poofs it away (ADR gather-reactions-per-spot-kind-grant-when-the-animation-ends-flush-on-every-exit).

const STAR_SCENE: PackedScene = preload("res://core/world/interaction_star.tscn")

## Name written on the prop ("bush", "tree", "barrel").
@export var label_text: String = "bush":
	set(value):
		label_text = value
		_refresh()
## Everything the spot gives, one unit per press (one kind; the first room's supply may hold more). With
## [member roll_by_depth] on, the room replaces them when it is built. A spot holding nothing is gone.
@export var yields: Array[IngredientAmount] = []:
	set(value):
		yields = value
		if _state != null:
			_state = GatherSpotState.new(yields)
			_refresh()
## On: what the spot gives is rolled by the room's depth when the room is built ([IngredientDrops], seeded by the room
## and this spot's path), whatever [member yields] holds. Off: [member yields] as authored (the first room's recipe
## supply).
@export var roll_by_depth: bool = true
## How often a spot that rolls by depth can be used, one ingredient each time. A stitched room sets it ([GatherPlanner]).
@export_range(1, 3) var uses: int = 1
@export var color: Color = Color(0.25, 0.55, 0.25):
	set(value):
		color = value
		_refresh()
@export var decoration: PlaceholderPainter.Decoration = PlaceholderPainter.Decoration.BERRIES:
	set(value):
		decoration = value
		_refresh()
## The drawing of each kind of spot, at its own size; [member block_size] stays what the witch bumps into.
@export var bush_art: SceneryArt = preload("res://data/dungeon/scenery/shared/bush.tres")
@export var tree_art: SceneryArt = preload("res://data/dungeon/scenery/shared/tree.tres")
@export var barrel_art: SceneryArt = preload("res://data/dungeon/scenery/shared/barrel.tres")
@export var block_size: Vector2 = Vector2(1.0, 0.9):
	set(value):
		block_size = value
		_refresh()
## How close the witch must stand to harvest, in metres.
@export_range(0.5, 5.0, 0.1) var interact_radius: float = 1.6

var _state: GatherSpotState
var _visual: PlaceholderBillboard
var _star: InteractionStar
var _area: Area3D
var _body: StaticBody3D
## The running reaction (shake, vanish); the spot's own tween, never the billboard's.
var _fx_tween: Tween
## True while a gone spot plays its last reaction (it stays shown until the vanish ends).
var _vanishing: bool = false


func _ready() -> void:
	add_to_group(FightFader.DECOR_GROUP)
	_state = GatherSpotState.new(yields)
	_visual = PlaceholderBillboard.new()
	_visual.eyes = false
	_visual.label_font_size = 56
	add_child(_visual, false, Node.INTERNAL_MODE_FRONT)
	_star = STAR_SCENE.instantiate() as InteractionStar
	_visual.add_child(_star)
	var body := StaticBody3D.new()
	_body = body
	body.collision_layer = WorldLayers.SOLID
	body.collision_mask = 0
	var body_col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(block_size.x * 0.8, 1.5, 0.6)
	body_col.shape = box
	body_col.position = Vector3(0, 0.75, 0)
	body.add_child(body_col)
	add_child(body, false, Node.INTERNAL_MODE_FRONT)
	_area = Area3D.new()
	_area.collision_layer = 0
	_area.collision_mask = WorldLayers.WITCH
	_area.monitorable = false
	var area_col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = interact_radius
	area_col.shape = sphere
	_area.add_child(area_col)
	add_child(_area, false, Node.INTERNAL_MODE_FRONT)
	_refresh()


## One press: the bundle (ingredient id -> count), empty once depleted. The last press makes the spot gone: walkable at
## once, and hidden at once unless [param keep_shown] (its reaction, [method play_reaction], hides it at the end).
func harvest(keep_shown: bool = false) -> Dictionary[StringName, int]:
	var bundle: Dictionary[StringName, int] = _state.harvest()
	if keep_shown and not bundle.is_empty() and _state.is_depleted():
		_vanishing = true
	_refresh()
	return bundle


## How this spot reacts to a press (from its decoration).
func get_kind() -> GatherFxSettings.Kind:
	return GatherFxSettings.kind_of(decoration)


## The drawing of this spot's kind (null = the placeholder block).
func get_art() -> SceneryArt:
	match get_kind():
		GatherFxSettings.Kind.TREE:
			return tree_art
		GatherFxSettings.Kind.BARREL:
			return barrel_art
	return bush_art


## Width of the shadow under it, in metres.
func get_shadow_width() -> float:
	return _visual.block_size.x if _visual != null else block_size.x


## How far behind its foot the middle of that shadow lies, in metres.
func get_shadow_back() -> float:
	var art: SceneryArt = get_art()
	return art.shadow_back_metres() if art != null else 0.0


## Height of the drawn block in metres (where the particles start).
func get_visual_height() -> float:
	return _visual.get_block_height() if _visual != null else block_size.y


## The press's reaction, as [param fx] times it: the shake from [member GatherKindFx.impact_seconds], and when the spot
## is gone (its last press, [method harvest] with keep_shown) the shrink that ends at [member GatherKindFx.grant_seconds],
## then it hides. [param on_impact] runs when the shake starts, [param on_vanish] when the shrink starts.
func play_reaction(fx: GatherKindFx, on_impact: Callable = Callable(), on_vanish: Callable = Callable()) -> void:
	if _visual == null or not is_inside_tree():
		_finish_vanish()
		return
	_kill_reaction()
	var last: bool = _vanishing
	var shake_end: float = fx.vanish_start() if last else fx.grant_seconds
	_fx_tween = create_tween()
	if fx.impact_seconds > 0.0:
		_fx_tween.tween_interval(fx.impact_seconds)
	if on_impact.is_valid():
		_fx_tween.tween_callback(on_impact)
	_fx_tween.tween_method(_shake_step.bind(fx), 0.0, 1.0, maxf(shake_end - fx.impact_seconds, 0.05))
	if last:
		if on_vanish.is_valid():
			_fx_tween.tween_callback(on_vanish)
		_fx_tween.tween_property(_visual, ^"scale", Vector3(1.25, 0.02, 1.0), fx.vanish_seconds) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		_fx_tween.tween_callback(_finish_vanish)
	else:
		_fx_tween.tween_callback(_reset_pose)


## True while a reaction plays.
func is_reacting() -> bool:
	return _fx_tween != null and _fx_tween.is_valid() and _fx_tween.is_running()


## True when nothing is left: the spot is hidden or about to be (its reaction may still play).
func is_gone() -> bool:
	return _state != null and _state.is_depleted()


## Sets the presses left (a resumed room), clamped to what it holds.
func set_presses_left(count: int) -> void:
	if _state != null:
		_state.resume(count)
		_kill_reaction()
		_vanishing = false
		_refresh()


func is_depleted() -> bool:
	return _state == null or _state.is_depleted()


func get_presses_left() -> int:
	return 0 if _state == null else _state.presses_left


## What the next press gives (ingredient id -> count); empty once gone.
func next_bundle() -> Dictionary[StringName, int]:
	if _state == null:
		return {} as Dictionary[StringName, int]
	return _state.next_bundle()


func get_state() -> GatherSpotState:
	return _state


func is_in_reach(body: Node3D) -> bool:
	return _area != null and _area.overlaps_body(body)


func _refresh() -> void:
	if _visual == null:
		return
	var art: SceneryArt = get_art()
	if art != null and not art.is_placeholder():
		SceneryLook.show_on(_visual, art)
	else:
		_visual.block_size = block_size
		_visual.color = color
		_visual.decoration = decoration
		_visual.label_text = label_text
	if _state == null or Engine.is_editor_hint():
		return
	# No name on the prop: the icons show in the interact prompt when the witch is close.
	var gone: bool = _state.is_depleted()
	_visual.label_text = ""
	_star.usable = not gone
	if _body != null:
		_body.set_deferred(&"collision_layer", 0 if gone else WorldLayers.SOLID)
	if not _vanishing:
		visible = not gone


func _shake_step(t: float, fx: GatherKindFx) -> void:
	var swing: float = sin(t * float(fx.shake_swings) * PI) * (1.0 - t)
	_visual.position = Vector3(swing * fx.shake_offset, 0, 0)
	_visual.tilt = deg_to_rad(swing * fx.shake_tilt_degrees)


func _reset_pose() -> void:
	if _visual == null:
		return
	_visual.position = Vector3.ZERO
	_visual.scale = Vector3.ONE
	_visual.tilt = 0.0


func _finish_vanish() -> void:
	_vanishing = false
	_reset_pose()
	_refresh()


func _kill_reaction() -> void:
	if _fx_tween != null and _fx_tween.is_valid():
		_fx_tween.kill()
	_fx_tween = null
	_reset_pose()
