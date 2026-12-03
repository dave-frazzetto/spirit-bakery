class_name CardData
extends Resource
## A player card (SDD 7.7). Pure data, edited in the inspector as a .tres file.

enum Rarity { COMMON, UNCOMMON, RARE }
## The card's colour family, used by the "same colour" sequence combination. Colours and names are in
## [CardKindPalette] (data/card_kind_palette.tres).
enum Kind { ATTACK, DEFENSE, UTILITY }
## The dream school (build) a card belongs to (PRD dream-deck). NONE = basic card. Rewards lean toward the
## schools already in the deck.
enum School { NONE, LULLABY, SLEEPWALK, LUCID }

## Card name shown on the card.
@export var display_name: String = "New Card"
## Flavor text. If [member rules_text] is empty the card view builds rules text
## from the effects' descriptions.
@export_multiline var description: String = ""
## Optional explicit rules text shown on the card (overrides generated text).
@export_multiline var rules_text: String = ""
## Card art. Empty for now: the card view draws a placeholder.
@export var art: Texture2D
## Placeholder colour used while there is no art.
@export var placeholder_color: Color = Color(0.85, 0.75, 0.6)
## Colour family: Attack (orange), Defense (blue) or Utility (purple). Cards of one kind can chain as a
## "same colour" sequence.
@export var kind: Kind = Kind.ATTACK
## Dream school (build): Lullaby (sleep and wake-up hits), Sleepwalk (charm), Lucid (bending the sequence).
@export var school: School = School.NONE
## Wildcard: links to any card in the sequence, before and after it (it restarts the cost ladder).
@export var wildcard: bool = false
## Sweep: the card hits every enemy. Cards target the front enemy otherwise (owner decision, PRD dream-deck: no
## other enemy targets on cards). Strong effects such as Sleep or Charm only get Sweep on very expensive cards.
@export var sweep: bool = false
## Used by the reward generator.
@export var rarity: Rarity = Rarity.COMMON
## Mana needed to play the card. Every card sacrificed gives the same flat mana
## ([member CombatSettings.sacrifice_mana]), so cards have no sacrifice value of their own.
@export_range(0, 9) var cost: int = 0
## Default target for effects whose own target is INHERIT. Player cards use OPPONENT_FRONT (enemies) or SELF (block,
## draw); set [member sweep] to hit every enemy instead.
@export var target_rule: Targeting.Rule = Targeting.Rule.OPPONENT_FRONT
## Effects applied in order every time the card resolves (play and every replay).
@export var effects: Array[CardEffect] = []


## Rules text shown on the card: explicit text, otherwise the effects' descriptions.
func get_rules_text() -> String:
	if not rules_text.is_empty():
		return keyword_prefix() + rules_text
	var parts: PackedStringArray = []
	if wildcard:
		parts.append("Wildcard")
	if sweep:
		parts.append("Sweep")
	for effect: CardEffect in effects:
		if effect == null:
			continue
		var text: String = effect.rules_text()
		if not text.is_empty():
			parts.append(text)
	return ". ".join(parts)


## "Wildcard. Sweep. " (the keywords in front of an explicit rules text).
func keyword_prefix() -> String:
	var out: String = ""
	if wildcard:
		out += "Wildcard. "
	if sweep:
		out += "Sweep. "
	return out


## The target an INHERIT effect of this card uses: every enemy with Sweep, else [member target_rule].
func effective_target_rule() -> Targeting.Rule:
	return Targeting.Rule.OPPONENT_ALL if sweep else target_rule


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


## Whether a spore is attached to this card (the card view draws the parasite overlay).
func is_spored() -> bool:
	return spore != null


## A fight-local copy of this card carrying [param spore_card]; playing it also resolves the spore's effects.
func with_spore(spore_card: CardData) -> CardData:
	var copy: CardData = duplicate() as CardData
	copy.spore = spore_card
	copy.spored_from = without_spore()
	return copy


## The plain card behind a spored copy (itself when it carries no spore).
func without_spore() -> CardData:
	return spored_from if spored_from != null else self
