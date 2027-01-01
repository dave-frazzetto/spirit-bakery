extends GutTest
## The pieces that turn to the camera work only when something has moved: after any change each must stand exactly where
## one made that moment stands.

var camera: Camera3D
var thing: PlaceholderBillboard
var star: InteractionStar
var glow: GlowSprite


func before_each() -> void:
	camera = Camera3D.new()
	add_child_autofree(camera)
	camera.position = Vector3(0, 6, 6)
	camera.rotation = Vector3(-PI / 4.0, 0, 0)
	camera.make_current()
	thing = _thing()
	star = thing.get_child(0) as InteractionStar
	glow = thing.get_child(1) as GlowSprite
	_step()


func _thing() -> PlaceholderBillboard:
	var made := PlaceholderBillboard.new()
	var look := GlowLook.new()
	look.halo = PlaceholderTexture2D.new()
	look.pool = look.halo
	look.show_pool = true
	var its_glow := GlowSprite.new()
	its_glow.look = look
	made.add_child(InteractionStar.new())
	made.add_child(its_glow)
	add_child_autofree(made)
	GroundShadow.attach(made)
	return made


func _step() -> void:
	thing._process(0.0)
	star._place()
	glow._place()
	GroundShadow.of(thing)._process(0.0)


## Where everything drawn of [param node] is.
func _places(node: Node) -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	for child: Node in node.get_children(true):
		if child is VisualInstance3D:
			places.append((child as Node3D).global_transform)
		places.append_array(_places(child))
	return places


func _check(what: String) -> void:
	_step()
	var fresh: PlaceholderBillboard = _thing()
	fresh.tilt = thing.tilt
	fresh.lean = thing.lean
	fresh.global_transform = thing.global_transform
	fresh._face.position = thing._face.position
	(fresh.get_child(0) as InteractionStar).nudge_px = star.nudge_px
	(fresh.get_child(1) as GlowSprite).height = glow.height
	fresh._process(0.0)
	(fresh.get_child(0) as InteractionStar)._place()
	(fresh.get_child(1) as GlowSprite)._place()
	GroundShadow.of(fresh)._process(0.0)
	var is_now: Array[Transform3D] = _places(thing)
	var wanted: Array[Transform3D] = _places(fresh)
	assert_eq(is_now.size(), wanted.size())
	for i: int in is_now.size():
		assert_true(is_now[i].is_equal_approx(wanted[i]), "%s, piece %d" % [what, i])


func test_every_kind_of_change_is_followed() -> void:
	_check("nothing moved")
	thing.position = Vector3(3, 0, -2)
	_check("teleported")
	camera.position += Vector3(1, 0, 2)
	_check("the camera moved")
	camera.rotation = Vector3(-PI / 3.0, 0.2, 0)
	_check("the camera turned")
	thing.tilt = 0.3
	_check("swaying")
	thing.lean = 0.2
	_check("leaning")
	thing._face.position = Vector3(0, 0.4, 0)
	_check("hopping")
	thing.scale = Vector3.ONE * 0.5
	_check("shrinking")
	star.nudge_px = Vector2(4, 2)
	glow.height = 1.4
	_check("its own settings")
	var holder := Node3D.new()
	add_child_autofree(holder)
	holder.position = Vector3(0, 0, 5)
	holder.rotation.y = 0.5
	thing.reparent(holder, false)
	_check("another parent")
	remove_child(camera)
	_step()
	thing.tilt = 0.0
	add_child(camera)
	camera.make_current()
	_check("the camera left and came back")


func test_a_shadow_goes_with_a_thing_that_dies_where_it_stands() -> void:
	thing.play_death(0.0)
	_step()
	assert_false(GroundShadow.of(thing).visible)
	thing.restore()
	_step()
	assert_true(GroundShadow.of(thing).visible)
