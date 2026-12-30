class_name RoomAssembler
extends RefCounted
## Builds the nodes of a [RoomPlan]: instances every section at its offset, hands out door slots and encounters, drops
## the optional enemies and gathering spots the plan does not keep, plugs the sockets nothing joined, and names
## everything uniquely and deterministically (enemy ids are node names; a save finds spots by path). The result is a
## [RoomLayout] that [RoomWorld.load_layout] takes like any hand-made room.

## Font size of the name on a placeholder prop box.
const PLACEHOLDER_FONT := 40
const CAP_COLOR := Color(0.36, 0.3, 0.38)
## Group of the lights cosmetic props give (the room world caps how many shine, [member AbyssLook.max_prop_lights]).
const PROP_LIGHT_GROUP := &"prop_light"


static func assemble(plan: RoomPlan) -> RoomLayout:
	var layout := RoomLayout.new()
	layout.name = "StitchedRoom"
	var spawn := Marker3D.new()
	spawn.name = RoomLayout.SPAWN_NAME
	spawn.position = Vector3(plan.spawn.x, 0, plan.spawn.y)
	layout.add_child(spawn)
	for i: int in plan.placed.size():
		var p: RoomPlan.Placed = plan.placed[i]
		var root: RoomSection = p.info.scene.instantiate() as RoomSection
		# The entry section is the layout's EntryRoom (spots under it count as reachable without a fight).
		root.name = String(RoomLayout.ENTRY_ROOM_NAME) if i == 0 else "S%d" % i
		root.position = Vector3(p.offset.x, 0, p.offset.y)
		layout.add_child(root)
		_doors(plan, i, p, root)
		_miniboss(plan, i, root)
		_optionals(plan, i, p, root)
		_spots(plan, i, p, root, layout)
		_cosmetics(plan, i, p, root)
		_caps(p, root)
		for node: Node in root.find_all(SectionSocket):
			node.get_parent().remove_child(node)
			node.free()
		var seed_spawn: Node = root.get_node_or_null(NodePath("Spawn"))
		if seed_spawn != null:
			seed_spawn.get_parent().remove_child(seed_spawn)
			seed_spawn.free()
	_find(plan, layout)
	return layout


## The walk-in find, on the layout itself: no gathering spot moves (its path is what a save knows it by).
static func _find(plan: RoomPlan, layout: RoomLayout) -> void:
	if plan.find == null:
		return
	var find := plan.find.find.scene.instantiate() as WalkInFind
	find.name = "Find"
	find.kind = plan.find.find.id
	find.position = Vector3(plan.find.at.x, 0.0, plan.find.at.y)
	layout.add_child(find)


static func _doors(plan: RoomPlan, index: int, p: RoomPlan.Placed, root: RoomSection) -> void:
	for k: int in p.info.doors.size():
		var door_info: SectionInfo.Door = p.info.doors[k]
		var key := Vector2i(index, k)
		var slot: int = plan.door_slots.get(key, -1)
		var door: ExitDoor = root.get_node(door_info.path) as ExitDoor
		door.slot = slot
		for node: Node in root.find_all(WorldEnemy):
			var enemy := node as WorldEnemy
			if enemy.role == RoomRules.Role.GUARD and enemy.door_slot == door_info.local_slot:
				enemy.door_slot = slot
				enemy.encounter = plan.guard_encounters.get(key)
				enemy.name = "G%d_%s" % [index, enemy.name]


## The den's enemy fights the hard encounter the ramp gave this room.
static func _miniboss(plan: RoomPlan, index: int, root: RoomSection) -> void:
	if index != plan.miniboss_index:
		return
	for node: Node in root.find_all(WorldEnemy):
		var enemy := node as WorldEnemy
		if enemy.role == RoomRules.Role.MINIBOSS:
			enemy.encounter = plan.miniboss_encounter


static func _optionals(plan: RoomPlan, index: int, p: RoomPlan.Placed, root: RoomSection) -> void:
	for k: int in p.info.optionals.size():
		var enemy: WorldEnemy = root.get_node(p.info.optionals[k].path) as WorldEnemy
		var key := Vector2i(index, k)
		if plan.optional_picks.has(key):
			enemy.encounter = plan.optional_picks[key]
			enemy.name = "O%d_%s" % [index, enemy.name]
		else:
			enemy.get_parent().remove_child(enemy)
			enemy.free()


static func _spots(plan: RoomPlan, index: int, p: RoomPlan.Placed, root: RoomSection, layout: RoomLayout) -> void:
	for k: int in p.info.spots.size():
		var spot: Node3D = root.get_node(p.info.spots[k].path) as Node3D
		var key := Vector2i(index, k)
		if not plan.kept_spots.has(key):
			spot.get_parent().remove_child(spot)
			spot.free()
		elif key == plan.well:
			# The room world swaps the spot for the well: it needs the spot's path inside the layout.
			layout.well_spot = NodePath(String(root.name) + "/" + String(p.info.spots[k].path))
		else:
			(spot as GatheringSpot).uses = plan.spot_uses.get(key, 1)


## Every cosmetic slot becomes its prop (a billboard standing on the slot) or is removed when it stays empty.
static func _cosmetics(plan: RoomPlan, index: int, p: RoomPlan.Placed, root: RoomSection) -> void:
	for k: int in p.info.cosmetics.size():
		var slot: Node3D = root.get_node(p.info.cosmetics[k].path) as Node3D
		var pick: CosmeticPicker.Pick = plan.cosmetics.get(Vector2i(index, k))
		if pick != null:
			var prop := PlaceholderBillboard.new()
			prop.name = "Prop%d_%d_%s" % [index, k, pick.prop.id]
			prop.eyes = false
			if pick.prop.art != null:
				# Clean for now: the room world infects it once it knows the biome ([method SceneryLook.dress]).
				SceneryLook.show_on(prop, pick.prop.art)
			else:
				# The placeholder: a box in the prop's colour, with its border and name.
				prop.block_size = Vector2(pick.prop.width, pick.prop.height)
				prop.color = pick.prop.color
				prop.label_text = pick.prop.display_name
				prop.label_font_size = PLACEHOLDER_FONT
			prop.add_to_group(FightFader.DECOR_GROUP, true)
			prop.position = slot.position + Vector3(pick.jitter.x, 0.0, pick.jitter.y)
			root.add_child(prop)
			if pick.prop.is_solid():
				var foot := SolidFoot.new()
				foot.name = "Foot"
				foot.prop = pick.prop
				prop.add_child(foot)
			if pick.prop.light_energy > 0.0:
				var light := OmniLight3D.new()
				light.name = "Light"
				light.light_color = pick.prop.light_color
				light.light_energy = pick.prop.light_energy
				light.omni_range = pick.prop.light_range
				light.omni_attenuation = 1.4
				light.shadow_enabled = false
				light.position = Vector3(pick.prop.light_offset, pick.prop.light_height, 0.3)
				light.add_to_group(PROP_LIGHT_GROUP, true)
				prop.add_child(light)
			if pick.prop.glow != null:
				var glow := GlowSprite.new()
				glow.name = "Glow"
				glow.look = pick.prop.glow
				glow.height = pick.prop.light_height
				glow.position.x = pick.prop.light_offset
				prop.add_child(glow)
		slot.get_parent().remove_child(slot)
		slot.free()


static func _caps(p: RoomPlan.Placed, root: RoomSection) -> void:
	for j: int in p.info.sockets.size():
		if p.used[j]:
			continue
		var socket: SectionInfo.Socket = p.info.sockets[j]
		var rect: Rect2 = RoomPlan.cap_rect(socket.pos, socket.dir, socket.width)
		var wall := WallBlock.new()
		wall.name = "Cap%d" % j
		wall.collision_mask = 0
		wall.size = Vector3(rect.size.x, 0.7, rect.size.y)
		wall.color = CAP_COLOR
		wall.position = Vector3(rect.get_center().x, 0, rect.get_center().y)
		root.add_child(wall)
