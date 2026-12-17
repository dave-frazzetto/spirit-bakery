class_name CharmStatus
extends StatusEffect
## Charmed: on its next turn the enemy's attacks hit the other enemies. Its support (heal, block, buffs) stays on itself and
## cards it would add to the witch's deck scatter. With no other enemy left when its turn comes, the Charm breaks and it
## attacks the witch (ADR charm-breaks-on-the-turn-of-a-lone-enemy). The witch's cards still target it like any enemy.


func describe() -> String:
	return "Fights for you: its attacks hit the other enemies"
