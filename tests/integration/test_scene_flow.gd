extends RoutedTest
## Stage 1: the whole flow can be clicked through with the router.


func test_every_registered_scene_loads() -> void:
	for id: StringName in SceneRouter.SCENES:
		var scene: Node = await route(id)
		assert_not_null(scene, "scene %s loads" % id)


func test_combat_returns_result_to_caller() -> void:
	var map: Node = await route(&"dungeon_map")
	press(map, "CombatButton")
	var combat: Node = await wait_for_scene(&"combat")
	assert_not_null(combat)
	combat.call(&"finish", true)
	var back: Node = await wait_for_scene(&"dungeon_map")
	assert_not_null(back)
	var result: CombatResult = SceneRouter.current_payload.get(SceneRouter.KEY_COMBAT_RESULT) as CombatResult
	assert_not_null(result, "dungeon got the combat result")
	if result != null:
		assert_true(result.won)


func test_perk_scenes_return_to_map() -> void:
	for perk: String in ["Campfire", "Cauldron", "Altar"]:
		var map: Node = await route(&"dungeon_map")
		press(map, perk + "Button")
		var scene: Node = await wait_for_scene(StringName(perk.to_lower()))
		assert_not_null(scene)
		scene.call(&"leave")
		assert_not_null(await wait_for_scene(&"dungeon_map"), "back from %s" % perk)
