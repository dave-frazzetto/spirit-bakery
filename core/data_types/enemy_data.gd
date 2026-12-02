class_name EnemyData
extends Resource
## An enemy type (SDD 7.7). Duplicate a file, tweak values, add it to an encounter.

@export var display_name: String = "Enemy"
## Sprite. When empty a labelled coloured block is drawn.
@export var sprite: Texture2D
## Placeholder colour used while there is no sprite.
@export var placeholder_color: Color = Color(0.5, 0.3, 0.6)
@export_range(1, 999) var max_health: int = 20
## Ordered action loop, cycled through turn after turn.
@export var actions: Array[EnemyActionData] = []

@export_group("Traits")
## One line shown under the enemy's name explaining its passive traits ("Sleepless. Hardens when you play").
@export_multiline var traits_text: String = ""
## Status ids this enemy never gets (for example &"sleep" for a sleepless parasite).
@export var immune_to: Array[StringName] = []
## Block this enemy gains every time a player card resolves, replays included (a reactive carapace: long chains of
## small hits feed it, one big hit beats it).
@export_range(0, 99) var block_per_card_resolved: int = 0
## Status this enemy gets when a hit wakes it up (for example Restless: cannot be put to sleep again at once).
@export var wake_status: StatusEffect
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
@export_group("")
