class_name PastryTimeSettings
extends Resource
## Tunables of Pastry Time's bakes at the cauldron and its results screen (SDD 14). Saved as
## `data/night_shift/pastry_time_settings.tres`. Each recipe's own numbers are [member RecipeData.bake]; the cafe's
## jinxed pastry numbers are in [BakerySettings].

@export_group("Bake")
## Bake used for a recipe that has none of its own.
@export var default_bake: CauldronBakeData
## How fast the ring drains while a gauge is out of its zone, as a share of the speed it fills.
@export_range(0.0, 4.0, 0.05) var charge_drain_factor: float = 0.5
## Seconds a gauge may stay in its jinx range before the batch is jinxed.
@export_range(0.05, 10.0, 0.05) var jinx_grace_sec: float = 1.0
## How fast the jinx clears with both gauges out of the jinx range, as a multiple of the speed it builds.
@export_range(0.0, 10.0, 0.1) var jinx_clear_factor: float = 2.0
## Stirring closer to the pot's centre than this does not count. A fraction of the stir area's radius (half the
## cauldron's width): 0.2 is the inner fifth.
@export_range(0.0, 0.9, 0.01) var stir_min_radius: float = 0.2
## Turns per second counted at most; faster scribbling counts only up to this.
@export_range(0.5, 20.0, 0.1) var stir_max_turns_per_sec: float = 4.0
## The Stir pad counts the thumb's travel, not its angle: one turn per circumference of a circle of this radius, a
## fraction of the pad's. Smaller stirs faster.
@export_range(0.1, 1.0, 0.01) var stir_touch_circle_ratio: float = 0.4

@export_group("Scene timings")
## Seconds the recipe's ingredients take to drop into the cauldron before the gauges go live.
@export_range(0.0, 3.0, 0.05) var drop_in_sec: float = 0.6
## Seconds the pastry pops out of the cauldron with its count after its bake, before the next one.
@export_range(0.0, 3.0, 0.05) var result_pop_sec: float = 1.1
## Seconds the last result stays before the results screen.
@export_range(0.0, 3.0, 0.05) var end_hold_sec: float = 0.5

@export_group("Feedback")
## How much harder the brew bubbles while the ring is filling (0..1, [member Cauldron.boil]).
@export_range(0.0, 1.0, 0.05) var filling_boil: float = 1.0
## Strength of the fire's flare on a heat press ([method Cauldron.pulse]).
@export_range(0.0, 2.0, 0.05) var press_flare: float = 0.4

@export_group("Sounds")
## Loops while the ring fills; its pitch rises with the ring from [member hum_pitch_min] to [member hum_pitch_max].
@export var hum_sound: AudioStream
@export_range(-60.0, 6.0, 0.5) var hum_db: float = -12.0
@export_range(0.1, 4.0, 0.05) var hum_pitch_min: float = 0.8
@export_range(0.1, 4.0, 0.05) var hum_pitch_max: float = 1.8
## Loops while a gauge is in its jinx range; it grows from [member hiss_quiet_db] to [member hiss_db] over the grace.
@export var hiss_sound: AudioStream
@export_range(-60.0, 6.0, 0.5) var hiss_quiet_db: float = -20.0
@export_range(-60.0, 6.0, 0.5) var hiss_db: float = -6.0
## The sour note of a jinxed batch.
@export var jinxed_sound: AudioStream
@export_range(-60.0, 6.0, 0.5) var jinxed_db: float = -4.0
## The warm chime of a baked batch.
@export var baked_sound: AudioStream
@export_range(-60.0, 6.0, 0.5) var baked_db: float = -5.0
## The fire's puff on a heat press, at a random pitch between the two.
@export var press_sound: AudioStream
@export_range(-60.0, 6.0, 0.5) var press_db: float = -12.0
@export_range(0.1, 4.0, 0.05) var press_pitch_min: float = 0.9
@export_range(0.1, 4.0, 0.05) var press_pitch_max: float = 1.15

@export_group("Music")
## The night shift song: one plain loop (backing stem).
@export var music: AudioStream
## The song's main theme stem, played together with [member music] (sample-aligned; null = backing only).
@export var music_melody: AudioStream
@export_range(-40.0, 6.0, 0.5) var music_db: float = -4.0
## Seconds the song takes to fade in when the first bake begins (before it, the title and Obi's intro have no music).
@export_range(0.0, 5.0, 0.05, "suffix:s") var music_fade_in_sec: float = 0.8

@export_group("Results screen")
## Seconds after the results screen opens during which all input is ignored (leftover presses).
@export_range(0.0, 3.0, 0.05) var results_input_grace_sec: float = 0.8
## Seconds each pastry line takes to count up.
@export_range(0.05, 3.0, 0.05) var reveal_line_sec: float = 0.6
## Scale of the pop when a line appears.
@export_range(1.0, 3.0, 0.05) var reveal_pop_scale: float = 1.3
## Confetti particles after a clean shift (no slot jinxed).
@export_range(0, 2000) var confetti_clean: int = 80
## Fireworks bursts per wave after a clean shift.
@export_range(0, 50) var fireworks_clean: int = 3
## Celebration jingle after a clean shift.
@export var jingle_clean: AudioStream


## The bake of [param recipe]: its own, else [member default_bake], else the resource's defaults.
func bake_for(recipe: RecipeData) -> CauldronBakeData:
	if recipe != null and recipe.bake != null:
		return recipe.bake
	if default_bake != null:
		return default_bake
	return CauldronBakeData.new()
