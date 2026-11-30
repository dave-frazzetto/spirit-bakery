class_name CombatTestKit
extends RefCounted
## Builders for combat tests: tiny in-memory cards, enemies and engines with a hand set by hand.

const R = Targeting.Rule


static func dmg(amount: int, rule: Targeting.Rule = R.INHERIT) -> DamageEffect:
	var e := DamageEffect.new()
	e.amount = amount
	e.target = rule
	return e


## Damage that spends Sugar. [param spend] is a count, or -1 for all Sugar.
static func sugar_dmg(amount: int, spend: int, bonus: int, required: bool = false, rule: Targeting.Rule = R.INHERIT) -> DamageEffect:
	var e: DamageEffect = dmg(amount, rule)
	if spend < 0:
		e.sugar_spend = DamageEffect.SugarSpend.ALL
	else:
		e.sugar_spend = DamageEffect.SugarSpend.AMOUNT
		e.sugar_amount = spend
	e.bonus_per_sugar = bonus
	e.sugar_required = required
	return e


static func blk(amount: int, rule: Targeting.Rule = R.SELF) -> BlockEffect:
	var e := BlockEffect.new()
	e.amount = amount
	e.target = rule
	return e


static func heal(amount: int, rule: Targeting.Rule = R.SELF) -> HealEffect:
	var e := HealEffect.new()
	e.amount = amount
	e.target = rule
	return e


static func draw(count: int) -> DrawEffect:
	var e := DrawEffect.new()
	e.count = count
	return e


static func sugar(amount: int) -> GainSugarEffect:
	var e := GainSugarEffect.new()
	e.amount = amount
	return e


static func status_fx(bonus: int, duration: int, rule: Targeting.Rule) -> ApplyStatusEffect:
	var s := DamageUpStatus.new()
	s.id = &"test_up"
	s.display_name = "Up"
	s.bonus = bonus
	s.duration = duration
	var e := ApplyStatusEffect.new()
	e.status = s
	e.target = rule
	return e


## A test card. Unless [param kind] is given (a [enum CardData.Kind] value), its kind is derived from the cost
## (cost % 3), so cards of neighbouring costs differ in colour and "same colour" does not hide breaks.
static func card(cost: int, effects: Array[CardEffect], sac: int = 1, rule: Targeting.Rule = R.OPPONENT_FRONT, title: String = "", kind: int = -1) -> CardData:
	var c := CardData.new()
	c.cost = cost
	c.kind = (kind if kind >= 0 else cost % 3) as CardData.Kind
	c.sacrifice_value = sac
	c.effects = effects
	c.target_rule = rule
	c.display_name = title if title != "" else "Card%d" % cost
	return c


static func action(effects: Array[CardEffect], rule: Targeting.Rule = R.OPPONENT_FRONT, title: String = "Act") -> EnemyActionData:
	var a := EnemyActionData.new()
	a.effects = effects
	a.target_rule = rule
	a.display_name = title
	return a


static func enemy(hp: int, actions: Array[EnemyActionData] = [], title: String = "Foe") -> EnemyData:
	var d := EnemyData.new()
	d.max_health = hp
	d.actions = actions
	d.display_name = title
	return d


## Engine with an empty deck at turn 1; [param hand], piles and mana are then set directly.
## Auto end turn is OFF here (hands are set by hand and emptied on purpose): tests of that rule call
## [method auto_end] on the engine.
static func engine(foes: Array[EnemyData], hand: Array[CardData] = [], draw_pile: Array[CardData] = [], discard: Array[CardData] = [], settings: CombatSettings = null, health: int = 40) -> CombatEngine:
	var enc := EncounterData.new()
	enc.enemies = foes
	var empty: Array[CardData] = []
	var own: CombatSettings = settings.duplicate() if settings != null else CombatSettings.new()
	own.auto_end_turn = false
	var e := CombatEngine.new()
	e.setup(enc, empty, health, 40, 7, own)
	e.start()
	e.hand = hand.duplicate()
	e.draw_pile = draw_pile.duplicate()
	e.discard_pile = discard.duplicate()
	e.mana = 0
	return e


## Switches the auto end turn rule back on for [param e] (its settings are its own copy).
static func auto_end(e: CombatEngine) -> CombatEngine:
	e.settings.auto_end_turn = true
	return e


## Sacrifices nothing: just grants mana for convenience.
static func with_mana(e: CombatEngine, amount: int) -> CombatEngine:
	e.mana = amount
	return e


static func count_events(e: CombatEngine, type: CombatEvent.Type) -> int:
	var n: int = 0
	for ev: CombatEvent in e.event_log:
		if ev.type == type:
			n += 1
	return n
