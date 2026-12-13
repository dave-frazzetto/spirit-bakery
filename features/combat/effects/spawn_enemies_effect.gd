class_name SpawnEnemiesEffect
extends CardEffect
## Spawns [member count] fresh copies of [member enemy] (SDD 6 dreams card pool FR-32: splits, the Dies with a bang
## archetype). As an on-death effect they take the dead enemy's place; from a living enemy they stand right behind it.
## Never more than [member CombatSettings.max_living_enemies] alive: the spawns that do not fit fail. Spawned enemies
## give no bones. Only enemies spawn: a witch source fails. Never spawn the owner's own type (a cyclic resource).

## The enemy type spawned.
@export var enemy: EnemyData
## Copies spawned per application.
@export_range(1, 4) var count: int = 1


func apply(ctx: Object) -> void:
	EffectText.cast(ctx).spawn_enemies(enemy, count)


func describe() -> String:
	return "Spawn %d %s" % [count, enemy.display_name if enemy != null else "?"]
