class_name ObiLevel
extends RefCounted
## Obi's level in a dungeon run (node-free). EXP is the bones earned this run ([member RunState.bones_gained]),
## never lowered by spending. Obi starts at level 0; level 1 costs [code]first_level_enemies * bones_per_enemy[/code]
## bones ([DungeonSettings]) and each next level costs [member DungeonSettings.level_growth] times the previous one:
## the cost of level [code]k[/code] is [code]ceil(base * growth^(k-1))[/code], at least 1, and the thresholds are
## the running sums of those costs (5, 13, 26, 47, 80, 133... with base 5 and growth 1.6). Uncapped. Every level
## gained gives one card offer (ADR obi-levels-trigger-card-offers).

## Bones needed to go from level [param level] - 1 to [param level] (level >= 1).
static func cost_of(level: int, settings: DungeonSettings) -> int:
	var base: float = float(maxi(settings.first_level_enemies, 1) * maxi(settings.bones_per_enemy, 1))
	var raw: float = base * pow(maxf(settings.level_growth, 1.0), maxi(level, 1) - 1)
	return maxi(int(ceil(raw - 0.0001)), 1)


## Total bones earned at which Obi reaches [param level] (0 for level 0).
static func threshold(level: int, settings: DungeonSettings) -> int:
	var total: int = 0
	for k: int in range(1, level + 1):
		total += cost_of(k, settings)
	return total


## Obi's level after earning [param bones_gained] bones.
static func level_for(bones_gained: int, settings: DungeonSettings) -> int:
	var level: int = 0
	var next: int = cost_of(1, settings)
	while bones_gained >= next:
		level += 1
		next += cost_of(level + 1, settings)
	return level


## How far toward the next level [param bones_gained] is, 0..1.
static func progress(bones_gained: int, settings: DungeonSettings) -> float:
	var level: int = level_for(bones_gained, settings)
	var from: int = threshold(level, settings)
	return clampf(float(bones_gained - from) / float(cost_of(level + 1, settings)), 0.0, 1.0)
