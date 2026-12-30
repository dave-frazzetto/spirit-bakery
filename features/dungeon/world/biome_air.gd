class_name BiomeAir
extends Node3D
## What moves in the air of a biome: shadows in the pale fog of the sunlit depths, only to look at.
## [b]Small birds[/b] ([member DungeonBiome.birds_left], [member DungeonBiome.bird_count]) are far away: two in three glide
## deep under the floor (hidden while they pass under the platform), the third beyond the room's far side, where a fight's
## camera sees them. They follow the witch only partly ([member DungeonBiome.bird_follow]), so they slide by more slowly than
## the platform, and come round again on her other side.
## [b]A huge creature[/b] ([member DungeonBiome.huge_left]) crosses the screen now and then ([FlyoverPlan]), one at a time: over
## the platform and everything on it like the shadow of a cloud, or through the open air beside it. Never in a fight.
## Flying left and flying right are two drawings.

## Metres to each side of the witch a small bird flies before it comes round again (wider than any screen shows).
const HALF_SPAN := 26.0
## The deep band: metres below the floor, and from how far north to how far south of the witch.
const LOW_Y := Vector2(-7.0, -3.0)
const LOW_Z := Vector2(-16.0, 2.0)
## Metres at either end of that band over which a bird fades, so none pops up when it comes round.
const LOW_FADE := 2.0
## The far band: metres round the floor's height, and how far beyond the floor's far side.
const FAR_Y := Vector2(-1.0, 2.0)
const FAR_Z := Vector2(1.0, 8.0)
## Metres a bird rises and sinks as it glides.
const BOB := 0.25
## A huge creature over the platform: its height, and from how far north to how far south of the witch.
const OVER_Y := 1.0
const OVER_Z := Vector2(-2.0, 0.5)
const HUGE_BOB := 0.35
## Drawn after everything in the room, so the shadow lies over all of it alike.
const OVER_PRIORITY := 10

## Whether a fight is on: a func() -> bool ([RoomWorld] sets it).
var is_fighting: Callable = func() -> bool: return false

var _birds: Array[_Bird] = []
var _biome: DungeonBiome
var _witch: Node3D
var _camera: Camera3D
var _floors: Array[Rect2] = []
var _tone: Color = Color.WHITE
var _time: float = 0.0
var _last_x: float = 0.0
var _last_z: float = 0.0
var _rng := RandomNumberGenerator.new()
var _plan := FlyoverPlan.new(_rng)
## The one flying past, null for most of the time; which way (-1 left, 1 right), its height and how much of it shows.
var _huge: Sprite3D
var _huge_way: float = 1.0
var _huge_y: float = 0.0
var _huge_share: float = 1.0


class _Bird:
	extends RefCounted
	var sprite: Sprite3D
	## Metres per second, negative to the left.
	var speed: float = 0.0
	var height: float = 0.0
	## Its z: from the witch in the deep band, in the world in the far one.
	var depth: float = 0.0
	var low: bool = false
	var phase: float = 0.0


func _init() -> void:
	name = &"BiomeAir"
	set_process(false)


## Replaces what the last room had with [param context]'s. The time to the next huge creature goes on.
func build(context: SceneryContext) -> void:
	clear()
	_biome = context.biome
	if _biome == null or context.floors.is_empty() or context.witch == null:
		return
	_witch = context.witch
	_camera = context.camera
	_floors = context.floors
	_last_x = _witch.global_position.x
	_last_z = _witch.global_position.z
	_plan.average = _biome.huge_every_seconds
	_plan.spread = _biome.huge_spread
	# Towards the fog's colour, so they are shapes in it, not birds in front of it.
	_tone = Color.WHITE.lerp(_biome.look.void_color, _biome.bird_fog_tint) if _biome.look != null else Color.WHITE
	_add_birds(context.seed_value)
	set_process(not _birds.is_empty() or _plan.average > 0.0)
	if is_processing():
		_move_birds(0.0)


func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_birds.clear()
	_huge = null
	_witch = null
	_camera = null
	set_process(false)


func get_bird_count() -> int:
	return _birds.size()


## The huge creature flying past, or null.
func get_huge() -> Sprite3D:
	return _huge


## Sends a huge creature past now: over the platform, or through the air beside it where that is on the screen. Does nothing
## while one flies, in a fight and in a biome without any.
func send_huge(over: bool) -> void:
	if _huge != null or not is_instance_valid(_witch) or is_fighting.call():
		return
	var to_left: bool = _rng.randf() < 0.5
	var drawings: Array[SceneryArt] = _biome.huge_left if to_left else _biome.huge_right
	if drawings.is_empty():
		return
	var at: Vector3 = _witch.global_position
	var lane: Vector2 = Vector2.INF if over else FlyoverPlan.open_lane(_floors, Vector2(at.x, at.z))
	over = lane == Vector2.INF
	if over:
		lane = Vector2(OVER_Y, at.z + _rng.randf_range(OVER_Z.x, OVER_Z.y))
	_huge = _sprite(SceneryLook.texture_of(drawings[_rng.randi_range(0, drawings.size() - 1)]), _biome.huge_frames, over)
	_huge.modulate = Color(_tone, _biome.huge_alpha)
	_huge_way = -1.0 if to_left else 1.0
	_huge_y = lane.x
	_huge_share = 1.0
	add_child(_huge)
	_huge.global_position = Vector3(at.x, lane.x, lane.y)
	_huge.global_position.x = _middle_x() - _huge_way * _off_screen()


func _add_birds(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "birds"])
	var north: float = _floors[0].position.y
	for rect: Rect2 in _floors:
		north = minf(north, rect.position.y)
	for i: int in _biome.bird_count:
		var to_left: bool = rng.randf() < 0.5
		var drawings: Array[SceneryArt] = _biome.birds_left if to_left else _biome.birds_right
		if drawings.is_empty():
			continue
		var bird := _Bird.new()
		bird.low = i % 3 != 2
		bird.speed = rng.randf_range(_biome.bird_speed.x, _biome.bird_speed.y) * (-1.0 if to_left else 1.0)
		bird.height = rng.randf_range(LOW_Y.x, LOW_Y.y) if bird.low else rng.randf_range(FAR_Y.x, FAR_Y.y)
		bird.depth = rng.randf_range(LOW_Z.x, LOW_Z.y) if bird.low else north - rng.randf_range(FAR_Z.x, FAR_Z.y)
		bird.phase = rng.randf() * TAU
		bird.sprite = _sprite(SceneryLook.texture_of(drawings[rng.randi_range(0, drawings.size() - 1)]), _biome.bird_frames)
		add_child(bird.sprite)
		# Spread over the span, one share each.
		var x: float = HALF_SPAN * (2.0 * (i + rng.randf()) / _biome.bird_count - 1.0)
		bird.sprite.position = Vector3(_last_x + x, bird.height, 0.0)
		_birds.append(bird)


func _process(delta: float) -> void:
	if not is_instance_valid(_witch):
		return
	_time += delta
	_move_birds(delta)
	var fighting: bool = is_fighting.call()
	if _plan.tick(delta, fighting, _huge != null):
		send_huge(_rng.randf() < _biome.huge_over_share)
	if _huge != null:
		_move_huge(delta, fighting)


func _move_birds(delta: float) -> void:
	var at: Vector3 = _witch.global_position
	var walked := Vector2(at.x - _last_x, at.z - _last_z)
	_last_x = at.x
	_last_z = at.z
	for bird: _Bird in _birds:
		var x: float = bird.sprite.position.x + bird.speed * delta + walked.x * _biome.bird_follow
		x = at.x + wrapf(x - at.x, -HALF_SPAN, HALF_SPAN)
		var shown: float = 1.0
		if bird.low:
			bird.depth = wrapf(bird.depth - walked.y * (1.0 - _biome.bird_follow), LOW_Z.x, LOW_Z.y)
			shown = clampf(minf(bird.depth - LOW_Z.x, LOW_Z.y - bird.depth) / LOW_FADE, 0.0, 1.0)
		bird.sprite.position = Vector3(x, bird.height + sin(_time * 0.7 + bird.phase) * BOB,
				bird.depth + (at.z if bird.low else 0.0))
		bird.sprite.modulate = Color(_tone, _biome.bird_alpha * shown)
		bird.sprite.frame = int(_time * _biome.bird_fps + bird.phase) % bird.sprite.hframes


func _move_huge(delta: float, fighting: bool) -> void:
	if fighting:
		_huge_share = move_toward(_huge_share, 0.0, delta / maxf(_biome.huge_fade_seconds, 0.01))
	var far: float = _off_screen()
	# Outrun by the witch it waits just off the screen, and comes when she slows down.
	var along: float = maxf((_huge.global_position.x - _middle_x()) * _huge_way + _biome.huge_speed * delta, -far)
	if along > far or _huge_share <= 0.0:
		remove_child(_huge)
		_huge.queue_free()
		_huge = null
		return
	_huge.global_position.x = _middle_x() + along * _huge_way
	_huge.global_position.y = _huge_y + sin(_time * 0.5) * HUGE_BOB
	_huge.modulate = Color(_tone, _biome.huge_alpha * _huge_share)
	_huge.frame = int(_time * _biome.huge_fps) % _huge.hframes


func _middle_x() -> float:
	return _camera.global_position.x if is_instance_valid(_camera) else _witch.global_position.x


## How far to the side of the screen's middle the huge creature is just out of sight, on any screen shape.
func _off_screen() -> float:
	if not is_instance_valid(_camera):
		return HALF_SPAN
	var view: Vector2 = _camera.get_viewport().get_visible_rect().size
	var away: float = maxf((_huge.global_position - _camera.global_position).dot(-_camera.global_basis.z), 1.0)
	var length: float = _huge.texture.get_width() / float(_huge.hframes) * _huge.pixel_size
	return away * tan(deg_to_rad(_camera.fov) * 0.5) * view.x / maxf(view.y, 1.0) + length * 0.5 + 0.5


static func _sprite(strip: Texture2D, frames: int, over_everything: bool = false) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = strip
	sprite.hframes = frames
	sprite.pixel_size = 1.0 / SceneryArt.PIXELS_PER_METRE
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.shaded = false
	sprite.modulate = Color(1, 1, 1, 0.5)
	sprite.basis = SceneryLook.lean_basis()
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if over_everything:
		sprite.no_depth_test = true
		sprite.render_priority = OVER_PRIORITY
	return sprite


## Draws one of each of its materials under [param holder], so their shaders are compiled ahead of play. Returns the
## materials to keep (a sprite's is the engine's own).
static func warm_up(holder: Node3D, at: Vector3, _facing: Basis) -> Array[Material]:
	var art := SceneryArt.new()
	art.size_px = Vector2i(8, 8)
	for over: bool in [false, true]:
		var sprite: Sprite3D = _sprite(SceneryLook.texture_of(art), 1, over)
		holder.add_child(sprite)
		sprite.global_position = at
	return []
