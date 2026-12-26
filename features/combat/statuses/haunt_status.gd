class_name HauntStatus
extends StatusEffect
## Haunt (Oni): at the start of its owner's turn, before it acts, the owner loses health equal to the whole stack, then
## the stack halves, rounded down ([method CombatEngine._tick_haunt]). Not a hit: block, Shield charges and Frail do not
## matter. It never expires with a turn ([member StatusEffect.persists]).


## All the health [param count] stacks still take if nothing removes them (12 -> 12 + 6 + 3 + 1 = 22).
static func total_damage(count: int) -> int:
	var total: int = 0
	while count > 0:
		total += count
		count >>= 1
	return total


## The Haunt damage still to come on [param who], never more than its health.
static func pending_on(who: Combatant) -> int:
	var haunt: StatusEffect = who.find_status_of(HauntStatus)
	return mini(total_damage(haunt.stacks), who.health) if haunt != null else 0


func is_debuff() -> bool:
	return true


func describe() -> String:
	return "At the start of its turn, loses %d health, ignoring block and Shield. Then Haunt halves (rounded down). Lasts until it reaches 0" % stacks
