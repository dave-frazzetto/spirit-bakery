extends GutTest
## Combat content is well-formed and every card and enemy action plays without errors.
##
## These tests read whatever is in `data/` and check invariants that hold under any tuning: they never repeat
## designer numbers (costs, damage, health, counts), so rebalancing a `.tres` does not break them. The rules
## themselves are tested with in-memory fixtures (`tests/support/combat_test_kit.gd`); balance is measured with
## the sims (`tests/support/run_combat_sim.gd`), not asserted here.

const CARDS_DIR := "res://data/cards"
const TOKENS_DIR := "res://data/cards/tokens"
const HEXED_DIR := "res://data/cards/hexed"
## The enemy-only card (the Abyss Devourer's spore actions): no school, in no deck and no pool.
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
	for res: Resource in _load_all(CARDS_DIR) + _load_all(TOKENS_DIR) + _load_all(HEXED_DIR):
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
		if not card.hexed and not card.hidden:  # A hexed or hidden card keeps its base card's name.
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


## Owner rule (ADR card-colours-show-utility-halves-and-linkers-are-their-own-pink-kind): every link card (Moon-phase,
## Wildcard, dynamic cost, Fits anywhere) is of kind Linker, only link cards are, and every Linker is plain pink. Hexed
## cards included.
func test_every_link_card_is_a_pink_linker() -> void:
	var linkers: int = 0
	for card: CardData in _cards():
		assert_eq(card.kind == CardData.Kind.LINKER, card.is_link_card(), "%s: kind Linker exactly when it links" % card.resource_path)
		if card.is_link_card():
			linkers += 1
			assert_eq(CardKindPalette.role_of(card), CardKindPalette.Role.LINK, "%s is pink" % card.resource_path)
			assert_false(CardMerger.can_merge_card(card), "%s never goes into the cauldron" % card.resource_path)
	assert_gt(linkers, 0, "there are link cards")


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


## PRD new-moonlight-meter FR-17: at least a third of the reward pool are spenders (cards with a spend gate). The share is
## read from the pool the dungeon really offers.
func test_a_third_of_the_reward_pool_are_spenders() -> void:
	var pool: Array[CardData] = (load("res://data/dungeon/reward_pool.tres") as RewardPool).available_cards()
	assert_false(pool.is_empty())
	var spenders: int = pool.filter(func(c: CardData) -> bool: return c.has_spend_gate()).size()
	assert_true(spenders * 3 >= pool.size(), "%d spenders of %d pool cards" % [spenders, pool.size()])


## Rule: a Moonlight price is valid and the meter can hold it. 1 / 3 / 6 by card cost is only the default
## ([method CardData.moonlight_price]); a card may be priced by hand.
func test_every_moonlight_cost_is_valid_and_fits_the_meter() -> void:
	var settings := load("res://data/combat/combat_settings.tres") as CombatSettings
	for card: CardData in _cards():
		var asks: Array[int] = []
		if card.moon_phase:
			asks.append(card.moon_phase_cost)
		for effect: CardEffect in card.effects:
			if effect is SpendMoonlightEffect:
				asks.append((effect as SpendMoonlightEffect).cost)
		for ask: int in asks:
			assert_gte(ask, 1, "%s asks a price" % card.resource_path)
			if settings.moonlight_cap > 0:
				assert_lte(ask, settings.moonlight_cap, "%s fits the meter" % card.resource_path)


## PRD new-moonlight-meter FR-8, FR-13: only resolutions fill the meter, so no card adds Moonlight (played with the meter's
## own gain off, it stays empty), and the starter deck holds no spender.
func test_no_card_adds_moonlight_and_the_starter_deck_holds_no_spender() -> void:
	var enc: EncounterData = _encounters()[0]
	for card: CardData in _cards():
		var req := CombatRequest.new()
		req.encounter = enc
		req.deck = [card, card, card, card, card, card] as Array[CardData]
		req.rng_seed = 4
		var settings := CombatSettings.new()
		settings.auto_end_turn = false
		settings.moonlight_per_resolution = 0
		var e: CombatEngine = CombatEngine.from_request(req, settings)
		e.mana = 99
		for i: int in 3:
			if e.is_over() or e.hand.is_empty():
				break
			e.play_card(0)
		assert_eq(e.moonlight(), 0, "%s adds no Moonlight" % card.display_name)
	var config: NewGameConfig = load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig
	for card: CardData in config.get_starting_cards():
		assert_false(card.has_spend_gate(), "%s in the starter deck is no spender" % card.display_name)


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


func _all_enemies() -> Array[EnemyData]:
	var out: Array[EnemyData] = []
	for enc: EncounterData in _encounters():
		for foe: EnemyData in enc.enemies:
			if foe != null and not (foe in out):
				out.append(foe)
	# Spawned types count as roster too.
	var i: int = 0
	while i < out.size():
		for fx: CardEffect in out[i].on_death_effects:
			var sp: SpawnEnemiesEffect = fx as SpawnEnemiesEffect
			if sp != null and sp.enemy != null and not (sp.enemy in out):
				out.append(sp.enemy)
		for loop: Array[EnemyActionData] in [out[i].actions, out[i].phase_two_actions]:
			for action: EnemyActionData in loop:
				for fx: CardEffect in action.effects:
					var sp2: SpawnEnemiesEffect = fx as SpawnEnemiesEffect
					if sp2 != null and sp2.enemy != null and not (sp2.enemy in out):
						out.append(sp2.enemy)
		if out[i].phase_two_partner != null and not (out[i].phase_two_partner in out):
			out.append(out[i].phase_two_partner)
		i += 1
	return out


## True when [param action] hurts its opponents directly (a damage effect) or poisons them.
func _action_threatens(action: EnemyActionData) -> bool:
	for fx: CardEffect in action.effects:
		var rule: Targeting.Rule = Targeting.effective(fx.target, action.target_rule)
		if not Targeting.hits_opponents(rule):
			continue
		if fx is DamageEffect:
			return true
		var st: ApplyStatusEffect = fx as ApplyStatusEffect
		if st != null and st.status is PoisonStatus:
			return true
	return false


func _prologue_enemies() -> Array[EnemyData]:
	return (load("res://data/encounters/abyss_devourer_prologue.tres") as EncounterData).enemies


func _check_loop(foe: EnemyData, loop: Array[EnemyActionData], what: String) -> void:
	# The prologue's monster is not part of the dungeon roster: its loop is one escalation that ends the fight.
	if not _prologue_enemies().has(foe):
		# An action that needs the phase-two partner comes on top: it leaves the loop with the partner.
		var lasting: int = loop.filter(func(a: EnemyActionData) -> bool: return a == null or not a.only_with_partner).size()
		assert_between(lasting, 2, 3, "%s %s has 2-3 actions" % [foe.display_name, what])
	var threatens: bool = false
	for action: EnemyActionData in loop:
		assert_not_null(action, "%s %s: no empty slot" % [foe.display_name, what])
		if action != null and _action_threatens(action):
			threatens = true
	assert_true(threatens, "%s %s has a damaging or poisoning action" % [foe.display_name, what])


func test_every_encounter_is_sized_and_every_loop_is_valid() -> void:
	var cap: int = CombatSettings.new().max_living_enemies
	for enc: EncounterData in _encounters():
		assert_between(enc.enemies.size(), 1, cap, "%s has 1..%d enemies" % [enc.resource_path, cap])
	for foe: EnemyData in _all_enemies():
		_check_loop(foe, foe.actions, "loop")
		if not foe.phase_two_actions.is_empty():
			_check_loop(foe, foe.phase_two_actions, "phase two loop")
		for action: EnemyActionData in foe.actions:
			assert_false(action.only_with_partner, "%s: no partner before phase two" % foe.display_name)
		for action: EnemyActionData in foe.phase_two_actions:
			assert_true(foe.phase_two_partner != null or not action.only_with_partner, "%s has the partner %s needs" % [foe.display_name, action.display_name])


func test_on_death_effects_and_spawn_graph_are_sound() -> void:
	var roster: Array[EnemyData] = _all_enemies()
	for foe: EnemyData in roster:
		for fx: CardEffect in foe.on_death_effects:
			assert_not_null(fx, "%s: no empty on-death slot" % foe.display_name)
			if fx != null:
				assert_ne(fx.rules_text().strip_edges(), "", "%s on-death has rules text" % foe.display_name)
		assert_true(foe.on_death_effects.is_empty() or foe.on_death_text() != "", "%s on-death text" % foe.display_name)
		for fx: CardEffect in foe.on_death_effects:
			var sp: SpawnEnemiesEffect = fx as SpawnEnemiesEffect
			if sp != null:
				assert_not_null(sp.enemy, "%s spawns a named enemy" % foe.display_name)
	# No enemy spawns itself, directly or through other spawns (on death or in its loops).
	for foe: EnemyData in roster:
		var seen: Array[EnemyData] = []
		var todo: Array[EnemyData] = _spawns_of(foe)
		while not todo.is_empty():
			var next: EnemyData = todo.pop_back()
			assert_ne(next, foe, "%s never spawns itself, even transitively" % foe.display_name)
			if next in seen:
				continue
			seen.append(next)
			todo.append_array(_spawns_of(next))


func _spawns_of(foe: EnemyData) -> Array[EnemyData]:
	var out: Array[EnemyData] = []
	if foe.phase_two_partner != null:
		out.append(foe.phase_two_partner)
	var effects: Array[CardEffect] = foe.on_death_effects.duplicate()
	for loop: Array[EnemyActionData] in [foe.actions, foe.phase_two_actions]:
		for action: EnemyActionData in loop:
			effects.append_array(action.effects)
	for fx: CardEffect in effects:
		var sp: SpawnEnemiesEffect = fx as SpawnEnemiesEffect
		if sp != null and sp.enemy != null:
			out.append(sp.enemy)
	return out


## Every monster file, whether or not a fight holds it yet.
func _monsters() -> Array[EnemyData]:
	var out: Array[EnemyData] = []
	for res: Resource in _load_all("res://data/enemies"):
		assert_true(res is EnemyData, "%s is an EnemyData" % res.resource_path)
		if res is EnemyData:
			out.append(res as EnemyData)
	return out


func test_every_monster_is_met_in_a_fight() -> void:
	var roster: Array[EnemyData] = _all_enemies()
	for foe: EnemyData in _monsters():
		assert_has(roster, foe, "%s is in an encounter or is spawned" % foe.resource_path)


func test_drops_and_biomes_name_real_things() -> void:
	var known: Array = (load("res://data/recipe_book.tres") as RecipeBook).ingredients
	var biomes: Array[StringName] = []
	for res: Resource in _load_all("res://data/dungeon/biomes"):
		if res is DungeonBiome:
			biomes.append((res as DungeonBiome).id)
	for foe: EnemyData in _monsters():
		if foe.drop_ingredient != null:
			assert_has(known, foe.drop_ingredient, "%s drops an ingredient of the book" % foe.display_name)
		for biome: StringName in foe.biomes:
			assert_has(biomes, biome, "%s lives in a real biome" % foe.display_name)
			assert_gt(foe.biomes[biome], 0.0, "%s: how often it is met in %s" % [foe.display_name, biome])


## A variant states only what differs, so its base's actions must not write their numbers out by hand.
func test_every_variant_resolves_over_its_base() -> void:
	var known: Array = (load("res://data/recipe_book.tres") as RecipeBook).ingredients
	var variants: Array[Resource] = _load_all("res://data/enemies/variants")
	assert_false(variants.is_empty(), "there are variants")
	for res: Resource in variants:
		var variant := res as EnemyVariantData
		assert_not_null(variant, "%s is an EnemyVariantData" % res.resource_path)
		if variant == null:
			continue
		assert_not_null(variant.base, "%s has a base" % res.resource_path)
		assert_ne(variant.display_name.strip_edges(), "", "%s has a name" % res.resource_path)
		assert_has(known, variant.drop_ingredient, "%s drops an ingredient of the book" % variant.display_name)
		if variant.base == null:
			continue
		assert_ne(variant.drop_ingredient, variant.base.drop_ingredient, "%s drops its own ingredient" % variant.display_name)
		for action: EnemyActionData in variant.base.actions + variant.base.phase_two_actions:
			assert_eq(action.description, "", "%s / %s: rules text is generated" % [variant.base.display_name, action.display_name])
		var foe: EnemyData = variant.resolved()
		assert_eq(foe.display_name, variant.display_name)
		_check_loop(foe, foe.actions, "loop")


func test_kept_ids_exist() -> void:
	var edge: EncounterData = load("res://data/encounters/abyss_edge.tres") as EncounterData
	var found: bool = false
	for foe: EnemyData in edge.enemies:
		found = found or foe.resource_path == "res://data/enemies/strange_creature.tres"
	assert_true(found, "abyss_edge holds the Strange Creature")
	for path: String in ["res://data/encounters/abyss_devourer.tres"]:
		var enc: EncounterData = load(path) as EncounterData
		var boss: EnemyData = null
		for foe: EnemyData in enc.enemies:
			if foe.resource_path == "res://data/enemies/abyss_devourer.tres":
				boss = foe
		assert_not_null(boss, "%s holds the Abyss Devourer" % path)
		if boss == null:
			continue
		assert_gt(boss.phase_two_at, 0.0, "the boss has a phase two")
		var spores: bool = false
		for loop: Array[EnemyActionData] in [boss.actions, boss.phase_two_actions]:
			for action: EnemyActionData in loop:
				for fx: CardEffect in action.effects:
					var at: AttachSporesEffect = fx as AttachSporesEffect
					spores = spores or (at != null and at.spore != null and at.spore.resource_path == SPORE_PATH)
		assert_true(spores, "the boss lays the Spore card")


func test_every_on_death_resolves_cleanly() -> void:
	var cap: int = CombatSettings.new().max_living_enemies
	for enc: EncounterData in _encounters():
		var req := CombatRequest.new()
		req.encounter = enc
		req.deck = (load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig).get_starting_cards()
		req.health = 999
		req.max_health = 999
		req.rng_seed = 3
		var e: CombatEngine = CombatEngine.from_request(req, CombatSettings.new())
		var ctx := EffectContext.new(e, e.witch, Targeting.Rule.OPPONENT_FRONT)
		var steps: int = 0
		while not e.is_over() and steps < 20:
			var target: Combatant = null
			for foe: Combatant in e.enemies:
				if foe.is_alive():
					target = foe
					break
			if target == null:
				break
			ctx.lose_health(target, target.health + target.block)
			steps += 1
			assert_lte(e.enemies.size(), cap, "%s: never more than %d enemies" % [enc.resource_path, cap])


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


## Spend gates pay their way too: every card played with a full Moonlight meter resolves cleanly, and its live rules text
## (lit or grey) always builds.
func test_every_card_plays_cleanly_with_moonlight_and_has_live_text() -> void:
	for enc: EncounterData in _encounters():
		for card: CardData in _cards():
			var req := CombatRequest.new()
			req.encounter = enc
			req.deck = [card, card, card, card, card, card] as Array[CardData]
			req.rng_seed = 4
			var settings := CombatSettings.new()
			settings.auto_end_turn = false
			var e: CombatEngine = CombatEngine.from_request(req, settings)
			e.mana = e.live_cost(card)
			e.gain_moonlight(9)
			assert_true(e.play_card(0), "%s can be played with Moonlight" % card.display_name)
	for card: CardData in _cards():
		for pool: int in [0, 9]:
			var info: Dictionary = {"moonlight": pool, "living_enemies": 2, "hand_others": 3, "position": 2}
			assert_ne(card.get_live_rules_text(info).strip_edges(), "", "%s live text with %d Moonlight" % [card.display_name, pool])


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
