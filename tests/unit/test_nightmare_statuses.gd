extends GutTest
## PRD nightmare-build: Poison ticking on an enemy at the start of its turn, Bleed costing health per hit, the stacks a
## condition swaps, doubling and bursting a status. In-memory fixtures only, never data values.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule
const N = CardEffect.Counter


func _bleed() -> BleedStatus:
	var s := BleedStatus.new()
	s.id = &"bleed"
	s.display_name = "Bleed"
	return s


func _poison_on(foe: Combatant) -> int:
	var p: StatusEffect = foe.find_status(&"poison")
	return p.stacks if p != null else 0


## Rule: Poison the witch gives an enemy ticks at the start of its turn, before it acts, ignoring block and Shield; then
## it expires with the enemy's turn and does not tick again.
func test_poison_ticks_on_an_enemy_when_its_turn_starts() -> void:
	var e: CombatEngine = K.engine([K.shielded_enemy(30, 2, [K.action([K.dmg(3)])])], [K.card(0, [K.poison_fx(4)])])
	e.play_card(0)
	assert_eq(_poison_on(e.enemies[0]), 4)
	e.end_turn()
	assert_eq(e.enemies[0].health, 26, "lost its Poison")
	assert_eq(e.enemies[0].shield_charges, 2, "no shield charge spent")
	assert_eq(e.witch.health, 37, "it still acted")
	assert_eq(_poison_on(e.enemies[0]), 0, "expired with its turn")
	e.end_turn()
	assert_eq(e.enemies[0].health, 26, "no second tick")


## Rule: lethal Poison kills the enemy before it attacks.
func test_lethal_poison_stops_the_attack() -> void:
	var e: CombatEngine = K.engine([K.enemy(5, [K.action([K.dmg(9)])]), K.enemy(30, [K.action([K.dmg(1)])])],
			[K.card(0, [K.poison_fx(5)])])
	var first: Combatant = e.enemies[0]
	e.play_card(0)
	e.end_turn()
	assert_false(first.is_alive())
	assert_eq(e.witch.health, 39, "only the second enemy hit her")


## Rule: replays stack Poison: a card first in a sequence of two applies it twice.
func test_replays_stack_poison() -> void:
	var e: CombatEngine = K.with_mana(K.engine([K.enemy(30)], [K.card(0, [K.poison_fx(2)]), K.card(1, [])]), 1)
	e.play_card(0)
	e.play_card(0)
	assert_eq(_poison_on(e.enemies[0]), 4)


## Rule: each hit on a bleeding enemy costs it its Bleed in health, ignoring block; the loss is recorded as status damage
## with the enemy as its own source.
func test_bleed_costs_health_per_hit() -> void:
	var e: CombatEngine = K.engine([K.enemy(50)], [K.card(0, [K.dmg(3), K.dmg(3)])])
	e.enemies[0].add_status(_bleed(), 2)
	e.enemies[0].block = 4
	e.play_card(0)
	# 3 + 3 against 4 block = 2 health; two hits bleed 2 each = 4.
	assert_eq(e.enemies[0].health, 50 - 2 - 4)
	var bleeds: Array[CombatEvent] = []
	for ev: CombatEvent in e.take_events():
		if ev.type == CombatEvent.Type.DAMAGE and ev.status is BleedStatus:
			bleeds.append(ev)
	assert_eq(bleeds.size(), 2)
	assert_eq(bleeds[0].source, e.enemies[0])


## Rule: a shield charge eats the hit but not the bleeding.
func test_bleed_goes_through_a_shield() -> void:
	var e: CombatEngine = K.engine([K.shielded_enemy(20, 1)], [K.card(0, [K.dmg(5)])])
	e.enemies[0].add_status(_bleed(), 3)
	e.play_card(0)
	assert_eq(e.enemies[0].shield_charges, 0)
	assert_eq(e.enemies[0].health, 17)


## Rule: Bleed that defeats an enemy counts as the card defeating it (the KILLED condition).
func test_bleed_kill_counts_as_a_kill() -> void:
	var draw_on_kill: DrawEffect = K.draw(1)
	draw_on_kill.when = CardEffect.Condition.KILLED
	# A second enemy keeps the fight going, so the draw happens.
	var e: CombatEngine = K.engine([K.enemy(4), K.enemy(30)], [K.card(0, [K.dmg(2), draw_on_kill])], [K.card(0, [])])
	var foe: Combatant = e.enemies[0]
	foe.add_status(_bleed(), 2)
	e.play_card(0)
	assert_false(foe.is_alive())
	assert_eq(e.hand.size(), 1, "drew a card")


## Rule: a condition may swap the stacks a status effect applies.
func test_apply_status_takes_its_better_number() -> void:
	var fx: ApplyStatusEffect = K.poison_fx(1)
	fx.when = CardEffect.Condition.SEQUENCE_AT_LEAST
	fx.value = 2
	fx.instead = 4
	var e: CombatEngine = K.with_mana(K.engine([K.enemy(30)], [K.card(0, [fx]), K.card(1, [])]), 1)
	e.play_card(0)
	assert_eq(_poison_on(e.enemies[0]), 1, "alone: the plain number")
	e.play_card(0)
	assert_eq(_poison_on(e.enemies[0]), 1 + 4, "replayed in a sequence of two: the better number")
	assert_string_contains(fx.rules_text(), "inflict 4 instead")


## Rule: doubling a status adds its stacks again, at most max_added per resolution; nothing without the status.
func test_multiply_status_doubles_with_a_cap() -> void:
	var fx := MultiplyStatusEffect.new()
	fx.status = K.poison_status()
	fx.max_added = 10
	var e: CombatEngine = K.engine([K.enemy(30), K.enemy(30)], [K.card(0, [fx])])
	e.enemies[0].add_status(K.poison_status(), 3)
	e.play_card(0)
	assert_eq(_poison_on(e.enemies[0]), 6)
	assert_eq(_poison_on(e.enemies[1]), 0, "nothing without Poison")
	e = K.engine([K.enemy(30)], [K.card(0, [fx])])
	e.enemies[0].add_status(K.poison_status(), 20)
	e.play_card(0)
	assert_eq(_poison_on(e.enemies[0]), 30, "capped at +10")


## Rule: bursting Poison costs its stacks times the factor at once, ignoring block and Shield, and the Poison ends.
func test_burst_status_spends_the_poison_now() -> void:
	var fx := BurstStatusEffect.new()
	fx.status = K.poison_status()
	fx.factor = 2
	var e: CombatEngine = K.engine([K.shielded_enemy(30, 2)], [K.card(0, [fx])])
	e.enemies[0].add_status(K.poison_status(), 4)
	e.enemies[0].block = 5
	e.play_card(0)
	assert_eq(e.enemies[0].health, 22)
	assert_eq(e.enemies[0].block, 5)
	assert_eq(e.enemies[0].shield_charges, 2)
	assert_eq(_poison_on(e.enemies[0]), 0, "the Poison ended")
	e.end_turn()
	assert_eq(e.enemies[0].health, 22, "nothing left to tick")
