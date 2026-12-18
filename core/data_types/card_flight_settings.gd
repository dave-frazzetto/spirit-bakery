class_name CardFlightSettings
extends Resource
## How a played witch card flies (SDD 9, card flights): a small copy of the card lifts off its place in the sequence
## column and streaks to the enemy it hits, flies to the witch, or loops above the party. The card just played (first
## fire) flies bigger and longer than a replay; set each `first_*` equal to its `replay_*` to flatten that.
## Edit `data/combat/card_flight_settings.tres`. Read by the node-free [CardFlightPlan] and by the combat scene's
## flight layer. Tiers follow the sequence VFX: 0 none, 1 glow, 2 fire, 3 fireworks.

const DEFAULT_PATH := "res://data/combat/card_flight_settings.tres"
## Web (Compatibility renderer) budget: no burst has more particles than this.
const MAX_BURST_PARTICLES := 30

@export_group("Timing")
## Seconds a card's first resolution flies at speed 1 (divided by the playback speed).
@export_range(0.02, 2.0, 0.01) var first_seconds: float = 0.25
## Seconds a replay flies at speed 1.
@export_range(0.02, 2.0, 0.01) var replay_seconds: float = 0.12
## A Utility flight loops above the party, so it lasts this many times longer.
@export_range(1.0, 3.0, 0.05) var utility_time_scale: float = 1.25
## No flight is shorter than this, whatever the playback speed.
@export_range(0.01, 0.5, 0.01) var min_seconds: float = 0.04

@export_group("Path")
## How high the curve arcs above a straight line, as a fraction of the path length.
@export_range(0.0, 1.0, 0.01) var arc_height: float = 0.2
## Radius of the Utility loop, in card heights.
@export_range(0.0, 2.0, 0.01) var loop_radius: float = 0.3
## How far above the party the Utility loop sits, in card heights.
@export_range(0.0, 3.0, 0.01) var loop_lift: float = 0.45

@export_group("Size")
## Start size of the flying card as a multiple of the card's size, first fire and replay.
@export_range(0.05, 1.0, 0.01) var first_start_scale: float = 0.40
@export_range(0.05, 1.0, 0.01) var replay_start_scale: float = 0.25
## Size at the end of the flight, same unit (it shrinks as it travels).
@export_range(0.0, 1.0, 0.01) var end_scale: float = 0.06

@export_group("Trail")
@export_range(0, 40) var first_trail_points: int = 16
@export_range(0, 40) var replay_trail_points: int = 8
## Trail width at the card, as a fraction of the card's start width.
@export_range(0.0, 2.0, 0.01) var trail_width: float = 0.3

@export_group("Burst")
## Particles of the landing burst, first fire and replay (capped at [constant MAX_BURST_PARTICLES]).
@export_range(0, 30) var first_burst_particles: int = 28
@export_range(0, 30) var replay_burst_particles: int = 12
## Burst particle size multiplier, first fire and replay.
@export_range(0.1, 4.0, 0.05) var first_burst_size: float = 1.0
@export_range(0.1, 4.0, 0.05) var replay_burst_size: float = 0.6
@export_range(0.05, 2.0, 0.01) var burst_lifetime: float = 0.4
## Burst particle speed, pixels per second.
@export_range(10.0, 800.0, 1.0) var burst_speed: float = 160.0

@export_group("Colours")
## Fallback colour per kind when the card has none of its own.
@export var attack_color: Color = Color(1.0, 0.86, 0.45)
@export var defense_color: Color = Color(0.5, 0.8, 1.0)
@export var utility_color: Color = Color(0.8, 0.62, 1.0)

@export_group("Tiers")
## Start size multiplier per tier (none, glow, fire, fireworks).
@export var tier_scales: Array[float] = [1.0, 1.15, 1.3, 1.5]
## Trail length, burst particle count and burst size multiplier per tier.
@export var tier_burst_scales: Array[float] = [1.0, 1.2, 1.5, 1.8]
## Tint mixed into the trail and burst per tier.
@export var tier_tints: Array[Color] = [
	Color(0.85, 0.9, 1.0), Color(1.0, 0.82, 0.4), Color(1.0, 0.5, 0.15), Color(1.0, 0.4, 0.85)]
## How strongly the tier tint mixes into the colours (0 none, 1 all tint).
@export_range(0.0, 1.0, 0.01) var tier_tint_amount: float = 0.3


static func load_default() -> CardFlightSettings:
	var loaded: CardFlightSettings = load(DEFAULT_PATH) as CardFlightSettings
	return loaded if loaded != null else CardFlightSettings.new()


## Seconds of one flight at speed 1 ([param kind] is a [enum CardData.Kind]).
func seconds(kind: int, replay: bool) -> float:
	var base: float = replay_seconds if replay else first_seconds
	return base * utility_time_scale if kind == CardData.Kind.UTILITY else base


func start_scale(replay: bool, tier: int) -> float:
	return (replay_start_scale if replay else first_start_scale) * _at(tier_scales, tier)


func trail_points(replay: bool, tier: int) -> int:
	return roundi((replay_trail_points if replay else first_trail_points) * _at(tier_burst_scales, tier))


func burst_particles(replay: bool, tier: int) -> int:
	var n: int = roundi((replay_burst_particles if replay else first_burst_particles) * _at(tier_burst_scales, tier))
	return clampi(n, 0, MAX_BURST_PARTICLES)


func burst_size(replay: bool, tier: int) -> float:
	return (replay_burst_size if replay else first_burst_size) * _at(tier_burst_scales, tier)


func kind_color(kind: int) -> Color:
	if kind == CardData.Kind.DEFENSE:
		return defense_color
	if kind == CardData.Kind.UTILITY:
		return utility_color
	return attack_color


func tier_tint(tier: int) -> Color:
	return tier_tints[clampi(tier, 0, tier_tints.size() - 1)] if not tier_tints.is_empty() else Color.WHITE


func _at(list: Array[float], tier: int) -> float:
	return list[clampi(tier, 0, list.size() - 1)] if not list.is_empty() else 1.0
