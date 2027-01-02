class_name EnemyData
extends Resource
## An enemy type (SDD 7.7). Duplicate a file, tweak values, add it to an encounter.

@export var display_name: String = "Enemy"
## Sprite (a still: the 2D views, and the dungeon when there are no [member sprite_frames]). When both are empty a
## labelled coloured block is drawn.
@export var sprite: Texture2D
## Animated pixel art in the dungeon: animations idle (looping), attack, hit, death. Exported from the hand-drawn
## Pixelorama project by tools/art/character_frames/build.sh into data/enemies/sprites/.
@export var sprite_frames: SpriteFrames
## How big the enemy is drawn in the dungeon: 1 = the standard 0.8 m wide (the art's width), 1.5 = half again as big.
## Only the drawing grows, from its feet; where it stands and what it bumps into stay the same. Hand-drawn pixel art
## is 32 px per metre: its width in pixels / 32 / 0.8 (40 px = 1.5625).
@export_range(0.25, 4.0, 0.0025) var sprite_scale: float = 1.0
## Placeholder colour used while there is no sprite.
@export var placeholder_color: Color = Color(0.5, 0.3, 0.6)
@export_range(1, 9999, 1, "or_greater") var max_health: int = 20
## Ordered action loop, cycled through turn after turn.
@export var actions: Array[EnemyActionData] = []

@export_group("Traits")
## Designer note on its passive traits, not shown in combat ("Sleepless. Hardens when you play").
@export_multiline var traits_text: String = ""
## Status ids this enemy never gets (for example &"sleep" for a sleepless parasite or a Restless boss).
@export var immune_to: Array[StringName] = []
## Block this enemy gains every time a player card resolves, replays included (a reactive carapace: long chains of
## small hits feed it, one big hit beats it).
@export_range(0, 999, 1, "or_greater") var block_per_card_resolved: int = 0
## Shield charges at the start of the fight: each hit on this enemy spends one charge and deals 0, whatever its size;
## a Sweep is one hit per enemy; charges persist across turns; Eclipse's halving and Poison ignore them.
@export_range(0, 99) var shield_charges: int = 0
## Resolved once right after this enemy dies, whatever killed it (a hit, a Sweep, Eclipse's halving), with the dead
## enemy as source: OPPONENT_FRONT (and INHERIT) hits the witch, ALLY_* rules reach the surviving enemies,
## a SpawnEnemiesEffect spawns in its place (SDD 6 FR-32, the Dies with a bang archetype). Never spawn this enemy's
## own type (a cyclic resource).
@export var on_death_effects: Array[CardEffect] = []
@export_group("")

@export_group("Drop")
## The ingredient this monster drops when its fight is won. Empty = it drops nothing. Monsters that appear in the middle
## of a fight never drop anything. The monster is as rare as its ingredient.
@export var drop_ingredient: IngredientData
## How many of it.
@export_range(1, 99) var drop_amount: int = 1
@export_group("")

@export_group("Where it lives")
## Biome id (forest, caves, sunlit: the ids in data/dungeon/biomes) -> how often it is met there, next to the other
## monsters of that biome (1 = normal, 0.3 = seldom). Empty = it is never picked for a room by itself. Not read yet: the
## rooms still take their fights from the encounter ramp.
@export var biomes: Dictionary[StringName, float] = {}
@export_group("")

@export_group("Phase two")
## Phase two starts the first time health drops to this share of max health or lower (0 = no phase two).
@export_range(0.0, 1.0, 0.05) var phase_two_at: float = 0.0
## Shown when phase two starts.
@export var phase_two_name: String = ""
## Action loop used from phase two on (it starts from its first action).
@export var phase_two_actions: Array[EnemyActionData] = []
## Status ids this enemy never gets from phase two on.
@export var phase_two_immune_to: Array[StringName] = []
## Phase two removes every status on the enemy.
@export var phase_two_cleanses: bool = true
## Phase two takes away the bonuses this enemy built up: its Swell and its Shield charges. Statuses (Poison, Frail...) are
## [member phase_two_cleanses]'s.
@export var phase_two_clears_bonuses: bool = false
## Phase two never starts in the middle of the player's turn: at the threshold the enemy is stunned (its intent is gone)
## and its next turn is only the change. Off: it changes at the moment of the hit.
@export var phase_two_waits: bool = false
## Appears in the FRONT place when phase two starts and takes the aim: this enemy's partner. When the partner dies the
## fight goes on without the actions marked [member EnemyActionData.only_with_partner]; when this enemy dies the partner
## dies with it. Never this enemy's own type.
@export var phase_two_partner: EnemyData
## The change swallows the witch's familiar: its resource (Moonlight, Fear...) is still gained but no card can spend it until
## the partner dies. Does nothing without a [member phase_two_partner].
@export var phase_two_swallows_familiar: bool = false
@export_group("")


## The on-death effects as one line ("On death: ..." badge text), each effect's rules text joined with ". ";
## empty when the enemy has none.
func on_death_text() -> String:
	var parts: PackedStringArray = []
	for effect: CardEffect in on_death_effects:
		if effect == null:
			continue
		var text: String = effect.rules_text_for(Targeting.Rule.OPPONENT_FRONT)
		if not text.is_empty():
			parts.append(text)
	return ". ".join(parts)
