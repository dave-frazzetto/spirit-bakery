extends Control
## Main menu (SDD 6). New Game resets GameState and starts the prologue (which hands over to the intro); Grimoire browses every card; Debug opens
## the debug menu (every build during the prototype, ADR debug-menu-in-the-main-menu), which hosts the Combat Test.

@onready var _new_game_button: Button = %NewGameButton
@onready var _grimoire_button: Button = %GrimoireButton
@onready var _debug_button: Button = %DebugButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	_new_game_button.pressed.connect(start_new_game)
	_grimoire_button.pressed.connect(func() -> void: SceneRouter.goto(&"grimoire"))
	_debug_button.pressed.connect(func() -> void: SceneRouter.goto(&"debug_menu"))
	_quit_button.pressed.connect(func() -> void: get_tree().quit())


func start_new_game() -> void:
	GameState.start_new_game()
	SceneRouter.goto(&"prologue")
