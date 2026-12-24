class_name NightShiftKit
extends RefCounted
## In-memory fixtures for the night shift rules tests (never reads data/).


## A recipe: [param needs] maps ingredient id to amount.
## [param needs] is what ONE pastry takes.
static func recipe(id: StringName, needs: Dictionary, price: int = 2) -> RecipeData:
	var r := RecipeData.new()
	r.id = id
	r.walk_in_price = price
	for ingredient_id: StringName in needs:
		var ingredient := IngredientData.new()
		ingredient.id = ingredient_id
		var amount := IngredientAmount.new()
		amount.ingredient = ingredient
		amount.amount = needs[ingredient_id]
		r.ingredients.append(amount)
	return r


## A plan from (recipe, count) pairs: [[bun, 3], [cake, 1]].
static func plan(pairs: Array) -> ShiftPlan:
	var slots: Array[PlanSlot] = []
	for pair: Array in pairs:
		slots.append(PlanSlot.new(pair[0] as RecipeData, int(pair[1])))
	return ShiftPlan.new(slots)


## Balance with the SDD default grading numbers and explicit meter steps.
static func balance(fill: float = 0.1, drop: float = 0.05) -> RhythmBalance:
	var b := RhythmBalance.new()
	b.good_threshold = 0.5
	b.perfect_threshold = 0.7
	b.good_bonus = 0.15
	b.perfect_bonus = 0.30
	b.hit_window_ms = 100.0
	b.meter_fill_per_hit = fill
	b.meter_drop_per_miss = drop
	b.min_calibration_presses = 4
	return b


## 120 BPM (0.5 s per beat), 4/4, 2 calibration bars (8 beats), audio loops of 1 bar; the chart is played once
## over [param scored_bars] bars.
static func song(note_beats: Array[float], scored_bars: int = 2, loop_bars: int = 1) -> SongData:
	var s := SongData.new()
	s.bpm = 120.0
	s.beats_per_bar = 4
	s.first_beat_offset_sec = 0.0
	s.loop_bars = loop_bars
	s.scored_bars = scored_bars
	s.calibration_bars = 2
	s.chart = ChartData.new()
	s.chart.note_beats = PackedFloat32Array(note_beats)
	return s
