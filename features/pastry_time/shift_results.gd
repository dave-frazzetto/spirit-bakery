class_name ShiftResultsScene
extends Control
## Results of a night shift (SDD 14, "Results screen"): a banner, one row per plan slot (baked or jinxed; a jinxed
## slot's pastries wear the jinxed wisp) with its pastries, the upgrade pastries and the total, the total, notes that
## explain the blue upgrade pastries and the jinxed pastries, the compost note with the spoiled ingredients' icons, and
## Continue. The result is applied to GameState when the screen opens ([method NightShift.apply] in _ready), so the
## numbers shown are exactly what was added.
## Reveal timings come from [PastryTimeSettings]; any key or click skips to the final state. For
## results_input_grace_sec after opening all input is ignored (leftover presses), and Continue only takes focus
## after a natural finish of the reveal (never after a skip), so one SPACE tap cannot both skip and continue. A shift
## with no jinxed slot starts a small celebration with the banner (confetti, the shared combat fireworks and the jingle)
## that stays behind the content, never takes input, and fades out on Continue; a jinxed slot means none.
##
## Test API: [method is_revealing], [method skip_reveal], [method press_continue], [method get_result],
## [method get_rows], [method is_celebrating].

signal reveal_finished()

const BAKERY_SCENE := &"bakery"
const FIRST_PASTRY_STORY_SCENE := &"first_pastry_story"
const ITEM_ICON: PackedScene = preload("res://core/ui/item_icon.tscn")

@export var settings: PastryTimeSettings = preload("res://data/night_shift/pastry_time_settings.tres")
## Ingredients, to find the spoiled ones.
@export var book: RecipeBook = preload("res://data/recipe_book.tres")
## Plan used for a fake result when the scene runs alone (F6).
@export var fallback_recipe: RecipeData = preload("res://data/recipes/plain_bun.tres")
@export var row_scene: PackedScene = preload("res://features/pastry_time/scenes/yield_row.tscn")
@export_group("Text")
@export var total_format: String = "Total: %d pastries added to your shelves"
## Note when a slot was jinxed; {n} is the number of jinxed pastries.
@export var jinxed_note_format: String = "Red smoke: jinxed pastries (x{n}). Most guests will hate them, a few will love them and pay double."
## Banner text of a clean shift, and of one with a jinxed slot.
@export var banner_clean: String = "Baked!"
@export var banner_jinxed: String = "Jinxed!"
@export var upgrade_note: String = "Blue numbers: extra pastries from your bakery upgrades."
@export var compost_note: String = "Leftover ingredients went to the compost bin:"
@export var compost_none_note: String = "No ingredients were left over, nothing went to the compost bin."
@export var compost_fridge_note: String = "The fridge keeps your leftover ingredients fresh: nothing went to the compost bin."
## Palette colour of the upgrade note (matches [member YieldRow.upgrade_colour]).
@export var upgrade_note_colour: String = "Obi blue light"
@export var jinxed_note_colour: String = "Parasite red light"
@export_group("Reveal")
@export_range(0.05, 2.0) var banner_pop_sec: float = 0.4
@export_range(0.0, 1.0) var line_gap_sec: float = 0.1
@export_group("Banner")
@export var clean_colour: String = "Moonlight yellow base"
@export var clean_glow_color: Color = Color(1.0, 0.82, 0.4)
@export var jinxed_banner_colour: String = "Parasite red base"
@export_group("Celebration")
## Colours of the fireworks: no red, the jinx's colour. Moonlight yellow, link pink, witch purple light,
## Obi blue light, witch white.
@export var firework_colors: Array[Color] = [Color(1.0, 0.824, 0.247), Color(0.961, 0.443, 0.675),
	Color(0.765, 0.608, 0.941), Color(0.561, 0.827, 0.969), Color(0.91, 0.902, 0.961)]
## Seconds over which one wave of fireworks (fireworks_clean bursts) goes off; waves repeat.
@export_range(0.5, 10.0) var fireworks_wave_sec: float = 2.4
@export_range(0.0, 2.0) var fade_out_sec: float = 0.4

@onready var _celebration: Control = %Celebration
@onready var _confetti: ConfettiFx = %Confetti
@onready var _fireworks: FireworksFx = %Fireworks
@onready var _banner_box: Control = %BannerBox
@onready var _banner: Label = %Banner
@onready var _banner_glow: GlowFx = %BannerGlow
@onready var _lines: VBoxContainer = %Lines
@onready var _total: Label = %Total
@onready var _compost: Control = %Compost
@onready var _notes: Control = %Notes
@onready var _upgrade_note: Label = %UpgradeNote
@onready var _jinxed_note: Label = %JinxedNote
@onready var _compost_note: Label = %CompostNote
@onready var _continue: Button = %Continue
@onready var _jingle: AudioStreamPlayer = %Jingle

var _result: ShiftResult
var _rows: Array[YieldRow] = []
var _revealing: bool = false
var _reveal_tween: Tween
var _celebrating: bool = false
var _firework_count: int = 0
var _firework_timer: float = 0.0
var _leaving: bool = false
## Ticks (msec) when the screen opened; input is ignored for results_input_grace_sec after it.
var _opened_msec: int = 0


func _exit_tree() -> void:
	SaveScenes.unregister(&"shift_results", self)


func _ready() -> void:
	_opened_msec = Time.get_ticks_msec()
	_result = GameState.last_shift_result
	if _result == null:
		_result = _fake_result()
	# Continue goes where the Continue button does (the results are applied exactly once): the bakery, or the storyboard
	# when the player quits here after their first bake.
	SaveScenes.register(self, &"shift_results", func() -> Dictionary: return {}, _next_scene())
	NightShift.apply(_result)
	SaveGame.save_now(&"results")
	for line: YieldLine in _result.lines:
		var row: YieldRow = row_scene.instantiate() as YieldRow
		_lines.add_child(row)
		row.setup(line)
		row.modulate.a = 0.0
		_rows.append(row)
	_total.text = total_format % _result.total_pastries()
	_total.modulate.a = 0.0
	_fill_compost()
	_fill_notes()
	_compost.modulate.a = 0.0
	_notes.modulate.a = 0.0
	_continue.disabled = true
	_continue.pressed.connect(press_continue)
	_style_banner()
	_start_reveal.call_deferred()


#region Test API
func get_result() -> ShiftResult:
	return _result


func get_rows() -> Array[YieldRow]:
	return _rows


func is_revealing() -> bool:
	return _revealing


func is_celebrating() -> bool:
	return _celebrating


func is_continue_enabled() -> bool:
	return not _continue.disabled


func get_firework_count() -> int:
	return _fireworks.burst_count()


## Jumps to the final state: every number shown, Continue active. The celebration keeps going.
func skip_reveal() -> void:
	if not _revealing:
		return
	if _reveal_tween != null:
		_reveal_tween.kill()
	_start_celebration()
	_banner_box.modulate.a = 1.0
	_banner_box.scale = Vector2.ONE
	for row: YieldRow in _rows:
		row.modulate.a = 1.0
		row.scale = Vector2.ONE
		row.show_final()
	_total.modulate.a = 1.0
	_total.scale = Vector2.ONE
	_compost.modulate.a = 1.0
	_notes.modulate.a = 1.0
	_finish_reveal(false)


## Continue: fades the celebration and goes back to the bakery (ignored during the reveal).
func press_continue() -> void:
	if _revealing or _leaving:
		return
	_leaving = true
	_continue.disabled = true
	_confetti.stop()
	_firework_count = 0
	var fade: Tween = create_tween()
	fade.tween_property(_celebration, "modulate:a", 0.0, fade_out_sec)
	fade.tween_callback(func() -> void: SceneRouter.goto(_next_scene()))


## The first results screen of a save is followed by the storyboard of that first bake (once, [constant StoryFacts.FIRST_PASTRY_STORY_FLAG]);
## an abandoned shift never reaches this screen, so it does not count.
func _next_scene() -> StringName:
	return BAKERY_SCENE if GameState.get_flag(StoryFacts.FIRST_PASTRY_STORY_FLAG) else FIRST_PASTRY_STORY_SCENE
#endregion


#region Reveal
func _start_reveal() -> void:
	_revealing = true
	_banner_box.modulate.a = 0.0
	_banner_box.pivot_offset = _banner_box.size * 0.5
	var pop: Vector2 = Vector2.ONE * settings.reveal_pop_scale
	var tween: Tween = create_tween()
	_reveal_tween = tween
	# 1. Banner pops in; the celebration starts with it.
	tween.tween_callback(_start_celebration)
	tween.tween_property(_banner_box, "modulate:a", 1.0, banner_pop_sec * 0.4)
	tween.parallel().tween_property(_banner_box, "scale", pop, banner_pop_sec * 0.6).from(Vector2(0.3, 0.3)) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_banner_box, "scale", Vector2.ONE, banner_pop_sec * 0.4).set_trans(Tween.TRANS_SINE)
	# 2. Lines one at a time, counting up from base to total with a pop.
	for row: YieldRow in _rows:
		tween.tween_interval(line_gap_sec)
		tween.tween_callback(func() -> void: row.pivot_offset = row.size * 0.5)
		tween.tween_property(row, "modulate:a", 1.0, 0.15)
		tween.tween_method(func(v: float) -> void: row.show_count(roundi(v)),
			float(row.line.base), float(row.line.total()), settings.reveal_line_sec)
		tween.tween_property(row, "scale", pop, 0.08)
		tween.tween_property(row, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK)
	# 3. Total, then the notes and the compost.
	tween.tween_callback(func() -> void: _total.pivot_offset = _total.size * 0.5)
	tween.tween_property(_total, "modulate:a", 1.0, 0.15)
	tween.parallel().tween_property(_total, "scale", Vector2.ONE, 0.25).from(pop).set_trans(Tween.TRANS_BACK)
	tween.tween_property(_notes, "modulate:a", 1.0, 0.25)
	tween.parallel().tween_property(_compost, "modulate:a", 1.0, 0.25)
	# 4. Continue.
	tween.tween_callback(_finish_reveal.bind(true))


## [param natural] is true when the reveal played to the end (Continue then takes focus once the grace period is
## over); a skip leaves focus alone so the skipping tap cannot also press Continue.
func _finish_reveal(natural: bool) -> void:
	if not _revealing:
		return
	_revealing = false
	_continue.disabled = false
	reveal_finished.emit()
	if natural:
		var wait: float = _grace_left_sec()
		if wait > 0.0:
			await get_tree().create_timer(wait).timeout
		if is_inside_tree() and not _leaving:
			_continue.grab_focus()


## Seconds of the input grace period still to run (0 once it is over).
func _grace_left_sec() -> float:
	return maxf(0.0, settings.results_input_grace_sec - (Time.get_ticks_msec() - _opened_msec) / 1000.0)


func _input(event: InputEvent) -> void:
	if _grace_left_sec() > 0.0:
		# Leftover presses from the bakes: swallow everything (no skip, no Continue).
		get_viewport().set_input_as_handled()
		return
	if not _revealing:
		return
	var key: InputEventKey = event as InputEventKey
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if (key != null and key.pressed and not key.echo) or (mouse != null and mouse.pressed):
		skip_reveal()
		get_viewport().set_input_as_handled()
#endregion


#region Banner and celebration
func _style_banner() -> void:
	var clean: bool = not _result.any_jinxed()
	_banner_glow.visible = clean
	_banner.text = banner_clean if clean else banner_jinxed
	_banner.add_theme_color_override(&"font_color", PixelBatch.colour(clean_colour if clean else jinxed_banner_colour))
	_banner.add_theme_color_override(&"font_outline_color", PixelBatch.colour("Neutral dark"))
	if clean:
		_banner_glow.set_look(clean_glow_color, 0.9, 5.0)
	_banner_glow.fit_around(_banner_box.size)


func _start_celebration() -> void:
	if _celebrating or _result.any_jinxed():
		return
	_celebrating = true
	_confetti.rain(size, settings.confetti_clean)
	_firework_count = settings.fireworks_clean
	_firework_timer = 0.0
	if settings.jingle_clean != null:
		_jingle.stream = settings.jingle_clean
		_jingle.play()


func _process(delta: float) -> void:
	if not _celebrating or _firework_count <= 0:
		return
	_firework_timer -= delta
	if _firework_timer > 0.0:
		return
	var rng: RandomNumberGenerator = _fireworks.random()
	_firework_timer = fireworks_wave_sec / _firework_count * rng.randf_range(0.6, 1.3)
	var color := Color(0, 0, 0, 0)
	if not firework_colors.is_empty():
		color = firework_colors[rng.randi_range(0, firework_colors.size() - 1)]
	_fireworks.spawn(Vector2(rng.randf_range(0.08, 0.92) * size.x, rng.randf_range(0.1, 0.55) * size.y), color)
#endregion


## Leftover ingredients that went to the compost bin, as icons with counts (nothing shown when none did).
func _fill_compost() -> void:
	for id: StringName in _result.spoiled:
		var ingredient: IngredientData = _ingredient(id)
		if ingredient == null:
			continue
		var icon: ItemIcon = ITEM_ICON.instantiate() as ItemIcon
		icon.icon_size = ItemIcon.IconSize.MEDIUM
		_compost.add_child(icon)
		icon.set_item(ingredient, _result.spoiled[id])
	_compost.visible = _compost.get_child_count() > 0


## The notes under the total: the blue +N when upgrades added pastries, the jinxed pastries, and where the leftover
## ingredients went.
func _fill_notes() -> void:
	var upgrades: bool = false
	for line: YieldLine in _result.lines:
		upgrades = upgrades or line.upgrade_bonus > 0
	_upgrade_note.text = upgrade_note
	_upgrade_note.visible = upgrades
	_tint(_upgrade_note, upgrade_note_colour)
	var jinxed: int = _result.jinxed_pastries()
	_jinxed_note.text = jinxed_note_format.format({"n": jinxed})
	_jinxed_note.visible = jinxed > 0
	_tint(_jinxed_note, jinxed_note_colour)
	if not _result.spoiled.is_empty():
		_compost_note.text = compost_note
	elif BakeryModifiers.current().ingredients_never_spoil:
		_compost_note.text = compost_fridge_note
	else:
		_compost_note.text = compost_none_note


func _tint(label: Label, colour: String) -> void:
	label.add_theme_color_override(&"font_color", PixelBatch.colour(colour))


func _ingredient(id: StringName) -> IngredientData:
	for ingredient: IngredientData in book.ingredients:
		if ingredient.id == id:
			return ingredient
	return null


func _fake_result() -> ShiftResult:
	return ShiftResult.new(ShiftPlan.of(fallback_recipe, 3))
