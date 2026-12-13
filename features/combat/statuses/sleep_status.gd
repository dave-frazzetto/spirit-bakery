class_name SleepStatus
extends StatusEffect
## Asleep (PRD dream-deck): the enemy skips its next turn, then the Sleep expires with its other statuses at the end of
## that turn. A hit wakes it at once; a hit with Rude Awakening deals its bonus damage then.
## Re-applying only adds stacks (no extra turns), so replays cannot lock an enemy forever. The badge shows no number.


func describe() -> String:
	return "Skips its next turn; a hit wakes it with bonus damage"
