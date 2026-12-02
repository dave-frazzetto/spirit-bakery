class_name EchoEffect
extends CardEffect
## Lucid: earlier cards of the sequence resolve again right now (as replays: Once effects stay quiet, Afterimage
## effects fire). [member cards] = 1 echoes the card just before this one; 0 echoes every card before it, in order.

## How many cards before this one resolve again (0 = all of them).
@export_range(0, 9) var cards: int = 1


func apply(ctx: Object) -> void:
	var c: EffectContext = EffectText.cast(ctx)
	if c.entry == null or c.echo_depth > 0 and cards == 0:
		return
	var at: int = c.engine.sequence.index_of(c.entry)
	if at <= 0:
		c.fail("Nothing to echo")
		return
	var first: int = 0 if cards == 0 else maxi(0, at - cards)
	var earlier: Array[SequenceEntry] = c.engine.sequence.entries.slice(first, at)
	for e: SequenceEntry in earlier:
		c.engine.resolve_again(e, c.echo_depth)


func describe() -> String:
	if cards == 0:
		return "Every card before this one resolves again"
	if cards == 1:
		return "The card before this one resolves again"
	return "The %d cards before this one resolve again" % cards
