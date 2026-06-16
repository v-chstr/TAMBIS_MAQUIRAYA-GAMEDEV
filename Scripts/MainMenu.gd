extends Control
## MainMenu.gd
## =================================================================
## Controls the start screen.
## - "Play" starts the game with the currently selected difficulty.
## - "Easy" / "Hard" buttons choose the difficulty.
## - "Quit" closes the game.
##
## EXPECTED SCENE STRUCTURE (see the guide for full details):
##   MainMenu (Control)  [this script]
##   ├── Background (TextureRect)
##   └── VBoxContainer
##        ├── PlayButton   (TextureButton or Button)
##        ├── EasyButton   (TextureButton or Button)
##        ├── HardButton   (TextureButton or Button)
##        └── QuitButton   (TextureButton or Button)
## =================================================================

# Optional labels to show which difficulty is selected.
# Use @onready + unique-name (%) access. If you don't add these nodes,
# the null checks below keep things from crashing.
@onready var easy_button: BaseButton = %EasyButton
@onready var hard_button: BaseButton = %HardButton


func _ready() -> void:
	# Make sure the game is unpaused when we land on the menu.
	get_tree().paused = false
	# Start with EASY selected by default and reflect it visually.
	GameManager.set_difficulty(GameManager.Difficulty.EASY)
	_update_selection_visuals()


## --- BUTTON SIGNAL HANDLERS -------------------------------------
## Connect each button's "pressed()" signal to these in the editor,
## OR connect them in code (see _ready alternative in the guide).

func _on_play_button_pressed() -> void:
	GameManager.start_game()


func _on_easy_button_pressed() -> void:
	GameManager.set_difficulty(GameManager.Difficulty.EASY)
	_update_selection_visuals()


func _on_hard_button_pressed() -> void:
	GameManager.set_difficulty(GameManager.Difficulty.HARD)
	_update_selection_visuals()


func _on_quit_button_pressed() -> void:
	GameManager.quit_game()


## Dim the unselected difficulty button so the player can see
## which mode is active. Purely cosmetic.
func _update_selection_visuals() -> void:
	if easy_button:
		easy_button.modulate.a = 1.0 if GameManager.difficulty == GameManager.Difficulty.EASY else 0.5
	if hard_button:
		hard_button.modulate.a = 1.0 if GameManager.difficulty == GameManager.Difficulty.HARD else 0.5
