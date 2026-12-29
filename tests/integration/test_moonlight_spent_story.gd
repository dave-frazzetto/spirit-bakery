extends RoutedTest
## The combat scene announces the first locked Moonlight (StoryTriggers.MOONLIGHT_SPENT): only a real payment, after
## the sequence tip, never in the prologue. Cards, rules and beats are built here.

const K = preload("res://tests/support/combat_test_kit.gd")
const D = preload("res://tests/support/combat_scene_driver.gd")
const R = Targeting.Rule

var _beats_before: Array[StoryBeat] = []
var _started: Array[StringName] = []


func before_each() -> void:
	await super.before_each()
	_beats_before = StoryDirector.beats
	# One beat per trigger, no once limit: what starts is what combat announced.
	StoryDirector.beats = [_beat(&"linked", StoryTriggers.SEQUENCE_LINKED), _beat(&"spent", StoryTriggers.MOONLIGHT_SPENT)] as Array[StoryBeat]
	_started = []
	EventBus.story_beat_started.connect(_on_beat)


func after_each() -> void:
	EventBus.story_beat_started.disconnect(_on_beat)
	StoryDirector.beats = _beats_before
	await super.after_each()


func _on_beat(id: StringName) -> void:
	_started.append(id)


func _beat(id: StringName, trigger: StringName) -> StoryBeat:
	var beat := StoryBeat.new()
	beat.id = id
	beat.trigger = trigger
	return beat


## A hand of [param cards] on top, in a fight with a story context.
func _fight(cards: Array[CardData], extra: Dictionary = {}, auto_end: bool = false) -> CombatScene:
	var settings := CombatSettings.new()
	settings.auto_end_turn = auto_end
	settings.hand_size = cards.size()
	settings.mana_per_turn = 12
	var payload: Dictionary = D.payload(D.request(cards, [K.enemy(999)]), true, false, settings)
	payload[CombatScene.KEY_STORY_CONTEXT] = {StoryTriggers.RUN_MODE: StoryTriggers.MODE_RUN}
	payload.merge(extra, true)
	var scene: CombatScene = await route(&"combat", payload) as CombatScene
	await scene.wait_until_idle()
	return scene


func _play(scene: CombatScene, title: String) -> void:
	for i: int in scene.get_engine().hand.size():
		if scene.get_engine().hand[i].display_name == title:
			assert_true(scene.play_hand_card(i), "%s is played" % title)
			await scene.wait_until_idle()
			return
	fail_test("no %s in the hand" % title)


func _glow(cost: int, title: String = "Glow") -> CardData:
	return K.card(cost, [K.blk(1)], R.SELF, title)


func _spender(cost: int, price: int, title: String = "Spender") -> CardData:
	return K.card(cost, [K.spend(price), K.paid(K.blk(1))], R.SELF, title)


func test_a_paid_spender_announces_after_the_sequence_tip_and_a_release_does_not() -> void:
	var scene: CombatScene = await _fight([_glow(0), _spender(1, 1), _glow(5, "Breaker")] as Array[CardData])
	await _play(scene, "Glow")
	assert_eq(_started, [] as Array[StringName], "nothing linked, nothing locked")
	await _play(scene, "Spender")
	assert_eq(scene.get_engine().moonlight_locked, 1)
	assert_eq(_started, [&"linked", &"spent"] as Array[StringName], "the sequence tip goes first")
	_started.clear()
	await _play(scene, "Breaker")
	assert_eq(scene.get_engine().moonlight_locked, 0, "the break freed the room")
	assert_eq(_started, [] as Array[StringName], "freeing is not a payment")


func test_an_unpaid_spender_does_not_announce() -> void:
	var scene: CombatScene = await _fight([_glow(0), _spender(1, 99)] as Array[CardData])
	await _play(scene, "Glow")
	await _play(scene, "Spender")
	assert_eq(_started, [&"linked"] as Array[StringName])


func test_a_paid_moon_phase_link_announces() -> void:
	var phase: CardData = _glow(0, "Phase")
	phase.moon_phase = true
	phase.moon_phase_cost = 1
	var scene: CombatScene = await _fight([phase, _glow(4)] as Array[CardData])
	await _play(scene, "Phase")
	await _play(scene, "Glow")
	assert_eq(scene.get_engine().moonlight_locked, 1, "the link was paid")
	assert_eq(_started, [&"linked", &"spent"] as Array[StringName])


func test_a_payment_that_ends_the_turn_still_announces_once() -> void:
	var scene: CombatScene = await _fight([_glow(0), _spender(1, 1)] as Array[CardData], {}, true)
	await _play(scene, "Glow")
	await _play(scene, "Spender")
	assert_gt(K.count_events(scene.get_engine(), CombatEvent.Type.TURN_AUTO_ENDED), 0, "the hand is empty: the turn ended")
	assert_eq(_started, [&"linked", &"spent"] as Array[StringName])


func test_nothing_about_the_silver_while_the_meter_is_hidden() -> void:
	var scene: CombatScene = await _fight([_glow(0), _spender(1, 1)] as Array[CardData], {CombatScene.KEY_MOONLIGHT_METER: MoonlightOnboarding.Mode.HIDDEN})
	await _play(scene, "Glow")
	await _play(scene, "Spender")
	assert_eq(_started, [&"linked"] as Array[StringName])


func test_the_shipped_beat_stays_out_of_the_prologue() -> void:
	assert_true(story_timelines(StoryTriggers.MOONLIGHT_SPENT, {StoryTriggers.RUN_MODE: StoryTriggers.MODE_PROLOGUE}).is_empty())
	assert_false(story_timelines(StoryTriggers.MOONLIGHT_SPENT, {StoryTriggers.RUN_MODE: StoryTriggers.MODE_RUN}).is_empty())
