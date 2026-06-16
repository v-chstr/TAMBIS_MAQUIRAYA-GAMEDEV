extends Control
## GameOverMenu.gd
## =================================================================
## Shown when the player dies.
## - "Restart Level" reloads the level with fresh health.
## - "Main Menu" returns to the start screen.
##
## EXPECTED SCENE STRUCTURE:
##   GameOverMenu (Control)  [this script]
##   ├── Background / DimRect (ColorRect or TextureRect)
##   └── VBoxContainer
##        ├── TitleLabel        ("GAME OVER")
##        ├── RestartButton
##        └── MainMenuButton
## =================================================================


func _ready() -> void:
	# Ensure we are not paused (the level may have paused on death).
	get_tree().paused = false


func _on_restart_button_pressed() -> void:
	GameManager.restart_level()


func _on_main_menu_button_pressed() -> void:
	GameManager.go_to_main_menu()
