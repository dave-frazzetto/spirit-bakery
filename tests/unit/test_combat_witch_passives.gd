extends GutTest
## The witch's passives from lit familiar stars (PRD familiar-constellations): start block, sequence damage that
## multiplies her hits only once the sequence is long enough (highest tier only), sacrificing locked until a star
## unlocks it, and the play preview clone keeps it.

const Kit = preload("res://tests/support/combat_test_kit.gd")


func _engine(passives: WitchPassives, hand: Array[CardData], foe_hp: int = 100) -> CombatEngine:
	var enc := EncounterData.new()
	enc.enemies = [Kit.enemy(foe_hp)] as Array[EnemyData]
	var own := CombatSettings.new()
	own.auto_end_turn = false
	var e := CombatEngine.new()
	e.setup(enc, [] as Array[CardData], 40, 40, 7, own)
	e.witch_passives = passives
	e.start()
	e.hand = hand.duplicate()
	e.mana = 99
	return e


func _passives(start_block: int, tiers: Dictionary[int, float]) -> WitchPassives:
	var p := WitchPassives.new()
	p.start_block = start_block
	p.sequence_damage = tiers
	return p


## Three linked cards (cost 1, 2, 3) dealing 4 each.
func _chain() -> Array[CardData]:
	return [Kit.card(1, [Kit.dmg(4)] as Array[CardEffect]), Kit.card(2, [Kit.dmg(4)] as Array[CardEffect]),
			Kit.card(3, [Kit.dmg(4)] as Array[CardEffect])] as Array[CardData]


func test_start_block_is_gained_at_the_first_turn() -> void:
	var e: CombatEngine = _engine(_passives(3, {}), [] as Array[CardData])
	assert_eq(e.witch.block, 3)
	var plain: CombatEngine = _engine(null, [] as Array[CardData])
	assert_eq(plain.witch.block, 0)


## Sacrificing is gated by the passives (ADR substance-lights-the-familiar-stars): locked passives refuse it, offer no
## SACRIFICE action and do not count it when deciding whether a card is still payable; no passives (prologue, combat
## test) leave it open.
func test_sacrifice_is_locked_until_a_star_unlocks_it() -> void:
	var hand: Array[CardData] = [Kit.card(2, [Kit.dmg(1)] as Array[CardEffect]),
			Kit.card(2, [Kit.dmg(1)] as Array[CardEffect])] as Array[CardData]
	var locked: CombatEngine = _engine(_passives(0, {}), hand)
	locked.mana = 1
	assert_false(locked.sacrifice_unlocked())
	assert_false(locked.can_sacrifice(0))
	assert_false(locked.sacrifice_card(0))
	assert_eq(locked.hand.size(), 2, "a refused sacrifice changes nothing")
	assert_eq(locked.mana, 1)
	for action: CombatAction in locked.legal_actions():
		assert_ne(action.type, CombatAction.Type.SACRIFICE, "no sacrifice is offered")
	assert_false(locked.has_playable_card(), "sacrificing the other card does not count while locked")
	var unlocked_passives: WitchPassives = _passives(0, {})
	unlocked_passives.sacrifice_unlocked = true
	var unlocked: CombatEngine = _engine(unlocked_passives, hand)
	unlocked.mana = 1
	assert_true(unlocked.has_playable_card())
	assert_true(unlocked.sacrifice_card(0))
	assert_eq(unlocked.mana, 1 + unlocked.settings.sacrifice_mana)
	assert_true(_engine(null, hand).can_sacrifice(0), "no passives: unrestricted")
	assert_false(_engine(_passives(0, {}), hand).clone().can_sacrifice(0), "the preview clone keeps the lock")


func test_sequence_damage_needs_the_minimum_length() -> void:
	var e: CombatEngine = _engine(_passives(0, {3: 2.0}), _chain())
	var foe: Combatant = e.enemies[0]
	assert_true(e.play_card(0))
	assert_eq(foe.health, 96, "1 card: plain")
	assert_true(e.play_card(0))
	assert_eq(foe.health, 88, "2 cards: plain replay")
	assert_true(e.play_card(0))
	assert_eq(foe.health, 88 - 3 * 8, "3 cards: every hit of the replay doubled")


func test_only_the_highest_multiplier_applies() -> void:
	var e: CombatEngine = _engine(_passives(0, {2: 1.5, 3: 2.0}), _chain())
	var foe: Combatant = e.enemies[0]
	e.play_card(0)
	e.play_card(0)
	assert_eq(foe.health, 100 - 4 - 2 * 6, "2 cards: x1.5")
	e.play_card(0)
	assert_eq(foe.health, 100 - 4 - 12 - 3 * 8, "3 cards: x2, not x3")


func test_the_preview_clone_keeps_the_passive() -> void:
	var e: CombatEngine = _engine(_passives(0, {3: 2.0}), _chain())
	e.play_card(0)
	e.play_card(0)
	var preview: PlayOutcomePreview = e.preview_play_outcome(0)
	assert_not_null(preview)
	assert_eq(preview.enemies[0].health_lost, 3 * 8, "the preview shows the multiplied replay")
	assert_eq(e.enemies[0].health, 88, "the real fight is untouched")


func test_the_request_carries_the_passives_into_the_fight() -> void:
	var request := CombatRequest.new()
	request.encounter = EncounterData.new()
	request.encounter.enemies = [Kit.enemy(10)] as Array[EnemyData]
	request.rng_seed = 1
	request.witch_passives = _passives(2, {3: 1.5})
	var own := CombatSettings.new()
	own.auto_end_turn = false
	var e: CombatEngine = CombatEngine.from_request(request, own)
	assert_eq(e.witch.block, 2)
	assert_eq(e.witch_passives, request.witch_passives)
	assert_true(e.witch.statuses.is_empty(), "Sequence Might is a passive, not a status")
	assert_eq(e.witch_passives.describe("Might"), "Might: 3+ cards x1.5")


func test_setup_from_request_carries_the_passives_too() -> void:
	# The combat scene builds its engine with setup_from_request (views between setup and start).
	var request := CombatRequest.new()
	request.encounter = EncounterData.new()
	request.encounter.enemies = [Kit.enemy(10)] as Array[EnemyData]
	request.witch_passives = _passives(2, {})
	var own := CombatSettings.new()
	own.auto_end_turn = false  # An empty hand would end the turn (and clear the block) by itself.
	var e := CombatEngine.new()
	e.setup_from_request(request, own)
	assert_eq(e.witch_passives, request.witch_passives)
	e.start()
	assert_eq(e.witch.block, 2)
