class_name Targeting
extends RefCounted
## Target rules shared by player cards and enemy actions.
##
## Rules are relative to the SOURCE of the effect: for a player card the
## "opponents" are the enemies and the "allies" are the witch; for an enemy the
## "opponent" is the witch and the "allies" are the other enemies. Effects in the
## sequence target a POSITION, never a specific enemy instance, so a rule is
## re-evaluated every time the effect resolves (see SDD 7.5).

enum Rule {
	INHERIT, ## Use the target rule of the owning card / enemy action.
	SELF, ## The source itself (witch for player cards, the acting enemy for enemy cards).
	OPPONENT_FRONT, ## Front-most living opponent. For enemies this is the witch.
	OPPONENT_SECOND, ## Opponent right behind the front one (falls back to the front one).
	OPPONENT_BACK, ## Last living opponent in line (never fizzles while one is alive).
	OPPONENT_ALL, ## Every living opponent.
	ALLY_MOST_DAMAGED, ## Living ally (including self) missing the most health.
	ALLY_ALL, ## Every living ally including self.
	OPPONENT_BEHIND_FRONT, ## Every living opponent except the front one (nobody when only one is left).
	ALLY_FRONT, ## Front-most living ally other than the source (the source itself when it is alone).
}
