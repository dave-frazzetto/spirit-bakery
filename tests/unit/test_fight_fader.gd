extends GutTest
## FightFader (SDD 9, D7) on plain nodes: per-instance overrides, exact restore, shader surfaces skipped, a value
## changed by someone else is left alone.


func _fader() -> FightFader:
	return FightFader.new(self)


func _mesh(parent: Node3D, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	parent.add_child(mesh)
	return mesh


func test_a_shared_material_is_never_touched_and_restore_is_exact() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var shared := StandardMaterial3D.new()
	shared.albedo_color = Color(0.2, 0.4, 0.6)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.material_override = shared
	root.add_child(mesh)
	var sprite := Sprite3D.new()
	sprite.texture = PlaceholderTexture2D.new()
	sprite.modulate = Color(1, 0.5, 0.5)
	root.add_child(sprite)
	var fader := _fader()
	fader.fade_to(root, 0.25, 0.0)
	assert_true(fader.is_faded(root))
	assert_ne(mesh.material_override, shared, "the node gets its own copy")
	assert_eq(shared.albedo_color, Color(0.2, 0.4, 0.6), "the shared material is untouched")
	assert_eq(shared.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED)
	assert_almost_eq(sprite.modulate.a, 0.25, 0.001)
	assert_eq(sprite.alpha_cut, SpriteBase3D.ALPHA_CUT_DISABLED)
	fader.restore_all(0.0)
	assert_false(fader.is_faded(root))
	assert_eq(mesh.material_override, shared, "the original override is back")
	assert_eq(sprite.modulate, Color(1, 0.5, 0.5))


func test_alpha_cut_comes_back() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var sprite := Sprite3D.new()
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	root.add_child(sprite)
	var label := Label3D.new()
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	root.add_child(label)
	var fader := _fader()
	fader.fade_to(root, 0.5, 0.0)
	assert_eq(sprite.alpha_cut, SpriteBase3D.ALPHA_CUT_DISABLED)
	assert_eq(label.alpha_cut, Label3D.ALPHA_CUT_DISABLED)
	fader.forget()
	assert_eq(sprite.alpha_cut, SpriteBase3D.ALPHA_CUT_DISCARD)
	assert_eq(label.alpha_cut, Label3D.ALPHA_CUT_DISCARD)


func test_a_shader_surface_is_skipped() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	var shader_mat := ShaderMaterial.new()
	mesh.material_override = shader_mat
	root.add_child(mesh)
	var fader := _fader()
	fader.fade_to(root, 0.3, 0.0)
	assert_false(fader.is_faded(root), "nothing fadeable in it")
	assert_eq(mesh.material_override, shader_mat)


func test_per_surface_overrides_on_a_multi_surface_mesh() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var array_mesh := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 1, 0)])
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var a := StandardMaterial3D.new()
	a.albedo_color = Color.RED
	array_mesh.surface_set_material(0, a)
	array_mesh.surface_set_material(1, ShaderMaterial.new())
	var mesh := MeshInstance3D.new()
	mesh.mesh = array_mesh
	root.add_child(mesh)
	var fader := _fader()
	fader.fade_to(root, 0.4, 0.0)
	var copy := mesh.get_surface_override_material(0) as StandardMaterial3D
	assert_not_null(copy, "surface 0 got its own copy")
	assert_almost_eq(copy.albedo_color.a, 0.4, 0.001)
	assert_eq(a.albedo_color, Color.RED, "the mesh's material is untouched")
	assert_null(mesh.get_surface_override_material(1), "the shader surface is left alone")
	fader.restore_all(0.0)
	assert_null(mesh.get_surface_override_material(0), "no override again")


func test_a_value_changed_by_someone_else_is_not_overwritten() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var sprite := Sprite3D.new()
	root.add_child(sprite)
	var fader := _fader()
	fader.fade_to(root, 0.2, 0.0)
	sprite.modulate = Color(1, 0, 0, 1)
	fader.restore_all(0.0)
	assert_eq(sprite.modulate, Color(1, 0, 0, 1), "the other change stays")


func test_restore_while_a_tween_runs_is_exact_and_idempotent() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var mesh: MeshInstance3D = _mesh(root, Color(0.5, 0.5, 0.5))
	var original: Material = mesh.material_override
	var fader := _fader()
	fader.fade_to(root, 0.1, 1.0)
	await wait_process_frames(2)
	fader.restore_all(0.0)
	fader.restore_all(0.0)
	fader.forget()
	assert_eq(mesh.material_override, original)
	assert_false(fader.is_faded(root))


func test_fading_back_over_time_restores_at_the_end() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var mesh: MeshInstance3D = _mesh(root, Color(0.5, 0.5, 0.5))
	var original: Material = mesh.material_override
	var fader := _fader()
	fader.fade_to(root, 0.3, 0.0)
	fader.restore_all(0.1)
	assert_true(fader.is_faded(root), "still fading in")
	await wait_seconds(0.3)
	assert_false(fader.is_faded(root))
	assert_eq(mesh.material_override, original)
