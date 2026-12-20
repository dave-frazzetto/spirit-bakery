extends GutTest
## SaveScenes: the registry of the live scene and what it contributes to the save.


class FakeScene extends RefCounted:
	var payload: Dictionary = {"k": 1}

	func state() -> Dictionary:
		return payload


func before_each() -> void:
	SaveScenes.clear()


func after_each() -> void:
	SaveScenes.clear()


func test_nothing_registered_has_an_empty_snapshot() -> void:
	assert_false(SaveScenes.has_active())
	assert_false(SaveScenes.can_manual_save())
	assert_eq(SaveScenes.snapshot(), {})


func test_snapshot_carries_the_scene_id_and_its_data() -> void:
	var scene := FakeScene.new()
	SaveScenes.register(scene, &"bakery", scene.state)
	assert_true(SaveScenes.has_active())
	var snap: Dictionary = SaveScenes.snapshot()
	assert_eq(snap["id"], "bakery")
	assert_eq(snap["data"], {"k": 1})


func test_continue_as_replaces_the_id() -> void:
	var scene := FakeScene.new()
	SaveScenes.register(scene, &"pastry_time", scene.state, &"bakery")
	assert_eq(SaveScenes.snapshot()["id"], "bakery")


func test_a_newer_scene_replaces_the_active_one() -> void:
	var a := FakeScene.new()
	var b := FakeScene.new()
	SaveScenes.register(a, &"bakery", a.state)
	SaveScenes.register(b, &"shop_front", b.state)
	assert_eq(SaveScenes.snapshot()["id"], "shop_front")


func test_unregister_by_a_non_owner_is_ignored() -> void:
	var a := FakeScene.new()
	var b := FakeScene.new()
	SaveScenes.register(b, &"shop_front", b.state)
	SaveScenes.unregister(&"bakery", a)
	assert_true(SaveScenes.has_active(), "wrong id and owner")
	SaveScenes.unregister(&"shop_front", a)
	assert_true(SaveScenes.has_active(), "right id, wrong owner")
	SaveScenes.unregister(&"shop_front", b)
	assert_false(SaveScenes.has_active())


func test_a_lambda_provider_unregisters_by_its_owner() -> void:
	var scene := FakeScene.new()
	SaveScenes.register(scene, &"bakery", func() -> Dictionary: return {})
	SaveScenes.unregister(&"bakery", scene)
	assert_false(SaveScenes.has_active(), "the owner named at register, not the lambda's script")


func test_manual_save_flag() -> void:
	var scene := FakeScene.new()
	SaveScenes.register(scene, &"dungeon", scene.state, &"bakery", false)
	assert_true(SaveScenes.has_active())
	assert_false(SaveScenes.can_manual_save())
