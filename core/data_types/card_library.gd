class_name CardLibrary
extends RefCounted
## Scans a folder of card files (the one place that knows how: the Grimoire and the reward pool share it, ADR
## grimoire-lists-every-card-by-scanning-data-cards). Node-free.


## Every non-token, non-hexed [CardData] saved in [param dir] (a res:// folder, not recursive: tokens and hexed cards
## live in its tokens/ and hexed/ folders), in file order. Other files (the cards CSV) are skipped. Uses
## [method ResourceLoader.list_directory], so it also works in exported builds (remapped .tres files).
static func load_cards(dir: String) -> Array[CardData]:
	var out: Array[CardData] = []
	for file: String in ResourceLoader.list_directory(dir):
		if not file.ends_with(".tres"):
			continue
		var res: Resource = load(dir.path_join(file))
		if res is CardData and not (res as CardData).token and not (res as CardData).hexed:
			out.append(res as CardData)
	return out
