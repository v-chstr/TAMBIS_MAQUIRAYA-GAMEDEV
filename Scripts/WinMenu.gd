extends Control
## WinMenu.gd
## =================================================================
## Shown when the player reaches the Finish Line.
## - "Play Again" restarts the level.
## - "Main Menu" returns to the start screen.
##
## EXPECTED SCENE STRUCTURE:
##   WinMenu (Control)  [this script]
##   └── VBoxContainer
##        ├── TitleLabel       ("YOU WIN!")
##        ├── PlayAgainButton
##        └── MainMenuButton
## =================================================================


func _ready() -> void:
	get_tree().paused = false


func _on_play_again_button_pressed() -> void:
	GameManager.restart_level()


func _on_main_menu_button_pressed() -> void:
	GameManager.go_to_main_menu()
