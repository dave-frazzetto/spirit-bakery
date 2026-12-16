class_name CombatTestKit
extends RefCounted
## Builders for combat tests: tiny in-memory cards, enemies and engines with a hand set by hand.

const R = Targeting.Rule


static func dmg(amount: int, rule: Targeting.Rule = R.INHERIT) -> DamageEffect:
	var e := DamageEffect.new()
	e.amount = amount
	e.target = rule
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


static func mana(amount: int) -> GainManaEffect:
	var e := GainManaEffect.new()
	e.amount = amount
	return e


## A flat damage-up status ([param bonus] per stack, like Rally) applied with [param stacks] stacks to [param rule].
static func status_fx(bonus: int, stacks: int, rule: Targeting.Rule) -> ApplyStatusEffect:
	var s := DamageUpStatus.new()
	s.id = &"test_up"
	s.display_name = "Up"
	s.bonus = bonus
	return apply(s, rule, stacks)


static func sleep_status() -> SleepStatus:
	var s := SleepStatus.new()
	s.id = &"sleep"
	s.display_name = "Sleep"
	s.shows_stacks = false
	return s


static func charm_status() -> CharmStatus:
	var s := CharmStatus.new()
	s.id = &"charm"
	s.display_name = "Charm"
	s.shows_stacks = false
	return s


## Weak: -[param percent]% damage per stack on the owner's direct hits.
static func weak_status(percent: int = 10) -> PercentStatus:
	var s := PercentStatus.new()
	s.stat = PercentStatus.Stat.DAMAGE_DEALT
	s.id = &"weak"
	s.display_name = "Weak"
	s.percent_per_stack = percent
	return s


static func weak_fx(stacks: int = 1, rule: Targeting.Rule = R.INHERIT) -> ApplyStatusEffect:
	return apply(weak_status(), rule, stacks)


## Frail: -[param percent]% block gained per stack (the same script as Weak, the other stat).
static func frail_status(percent: int = 10) -> PercentStatus:
	var s := PercentStatus.new()
	s.stat = PercentStatus.Stat.BLOCK_GAINED
	s.id = &"frail"
	s.display_name = "Frail"
	s.percent_per_stack = percent
	return s


static func frail_fx(stacks: int = 1, rule: Targeting.Rule = R.INHERIT) -> ApplyStatusEffect:
	return apply(frail_status(), rule, stacks)


## Poison: loses its stacks as health at the end of the owner's turn, ignoring block.
static func poison_status() -> PoisonStatus:
	var s := PoisonStatus.new()
	s.id = &"poison"
	s.display_name = "Poison"
	return s


static func poison_fx(stacks: int = 1, rule: Targeting.Rule = R.OPPONENT_FRONT) -> ApplyStatusEffect:
	return apply(poison_status(), rule, stacks)


## A permanent attack bonus trait gain (Swell) of [param amount] on [param rule] (default the source itself).
static func attack_bonus_fx(amount: int, rule: Targeting.Rule = R.SELF) -> GainAttackBonusEffect:
	var e := GainAttackBonusEffect.new()
	e.amount = amount
	e.target = rule
	return e


## Shield charges (the Shielded archetype): [param rule] gains [param amount] charges (default the source itself).
static func shield_fx(amount: int, rule: Targeting.Rule = R.SELF) -> GainShieldEffect:
	var e := GainShieldEffect.new()
	e.amount = amount
	e.target = rule
	return e


## Gain [param amount] Moonlight plus [param bonus_amount] per [param bonus_per].
static func moon(amount: int, bonus_per: CardEffect.Counter = CardEffect.Counter.NONE, bonus_amount: int = 0) -> GainMoonlightEffect:
	var e := GainMoonlightEffect.new()
	e.amount = amount
	e.bonus_per = bonus_per
	e.bonus_amount = bonus_amount
	return e


static func double_moon() -> DoubleMoonlightEffect:
	return DoubleMoonlightEffect.new()


## The spend gate: pays [param cost] Moonlight on every resolution it can afford, or ALL of the pool with [param all].
static func spend(cost: int = 2, all: bool = false) -> SpendMoonlightEffect:
	var e := SpendMoonlightEffect.new()
	e.cost = cost
	e.all = all
	return e


## [param effect] marked [member CardEffect.if_paid] (it happens only when the gate before it paid).
static func paid(effect: CardEffect) -> CardEffect:
	effect.if_paid = true
	return effect


## [param effect] with a [member CardEffect.paid_bonus] of [param bonus] (EMPOWER: the gate before it adds to its number).
static func empower(effect: CardEffect, bonus: int) -> CardEffect:
	effect.paid_bonus = bonus
	return effect


## Draws 1 card per [param per] Moonlight the gate before it spent.
static func draw_per_moon(per: int) -> DrawPerMoonlightEffect:
	var e := DrawPerMoonlightEffect.new()
	e.per = per
	return e


## Halves the target's current HP (Eclipse; put [method paid] around it after a [method spend] gate for the price).
static func halve(rule: Targeting.Rule = R.INHERIT) -> HalveHealthEffect:
	var e := HalveHealthEffect.new()
	e.target = rule
	return e


static func strip(count: int = 1, rule: Targeting.Rule = R.INHERIT) -> StripShieldEffect:
	var e := StripShieldEffect.new()
	e.count = count
	e.target = rule
	return e


static func cleanse_fx() -> CleanseEffect:
	return CleanseEffect.new()


## Damage multiplied by a counter (Moonfall, Slumber Party), optionally doubling per payment of its gate (Goodnight Kiss).
static func mult_dmg(amount: int, multiplier: CardEffect.Counter, doubles: bool = false, rule: Targeting.Rule = R.INHERIT) -> DamageEffect:
	var e: DamageEffect = dmg(amount, rule)
	e.multiplier = multiplier
	e.doubles_per_payment = doubles
	return e


## Damage hitting 1 + count([param per]) times (R.E.M.: the sequence position).
static func multi_hit(amount: int, per: CardEffect.Counter, rule: Targeting.Rule = R.INHERIT) -> DamageEffect:
	var e: DamageEffect = dmg(amount, rule)
	e.extra_hits_per = per
	return e


## Applies [param stacks] stacks of [param status] to [param rule].
static func apply(status: StatusEffect, rule: Targeting.Rule = R.INHERIT, stacks: int = 1) -> ApplyStatusEffect:
	var e := ApplyStatusEffect.new()
	e.status = status
	e.target = rule
	e.stacks = stacks
	return e


static func sleep_fx(rule: Targeting.Rule = R.INHERIT) -> ApplyStatusEffect:
	return apply(sleep_status(), rule)


static func charm_fx(rule: Targeting.Rule = R.INHERIT) -> ApplyStatusEffect:
	return apply(charm_status(), rule)


## Damage with a Rude Awakening bonus (added when the hit wakes a sleeping target).
static func wake_dmg(amount: int, awakening_bonus: int, rule: Targeting.Rule = R.INHERIT) -> DamageEffect:
	var e: DamageEffect = dmg(amount, rule)
	e.awakening_bonus = awakening_bonus
	return e


static func discount(amount: int = 1) -> DiscountNextCardEffect:
	var e := DiscountNextCardEffect.new()
	e.amount = amount
	return e


static func echo(cards: int) -> EchoEffect:
	var e := EchoEffect.new()
	e.cards = cards
	return e


static func add_cards(what: CardData, count: int, into_draw_pile: bool) -> AddCardsEffect:
	var e := AddCardsEffect.new()
	e.card = what
	e.count = count
	e.into_draw_pile = into_draw_pile
	return e


static func spores(spore: CardData, count: int) -> AttachSporesEffect:
	var e := AttachSporesEffect.new()
	e.spore = spore
	e.count = count
	return e


## [param effect] with its [enum CardEffect.Timing] set (returns the same effect).
static func timed(effect: CardEffect, timing: CardEffect.Timing) -> CardEffect:
	effect.timing = timing
	return effect


## A Wildcard test card (links to anything, and anything links to it).
static func wild(cost: int, effects: Array[CardEffect] = [], kind: int = -1) -> CardData:
	var c: CardData = card(cost, effects, R.OPPONENT_FRONT, "Wild%d" % cost, kind)
	c.wildcard = true
	return c


## A test card. Unless [param kind] is given (a [enum CardData.Kind] value), its kind is derived from the cost
## (cost % 3), so cards of neighbouring costs differ in colour and "same colour" does not hide breaks.
static func card(cost: int, effects: Array[CardEffect], rule: Targeting.Rule = R.OPPONENT_FRONT, title: String = "", kind: int = -1) -> CardData:
	var c := CardData.new()
	c.cost = cost
	c.kind = (kind if kind >= 0 else cost % 3) as CardData.Kind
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


## An enemy that starts the fight with [param charges] shield charges.
static func shielded_enemy(hp: int, charges: int, actions: Array[EnemyActionData] = [], title: String = "Shielded") -> EnemyData:
	var d: EnemyData = enemy(hp, actions, title)
	d.shield_charges = charges
	return d


## [param data] with [param effects] as its on-death effects (returns the same resource, for chaining).
static func with_on_death(data: EnemyData, effects: Array[CardEffect]) -> EnemyData:
	data.on_death_effects = effects
	return data


## Spawns [param count] copies of [param data] (a split when used as an on-death effect).
static func spawn_fx(data: EnemyData, count: int = 1) -> SpawnEnemiesEffect:
	var e := SpawnEnemiesEffect.new()
	e.enemy = data
	e.count = count
	return e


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


## Player cards the fight holds right now: hand, draw pile, discard pile, exile pile and the cards waiting in the
## sequence (a played card stays in the sequence until it breaks or clears; PRD dream-deck).
static func cards_in_fight(e: CombatEngine) -> int:
	var n: int = e.hand.size() + e.draw_pile.size() + e.discard_pile.size() + e.exile_pile.size()
	for entry: SequenceEntry in e.sequence.entries:
		if not entry.is_enemy():
			n += 1
	return n


## Cards made during the fight by effects (CARDS_ADDED, for example Spores), which join the piles for this fight.
static func cards_added(e: CombatEngine) -> int:
	var n: int = 0
	for ev: CombatEvent in e.event_log:
		if ev.type == CombatEvent.Type.CARDS_ADDED:
			n += ev.amount
	return n
