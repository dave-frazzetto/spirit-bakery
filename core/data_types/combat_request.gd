class_name CombatRequest
extends RefCounted
## Input contract of the combat scene (SDD 7.1). Built by whoever starts a fight
## (dungeon, combat test scene) and passed through SceneRouter in the payload
## under [constant SceneRouter.KEY_COMBAT_REQUEST].

var encounter: EncounterData
## The deck to fight with. Combat never mutates these resources.
var deck: Array[CardData] = []
var health: int = 40
var max_health: int = 40
## Familiar shown next to the witch (visual only).
var familiar: StringName = &"obi"
## The familiar's fight rules (from the deck, [member DeckData.rules]); null = Obi's.
var rules: FamiliarRules = null
## Seed for shuffling; -1 means random.
var rng_seed: int = -1
## Permanent bonuses of the witch for this fight (lit familiar stars, PRD familiar-constellations). Filled by the
## dungeon run only; the prologue and the combat test leave it null (no bonuses).
var witch_passives: WitchPassives = null
