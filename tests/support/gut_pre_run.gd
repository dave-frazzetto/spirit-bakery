extends GutHookScript
## Runs once before the tests (.gutconfig.json): the headless window is 64x64, and with the `expand` stretch aspect the
## view takes the window's shape, so scene tests would see a square screen. Gives them the design size (16:9).


func run() -> void:
	gut.get_tree().root.size = Vector2i(
			int(ProjectSettings.get_setting("display/window/size/viewport_width")),
			int(ProjectSettings.get_setting("display/window/size/viewport_height")))
	print("Test view: ", gut.get_tree().root.get_visible_rect().size)
