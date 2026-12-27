class_name CardData
extends Resource
## A player card (SDD 7.7). Pure data, edited in the inspector as a .tres file.

## LEGENDARY is only made in the dungeon cauldron: never offered, sold or rolled.
enum Rarity { COMMON, UNCOMMON, RARE, LEGENDARY }
## The card's kind, used by the "same colour" sequence combination and by Obi's cast. Names are in [CardKindPalette]
## (data/card_kind_palette.tres); the card's colours come from what it does, not from its kind. LINKER: every link card
## (Moon-phase, Wildcard, dynamic cost, Fits anywhere; [method is_link_card]); it casts by what it does ([method cast_kind]).
enum Kind { ATTACK, DEFENSE, UTILITY, LINKER }
## The school a card belongs to. NONE = no school (the enemy-only Spore); DREAMS = the Dreams familiar (SDD 6).
enum School { NONE, DREAMS, ONI }

## Card name shown on the card.
@export var display_name: String = "New Card"
## Active: the card is part of the game. Off, it never reaches players (reward offers, the bone shop, the Grimoire, new
## games' decks) and every copy disappears from saved decks when a game loads; the debug menu and the Combat Test still
## list it, marked inactive, so it can be tried (ADR cards-have-an-active-switch). Use [method is_active], which also
## follows a hexed card's base card and both halves of a cauldron card.
@export var active: bool = true
## Flavor text. If [member rules_text] is empty the card view builds rules text
## from the effects' descriptions.
@export_multiline var description: String = ""
## Optional explicit rules text shown on the card (overrides generated text).
@export_multiline var rules_text: String = ""
## Card art. Empty for now: the card view draws a placeholder.
@export var art: Texture2D
## Placeholder colour used while there is no art.
@export var placeholder_color: Color = Color(0.85, 0.75, 0.6)
## Kind: Attack, Defense, Utility, or Linker for every link card ([method is_link_card]). Cards of one kind can chain as
## a "same colour" sequence (switched off). Not shown on the card face; the colours follow what the card does.
@export var kind: Kind = Kind.ATTACK
## School: DREAMS for Obi's cards, ONI for Oni's (data/cards/oni), NONE for the enemy-only Spore.
@export var school: School = School.NONE
## Wildcard: links to any card in the sequence, before and after it (it restarts the cost ladder).
@export var wildcard: bool = false
## Sweep: the card hits every enemy. Cards target the front enemy otherwise (owner decision, PRD dream-deck: no
## other enemy targets on cards). Strong effects such as Sleep or Tempt only get Sweep on very expensive cards.
@export var sweep: bool = false
## Used by the reward generator.
@export var rarity: Rarity = Rarity.COMMON
## Mana needed to play the card. Every card sacrificed gives the same flat mana
## ([member CombatSettings.sacrifice_mana]), so cards have no sacrifice value of their own.
@export_range(0, 9) var cost: int = 0
## Dynamic cost (R.E.M., SDD 6 FR-18): in a fight the card costs the previous chain cost + 1 (1 as the first card of a
## sequence) and always links. [member cost] then only stores the first-card cost 1, for sorting and lists.
@export var dynamic_cost: bool = false
## Ethereal (SDD 6 FR-16): resolves once (never on replays), still counts as a link, and is exiled for the rest of the
## fight when the sequence breaks or clears. Sacrificed or discarded from the hand it goes to the discard pile.
@export var ethereal: bool = false
## Moon-phase (SDD 6 FR-15): the card after it may be any cost. When the next card is played right after it, it pays
## [member moon_phase_cost] Moonlight once, before anything resolves (replays do not charge again); when short, the link
## fizzles: the sequence breaks and that card starts a new one on its own.
@export var moon_phase: bool = false
## Moonlight a Moon-phase card asks of the card played after it (paid once, at play time).
@export_range(0, 9) var moon_phase_cost: int = 2
## Fits anywhere (SDD 6 FR-17): links after any card and then counts as chain cost 0 (the next card must cost 1).
@export var fits_anywhere: bool = false
## Token: made in fights only (Sweet Dream); kept out of the Grimoire, rewards, the shop and debug card lists.
@export var token: bool = false
## Hexed (PRD hexed-cards): the permanent upgrade the owner buys for one copy of a deck card at the cauldron's Hexes
## page. A hexed card is its own file in data/cards/hexed/ ([member hexed_of] names its base card), with the same name
## and cost and stronger numbers; the card view draws it with an iridescent border. Kept out of the Grimoire, rewards,
## the shop and debug card lists like a token.
@export var hexed: bool = false
## Hidden (PRD moonlight-currency FR-11): a plain copy that exists only to be played (the prologue deck's cards): left
## out of the Grimoire, the debug Cards tab, the Combat Test's card lists and the reward pool, and allowed to share a
## display name with a visible card.
@export var hidden: bool = false
## For a hexed card: the id (file name) of the base card it upgrades. Empty on every other card.
@export var hexed_of: StringName = &""
## In reward pool: the dungeon scans data/cards and offers every card with this on (Obi's level-up offers and the bone
## shop stock). Off for the starter deck's cards and the enemy-only Spore. Tokens, hexed and Legendary cards are never
## offered whatever this says (ADR reward-pool-scans-data-cards-with-a-per-card-in-reward-pool-flag).
@export var in_reward_pool: bool = true
## Default target for effects whose own target is INHERIT. Player cards use OPPONENT_FRONT (enemies) or SELF (block,
## draw); set [member sweep] to hit every enemy instead.
@export var target_rule: Targeting.Rule = Targeting.Rule.OPPONENT_FRONT
## Effects applied in order every time the card resolves (play and every replay).
@export var effects: Array[CardEffect] = []


## Whether the card is in the game: [member active], and also its base card's for a hexed card, both halves' for a cauldron
## card and the original's for a fight-local spored copy.
func is_active() -> bool:
	if spored_from != null:
		return spored_from.is_active()
	if merged_from.size() == 2:
		return merged_from[0] != null and merged_from[1] != null and merged_from[0].is_active() and merged_from[1].is_active()
	if not active:
		return false
	if hexed and hexed_of != &"":
		var base_path: String = "res://data/cards".path_join(String(hexed_of) + ".tres")
		var base: CardData = load(base_path) as CardData if ResourceLoader.exists(base_path) else null
		return base == null or base.is_active()
	return true


## Rules text shown on the card: explicit text, otherwise the effects' descriptions.
func get_rules_text() -> String:
	if not rules_text.is_empty():
		return keyword_prefix() + rules_text
	return _join_parts(rules_parts({}, false))


## [method get_rules_text] with the live numbers of the effects ([method CardEffect.live_text]). A card with an
## explicit [member rules_text] keeps it. [param info] is [method CombatEngine.live_info].
func get_live_rules_text(info: Dictionary) -> String:
	if not rules_text.is_empty():
		return get_rules_text()
	return _join_parts(rules_parts(info, true))


## The generated rules text as pieces, for views that style them (the card view lights a spend clause): keywords first,
## then one sentence per unconditional effect in data order (identical neighbours merge: "Deal 3 damage twice"), then one
## SPEND CLAUSE per spend gate ("Spend 2: +4 damage", "Spend 5: Draw 1 card per card in the sequence"). Each piece is
## [code]{text: String, clause: bool, lit: bool}[/code], a clause also [code]cost: int, body: String, items: PackedStringArray[/code] (the card
## view draws a moon glyph and the cost instead of "Spend N:"); a clause is [code]lit[/code] when [param live] and the meter in
## [param info] ([code]info.moonlight[/code]) can pay its gate ([method SpendMoonlightEffect.would_pay]). Empty for a card
## with an explicit [member rules_text].
func rules_parts(info: Dictionary, live: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for keyword: String in keywords():
		out.append({"text": keyword, "clause": false, "lit": false})
	var inherited: Targeting.Rule = text_target_rule()
	var live_info: Dictionary = info.duplicate()
	live_info["inherited_target"] = inherited
	var state: Dictionary = {"clause": {}, "clauses": [] as Array[Dictionary], "live_info": live_info}
	# Each block's sentences, then the spend clause it opened (its text is read at the end: the paid effects of a later
	# block of a merged card join the one clause too).
	var pieces: Array = []
	for group: Array[CardEffect] in _text_groups():
		var opened: int = (state["clauses"] as Array[Dictionary]).size()
		for sentence: String in _merge_repeats(_group_sentences(group, info, live, inherited, state)):
			pieces.append(sentence)
		pieces.append_array((state["clauses"] as Array[Dictionary]).slice(opened))
	for piece: Variant in pieces:
		if piece is String:
			out.append({"text": piece, "clause": false, "lit": false})
			continue
		var c: Dictionary = piece
		var items: PackedStringArray = PackedStringArray((c["bonus"] as Array[String]) + (c["paid"] as Array[String]))
		var prefix: String = (c["gate"] as SpendMoonlightEffect).clause_prefix()
		out.append({"text": "%s %s" % [prefix, ", ".join(items)] if not items.is_empty() else prefix.trim_suffix(":"),
				"fear": c["gate"] is SpendFearEffect, "clause": true, "lit": c["lit"], "cost": (c["gate"] as SpendMoonlightEffect).cost, "body": ", ".join(items),
				"items": items})
	return out


## The effects one block of sentences covers. A merged card has one block per source card, in the order they resolve: what
## the first card does (lose all your block) can change the second one, so their sentences never mix. Its one spend gate
## (first in its effects, [method CardMerger.merged_gate]) opens the first block; the paid effects of both halves go in the
## one spend clause, after the first block's sentences.
func _text_groups() -> Array[Array]:
	var sizes: Array[int] = _source_sizes()
	if sizes.size() < 2:
		return [effects]
	var gates: Array[CardEffect] = []
	var body: Array[CardEffect] = []
	for effect: CardEffect in effects:
		if effect is SpendMoonlightEffect:
			gates.append(effect)
		elif effect != null:
			body.append(effect)
	var total: int = 0
	for size: int in sizes:
		total += size
	if total != body.size():
		return [effects]
	var out: Array[Array] = []
	var at: int = 0
	for size: int in sizes:
		out.append(body.slice(at, at + size))
		at += size
	var first: Array[CardEffect] = gates.duplicate()
	first.append_array(out[0])
	out[0] = first
	return out


## How many effects (spend gates left out) each source of a merged card brought, first to last (one number for a plain card).
func _source_sizes() -> Array[int]:
	if merged_from.is_empty():
		return [effects.filter(func(e: CardEffect) -> bool: return e != null and not e is SpendMoonlightEffect).size()]
	var out: Array[int] = []
	for source: CardData in merged_from:
		out.append_array(source._source_sizes())
	return out


## The sentences of one block of effects; spend gates open a clause in [param state] that the paid effects after them
## (in this block or a later one) join.
func _group_sentences(group: Array, info: Dictionary, live: bool, inherited: Targeting.Rule, state: Dictionary) -> Array[String]:
	var live_info: Dictionary = state["live_info"]
	var sentences: Array[String] = []
	var prior: CardEffect = null
	for item: Variant in group:
		var effect: CardEffect = item as CardEffect
		if effect == null:
			continue
		if effect is SpendMoonlightEffect:
			var gate: SpendMoonlightEffect = effect as SpendMoonlightEffect
			var clause: Dictionary = {"gate": gate, "bonus": [] as Array[String], "paid": [] as Array[String], "lit": live and gate.would_pay(info)}
			state["clause"] = clause
			(state["clauses"] as Array[Dictionary]).append(clause)
			continue
		var open: Dictionary = state["clause"]
		if effect.if_paid and not open.is_empty():
			var text: String = effect.describe_paid_live(inherited, prior, live_info) if open["lit"] else effect.describe_paid(inherited, prior)
			if prior != null and prior.unless_paid and not text.is_empty():
				text += " instead"
			if not text.is_empty():
				(open["paid"] as Array[String]).append(text)
			continue
		if effect.paid_bonus > 0 and not open.is_empty():
			var phrase: String = effect.paid_bonus_phrase()
			if not phrase.is_empty():
				(open["bonus"] as Array[String]).append(phrase)
		var sentence: String = effect.live_text(live_info) if live else effect.rules_text_for(inherited)
		if effect.is_otherwise_of(prior):
			sentence = sentence.replace(effect.condition_phrase(), "Otherwise")
		if not sentence.is_empty():
			sentences.append(sentence)
		prior = effect
	return sentences


## Whether the card is a link card by its rules (Moon-phase, Wildcard, dynamic cost, Fits anywhere): its [member kind]
## must be [constant Kind.LINKER] and it is always pink ([method CardKindPalette.role_of]).
func is_link_card() -> bool:
	return moon_phase or wildcard or dynamic_cost or fits_anywhere


## The kind Obi casts the card as (its hop, ward or rise, its flight and its sound): [member kind], except a
## [constant Kind.LINKER] card, which follows what it does: Attack when an effect hurts an enemy, else Defense when one
## protects, else Utility.
func cast_kind() -> Kind:
	if kind != Kind.LINKER:
		return kind
	var protects: bool = false
	for effect: CardEffect in effects:
		if effect == null:
			continue
		if effect.hurts_opponents(target_rule):
			return Kind.ATTACK
		if effect.protects(target_rule):
			protects = true
	return Kind.DEFENSE if protects else Kind.UTILITY


## Whether the card has a spend gate ([SpendMoonlightEffect]): the card view shows its spend clause lit or grey.
func has_spend_gate() -> bool:
	return effects.any(func(e: CardEffect) -> bool: return e is SpendMoonlightEffect)


## The card's spend gate (a card has at most one), or null.
func spend_gate() -> SpendMoonlightEffect:
	for effect: CardEffect in effects:
		if effect is SpendMoonlightEffect:
			return effect as SpendMoonlightEffect
	return null


## The Moonlight (or Fear) the card's spend gate asks (a card has at most one), -1 when it has none: the moon badge on the card.
func spend_cost() -> int:
	for effect: CardEffect in effects:
		var gate: SpendMoonlightEffect = effect as SpendMoonlightEffect
		if gate != null:
			return gate.cost
	return -1


## Whether some spend gate of this card can pay from the meter in [param info] ([code]info.moonlight[/code]).
func can_pay_spend(info: Dictionary) -> bool:
	for effect: CardEffect in effects:
		var gate: SpendMoonlightEffect = effect as SpendMoonlightEffect
		if gate != null and gate.would_pay(info):
			return true
	return false


static func _join_parts(parts: Array[Dictionary]) -> String:
	var texts: PackedStringArray = []
	for part: Dictionary in parts:
		texts.append(part["text"])
	return ". ".join(texts)


## Identical neighbouring sentences become one with a count ("Deal 3 damage twice", "... 3 times").
static func _merge_repeats(sentences: Array[String]) -> Array[String]:
	var out: Array[String] = []
	var i: int = 0
	while i < sentences.size():
		var run: int = 1
		while i + run < sentences.size() and sentences[i + run] == sentences[i]:
			run += 1
		out.append(sentences[i] if run == 1 else "%s %s" % [sentences[i], "twice" if run == 2 else "%d times" % run])
		i += run
	return out


## The live formulas of the effects, one per line ([method CardEffect.live_formula]) and, for a card that deals damage,
## the star percent notes of [code]info.damage_notes[/code] ([method CombatEngine.damage_notes]); empty when there are none.
func get_live_formula(info: Dictionary) -> String:
	var lines: PackedStringArray = []
	var formula_info: Dictionary = info.duplicate()
	for effect: CardEffect in effects:
		if effect == null:
			continue
		if effect is SpendMoonlightEffect:
			continue
		var line: String = effect.live_formula(formula_info)
		if not line.is_empty():
			lines.append(line)
	# The witch's star percents (Desperation, Shellbreaker) apply to every hit the card deals.
	if effects.any(func(e: CardEffect) -> bool: return e != null and e.deals_damage()):
		for note: String in info.get("damage_notes", []):
			lines.append(note)
	return "\n".join(lines)


## What a card of mana cost [param card_cost] asks by default when it uses Moonlight (a Spend clause or a Moon-phase
## link): what a clean chain has made when the card is played into it, 1 / 3 / 6 for cost 1 / 2 / 3, and 1 at cost 0 (ADR
## moonlight-locks-from-the-top-of-a-meter-of-6-and-spenders-cost-1-3-6-by-card-cost). A default, not a rule: a card
## may be priced by hand (the data test only checks that a price is at least 1 and fits the meter). A cauldron merge
## sums its two halves instead ([CardMerger]).
static func moonlight_price(card_cost: int) -> int:
	return maxi(1, card_cost * (card_cost + 1) / 2)


## The card's keywords in display order: its dynamic cost, Ethereal, Moon-phase (N), Fits anywhere, Wildcard, Sweep.
func keywords() -> PackedStringArray:
	var out: PackedStringArray = []
	if dynamic_cost:
		out.append("Previous + 1")
	if ethereal:
		out.append("Ethereal")
	if moon_phase:
		out.append("Moon-phase (%d)" % moon_phase_cost)
	if fits_anywhere:
		out.append("Fits anywhere")
	if wildcard:
		out.append("Wildcard")
	if sweep:
		out.append("Sweep")
	return out


## "Ethereal. Sweep. " (the keywords in front of an explicit rules text).
func keyword_prefix() -> String:
	var out: String = ""
	for keyword: String in keywords():
		out += keyword + ". "
	return out


## The target an INHERIT effect of this card uses: every enemy with Sweep, else [member target_rule].
func effective_target_rule() -> Targeting.Rule:
	return Targeting.Rule.OPPONENT_ALL if sweep else target_rule


## The INHERIT target the generated rules text names: every enemy with Sweep; otherwise none (the front enemy is the
## unspoken default).
func text_target_rule() -> Targeting.Rule:
	return Targeting.Rule.OPPONENT_ALL if sweep else Targeting.Rule.INHERIT


## Whether some effect of this card hits the witch's aimed enemy (an enemy-targeted effect without Sweep), so
## aiming the play at another enemy changes what it does.
func hits_aimed_enemy() -> bool:
	for effect: CardEffect in effects:
		if effect == null or not effect.uses_target():
			continue
		var rule: Targeting.Rule = effect.target
		if rule == Targeting.Rule.INHERIT:
			rule = effective_target_rule()
		if rule == Targeting.Rule.OPPONENT_FRONT or rule == Targeting.Rule.INHERIT:
			return true
	return false


## Runtime only, never saved: the spore card attached to this card during a fight (PRD dream-deck "spores"). Set
## only on a fight-local copy made by [method with_spore]; the shared .tres is never changed.
var spore: CardData
## Runtime only: the card this spored copy was made from (what goes back to the discard pile).
var spored_from: CardData
## Runtime only: for a card made by [CardMerger.merge], its two sources `[first card, second card]` (a merged card has no
## resource path, so a save stores this recipe instead). A plain `var`, not an export: `duplicate()` does not copy it.
var merged_from: Array[CardData] = []


## Whether a spore is attached to this card (the card view draws the parasite overlay).
func is_spored() -> bool:
	return spore != null


## A fight-local copy of this card carrying [param spore_card]; playing it also resolves the spore's effects.
func with_spore(spore_card: CardData) -> CardData:
	var copy: CardData = duplicate() as CardData
	copy.spore = spore_card
	copy.spored_from = without_spore()
	copy.merged_from = merged_from
	return copy


## The plain card behind a spored copy (itself when it carries no spore).
func without_spore() -> CardData:
	return spored_from if spored_from != null else self
