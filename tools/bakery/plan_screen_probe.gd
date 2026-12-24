extends Node
## Screenshot probe for the spell book's plan screen (tools/web_shots, runs invisibly in a web build): a fresh game at
## the bakery with every ingredient discovered and a pantry, opens the book on the recipes, plans a few pastries and
## hovers a recipe.
##   tools/web_shots/build.sh . <out>
##   node tools/web_shots/run.mjs <out> tools/bakery/plan_screen_probe.gd <png prefix> 1920x1080

var host: Node


func _seconds(s: float) -> void:
	await get_tree().create_timer(s).timeout


func run() -> void:
	GameState.start_new_game()
	GameState.set_flag(&"intro_seen")
	GameState.set_flag(BookTabs.TOUR_FLAG)
	for beat: StoryBeat in StoryBeatLibrary.load_beats():
		if beat != null and beat.once == StoryBeat.OnceScope.SAVE and beat.once_per == &"":
			GameState.set_flag(beat.get_once_flag())
	var book: RecipeBook = DayCycle.book()
	RecipeDiscovery.discover_all_quietly(book.recipes)
	var pantry: Dictionary[StringName, int] = {}
	for ingredient: IngredientData in book.ingredients:
		pantry[ingredient.id] = 6
	pantry[&"substance"] = 9
	pantry[&"spirit_essence"] = 1
	GameState.add_ingredients(pantry)
	SceneRouter.goto(&"bakery")
	var bakery: Node = null
	for i: int in 200:
		await get_tree().process_frame
		bakery = SceneRouter.current_scene_node
		if bakery != null and bakery.has_method(&"open_table") and bakery.is_node_ready():
			break
	await _seconds(1.0)
	bakery.call(&"open_table")
	await _seconds(1.0)
	await host.shot("a_open")
	var panel: PlanningPanel = bakery.get_node("%PlanningPanel") as PlanningPanel
	var bun: RecipeData = panel.get_row(&"plain_bun").recipe
	var tart: RecipeData = panel.get_row(&"frog_eye_tart").recipe
	var cake: RecipeData = panel.get_row(&"dream_cake").recipe
	panel.add_recipe(bun)
	panel.plus_slot(0)
	panel.plus_slot(0)
	panel.add_recipe(tart, 2)
	panel.call(&"_on_recipe_hovered", cake, true)
	await _seconds(0.4)
	await host.shot("b_planned_hover_cake")
	panel.call(&"_on_recipe_hovered", cake, false)
	panel.call(&"_on_recipe_hovered", tart, true)
	await _seconds(0.3)
	await host.shot("c_hover_tart")
	panel.call(&"_on_recipe_hovered", tart, false)
	UpgradeShop.grant(&"second_oven")
	await _seconds(0.4)
	await host.shot("d_second_oven")
	panel.close()
	GameState.shift_locked = true
	bakery.call(&"open_table")
	await _seconds(1.0)
	await host.shot("e_cold")
