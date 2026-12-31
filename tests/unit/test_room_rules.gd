extends GutTest
## RoomRules: grace, first-touched, doors, pentagram and the fight lifecycle.

var rules: RoomRules


func before_each() -> void:
	var settings := DungeonSettings.new()
	settings.grace_seconds = 1.0
	rules = RoomRules.new(settings)
	rules.add_enemy(&"opt", RoomRules.Role.OPTIONAL)
	rules.add_enemy(&"guard0", RoomRules.Role.GUARD, 0)
	rules.add_enemy(&"guard1", RoomRules.Role.GUARD, 1)
	rules.add_enemy(&"boss", RoomRules.Role.BOSS)


## Rule: one guard can keep several doors closed (the abyss edge: one fight, two doors); all open when it falls.
func test_a_guard_can_block_several_doors() -> void:
	var wide := RoomRules.new(DungeonSettings.new())
	var also: Array[int] = [1]
	wide.add_enemy(&"warden", RoomRules.Role.GUARD, 0, also)
	assert_false(wide.is_door_open(0))
	assert_false(wide.is_door_open(1))
	assert_true(wide.is_door_open(2), "a door it does not block is open")
	wide.defeat(&"warden")
	assert_true(wide.is_door_open(0))
	assert_true(wide.is_door_open(1))


func _touch(ids: Array[StringName]) -> StringName:
	return rules.pick_encounter(ids)


func test_no_fight_starts_during_grace_and_after_it_the_first_touch_wins() -> void:
	rules.start_grace()
	assert_true(rules.is_in_grace())
	assert_eq(_touch([&"opt"]), &"", "grace blocks the fight")
	rules.tick(0.5)
	assert_eq(_touch([&"opt"]), &"")
	rules.tick(0.6)
	assert_false(rules.is_in_grace())
	assert_eq(_touch([&"guard1", &"opt"]), &"guard1", "only the first of two touches")


func test_defeated_enemies_cannot_be_touched_again() -> void:
	rules.defeat(&"opt")
	assert_eq(_touch([&"opt"]), &"")
	assert_eq(_touch([&"opt", &"guard0"]), &"guard0", "a dead first touch is skipped")


func test_doors_open_only_when_their_own_guard_is_dead() -> void:
	assert_false(rules.is_door_open(0))
	assert_false(rules.is_door_open(1))
	rules.defeat(&"guard0")
	assert_true(rules.is_door_open(0))
	assert_false(rules.is_door_open(1))
	assert_true(rules.is_door_open(5), "a slot with no guard is open")


func test_optional_enemies_never_block_doors_or_the_pentagram() -> void:
	rules.defeat(&"guard0")
	rules.defeat(&"guard1")
	rules.defeat(&"boss")
	assert_eq(rules.get_living_count(), 1, "the optional enemy still lives")
	assert_true(rules.is_door_open(0))
	assert_true(rules.is_pentagram_open())


func test_pentagram_opens_with_the_boss() -> void:
	assert_false(rules.is_pentagram_open())
	rules.defeat(&"guard0")
	assert_false(rules.is_pentagram_open(), "guards do not open it")
	rules.defeat(&"boss")
	assert_true(rules.is_pentagram_open())


## Rule: a boss nobody summoned cannot be touched and is not beaten; the summon starts his fight, once.
func test_a_waiting_boss_fights_only_when_summoned() -> void:
	rules.hide_boss(&"boss")
	assert_true(rules.is_boss_waiting())
	assert_true(rules.is_alive(&"boss"))
	assert_false(rules.is_pentagram_open(), "not beaten")
	assert_eq(_touch([&"boss"]), &"")
	assert_eq(_touch([&"boss", &"opt"]), &"opt", "others fight as ever")
	rules.begin_fight(&"opt")
	assert_eq(rules.summon_boss(), &"", "not during another fight")
	rules.end_fight(true)
	assert_eq(rules.summon_boss(), &"boss")
	assert_true(rules.is_fight_active())
	assert_false(rules.is_boss_waiting())
	assert_false(rules.is_pentagram_open())
	assert_eq(rules.summon_boss(), &"", "only once")
	rules.end_fight(true)
	assert_true(rules.is_pentagram_open())


func test_a_waiting_boss_beaten_or_fought_at_once_waits_no_more() -> void:
	rules.hide_boss(&"boss")
	rules.begin_fight(&"boss")
	assert_false(rules.is_boss_waiting(), "a saved fight goes on")
	rules.end_fight(false)
	assert_false(rules.is_pentagram_open())
	rules.hide_boss(&"boss")
	rules.defeat(&"boss")
	assert_false(rules.is_boss_waiting())
	assert_true(rules.is_pentagram_open())


func test_fight_lifecycle_won() -> void:
	rules.begin_fight(&"guard0")
	assert_true(rules.is_fight_active())
	assert_eq(_touch([&"guard1"]), &"", "no second fight while one runs")
	rules.end_fight(true)
	assert_false(rules.is_fight_active())
	assert_false(rules.is_alive(&"guard0"), "a won fight defeats the enemy")
	assert_true(rules.is_in_grace(), "grace restarts after a fight")
	assert_eq(_touch([&"guard1"]), &"")


func test_fight_lifecycle_lost_keeps_the_enemy_alive() -> void:
	rules.begin_fight(&"opt")
	rules.end_fight(false)
	assert_true(rules.is_alive(&"opt"))
	assert_true(rules.is_in_grace())
	rules.tick(2.0)
	assert_eq(_touch([&"opt"]), &"opt")
