extends GutTest
## FightFader (SDD 9, D7) on plain nodes: per-instance overrides, exact restore, shader surfaces skipped unless they can fade, a value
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


func test_at_zero_nothing_is_drawn_and_visible_is_left_alone() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var sprite := Sprite3D.new()
	sprite.layers = 5
	root.add_child(sprite)
	var plain := MeshInstance3D.new()
	plain.mesh = BoxMesh.new()
	plain.material_override = ShaderMaterial.new()
	root.add_child(plain)
	var hidden := Sprite3D.new()
	hidden.visible = false
	root.add_child(hidden)
	var light := OmniLight3D.new()
	light.light_energy = 2.0
	root.add_child(light)
	var fader := _fader()
	fader.fade_to(root, 0.5, 0.0)
	assert_eq(sprite.layers, 5)
	assert_almost_eq(light.light_energy, 1.0, 0.001)
	fader.fade_to(root, 0.0, 0.0)
	assert_eq([sprite.layers, plain.layers], [0, 0], "also a shader that cannot fade")
	assert_eq(light.light_energy, 0.0)
	assert_true(sprite.visible)
	fader.restore_all(0.0)
	assert_eq([sprite.layers, plain.layers], [5, 1])
	assert_eq(light.light_energy, 2.0)
	assert_false(hidden.visible, "what was hidden stays hidden")


func test_a_shader_with_a_fade_uniform_fades_on_meshes_and_multimeshes() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var shader := Shader.new()
	shader.code = "shader_type spatial;\nuniform float fade = 1.0;\nvoid fragment() { ALPHA = fade; }"
	var shared := ShaderMaterial.new()
	shared.shader = shader
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	var multi := MultiMeshInstance3D.new()
	multi.multimesh = MultiMesh.new()
	multi.multimesh.mesh = BoxMesh.new()
	for drawn: GeometryInstance3D in [mesh, multi]:
		drawn.material_override = shared
		root.add_child(drawn)
	var fader := _fader()
	fader.fade_to(root, 0.25, 0.0)
	for drawn: GeometryInstance3D in [mesh, multi]:
		assert_ne(drawn.material_override, shared)
		assert_almost_eq(float((drawn.material_override as ShaderMaterial).get_shader_parameter(&"fade")), 0.25, 0.001)
	assert_null(shared.get_shader_parameter(&"fade"), "the shared material is untouched")
	fader.restore_all(0.0)
	assert_eq([mesh.material_override, multi.material_override], [shared, shared])


func test_a_multimesh_with_a_plain_material_on_its_mesh_fades() -> void:
	var multi := MultiMeshInstance3D.new()
	var box := BoxMesh.new()
	box.material = StandardMaterial3D.new()
	multi.multimesh = MultiMesh.new()
	multi.multimesh.mesh = box
	add_child_autofree(multi)
	var fader := _fader()
	fader.fade_to(multi, 0.4, 0.0)
	assert_almost_eq((multi.material_override as StandardMaterial3D).albedo_color.a, 0.4, 0.001)
	fader.forget()
	assert_null(multi.material_override, "no override again")


func test_a_node_freed_while_faded_does_not_keep_the_others_hidden() -> void:
	var root: Node3D = add_child_autofree(Node3D.new())
	var sprites: Array[Sprite3D] = []
	for i: int in 3:
		var sprite := Sprite3D.new()
		sprite.layers = i + 1
		root.add_child(sprite)
		sprites.append(sprite)
	var fader := _fader()
	fader.fade_to(root, 0.0, 0.0)
	sprites[1].free()
	fader.restore_all(0.0)
	assert_eq([sprites[0].layers, sprites[2].layers], [1, 3])


func test_a_unit_freed_while_faded_does_not_keep_the_others_hidden() -> void:
	var sprites: Array[Sprite3D] = []
	var fader := _fader()
	for i: int in 3:
		var sprite := Sprite3D.new()
		add_child(sprite)
		sprites.append(sprite)
		fader.fade_to(sprite, 0.0, 0.0)
	sprites[1].free()
	assert_eq(fader.faded_units(), [sprites[0], sprites[2]] as Array[Node])
	fader.restore_all(0.0)
	assert_eq([sprites[0].layers, sprites[2].layers], [1, 1])
	sprites[0].free()
	sprites[2].free()
