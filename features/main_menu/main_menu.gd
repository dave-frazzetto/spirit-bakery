extends Control
## Main menu (SDD 6). New Game resets GameState and starts the prologue (which hands over to the intro); Grimoire browses every card.

@onready var _new_game_button: Button = %NewGameButton
@onready var _grimoire_button: Button = %GrimoireButton
@onready var _combat_test_button: Button = %CombatTestButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	_new_game_button.pressed.connect(start_new_game)
	_grimoire_button.pressed.connect(func() -> void: SceneRouter.goto(&"grimoire"))
	_combat_test_button.pressed.connect(func() -> void: SceneRouter.goto(&"combat_test"))
	_quit_button.pressed.connect(func() -> void: get_tree().quit())


func start_new_game() -> void:
	GameState.start_new_game()
	SceneRouter.goto(&"prologue")
