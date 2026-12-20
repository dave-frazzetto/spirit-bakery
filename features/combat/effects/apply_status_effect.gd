class_name ApplyStatusEffect
extends CardEffect
## Applies a status (a StatusEffect resource used as a template; the target gets a runtime copy) with [member stacks]
## stacks. Re-applying the same status adds the stacks. It lasts until the end of the target's turn (SDD 6 FR-7).
## A condition may swap the stacks for [member CardEffect.instead] ("Inflict 1 Poison. With 3+ cards in the sequence,
## inflict 4 instead"), and a spend gate that paid adds [member CardEffect.paid_bonus].

@export var status: StatusEffect
## Stacks given per application.
@export_range(1, 99) var stacks: int = 1


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if status == null:
		return
	var count: int = c.number_of(self, stacks) + c.bonus_of(self)
	for t: Combatant in c.resolve_targets(target):
		# A Tempted enemy's debuff on the witch lands at 50%, rounded up, on her and on its second target.
		if status.is_debuff() and c.tempt_splits(t):
			var half: int = CombatEngine.tempted_stacks(count, c.source)
			c.apply_status(t, status, half)
			var second: Combatant = c.tempt_target()
			if second != null:
				c.apply_status(second, status, half)
		else:
			c.apply_status(t, status, count)


func describe() -> String:
	return _text(stacks, target)


## A Sweep card passes [code]OPPONENT_ALL[/code]: "Inflict 1 Bleed to every enemy".
func describe_for(inherited: Targeting.Rule) -> String:
	return _text(stacks, inherited if target == Targeting.Rule.INHERIT else target)


func live_text(info: Dictionary) -> String:
	var inherited: Targeting.Rule = int(info.get("inherited_target", Targeting.Rule.INHERIT)) as Targeting.Rule
	return _with_timing(_text(number_for(stacks, info), inherited if target == Targeting.Rule.INHERIT else target), info)


func _text(count: int, rule: Targeting.Rule) -> String:
	if status == null:
		return ""
	if not status.shows_stacks:
		return "%s%s" % [status.display_name, EffectText.target_phrase(rule)]
	return "%s %d %s%s" % [_verb(), count, status.display_name, EffectText.target_phrase(rule) if _verb() != "Gain" else ""]


func _verb() -> String:
	match target:
		Targeting.Rule.SELF:
			return "Gain"
		Targeting.Rule.ALLY_MOST_DAMAGED, Targeting.Rule.ALLY_ALL, Targeting.Rule.ALLY_FRONT:
			return "Give"
	return "Inflict"


func instead_phrase() -> String:
	if status == null or not status.shows_stacks:
		return ""
	return "%s %d instead" % [_verb().to_lower(), instead]


func paid_bonus_phrase() -> String:
	return "+%d %s" % [paid_bonus, status.display_name] if paid_bonus > 0 and status != null else ""


func uses_target() -> bool:
	return true
