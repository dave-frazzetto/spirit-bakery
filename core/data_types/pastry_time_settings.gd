class_name PastryTimeSettings
extends Resource
## Tunables of Pastry Time's timing bars and its results screen (PRD pastry-time-timing-bar). Saved as
## `data/night_shift/pastry_time_settings.tres`. Each recipe's own bar is [member RecipeData.timing_bar]; the cafe's
## jinxed pastry numbers are in [BakerySettings].

@export_group("Bars")
## One-way sweeps of the pointer before an unpressed bar resolves as normal.
@export_range(1, 10) var max_sweeps: int = 3
## Bar used for a recipe that has none of its own.
@export var default_bar: TimingBarData
## Extra pastries on a Good press, as a fraction of the slot's pastries (rounded, at least 1).
@export_range(0.0, 2.0, 0.01) var good_bonus: float = 0.25
## Extra pastries on a Perfect press, as a fraction of the slot's pastries (rounded, at least 1).
@export_range(0.0, 2.0, 0.01) var perfect_bonus: float = 0.5

@export_group("Scene timings")
## Seconds the recipe's ingredients take to drop into the cauldron before the pointer starts.
@export_range(0.0, 3.0, 0.05) var drop_in_sec: float = 0.6
## Seconds the pastry pops out of the cauldron with its count after the press, before the next bar.
@export_range(0.0, 3.0, 0.05) var result_pop_sec: float = 1.1
## Seconds the last result stays before the results screen.
@export_range(0.0, 3.0, 0.05) var end_hold_sec: float = 0.5

@export_group("Music")
## The night shift song: one plain loop (backing stem).
@export var music: AudioStream
## The song's main theme stem, played together with [member music] (sample-aligned; null = backing only).
@export var music_melody: AudioStream
@export_range(-40.0, 6.0, 0.5) var music_db: float = -4.0

@export_group("Results screen")
## Seconds after the results screen opens during which all input is ignored (leftover presses).
@export_range(0.0, 3.0, 0.05) var results_input_grace_sec: float = 0.8
## Seconds each pastry line takes to count up.
@export_range(0.05, 3.0, 0.05) var reveal_line_sec: float = 0.6
## Scale of the pop when a line appears.
@export_range(1.0, 3.0, 0.05) var reveal_pop_scale: float = 1.3
## Colour of the bonus part of a line.
@export var bonus_color: Color = Color(1.0, 0.82, 0.25)
## Confetti particles when the best bar was Good / Perfect.
@export_range(0, 2000) var confetti_good: int = 80
@export_range(0, 2000) var confetti_perfect: int = 200
## Fireworks bursts per wave when the best bar was Good / Perfect.
@export_range(0, 50) var fireworks_good: int = 3
@export_range(0, 50) var fireworks_perfect: int = 8
## Celebration jingle when the best bar was Good / Perfect.
@export var jingle_good: AudioStream
@export var jingle_perfect: AudioStream


## The bonus fraction of a zone (0 for normal and jinxed).
func bonus_for(zone: TimingBarData.Zone) -> float:
	match zone:
		TimingBarData.Zone.PERFECT:
			return perfect_bonus
		TimingBarData.Zone.GOOD:
			return good_bonus
	return 0.0


## The bar of [param recipe]: its own, else [member default_bar], else a plain centred bar.
func bar_for(recipe: RecipeData) -> TimingBarData:
	if recipe != null and recipe.timing_bar != null:
		return recipe.timing_bar
	if default_bar != null:
		return default_bar
	return TimingBarData.new()
