class_name WorldCombatStage
extends CombatStage
## The combat stage of a dungeon room (SDD 7): the overlay's badges sit above the
## real actors standing in the world, and attacks, hits and deaths are played by
## the actors' placeholder sprites. Built by [method RoomWorld.make_combat_stage].

## Metres above an actor's drawn top where its badges are anchored.
var anchor_above: float = 0.2
## Enemy badges are split: the intent and the health bar stand above the head, everything the enemy carries (block,
## statuses with their stacks, shield charges, Swell, traits) hangs under its feet. Off: one column below the feet.
## The witch's and Obi's always hang in one column below their feet, on the ground, so they never cover the enemies
## she faces.
var enemy_badges_above: bool = false
## Metres below the feet (towards the camera) where the hanging badges start.
var below_feet_offset: float = 0.1

## Where a spawned enemy may stand (world positions, preference order; empty: the old fan next to its spawner),
## the z splitting the front row from the back row, the closest a place may be to a living enemy, and how far
## sideways from a living enemy of the other row. [member place_ok] (Callable(Vector3) -> bool) vets the floor.
var spawn_places: Array[Vector3] = []
## Metres the badges of back-row enemies (z behind [member spawn_row_split_z]) are lifted; 0 = none.
var back_row_badge_lift: float = 0.0
var spawn_row_split_z: float = 0.0
var spawn_min_gap: float = 0.9
var spawn_min_side: float = 0.0
var place_ok: Callable

## The fight camera rig (shots and kicks, SDD 9); null: no shots.
var rig: FightCameraRig
## The fight is staged in depth (a home shot exists); false in the flat row, which only kicks.
var depth: bool = false
var mirrored: bool = false
var _frame_dirty: bool = false
var _rig_connected: bool = false
## Called (no arguments) after the home shot re-framed for a spawn or a death: the room refreshes its fades.
var on_reframed: Callable
## Callable(Vector3) -> bool: false when the camera may not stand there (inside a prop); vets the victory ease.
var camera_ok: Callable
## The victory pose is held (after [constant CombatStage.Shot.VICTORY]) until the host releases the camera, so a
## settle or a scene exit never snaps it home.
var _victory_held: bool = false

## Badge sliding (SDD 9, D8), depth fights only; tunables from [FightLayoutSettings] set by the room.
var slide_enabled: bool = false
var slide_gap: Vector2 = Vector2(12.0, 8.0)
var slide_max: float = 260.0
var slide_rate: float = 16.0
var slide_edge: float = 8.0
var _slider := BadgeSlider.new()

var _camera: Camera3D
var _witch: PlaceholderBillboard
var _familiar: PlaceholderBillboard
## Swallowed ([method show_familiar]).
var _familiar_away: bool = false
## Metres the familiar hops when it leaves and when it comes back.
var familiar_hop: float = 0.6
var _enemies: Array[PlaceholderBillboard] = []
## Actors made for enemies spawned during the fight; freed by [method free_spawned].
var _spawned: Array[PlaceholderBillboard] = []
## Slots of enemies that died (their place is free again).
var _dead: Dictionary[int, bool] = {}

## The cast effects (built on the first cast, freed with the fight) and their tunables.
var cast_settings: CastSettings
var _cast_fx: CastFx3D

## Without spawn places (the flat row, a fight where nobody moves): metres sideways between a spawn and the enemy
## at the far end of the row (at least 1.4 body widths; the room sets the row's spacing), so it never stands on
## anyone; the camera pulls back to fit.
var spawn_row_step: float = 1.8
## A depth fight, an enemy that appears in front of another: metres towards the camera, and how far beside it (share of
## both half widths; below 1 they overlap a little).
var front_step: float = 0.6
var front_side_share: float = 0.95


func _init(camera: Camera3D, witch: PlaceholderBillboard, familiar: PlaceholderBillboard,
		enemies: Array[PlaceholderBillboard]) -> void:
	_camera = camera
	_witch = witch
	_familiar = familiar
	_enemies = enemies.duplicate()


## The actor in [param slot], or null.
func get_actor(slot: int) -> PlaceholderBillboard:
	var actor: PlaceholderBillboard = null
	if slot == WITCH:
		actor = _witch
	elif slot == FAMILIAR:
		actor = _familiar
	elif slot >= 0 and slot < _enemies.size():
		actor = _enemies[slot]
	if actor == null or not is_instance_valid(actor) or not actor.is_inside_tree():
		return null
	return actor


func get_screen_anchor(slot: int) -> Vector2:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor == null or _camera == null or not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return Vector2.INF
	var lift: float = back_row_badge_lift if actor.global_position.z < spawn_row_split_z else 0.0
	var point: Vector3 = actor.get_top_global(anchor_above + lift)
	if is_anchor_below(slot):
		point = _feet_point(actor)
	if _camera.is_position_behind(point):
		return Vector2.INF
	return _camera.unproject_position(point)


func splits_badges(slot: int) -> bool:
	return slot >= 0 and enemy_badges_above


func get_feet_anchor(slot: int) -> Vector2:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor == null or _camera == null or not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return Vector2.INF
	var point: Vector3 = _feet_point(actor)
	if _camera.is_position_behind(point):
		return Vector2.INF
	return _camera.unproject_position(point)


## Just in front of the feet (towards the camera): on screen that is just under the actor.
func _feet_point(actor: PlaceholderBillboard) -> Vector3:
	return actor.global_position + _ground_towards_camera() * below_feet_offset


## The middle of the actor's body on the screen: where a card flight lands.
func get_screen_point(slot: int) -> Vector2:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor == null or _camera == null or not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return Vector2.INF
	var point: Vector3 = actor.global_position + Vector3(0, actor.get_block_height() * 0.5, 0)
	if _camera.is_position_behind(point):
		return Vector2.INF
	return _camera.unproject_position(point)


func is_anchor_below(slot: int) -> bool:
	return slot < 0 or not enemy_badges_above


## In a depth fight, badges that would overlap on screen slide apart (see [BadgeSlide]); the flat row keeps the raw
## anchors exactly as before. Placing order: the party's columns, then the enemies' head columns (the intents stay where
## they are read), then the feet columns, which also slide clear of the actors.
func resolve_badge_anchors(sizes: Dictionary[int, Vector2], delta: float, snap: bool = false) -> Dictionary[int, Vector2]:
	var raw: Dictionary[int, Vector2] = super.resolve_badge_anchors(sizes, delta, snap)
	if not depth or not slide_enabled or _camera == null or not is_instance_valid(_camera) or not _camera.is_inside_tree():
		return raw
	var items: Array[BadgeSlide.Item] = []
	for key: int in sizes:
		var slot: int = key - FEET_KEY if key >= FEET_KEY else key
		if _dead.has(slot):
			_slider.forget(key)
			continue
		var feet: bool = key >= FEET_KEY
		var priority: int = 0 if slot == WITCH else (1 if slot == FAMILIAR else slot + 2)
		var avoids: int = BadgeSlide.Avoid.NOTHING
		if slot >= 0:
			priority += 100 if feet else 0
			avoids = BadgeSlide.Avoid.ACTORS
		items.append(BadgeSlide.Item.make(key, raw[key], sizes[key], feet or is_anchor_below(slot), priority, slot, avoids))
	var view: Rect2 = _camera.get_viewport().get_visible_rect().grow(-slide_edge)
	var slid: Dictionary[int, Vector2] = _slider.update(items, view, slide_gap, slide_max, slide_rate, delta, snap, _solids())
	for key: int in slid:
		raw[key] = slid[key]
	return raw


## The living actors as rects on the screen (feet to top, at rest: a lunge or a hit never moves them).
func _solids() -> Array[BadgeSlide.Solid]:
	var solids: Array[BadgeSlide.Solid] = []
	var slots: Array[int] = [WITCH]
	if not _familiar_away:
		slots.append(FAMILIAR)
	for slot: int in _enemies.size():
		if not _dead.has(slot):
			slots.append(slot)
	for slot: int in slots:
		var actor: PlaceholderBillboard = get_actor(slot)
		if actor == null:
			continue
		var foot: Vector3 = actor.global_position
		var top: Vector3 = foot + Vector3.UP * actor.get_block_height()
		var side: Vector3 = _camera.global_basis.x * (actor.block_size.x * 0.5)
		if _camera.is_position_behind(foot) or _camera.is_position_behind(top):
			continue
		var low: Vector2 = _camera.unproject_position(foot)
		var high: Vector2 = _camera.unproject_position(top)
		var half: float = absf(_camera.unproject_position(foot + side).x - low.x)
		solids.append(BadgeSlide.Solid.make(slot, Rect2(Vector2(low.x - half, high.y), Vector2(half * 2.0, low.y - high.y)), slot < 0))
	return solids


## The unit direction on the ground from the actors to the camera (+z for a camera without yaw).
func _ground_towards_camera() -> Vector3:
	var back: Vector3 = _camera.global_basis.z
	back.y = 0.0
	return back.normalized() if back.length() > 0.001 else Vector3(0, 0, 1)


func play_lunge(slot: int, target_slot: int, duration: float) -> void:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor == null:
		return
	var target: PlaceholderBillboard = get_actor(target_slot) if target_slot != slot else null
	actor.play_lunge(target.global_position if target != null else null, duration)


func play_cast(kind: int, target_slots: Array[int], tier: int, duration: float, landing_delay: float = 0.0) -> void:
	var caster: PlaceholderBillboard = get_actor(FAMILIAR)
	if caster == null or _familiar_away:
		caster = get_actor(WITCH)
	if caster == null or duration <= 0.0:
		return
	if _cast_fx == null or not is_instance_valid(_cast_fx):
		_cast_fx = CastFx3D.new(cast_settings)
		caster.get_parent().add_child(_cast_fx)
		_cast_fx.top_level = true
	var targets: Array[PlaceholderBillboard] = []
	for slot: int in target_slots:
		var actor: PlaceholderBillboard = get_actor(slot)
		if actor != null and actor != caster:
			targets.append(actor)
	_cast_fx.cast(caster, get_actor(WITCH), kind, targets, tier, duration, landing_delay)


func play_hit(slot: int, duration: float) -> void:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor != null:
		actor.play_hit(duration)


func play_death(slot: int, duration: float) -> void:
	var actor: PlaceholderBillboard = get_actor(slot)
	if actor != null:
		actor.play_death(duration)
		if slot >= 0 and not _dead.has(slot):
			_dead[slot] = true
			# The group shrank: the camera comes back in (not after the last one, the fight is over).
			_frame_dirty = _living_enemy_count() > 0


func show_familiar(present: bool, duration: float) -> void:
	if _familiar_away != present:
		return
	_familiar_away = not present
	var actor: PlaceholderBillboard = get_actor(FAMILIAR)
	if actor == null:
		return
	if present:
		actor.play_return(familiar_hop, duration)
	else:
		actor.play_leave(familiar_hop, duration)


func add_enemy_actor(slot: int, near_slot: int, enemy: EnemyData, in_front: bool = false) -> void:
	var near: PlaceholderBillboard = get_actor(near_slot)
	if near == null:
		near = get_actor(WITCH)
	if near == null or slot < 0:
		return
	var actor := PlaceholderBillboard.new()
	actor.name = "Spawn%d" % _spawned.size()
	actor.glow_proof = true
	if enemy != null:
		actor.texture = enemy.sprite
		actor.sprite_frames = enemy.sprite_frames
		actor.art_scale = enemy.sprite_scale
		actor.color = enemy.placeholder_color
		if enemy.sprite == null and enemy.sprite_frames == null:
			actor.label_text = enemy.display_name
	actor.block_size = near.block_size if near.block_size != Vector2.ZERO else Vector2(0.8, 1.0)
	actor.label_font_size = 46
	var parent: Node = near.get_parent()
	parent.add_child(actor)
	GroundShadow.attach(actor)
	if in_front:
		actor.global_position = _on_floor(_position_in_front(near, actor))
		_register_spawn(actor, slot)
		return
	var place: int = _free_place_index()
	if place >= 0:
		# World position: the actor's parent is the enemy group's node, not the world. Nobody else moves.
		actor.global_position = _on_floor(spawn_places[place])
	else:
		actor.global_position = _on_floor(_fallback_position(near, actor.block_size.x))
	_register_spawn(actor, slot)


## [param at] on the floor the witch stands on: who spawns beside a floating boss does not float.
func _on_floor(at: Vector3) -> Vector3:
	var witch: PlaceholderBillboard = get_actor(WITCH)
	return Vector3(at.x, witch.global_position.y if witch != null else 0.0, at.z)


func _register_spawn(actor: PlaceholderBillboard, slot: int) -> void:
	_spawned.append(actor)
	while _enemies.size() <= slot:
		_enemies.append(null)
	_enemies[slot] = actor
	_frame_dirty = true


## Where [param actor] stands that appears in front of [param near] (world position). In a depth fight a step towards the
## camera and beside it, on the side with the clearer view (nothing standing before it); in the flat row between it and the
## witch, at most one row step towards her and a little nearer to the camera.
func _position_in_front(near: PlaceholderBillboard, actor: PlaceholderBillboard) -> Vector3:
	var to_camera: Vector3 = _ground_towards_camera()
	if not depth:
		var witch: PlaceholderBillboard = get_actor(WITCH)
		var gap: float = witch.global_position.x - near.global_position.x if witch != null else -spawn_row_step * 2.0
		return near.global_position + Vector3(signf(gap) * minf(spawn_row_step, absf(gap) * 0.5), 0.0, 0.0) + to_camera * 0.5
	var side: Vector3 = Vector3.UP.cross(to_camera)
	var half: float = actor.block_size.x * actor.art_scale * 0.5
	var step: float = (near.block_size.x * near.art_scale * 0.5 + half) * front_side_share
	var best := Vector3.INF
	var best_clear: int = -1
	for sign_x: float in [-1.0, 1.0]:
		var at: Vector3 = near.global_position + side * step * sign_x + to_camera * front_step
		var clear: int = _clear_view(at, side * half, to_camera)
		if clear > best_clear:
			best = at
			best_clear = clear
	return best


## How much of the floor from [param at] towards the camera is free of things that would stand before an actor there that
## reaches [param reach] to each side; the spot itself counts most.
func _clear_view(at: Vector3, reach: Vector3, to_camera: Vector3) -> int:
	if not place_ok.is_valid():
		return 0
	var clear: int = 10 if (place_ok.call(at) as bool) else 0
	for metres: float in [0.5, 1.0, 1.5, 2.0]:
		for share: float in [-0.8, 0.0, 0.8]:
			if (place_ok.call(at + to_camera * metres + reach * share) as bool):
				clear += 1
	return clear


## Where a spawn without spawn places stands (world position): the spot of a fallen enemy no living enemy stands
## near, else one step past the living enemy farthest from the witch along the row (away from her side). Nobody
## else moves; the camera re-frames to fit.
func _fallback_position(near: PlaceholderBillboard, width: float) -> Vector3:
	var living: Array[PlaceholderBillboard] = []
	var fallen: Array[PlaceholderBillboard] = []
	for slot: int in _enemies.size():
		var actor: PlaceholderBillboard = get_actor(slot)
		if actor == null:
			continue
		if _dead.has(slot):
			fallen.append(actor)
		else:
			living.append(actor)
	var gap: float = maxf(width * 1.4, spawn_min_gap)
	for spot: PlaceholderBillboard in fallen:
		var free: bool = true
		for other: PlaceholderBillboard in living:
			if Vector2(other.global_position.x - spot.global_position.x, other.global_position.z - spot.global_position.z).length() < gap:
				free = false
				break
		if free:
			return Vector3(spot.global_position.x, near.global_position.y, spot.global_position.z)
	var witch: PlaceholderBillboard = get_actor(WITCH)
	var side: float = 1.0
	if witch != null and near.global_position.x < witch.global_position.x:
		side = -1.0
	var far: PlaceholderBillboard = near
	for other: PlaceholderBillboard in living:
		if other.global_position.x * side > far.global_position.x * side:
			far = other
	return far.global_position + Vector3(side * maxf(spawn_row_step, gap), 0.0, 0.0)


func _living_enemy_count() -> int:
	var count: int = 0
	for slot: int in _enemies.size():
		if not _dead.has(slot) and get_actor(slot) != null:
			count += 1
	return count


## Index into [member spawn_places] of the first place the floor allows that no living enemy stands on or just
## in front of / behind, or -1 (no places, or none free).
func _free_place_index() -> int:
	if spawn_places.is_empty():
		return -1
	var living: Array[Vector3] = []
	for slot: int in _enemies.size():
		var actor: PlaceholderBillboard = get_actor(slot)
		if actor != null and not _dead.has(slot):
			living.append(actor.global_position)
	var usable: Array[int] = []
	var candidates: Array[Vector3] = []
	for i: int in spawn_places.size():
		if place_ok.is_valid() and not (place_ok.call(spawn_places[i]) as bool):
			continue
		usable.append(i)
		candidates.append(spawn_places[i])
	var pick: int = FightFormation.first_free_place(candidates, living, spawn_min_gap, spawn_row_split_z, spawn_min_side)
	return usable[pick] if pick >= 0 else -1


#region Camera shots
func get_shot_settings() -> FightCameraSettings:
	return rig.get_settings() if rig != null else null


func is_depth_staged() -> bool:
	return depth


func is_frame_dirty() -> bool:
	return _frame_dirty


func camera_ease() -> Tween:
	return rig.ease_tween() if rig != null else null


func play_shot(shot: int, slot: int, intensity: float, duration: float) -> void:
	if rig == null:
		return
	_connect_rig()
	match shot:
		Shot.ENEMY_ACT:
			if not depth or not rig.is_active() or _victory_held:
				return
			var actor: PlaceholderBillboard = get_actor(slot)
			if actor == null:
				return
			var chest: Vector3 = actor.global_position + Vector3(0, actor.get_block_height() * 0.5, 0)
			rig.push_in(chest, intensity, duration, _party_points())
		Shot.KICK:
			rig.kick(intensity, duration)
		Shot.HOME:
			# Every formation: the flat row holds the camera on its own shot (FightCameraRig.go_flat).
			if not rig.is_active() or _victory_held:
				return
			var reframed: bool = _frame_dirty
			rig.ease_home(duration, living_frame_points() if _frame_dirty else ([] as Array[Vector3]), mirrored)
			_frame_dirty = false
			if reframed and on_reframed.is_valid():
				on_reframed.call()
		Shot.VICTORY:
			if not depth or not rig.is_active():
				return
			var party: PlaceholderBillboard = get_actor(WITCH)
			if party == null:
				return
			var mid: Vector3 = party.global_position
			var friend: PlaceholderBillboard = get_actor(FAMILIAR)
			if friend != null:
				mid = (mid + friend.global_position) * 0.5
			var chest: Vector3 = mid + Vector3(0, party.get_block_height() * 0.5, 0)
			_victory_held = true
			rig.ease_toward(chest, intensity, duration, _party_points(), camera_ok)


func clear_shots() -> void:
	if rig == null:
		return
	rig.clear_kick()
	if rig.is_active():
		rig.ease_home(0.0)  # a no-op while the rig holds the victory pose


## True after the victory ease started (the pose is held until the camera is released).
func is_victory_held() -> bool:
	return _victory_held


## Boxes of the witch, Obi and every living enemy where they stand now (for the fade occlusion test).
func living_actor_boxes() -> Array[FightOcclusion.ActorBox]:
	var boxes: Array[FightOcclusion.ActorBox] = []
	var slots: Array[int] = [WITCH, FAMILIAR]
	for slot: int in _enemies.size():
		if not _dead.has(slot):
			slots.append(slot)
	for slot: int in slots:
		var actor: PlaceholderBillboard = get_actor(slot)
		if actor != null:
			boxes.append(FightOcclusion.ActorBox.make(actor.global_position, actor.get_block_height(), actor.block_size.x * 0.5))
	return boxes


func _connect_rig() -> void:
	if not _rig_connected:
		_rig_connected = true
		rig.eased_home.connect(func() -> void: eased_home.emit())


## Feet and heads of the witch and Obi: they must stay in the frame whatever the push-in does.
func _party_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for slot: int in [WITCH, FAMILIAR]:
		var actor: PlaceholderBillboard = get_actor(slot)
		if actor != null:
			points.append(actor.global_position)
			points.append(actor.get_top_global())
	return points


## Feet and heads of the witch, Obi and every living enemy (spawned ones too) where they stand now; an enemy's head
## point is its badge anchor (a back-row enemy's lifted one). The re-framed home shot of a spawn or a death.
func living_frame_points() -> Array[Vector3]:
	var points: Array[Vector3] = _party_points()
	for slot: int in _enemies.size():
		if _dead.has(slot):
			continue
		var actor: PlaceholderBillboard = get_actor(slot)
		if actor == null:
			continue
		var head: Vector3 = actor.get_top_global()
		points.append(actor.global_position)
		points.append(head)
		if not is_anchor_below(slot):
			points.append(actor.get_top_global(anchor_above))
		if back_row_badge_lift > 0.0 and actor.global_position.z < spawn_row_split_z:
			points.append(head + Vector3(0, back_row_badge_lift, 0))
	return points
#endregion


## Removes every actor made for a spawned enemy (the fight is over).
func free_spawned() -> void:
	show_familiar(true, 0.0)
	_frame_dirty = false
	_victory_held = false
	_slider.clear()
	for actor: PlaceholderBillboard in _spawned:
		if is_instance_valid(actor):
			actor.queue_free()
	_spawned.clear()
	if _cast_fx != null and is_instance_valid(_cast_fx):
		_cast_fx.queue_free()
	_cast_fx = null
