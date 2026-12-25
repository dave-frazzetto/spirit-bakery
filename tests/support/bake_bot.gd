class_name BakeBot
extends RefCounted
## A simulated player at the cauldron (SDD 14 "Economy"): plays the real [CauldronBake] at a fixed tick, so the jinx
## rates of the economy sim come out of each recipe's own numbers. Deterministic for a seed; node-free.
##
## What the player is like ([Skill]):
## - She sees the gauges as they were [member Skill.reaction] seconds ago. She knows what she has pressed and stirred
##   since, and allows for [constant ANTICIPATION] of the sinking in between.
## - She holds each gauge around an aim point inside its zone ([member Skill.aim]) that wanders: off by
##   [member Skill.aim_spread] gauge units (not a share of the zone, so the same hand finds a wide zone easier than a
##   narrow one), drawn again every [constant AIM_DRIFT_SEC], so a bad guess is corrected.
## - Heat: she presses when the gauge would be half a press under her aim, at most
##   [member Skill.max_presses_per_sec]. Each press lands early or late by [member Skill.press_jitter] seconds (Gaussian).
## - Stir: she circles at the speed that holds the gauge, faster or slower to close the gap, off by
##   [member Skill.stir_error] (a share of the speed, redrawn every [constant STIR_WOBBLE_SEC]), never faster than
##   [member Skill.max_turns_per_sec].
##
## The two speed limits default to what SDD 14 calls humanly possible ([constant
## CauldronBakeData.MAX_HOLD_PRESSES_PER_SEC], [constant CauldronBakeData.MAX_HOLD_TURNS_PER_SEC]) and bind the climb
## from zero too. A real hand can go faster for a moment, so her climbs are on the slow side.
##
## She reads only what the screen shows: both levels, both zones and how the bake ended; she has learned the recipe's
## kicks and sinking. Never the jinx meter, which is hidden.
##
## The game has no clock. [constant CAP_SECONDS] is only a guard against an endless simulation: a bake still running
## then is cut off, counts as baked (nothing jinxed it, and the game would simply go on waiting) and is flagged
## "capped". The report prints the count; more than a stray one means the recipe or the bot is broken.

const TICK: float = 1.0 / 60.0
const CAP_SECONDS: float = 120.0
## How fast she closes a stir gap: share of the gap per second.
const STIR_GAIN: float = 2.0
const STIR_WOBBLE_SEC: float = 0.4
## Share of the sinking during her reaction delay that she allows for.
const ANTICIPATION: float = 0.9
const AIM_DRIFT_SEC: float = 3.0


class Skill:
	extends RefCounted
	## Seconds between a gauge moving and her acting on it.
	var reaction: float = 0.3
	## Standard deviation of a press's timing, seconds.
	var press_jitter: float = 0.1
	## Standard deviation of the stirring speed, as a share of the speed.
	var stir_error: float = 0.2
	## Where in each zone she holds the gauge: 0 the zone's start, 1 its end.
	var aim: float = 0.5
	## Standard deviation of that aim point's wander, in gauge units (0..100).
	var aim_spread: float = 4.0
	## The fastest she taps, presses per second.
	var max_presses_per_sec: float = CauldronBakeData.MAX_HOLD_PRESSES_PER_SEC
	## The fastest she circles, turns per second (the game's own cap still applies).
	var max_turns_per_sec: float = CauldronBakeData.MAX_HOLD_TURNS_PER_SEC


## One bake of [param bake] by [param skill]. Returns {jinxed: bool, seconds: float, capped: bool,
## presses: int, turns: float} (the last two over the whole bake).
static func play(bake: CauldronBakeData, settings: PastryTimeSettings, skill: Skill, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pot := CauldronBake.new(bake, settings)
	var heat_aim: float = 0.0
	var stir_aim: float = 0.0
	var drift_every: int = roundi(AIM_DRIFT_SEC / TICK)
	var delay: int = roundi(skill.reaction / TICK)
	var turn_cap: float = minf(skill.max_turns_per_sec, settings.stir_max_turns_per_sec)
	var stir_hold: float = bake.stir_fall_per_sec / maxf(bake.stir_per_turn, 0.001)
	# Ring buffers over the last `delay` ticks: what she saw, and what she put in since.
	var size: int = delay + 1
	var seen_heat := PackedFloat32Array()
	var seen_stir := PackedFloat32Array()
	var put_heat := PackedFloat32Array()
	var put_stir := PackedFloat32Array()
	seen_heat.resize(size)
	seen_stir.resize(size)
	put_heat.resize(size)
	put_stir.resize(size)
	var unseen_heat: float = 0.0
	var unseen_stir: float = 0.0
	var press_wait: float = 0.0
	var press_error: float = rng.randfn(0.0, skill.press_jitter)
	var wobble: float = 0.0
	var wobble_left: float = 0.0
	var press_gap: float = 1.0 / maxf(skill.max_presses_per_sec, 0.1)
	var all_presses: int = 0
	var all_turns: float = 0.0
	var ticks: int = roundi(CAP_SECONDS / TICK)
	for tick: int in ticks:
		var at: int = tick % size
		if tick % drift_every == 0:
			heat_aim = _aim_in(pot.heat_range(), skill, rng)
			stir_aim = _aim_in(pot.stir_range(), skill, rng)
		# The gauges are at zero when she starts, so the empty buffer is what she saw before the first tick.
		seen_heat[at] = pot.heat
		seen_stir[at] = pot.stir
		var old: int = (at + 1) % size
		var presses: int = 0
		var turns: float = 0.0
		if tick >= delay:
			var heat_now: float = seen_heat[old] + unseen_heat - bake.heat_fall_per_sec * delay * TICK * ANTICIPATION
			var stir_now: float = seen_stir[old] + unseen_stir - bake.stir_fall_per_sec * delay * TICK * ANTICIPATION
			press_wait -= TICK
			var trigger: float = heat_aim - bake.heat_per_press * 0.5 + bake.heat_fall_per_sec * press_error
			if press_wait <= 0.0 and heat_now < trigger:
				presses = 1
				press_wait = press_gap
				press_error = rng.randfn(0.0, skill.press_jitter)
			wobble_left -= TICK
			if wobble_left <= 0.0:
				wobble = rng.randfn(0.0, skill.stir_error)
				wobble_left = STIR_WOBBLE_SEC
			var speed: float = stir_hold + STIR_GAIN * (stir_aim - stir_now) / maxf(bake.stir_per_turn, 0.001)
			turns = clampf(clampf(speed, 0.0, turn_cap) * (1.0 + wobble), 0.0, turn_cap) * TICK
		# What went in `delay` ticks ago is visible to her now.
		put_heat[at] = presses * bake.heat_per_press
		put_stir[at] = turns * bake.stir_per_turn
		unseen_heat += put_heat[at] - put_heat[old]
		unseen_stir += put_stir[at] - put_stir[old]
		all_presses += presses
		all_turns += turns
		var status: CauldronBake.Status = pot.step(TICK, presses, turns)
		if status != CauldronBake.Status.RUNNING:
			return {"jinxed": status == CauldronBake.Status.JINXED, "seconds": (tick + 1) * TICK, "capped": false,
					"presses": all_presses, "turns": all_turns}
	return {"jinxed": false, "seconds": CAP_SECONDS, "capped": true, "presses": all_presses, "turns": all_turns}


static func _aim_in(zone: Vector2, skill: Skill, rng: RandomNumberGenerator) -> float:
	return lerpf(zone.x, zone.y, skill.aim) + rng.randfn(0.0, skill.aim_spread)
