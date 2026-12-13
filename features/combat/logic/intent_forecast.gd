class_name IntentForecast
extends RefCounted
## What an enemy's next action will do, as one icon part per effect (SDD 6 FR-30): its kind (an
## [IntentIconSet] kind), its final number and its rules text. Damage numbers come from the engine itself
## ([method CombatEngine.intent_hit_damage]: the enemy's buffs and the witch's incoming modifiers, before block), so
## new damage modifiers flow in without touching this class.
##
## Numbers are computed as if the enemy acts: an asleep or charmed enemy is not zeroed here (the view's existing
## note and dimming say it skips its turn / hits its allies). Stateless: nothing to clone and no planner key; the
## view recomputes the parts from the live engine whenever it refreshes, so previews are unaffected.


## One icon of the forecast.
class Part extends RefCounted:
	## The [IntentIconSet] kind (a status uses its status id).
	var kind: StringName
	## Kind used when [member kind] has no art or colour (BUFF / DEBUFF for statuses).
	var fallback_kind: StringName = &""
	## The number on the icon; -1 = no number.
	var amount: int = -1
	## Placeholder tint; alpha 0 = use the icon set's colour for the kind.
	var color: Color = Color(0, 0, 0, 0)
	## The effect's rules text (tooltips).
	var text: String = ""


## The parts of [param enemy]'s [param action] (default: its next action), one per effect in order; [] without an
## action. An action with no effects gives one part from its [member EnemyActionData.intent], with no number.
static func parts(engine: CombatEngine, enemy: Combatant, action: EnemyActionData = null) -> Array[Part]:
	var out: Array[Part] = []
	if action == null:
		action = enemy.next_action()
	if action == null:
		return out
	for effect: CardEffect in action.effects:
		if effect != null:
			out.append(_part_for(engine, enemy, action, effect))
	if out.is_empty():
		var fallback := Part.new()
		fallback.kind = _intent_kind(action.intent)
		fallback.text = action.get_rules_text()
		out.append(fallback)
	return out


## "Next turn: <name>: <rules text>" for [param action]; empty for null.
static func tooltip(action: EnemyActionData) -> String:
	if action == null:
		return ""
	var rules: String = action.get_rules_text()
	if rules.is_empty():
		return "Next turn: %s" % action.display_name
	return "Next turn: %s: %s" % [action.display_name, rules]


static func _part_for(engine: CombatEngine, enemy: Combatant, action: EnemyActionData, effect: CardEffect) -> Part:
	var part := Part.new()
	part.text = effect.rules_text()
	part.kind = IntentIconSet.UNKNOWN
	if effect is DamageEffect:
		part.kind = IntentIconSet.ATTACK
		part.amount = engine.intent_hit_damage(enemy, effect as DamageEffect)
	elif effect is BlockEffect:
		var block: BlockEffect = effect as BlockEffect
		part.kind = IntentIconSet.BLOCK
		# Slice 3 Frail must route this through the engine's block modifier once it exists.
		part.amount = block.amount + block.bonus_amount * _count(engine, enemy, action, block.bonus_per)
	elif effect is HealEffect:
		part.kind = IntentIconSet.HEAL
		part.amount = (effect as HealEffect).amount
	elif effect is ApplyStatusEffect and (effect as ApplyStatusEffect).status != null:
		var status_fx: ApplyStatusEffect = effect as ApplyStatusEffect
		part.kind = status_fx.status.id
		part.fallback_kind = IntentIconSet.DEBUFF if _hits_opponents(effect, action) else IntentIconSet.BUFF
		part.amount = _status_amount(status_fx)
		part.color = status_fx.status.placeholder_color
	elif effect is AttachSporesEffect:
		part.kind = IntentIconSet.SPORES
		part.amount = (effect as AttachSporesEffect).count
	elif effect is AddCardsEffect and (effect as AddCardsEffect).card != null:
		part.kind = IntentIconSet.ADD_CARDS
		part.amount = (effect as AddCardsEffect).count
	elif effect is WakeEffect:
		part.kind = IntentIconSet.WAKE
	elif effect is GainAttackBonusEffect:
		part.kind = IntentIconSet.BUFF
		part.amount = (effect as GainAttackBonusEffect).amount
	return part


## The number on a status part: the stacks it applies (statuses without stacks, such as Sleep, show none).
static func _status_amount(effect: ApplyStatusEffect) -> int:
	return effect.stacks if effect.status.shows_stacks else -1


## Whether [param effect] lands on the enemy's opponents (a debuff) rather than itself or its allies (a buff).
static func _hits_opponents(effect: CardEffect, action: EnemyActionData) -> bool:
	var rule: Targeting.Rule = effect.target
	if rule == Targeting.Rule.INHERIT:
		rule = action.target_rule
	if rule == Targeting.Rule.INHERIT:
		rule = Targeting.Rule.OPPONENT_FRONT
	match rule:
		Targeting.Rule.SELF, Targeting.Rule.ALLY_MOST_DAMAGED, Targeting.Rule.ALLY_ALL, Targeting.Rule.ALLY_FRONT:
			return false
	return true


## Read-only counter value for the enemy's action (the same count its effects would see).
static func _count(engine: CombatEngine, enemy: Combatant, action: EnemyActionData, counter: CardEffect.Counter) -> int:
	return EffectContext.new(engine, enemy, action.target_rule).count(counter)


static func _intent_kind(intent: EnemyActionData.Intent) -> StringName:
	match intent:
		EnemyActionData.Intent.ATTACK:
			return IntentIconSet.ATTACK
		EnemyActionData.Intent.DEFEND:
			return IntentIconSet.BLOCK
		EnemyActionData.Intent.BUFF:
			return IntentIconSet.BUFF
		EnemyActionData.Intent.HEAL:
			return IntentIconSet.HEAL
		EnemyActionData.Intent.DEBUFF:
			return IntentIconSet.DEBUFF
	return IntentIconSet.UNKNOWN
