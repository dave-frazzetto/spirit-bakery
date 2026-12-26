extends Node
## Screenshot probe for a new recipe appearing between others in the spell book (tools/web_shots, runs invisibly in a web
## build): the rows sliding apart, a full page handing its bottom row to the next one, an appearance on page 2, and Obi's
## recipe tour over the list. The recipes known before are picked by price rank, so any prices work.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/bakery/recipe_appearance_probe.gd <png prefix> 1920x1080 [?touch=1]

var host: Node
var bakery: Node
var panel: PlanningPanel


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _until(done: Callable) -> void:
	for i: int in 900:
		if done.call():
			return
		await get_tree().process_frame
	push_error("probe: timed out")


## Everything is known but the recipe of price rank [param fresh]; of the others only the ranks in [param known] show.
func _know(known: Array[int], fresh: int) -> RecipeRow:
	panel.close()
	GameState.recipes_seen.clear()
	GameState.ingredients.clear()
	for i: int in known:
		GameState.recipes_seen[panel.rows[i].recipe.id] = true
	for part: IngredientAmount in panel.rows[fresh].recipe.ingredients:
		GameState.ingredients[part.ingredient.id] = part.amount
	# What else that pantry covers is known too, or it would appear as well.
	for i: int in panel.rows.size():
		if i != fresh and RecipeDiscovery.is_known(panel.rows[i].recipe):
			GameState.recipes_seen[panel.rows[i].recipe.id] = true
	return panel.rows[fresh]


## Opens the book and shoots the page before, mid-slide, mid-unfurl and after.
func _shoot(shot_name: String, row: RecipeRow, fades: bool) -> void:
	var slide: RowSlide = panel.get_node("%RowSlide") as RowSlide
	var reveal: TabReveal = panel.get_node("%TabReveal") as TabReveal
	# Slow enough to catch: a screenshot takes several frames in a web build.
	slide.fade_time = 1.6
	slide.slide_time = 1.6
	bakery.call(&"open_table")
	if fades:
		await _until(func() -> bool: return panel.rows.any(func(r: RecipeRow) -> bool: return r.presence > 0.0 and r.presence < 0.6))
		await host.shot(shot_name + "_1_fade")
	await _until(func() -> bool: return panel.rows.any(func(r: RecipeRow) -> bool:
		return r.offset_transform_enabled and r.offset_transform_position.y > -70.0))
	await host.shot(shot_name + "_2_slide")
	await _until(func() -> bool: return reveal.is_revealing() and row.scale.x > 0.6)
	await host.shot(shot_name + "_3_unfurl")
	await _until(func() -> bool: return not panel.is_revealing_recipes())
	await _seconds(0.5)
	await host.shot(shot_name + "_4_after")


func run() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	GameState.set_flag(BookTabs.TOUR_FLAG)
	GameState.book_last_reveal_day = GameState.day
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	SceneRouter.goto(&"bakery")
	await _until(func() -> bool:
		bakery = SceneRouter.current_scene_node
		return bakery != null and bakery.has_method(&"open_table") and bakery.is_node_ready())
	await _seconds(1.0)
	panel = bakery.get_node("%PlanningPanel") as PlanningPanel
	RecipeDiscovery.discover_all_quietly(panel.book.recipes)
	await _shoot("a_middle", _know([0, 2], 1), false)
	await _shoot("b_full_page", _know([0, 1, 3, 4], 2), true)
	panel.turn_page(1)
	await _seconds(0.6)
	await host.shot("b_full_page_5_next_page")
	await _shoot("c_page_two", _know([0, 1, 2, 3, 5], 4), false)
	# Obi's tour, on the first opening with a recipe that can be planned: after the appearance, over the whole list.
	GameState.story_flags.erase(BookTabs.TOUR_FLAG)
	GameState.book_last_reveal_day = 0
	_know([0, 2], 1)
	bakery.call(&"open_table")
	await _until(func() -> bool: return panel.is_revealing_recipes())
	await _until(func() -> bool: return not panel.is_revealing_recipes())
	await _seconds(1.5)
	await host.shot("d_tour")
