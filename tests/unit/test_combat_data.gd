extends GutTest
## Combat content is well-formed and every card and enemy action plays without errors.
##
## These tests read whatever is in `data/` and check invariants that hold under any tuning: they never repeat
## designer numbers (costs, damage, health, counts), so rebalancing a `.tres` does not break them. The rules
## themselves are tested with in-memory fixtures (`tests/support/combat_test_kit.gd`); balance is measured with
## the sims (`tests/support/run_combat_sim.gd`), not asserted here.

const CARDS_DIR := "res://data/cards"
const TOKENS_DIR := "res://data/cards/tokens"
## The enemy-only card (the Brood Queen's spore actions): no school, in no deck and no pool.
const SPORE_PATH := "res://data/cards/spore.tres"
const ENCOUNTERS_DIR := "res://data/encounters"


static func _load_all(dir: String) -> Array[Resource]:
	var out: Array[Resource] = []
	for f: String in ResourceLoader.list_directory(dir):
		if f.ends_with(".tres"):
			out.append(load(dir.path_join(f)))
	return out


## Every card of data/cards and of its tokens folder.
func _cards() -> Array[CardData]:
	var out: Array[CardData] = []
	for res: Resource in _load_all(CARDS_DIR) + _load_all(TOKENS_DIR):
		assert_true(res is CardData, "%s is a CardData" % res.resource_path)
		if res is CardData:
			out.append(res as CardData)
	return out


func _encounters() -> Array[EncounterData]:
	var out: Array[EncounterData] = []
	for res: Resource in _load_all(ENCOUNTERS_DIR):
		assert_true(res is EncounterData, "%s is an EncounterData" % res.resource_path)
		if res is EncounterData:
			out.append(res as EncounterData)
	return out


func test_every_card_is_well_formed() -> void:
	var cards: Array[CardData] = _cards()
	assert_gt(cards.size(), 0, "there are cards")
	var names: Dictionary[String, String] = {}
	for card: CardData in cards:
		var label: String = card.resource_path
		assert_ne(card.display_name.strip_edges(), "", "%s has a name" % label)
		assert_false(names.has(card.display_name), "%s: name also used by %s" % [label, names.get(card.display_name, "")])
		names[card.display_name] = label
		assert_gte(card.cost, 0, "%s cost" % label)
		for effect: CardEffect in card.effects:
			assert_not_null(effect, "%s has no empty effect slot" % label)
		assert_ne(card.get_rules_text().strip_edges(), "", "%s has rules text" % label)


## Rule (SDD 6 FR-2, FR-5): tokens live in tokens/ and are flagged; nothing else is flagged; every card is school Dreams
## except the enemy-only Spore.
func test_tokens_are_flagged_and_every_card_has_its_school() -> void:
	for card: CardData in _cards():
		var in_tokens: bool = card.resource_path.begins_with(TOKENS_DIR + "/")
		assert_eq(card.token, in_tokens, "%s: token flag matches its folder" % card.resource_path)
		if card.resource_path == SPORE_PATH:
			assert_eq(card.school, CardData.School.NONE, "the spore has no school")
		else:
			assert_eq(card.school, CardData.School.DREAMS, "%s is a Dreams card" % card.resource_path)


## Owner rule (PRD dream-deck): a card hits the aimed enemy (OPPONENT_FRONT, which the player aims per play), or
## every enemy with Sweep. No card (nor any of its effects) uses another enemy position; self-targeting (block, draw,
## self-damage) is fine.
func test_cards_target_only_the_aimed_enemy_or_sweep() -> void:
	var allowed: Array[Targeting.Rule] = [Targeting.Rule.INHERIT, Targeting.Rule.SELF, Targeting.Rule.OPPONENT_FRONT]
	for card: CardData in _cards():
		assert_true(card.target_rule in allowed, "%s: card target must be the aimed enemy (opponent_front) or self (use Sweep for all)" % card.display_name)
		for effect: CardEffect in card.effects:
			assert_true(effect.target in allowed, "%s: effect target must be inherit, self or front (use Sweep)" % card.display_name)


func test_starter_deck_is_playable_content() -> void:
	var config: NewGameConfig = load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig
	assert_not_null(config)
	assert_false(config.get_starting_cards().is_empty(), "the starter deck has cards")
	for card: CardData in config.get_starting_cards():
		assert_not_null(card, "no empty slot in the starter deck")


func test_every_encounter_and_enemy_is_well_formed() -> void:
	var encounters: Array[EncounterData] = _encounters()
	assert_gt(encounters.size(), 0, "there are encounters")
	for enc: EncounterData in encounters:
		assert_false(enc.enemies.is_empty(), "%s has enemies" % enc.resource_path)
		for foe: EnemyData in enc.enemies:
			assert_not_null(foe, "%s: no empty enemy slot" % enc.resource_path)
			if foe == null:
				continue
			assert_ne(foe.display_name.strip_edges(), "", "enemy has a name")
			assert_gt(foe.max_health, 0, "%s health" % foe.display_name)
			assert_false(foe.actions.is_empty(), "%s has actions" % foe.display_name)
			for action: EnemyActionData in foe.actions:
				assert_not_null(action, "%s: no empty action slot" % foe.display_name)
				if action == null:
					continue
				assert_ne(action.display_name.strip_edges(), "", "%s action has a name" % foe.display_name)
				assert_false(action.effects.is_empty(), "%s / %s does something" % [foe.display_name, action.display_name])
				assert_ne(action.get_rules_text().strip_edges(), "", "%s / %s has rules text" % [foe.display_name, action.display_name])


func test_default_settings_file_loads() -> void:
	var settings: CombatSettings = load("res://data/combat/combat_settings.tres") as CombatSettings
	assert_not_null(settings)
	assert_gt(settings.hand_size, 0)


func test_every_card_plays_cleanly_in_every_encounter() -> void:
	for enc: EncounterData in _encounters():
		for card: CardData in _cards():
			var deck: Array[CardData] = [card, card, card, card, card, card]
			var req := CombatRequest.new()
			req.encounter = enc
			req.deck = deck
			req.rng_seed = 4
			var settings := CombatSettings.new()
			settings.auto_end_turn = false
			var e: CombatEngine = CombatEngine.from_request(req, settings)
			e.mana = e.live_cost(card)
			assert_true(e.play_card(0), "%s can be played" % card.display_name)
			assert_eq(CombatTestKit.cards_in_fight(e), deck.size() + CombatTestKit.cards_added(e), "%s: no card lost or duplicated" % card.display_name)


func test_every_enemy_action_resolves_cleanly() -> void:
	for enc: EncounterData in _encounters():
		var req := CombatRequest.new()
		req.encounter = enc
		req.deck = (load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig).get_starting_cards()
		req.health = 999
		req.max_health = 999
		req.rng_seed = 2
		var e: CombatEngine = CombatEngine.from_request(req, CombatSettings.new())
		var longest_loop: int = 0
		for foe: EnemyData in enc.enemies:
			longest_loop = maxi(longest_loop, foe.actions.size())
		for i: int in longest_loop + 1:
			if e.is_over():
				break
			e.end_turn()
		assert_false(e.is_over(), "%s: every enemy went through its whole loop" % enc.resource_path)
		# Phase two loops too (forced, whatever the health threshold).
		var second_loop: int = 0
		for foe: Combatant in e.enemies.duplicate():
			if foe.enemy_data.phase_two_at > 0.0 and not foe.enemy_data.phase_two_actions.is_empty():
				e.enter_phase_two(foe)
				second_loop = maxi(second_loop, foe.enemy_data.phase_two_actions.size())
		for i: int in second_loop + 1:
			if e.is_over():
				break
			e.end_turn()
		assert_false(e.is_over(), "%s: every enemy went through its phase two loop" % enc.resource_path)
