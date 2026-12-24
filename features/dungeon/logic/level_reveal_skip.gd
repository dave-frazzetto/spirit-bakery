class_name LevelRevealSkip
extends RefCounted
## Whether taps skip the crystal ball ritual (PRD `level-up-crystal-ball-reveal` FR-5), node-free: never on the first
## ritual of a save, after a few taps on every later one.

# Onboarding: level_reveal_first (data/onboarding/catalogue.tres)
## Story flag: the player has seen a whole reveal.
const SEEN_FLAG := &"level_reveal_seen"

var _seen: bool
var _taps_left: int


func _init(seen: bool, taps: int) -> void:
	_seen = seen
	_taps_left = maxi(taps, 1)


## One tap or click during the ritual. True exactly once: on the tap that skips it.
func tap() -> bool:
	if not _seen or _taps_left <= 0:
		return false
	_taps_left -= 1
	return _taps_left == 0
