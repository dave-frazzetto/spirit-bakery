class_name CardLibrary
extends RefCounted
## Scans a folder of card files (the one place that knows how: the Grimoire and the reward pool share it, ADR
## grimoire-lists-every-card-by-scanning-data-cards). Node-free.


## Every active, non-token, non-hexed, non-hidden [CardData] saved in [param dir] (a res:// folder, not recursive: tokens
## and hexed cards live in its tokens/ and hexed/ folders; hidden cards, such as the prologue deck's plain copies, and
## inactive cards ([method CardData.is_active], ADR cards-have-an-active-switch) stay out too), in file order. Other files (the cards CSV) are skipped. Uses
## [method ResourceLoader.list_directory], so it also works in exported builds (remapped .tres files).
static func load_cards(dir: String) -> Array[CardData]:
	var out: Array[CardData] = []
	for file: String in ResourceLoader.list_directory(dir):
		if not file.ends_with(".tres"):
			continue
		var res: Resource = load(dir.path_join(file))
		var card: CardData = res as CardData
		if card != null and not card.token and not card.hexed and not card.hidden and card.is_active():
			out.append(card)
	return out
