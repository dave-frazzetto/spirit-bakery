class_name SleepStatus
extends StatusEffect
## Asleep (PRD dream-deck): the enemy skips its turns while it sleeps; every skipped turn counts the duration down.
## A hit wakes it at once with an Awakening bonus ([member CombatSettings.wake_bonus] plus the hit's own bonus).
## Re-applying refreshes the duration (it never stacks), so replays cannot lock an enemy forever.


func describe() -> String:
	return "Skips its turns; a hit wakes it with bonus damage"
