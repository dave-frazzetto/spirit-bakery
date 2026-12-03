class_name AddCardsEffect
extends CardEffect
## Puts copies of a card (usually junk such as a Spore) into the witch's draw or discard pile for this fight only.

@export var card: CardData
@export_range(1, 9) var count: int = 1
## Shuffle them into the draw pile (true) or put them on the discard pile (false).
@export var into_draw_pile: bool = true


func apply(ctx: Object) -> void:
	EffectText.cast(ctx).add_cards(card, count, into_draw_pile)


func describe() -> String:
	if card == null:
		return ""
	return "Add %d %s to your %s pile" % [count, card.display_name, "draw" if into_draw_pile else "discard"]
