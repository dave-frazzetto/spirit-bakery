class_name ReplaySequenceEffect
extends CardEffect
## Full Moon: every other card of the sequence that already resolved does so again, in order ([member count] times), as replays.
## A replay caused by another effect never starts this one, so two copies cannot loop, and its spend gate does not pay when
## there is nothing to replay.

## How many times the rest of the sequence resolves again.
@export_range(1, 9) var count: int = 1


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if c.echo_depth > 0:
		return
	for i: int in count:
		for e: SequenceEntry in _others(c):
			c.engine.resolve_again(e, c.echo_depth)


func worth_paying(ctx: Object) -> bool:
	var c: EffectContext = EffectText.cast(ctx)
	return c.echo_depth == 0 and not _others(c).is_empty()


func _others(c: EffectContext) -> Array[SequenceEntry]:
	if c.breaks_sequence:
		return []
	return c.engine.sequence.entries.filter(func(e: SequenceEntry) -> bool:
		return e != c.entry and not e.is_enemy() and e.times_resolved > 0 and not e.card.ethereal)


func describe() -> String:
	if count == 1:
		return "The rest of the sequence resolves once more"
	return "The rest of the sequence resolves %d more times" % count


func describe_paid(_inherited: Targeting.Rule, _prior: CardEffect = null) -> String:
	return _with_condition(_lower_first(describe()))
