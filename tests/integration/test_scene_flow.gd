extends RoutedTest
## Every scene the router knows loads on its own, without a payload.


func test_every_registered_scene_loads() -> void:
	for id: StringName in SceneRouter.SCENES:
		var scene: Node = await route(id)
		assert_not_null(scene, "scene %s loads" % id)
