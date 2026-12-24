class_name FightFader
extends RefCounted
## Fades the things of a room that are in the way of a fight (SDD 9, D7): enemy groups that are not in the fight
## and props that hide an actor. Visual only: every change is a per-instance override (a copy of the material, the
## node's own modulate), never a shared Resource, and every original value is put back exactly on restore.
##
## A "unit" is any Node3D; every MeshInstance3D, Sprite3D and Label3D below it fades with it. Surfaces that are not
## a BaseMaterial3D (shader materials) are left alone, unless the override names a stand-in
## ([constant FADE_STAND_IN_META]). Tweens belong to the owner node, so they pause with the tree.

## Meta a non-BaseMaterial3D override may carry: the BaseMaterial3D drawn instead while the unit is faded (a stone
## [WallBlock]); the original goes back when the fade ends.
const FADE_STAND_IN_META := &"fade_stand_in"
## Render priority of the faded copies by distance rank (nearest on top); the mist wall uses the lowest.
const PRIORITY_NEAR := 100
const PRIORITY_STEP := 4


class _Mesh extends RefCounted:
	var node: MeshInstance3D
	## True: the node's material_override was replaced. False: per-surface overrides were set.
	var whole: bool = false
	var orig_override: Material
	## surface index -> the override that was there (null for none).
	var orig_surfaces: Dictionary[int, Material] = {}
	## The copies, with the albedo colour they started with.
	var copies: Array[BaseMaterial3D] = []
	var bases: Array[Color] = []
	var orig_priority: Array[int] = []


class _Flat extends RefCounted:
	var node: GeometryInstance3D
	var orig_modulate: Color
	var orig_outline: Color
	var orig_alpha_cut: int
	var set_modulate: Color
	var set_outline: Color
	var is_label: bool = false


class _Unit extends RefCounted:
	var root: Node3D
	var meshes: Array[_Mesh] = []
	var flats: Array[_Flat] = []
	var alpha: float = 1.0
	var tween: Tween


var _owner: Node
var _units: Dictionary[Node3D, _Unit] = {}
var _camera_at: Vector3 = Vector3.INF


func _init(owner: Node) -> void:
	_owner = owner


## Where the fight camera is, for the render priority of the faded copies.
func set_camera_position(at: Vector3) -> void:
	_camera_at = at


## Fades [param unit] to [param alpha] over [param seconds] (<= 0: at once). Fading to 1 restores the originals.
func fade_to(unit: Node3D, alpha: float, seconds: float) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	var u: _Unit = _units.get(unit)
	if u == null:
		if alpha >= 1.0:
			return
		u = _capture(unit)
		if u.meshes.is_empty() and u.flats.is_empty():
			return
		_units[unit] = u
	_kill_tween(u)
	if seconds <= 0.0 or _owner == null or not _owner.is_inside_tree():
		# Fading to 1 only puts the originals back (a value changed by someone else since is left alone).
		if alpha < 1.0:
			_apply(u, alpha)
		else:
			u.alpha = 1.0
		_finish(unit, u)
		return
	var tween: Tween = _owner.create_tween()
	u.tween = tween
	tween.tween_method(_apply_alpha.bind(u), u.alpha, alpha, seconds)
	tween.finished.connect(_finish.bind(unit, u))


## Brings every faded unit back over [param seconds] (<= 0: at once); the originals are restored at the end.
func restore_all(seconds: float) -> void:
	for unit: Node3D in _units.keys():
		fade_to(unit, 1.0, seconds)


## Restores one unit as [method restore_all] does.
func restore(unit: Node3D, seconds: float) -> void:
	if _units.has(unit):
		fade_to(unit, 1.0, seconds)


func is_faded(unit: Node3D) -> bool:
	return _units.has(unit)


## The unit's current alpha (1 when it is not faded).
func alpha_of(unit: Node3D) -> float:
	var u: _Unit = _units.get(unit)
	return u.alpha if u != null else 1.0


func faded_units() -> Array[Node3D]:
	var list: Array[Node3D] = []
	for unit: Node3D in _units:
		list.append(unit)
	return list


## Drops every unit at once with its originals back (a room change, an abnormal exit). Idempotent.
func forget() -> void:
	for unit: Node3D in _units.keys():
		var u: _Unit = _units[unit]
		_kill_tween(u)
		_restore_originals(u)
	_units.clear()


func _apply_alpha(alpha: float, u: _Unit) -> void:
	_apply(u, alpha)


func _finish(unit: Node3D, u: _Unit) -> void:
	u.tween = null
	if u.alpha >= 1.0 - 0.0001:
		_restore_originals(u)
		if _units.get(unit) == u:
			_units.erase(unit)


func _kill_tween(u: _Unit) -> void:
	if u.tween != null and u.tween.is_valid():
		u.tween.kill()
	u.tween = null


#region Capture and apply
func _capture(root: Node3D) -> _Unit:
	var u := _Unit.new()
	u.root = root
	_collect(root, u, 0)
	return u


func _collect(node: Node, u: _Unit, depth: int) -> void:
	if depth > 12:
		return
	var mesh := node as MeshInstance3D
	if mesh != null and mesh.mesh != null:
		var entry: _Mesh = _capture_mesh(mesh, u.root)
		if entry != null:
			u.meshes.append(entry)
	elif node is SpriteBase3D or node is Label3D:
		var flat := _Flat.new()
		flat.node = node as GeometryInstance3D
		flat.is_label = node is Label3D
		if node is SpriteBase3D:
			var sprite := node as SpriteBase3D
			flat.orig_modulate = sprite.modulate
			flat.orig_alpha_cut = sprite.alpha_cut
		else:
			var label := node as Label3D
			flat.orig_modulate = label.modulate
			flat.orig_outline = label.outline_modulate
			flat.orig_alpha_cut = label.alpha_cut
		flat.set_modulate = flat.orig_modulate
		flat.set_outline = flat.orig_outline
		u.flats.append(flat)
	for child: Node in node.get_children(true):
		_collect(child, u, depth + 1)


func _capture_mesh(mesh: MeshInstance3D, root: Node3D) -> _Mesh:
	var entry := _Mesh.new()
	entry.node = mesh
	var priority: int = _priority_of(mesh)
	var override: Material = mesh.material_override
	if override != null:
		var base := override as BaseMaterial3D
		if base == null and override.has_meta(FADE_STAND_IN_META):
			# A shader material (a stone wall) names the plain material that stands in while it is faded.
			base = override.get_meta(FADE_STAND_IN_META) as BaseMaterial3D
		if base == null:
			return null
		entry.whole = true
		entry.orig_override = override
		var copy := base.duplicate() as BaseMaterial3D
		entry.orig_priority.append(copy.render_priority)
		copy.render_priority = priority
		entry.copies.append(copy)
		entry.bases.append(copy.albedo_color)
		mesh.material_override = copy
		return entry
	for i: int in mesh.mesh.get_surface_count():
		var active: Material = mesh.get_active_material(i)
		var base := active as BaseMaterial3D
		if base == null:
			continue
		entry.orig_surfaces[i] = mesh.get_surface_override_material(i)
		var copy := base.duplicate() as BaseMaterial3D
		entry.orig_priority.append(copy.render_priority)
		copy.render_priority = priority
		entry.copies.append(copy)
		entry.bases.append(copy.albedo_color)
		mesh.set_surface_override_material(i, copy)
	if entry.copies.is_empty():
		return null
	return entry


func _priority_of(node: Node3D) -> int:
	if not _camera_at.is_finite() or not node.is_inside_tree():
		return 0
	var d: float = node.global_position.distance_to(_camera_at)
	return clampi(PRIORITY_NEAR - int(d * PRIORITY_STEP), -100, PRIORITY_NEAR)


func _apply(u: _Unit, alpha: float) -> void:
	u.alpha = alpha
	for entry: _Mesh in u.meshes:
		if not is_instance_valid(entry.node):
			continue
		for i: int in entry.copies.size():
			var copy: BaseMaterial3D = entry.copies[i]
			copy.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			var c: Color = entry.bases[i]
			copy.albedo_color = Color(c.r, c.g, c.b, c.a * alpha)
	for flat: _Flat in u.flats:
		if not is_instance_valid(flat.node):
			continue
		var m: Color = flat.orig_modulate
		flat.set_modulate = Color(m.r, m.g, m.b, m.a * alpha)
		if flat.is_label:
			var label := flat.node as Label3D
			var o: Color = flat.orig_outline
			flat.set_outline = Color(o.r, o.g, o.b, o.a * alpha)
			label.alpha_cut = Label3D.ALPHA_CUT_DISABLED
			label.modulate = flat.set_modulate
			label.outline_modulate = flat.set_outline
		else:
			var sprite := flat.node as SpriteBase3D
			sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
			sprite.modulate = flat.set_modulate


## Puts every original back; a value someone else changed since is left as it is.
func _restore_originals(u: _Unit) -> void:
	for entry: _Mesh in u.meshes:
		if not is_instance_valid(entry.node):
			continue
		if entry.whole:
			if entry.node.material_override == entry.copies[0]:
				entry.node.material_override = entry.orig_override
		else:
			var i: int = 0
			for surface: int in entry.orig_surfaces:
				if entry.node.get_surface_override_material(surface) == entry.copies[i]:
					entry.node.set_surface_override_material(surface, entry.orig_surfaces[surface])
				i += 1
	for flat: _Flat in u.flats:
		if not is_instance_valid(flat.node):
			continue
		if flat.is_label:
			var label := flat.node as Label3D
			if label.modulate == flat.set_modulate:
				label.modulate = flat.orig_modulate
			if label.outline_modulate == flat.set_outline:
				label.outline_modulate = flat.orig_outline
			label.alpha_cut = flat.orig_alpha_cut as Label3D.AlphaCutMode
		else:
			var sprite := flat.node as SpriteBase3D
			if sprite.modulate == flat.set_modulate:
				sprite.modulate = flat.orig_modulate
			sprite.alpha_cut = flat.orig_alpha_cut as SpriteBase3D.AlphaCutMode
#endregion


## Kept alive: the shader of a generated material is freed with the last material that uses it.
static var _faded_material: StandardMaterial3D


## Draws one tiny transparent mesh, sprite and label for a frame in front of [param camera] so the transparent
## shader variants are compiled at room load and not at the first fight (a hitch on the web build).
static func prewarm(camera: Node3D) -> void:
	if camera == null or not camera.is_inside_tree():
		return
	var holder := Node3D.new()
	camera.add_child(holder)
	holder.position = Vector3(0, 0, -2.0)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.001
	mesh.mesh = box
	if _faded_material == null:
		_faded_material = StandardMaterial3D.new()
		_faded_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material_override = _faded_material
	holder.add_child(mesh)
	var sprite := Sprite3D.new()
	sprite.texture = PlaceholderTexture2D.new()
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sprite.pixel_size = 0.00001
	holder.add_child(sprite)
	var label := Label3D.new()
	label.text = "."
	label.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	label.pixel_size = 0.00001
	holder.add_child(label)
	camera.get_tree().create_timer(0.2).timeout.connect(holder.queue_free)
