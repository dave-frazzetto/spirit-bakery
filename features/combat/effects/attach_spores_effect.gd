class_name AttachSporesEffect
extends CardEffect
## Attaches a spore to [member count] random cards of the witch's deck for this fight (PRD dream-deck "spores"):
## draw pile cards first, hand cards when the draw pile has none left without a spore. Playing a spored card also
## resolves the [member spore] card's effects once; the spore falls off when the card goes to the discard pile
## (played and then broken or cleared out of the sequence, or sacrificed).

## The spore: its effects resolve (source = the witch) when a spored card is played.
@export var spore: CardData
@export_range(1, 9) var count: int = 1


func apply(ctx: Object) -> void:
	EffectText.cast(ctx).attach_spores(spore, count)


func describe() -> String:
	if spore == null:
		return ""
	return "Attach spores to %d card%s in your deck" % [count, "" if count == 1 else "s"]
