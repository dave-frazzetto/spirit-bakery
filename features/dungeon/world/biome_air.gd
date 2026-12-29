class_name BiomeAir
extends Node3D
## What moves in the air of a biome: the birds of the sunlit depths, faint shapes gliding through the pale fog
## ([member DungeonBiome.birds_left], [member DungeonBiome.bird_count]). Two birds in three glide low over the pit (hidden
## while they pass under the platform), the third beyond the room's far side, where a fight's camera sees them. They
## cross sideways and come round again on the witch's other side, so some are always near; a bird flying left and one
## flying right are two drawings. Only to look at.

## Metres to each side of the witch a bird flies before it comes round again (wider than any screen shows).
const HALF_SPAN := 22.0
## The low band: metres below the floor, and from how far north to how far south of the witch.
const LOW_Y := Vector2(-5.0, -1.8)
const LOW_Z := Vector2(-13.0, 2.0)
## The far band: metres round the floor's height, and how far beyond the floor's far side.
const FAR_Y := Vector2(-1.0, 2.0)
const FAR_Z := Vector2(1.0, 8.0)
## Metres a bird rises and sinks as it glides.
const BOB := 0.25

var _birds: Array[_Bird] = []
var _witch: Node3D
var _fps: float = 0.0
var _time: float = 0.0


class _Bird:
	extends RefCounted
	var sprite: Sprite3D
	## Metres per second, negative to the left.
	var speed: float = 0.0
	var height: float = 0.0
	## Its z: from the witch in the low band, in the world in the far one.
	var depth: float = 0.0
	var low: bool = false
	var phase: float = 0.0


func _init() -> void:
	name = &"BiomeAir"
	set_process(false)


## Replaces what the last room had with [param context]'s.
func build(context: SceneryContext) -> void:
	clear()
	var biome: DungeonBiome = context.biome
	if biome == null or biome.bird_count <= 0 or context.floors.is_empty() or context.witch == null:
		return
	var north: float = context.floors[0].position.y
	for rect: Rect2 in context.floors:
		north = minf(north, rect.position.y)
	_witch = context.witch
	_fps = biome.bird_fps
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([context.seed_value, "birds"])
	for i: int in biome.bird_count:
		var to_left: bool = rng.randf() < 0.5
		var drawings: Array[SceneryArt] = biome.birds_left if to_left else biome.birds_right
		if drawings.is_empty():
			continue
		var art: SceneryArt = drawings[rng.randi_range(0, drawings.size() - 1)]
		var bird := _Bird.new()
		bird.low = i % 3 != 2
		bird.speed = rng.randf_range(biome.bird_speed.x, biome.bird_speed.y) * (-1.0 if to_left else 1.0)
		bird.height = rng.randf_range(LOW_Y.x, LOW_Y.y) if bird.low else rng.randf_range(FAR_Y.x, FAR_Y.y)
		bird.depth = rng.randf_range(LOW_Z.x, LOW_Z.y) if bird.low else north - rng.randf_range(FAR_Z.x, FAR_Z.y)
		bird.phase = rng.randf() * TAU
		bird.sprite = _sprite(SceneryLook.texture_of(art), biome.bird_frames, biome.bird_alpha)
		if biome.look != null:
			# Towards the fog's colour, so they are shapes in it, not birds in front of it.
			var tone: Color = Color.WHITE.lerp(biome.look.void_color, biome.bird_fog_tint)
			bird.sprite.modulate = Color(tone, biome.bird_alpha)
		add_child(bird.sprite)
		# Spread over the span, one share each.
		var x: float = HALF_SPAN * (2.0 * (i + rng.randf()) / biome.bird_count - 1.0)
		bird.sprite.position = Vector3(_witch.global_position.x + x, bird.height, 0.0)
		_birds.append(bird)
	set_process(not _birds.is_empty())
	_process(0.0)


func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_birds.clear()
	_witch = null
	set_process(false)


func get_bird_count() -> int:
	return _birds.size()


func _process(delta: float) -> void:
	if not is_instance_valid(_witch):
		return
	_time += delta
	var at: Vector3 = _witch.global_position
	for bird: _Bird in _birds:
		var x: float = bird.sprite.position.x + bird.speed * delta
		x = at.x + wrapf(x - at.x, -HALF_SPAN, HALF_SPAN)
		bird.sprite.position = Vector3(x, bird.height + sin(_time * 0.7 + bird.phase) * BOB,
				bird.depth + (at.z if bird.low else 0.0))
		bird.sprite.frame = int(_time * _fps + bird.phase) % bird.sprite.hframes


static func _sprite(strip: Texture2D, frames: int, alpha: float) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = strip
	sprite.hframes = frames
	sprite.pixel_size = 1.0 / SceneryArt.PIXELS_PER_METRE
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.shaded = false
	sprite.modulate = Color(1, 1, 1, alpha)
	sprite.basis = SceneryLook.lean_basis()
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sprite


## Draws one of each of its materials under [param holder], so their shaders are compiled ahead of play. Returns the
## materials to keep (a sprite's is the engine's own).
static func warm_up(holder: Node3D, at: Vector3, _facing: Basis) -> Array[Material]:
	var art := SceneryArt.new()
	art.size_px = Vector2i(8, 8)
	var sprite: Sprite3D = _sprite(SceneryLook.texture_of(art), 1, 0.5)
	holder.add_child(sprite)
	sprite.global_position = at
	return []
