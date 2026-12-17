class_name EchoEffect
extends CardEffect
## Channel: earlier player cards of the sequence resolve once more right now, as replays (through
## [method CombatEngine.resolve_again]: Afterimage effects fire, a lit spender keeps its paid effects without paying,
## each resolution adds to the Moonlight meter). [member cards] = 1 is the previous card; 0 is every card before this
## one, in order. Enemy entries are passed over. Loops stay finite: an echoed card that echoes again goes deeper
## ([member EffectContext.echo_depth], bounded by the engine), every-card echoes and Full Moon do nothing inside an echo,
## and an Ethereal card never resolves again. Nothing happens when there is no earlier card.

## How many player cards before this one resolve again (0 = all of them).
@export_range(0, 9) var cards: int = 1


func _init() -> void:
	target = Targeting.Rule.SELF


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if c.entry == null or c.entry.is_enemy() or (c.echo_depth > 0 and cards == 0):
		return
	for e: SequenceEntry in _earlier(c):
		c.engine.resolve_again(e, c.echo_depth)


## The player entries this one echoes, in sequence order.
func _earlier(c: EffectContext) -> Array[SequenceEntry]:
	var entries: Array[SequenceEntry] = c.engine.sequence.entries
	var at: int = entries.find(c.entry)
	var out: Array[SequenceEntry] = []
	for i: int in range(at - 1, -1, -1):
		if entries[i].is_enemy():
			continue
		out.push_front(entries[i])
		if cards > 0 and out.size() >= cards:
			break
	return out


func describe() -> String:
	if cards == 0:
		return "Every card before this one resolves once more"
	if cards == 1:
		return "The previous card in the sequence resolves once more"
	return "The %d previous cards in the sequence resolve once more" % cards
