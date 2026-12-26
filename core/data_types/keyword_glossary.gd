class_name KeywordGlossary
extends Resource
## The game terms the card tooltip explains (edit `data/ui/keyword_glossary.tres`). A card shows the entries whose
## keyword appears in its rules text, plus [member spores_keyword] while a spore is attached to it.

# Onboarding: keyword_glossary (data/onboarding/catalogue.tres)
const DEFAULT_PATH := "res://data/ui/keyword_glossary.tres"

## Every explained term. Order does not matter: longer keywords are matched first.
@export var entries: Array[KeywordEntry] = []
## The entry shown for a spored card (it never appears in rules text).
@export var spores_keyword: String = "Spores"

## The entry about the healable part of the HP bar (Oni).
const GREY_PART_KEYWORD := "Grey part"

static var _default: KeywordGlossary


## The project glossary (cached), or an empty one when the file is missing.
static func get_default() -> KeywordGlossary:
	if _default == null:
		_default = load(DEFAULT_PATH) as KeywordGlossary if ResourceLoader.exists(DEFAULT_PATH) else KeywordGlossary.new()
	return _default


## The entry for [param keyword] (case-insensitive), or null.
func find(keyword: String) -> KeywordEntry:
	for entry: KeywordEntry in entries:
		if entry != null and entry.keyword.nocasecmp_to(keyword) == 0:
			return entry
	return null


## The entries whose keyword appears in [param text] as whole words, case-insensitively, in order of first
## appearance. Longer keywords are matched first and blank out their span, so "Rude Awakening" is not also
## matched by a shorter keyword inside it.
func entries_in(text: String) -> Array[KeywordEntry]:
	var sorted: Array[KeywordEntry] = []
	for entry: KeywordEntry in entries:
		if entry != null and not entry.keyword.strip_edges().is_empty():
			sorted.append(entry)
	sorted.sort_custom(func(a: KeywordEntry, b: KeywordEntry) -> bool: return a.keyword.length() > b.keyword.length())
	var haystack: String = text.to_lower()
	var found: Dictionary[int, KeywordEntry] = {}
	for entry: KeywordEntry in sorted:
		var needle: String = entry.keyword.strip_edges().to_lower()
		var at: int = haystack.find(needle)
		while at != -1:
			var end: int = at + needle.length()
			if _is_boundary(haystack, at - 1) and _is_boundary(haystack, end):
				# "Tempt" and "Tempted" share one explanation: shown once.
				if not found.values().any(func(f: KeywordEntry) -> bool: return f == entry or (not f.description.is_empty() and f.description == entry.description)):
					found[at] = entry
				haystack = haystack.substr(0, at) + " ".repeat(needle.length()) + haystack.substr(end)
			at = haystack.find(needle, at + 1)
	var positions: Array[int] = found.keys()
	positions.sort()
	var out: Array[KeywordEntry] = []
	for position: int in positions:
		out.append(found[position])
	return out


## The entries the tooltip of [param card] shows: keywords in its rules text, plus Spores when a spore is attached.
## With [param live_info] (see [method CombatEngine.live_info]) the keywords are read from the live text and the
## damage formula comes first as an extra entry.
func entries_for(card: CardData, live_info: Dictionary = {}) -> Array[KeywordEntry]:
	if card == null:
		return []
	var out: Array[KeywordEntry] = []
	if live_info.is_empty():
		out = entries_in(card.get_rules_text())
	else:
		out = entries_in(card.get_live_rules_text(live_info))
		var formula: String = card.get_live_formula(live_info)
		if not formula.is_empty():
			var entry := KeywordEntry.new()
			entry.keyword = "Damage now" if card.effects.any(func(e: CardEffect) -> bool: return e != null and e.deals_damage()) else "Block now"
			entry.description = formula
			out.push_front(entry)
	# A Fear spender says "Spend N Fear": the Fear entry explains it, the Moonlight one would be wrong.
	if card.spend_gate() is SpendFearEffect:
		var moon_spend: KeywordEntry = find("Spend")
		out.erase(moon_spend)
	# Where a heal is limited to the grey part, a healing card explains it.
	if bool(live_info.get("heals_recent_only", false)) and card.effects.any(func(e: CardEffect) -> bool: return e is HealEffect):
		var grey: KeywordEntry = find(GREY_PART_KEYWORD)
		if grey != null and not out.has(grey):
			out.append(grey)
	if card.is_spored():
		var spores: KeywordEntry = find(spores_keyword)
		if spores != null and not out.has(spores):
			out.append(spores)
	return out


## Whether [param index] of [param text] is outside the string or not a letter/digit (a word boundary).
static func _is_boundary(text: String, index: int) -> bool:
	if index < 0 or index >= text.length():
		return true
	var c: String = text[index]
	return not (c.is_valid_identifier() or c.is_valid_int())
