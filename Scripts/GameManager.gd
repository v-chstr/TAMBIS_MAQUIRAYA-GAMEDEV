extends Node
## GameManager.gd
## =================================================================
## GLOBAL SINGLETON (Autoload).
## Tracks difficulty, player health/lives, and handles ALL scene
## transitions (Menu -> Game -> Game Over -> Win).
##
## Because this is an Autoload, you can call it from ANY script using:
##     GameManager.start_game()
##     GameManager.player_took_damage(1)
## etc.
## =================================================================

# --- DIFFICULTY -------------------------------------------------
# An enum makes the code readable instead of using magic numbers.
enum Difficulty { EASY, HARD }

# Currently selected difficulty. Defaults to EASY.
var difficulty: int = Difficulty.EASY

# --- HEALTH / LIVES ---------------------------------------------
# How much health the player starts with for the chosen difficulty.
var max_health: int = 3
# The player's current health during a run.
var current_health: int = 3

# --- SCENE PATHS ------------------------------------------------
# Centralise every scene path here so transitions are easy to edit.
# NOTE: Update these paths if you name/move your scenes differently.
const MAIN_MENU_SCENE: String = "res://Scenes/MainMenu.tscn"
const LEVEL_SCENE: String     = "res://Scenes/Level.tscn"
const GAME_OVER_SCENE: String = "res://Scenes/GameOverMenu.tscn"
const WIN_SCENE: String       = "res://Scenes/WinMenu.tscn"

# Emitted whenever health changes so the HUD can update its hearts.
signal health_changed(new_health: int, max_health: int)


## Called by the Main Menu difficulty buttons.
## EASY  -> 3 health (forgiving)
## HARD  -> 1 health (one hit = death)
func set_difficulty(new_difficulty: int) -> void:
	difficulty = new_difficulty
	match difficulty:
		Difficulty.EASY:
			max_health = 3
		Difficulty.HARD:
			max_health = 1
	print("Difficulty set to: ", Difficulty.keys()[difficulty], " | Max HP: ", max_health)


## Called by the Main Menu "Play" button.
## Resets the run and loads the level.
func start_game() -> void:
	_reset_health()
	get_tree().change_scene_to_file(LEVEL_SCENE)


## Resets health back to the difficulty's maximum.
func _reset_health() -> void:
	current_health = max_health
	health_changed.emit(current_health, max_health)


## Called by HeartItem.gd when the player picks up a health heart.
## Adds health without exceeding the difficulty's maximum.
func heal_player(amount: int = 1) -> void:
	current_health = min(current_health + amount, max_health)
	health_changed.emit(current_health, max_health)
	print("Player healed for ", amount, ". HP now: ", current_health)


## Called by the Player's take_damage() function.
## Subtracts health and triggers Game Over if it reaches 0.
## Returns true if the player died from this hit (useful for the player
## to play a death animation before the scene changes).
func player_took_damage(amount: int = 1) -> bool:
	current_health -= amount
	current_health = max(current_health, 0)
	health_changed.emit(current_health, max_health)
	print("Player took ", amount, " damage. HP left: ", current_health)

	if current_health <= 0:
		player_died()
		return true
	return false


## Instantly kills the player (used by traps in EASY mode too, if desired).
func player_died() -> void:
	print("Player died -> Game Over")
	# A short call_deferred avoids changing scenes mid-physics-callback,
	# which can crash when a body_entered signal is still being processed.
	call_deferred("_change_scene", GAME_OVER_SCENE)


## Called by the FinishLine when the player reaches the end.
func win_game() -> void:
	print("Level complete -> You Win!")
	call_deferred("_change_scene", WIN_SCENE)


## Restart the current level (Game Over -> "Restart Level" button).
func restart_level() -> void:
	_reset_health()
	get_tree().change_scene_to_file(LEVEL_SCENE)


## Return to the Main Menu (used by several menus).
func go_to_main_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


## Quit the whole game (Main Menu "Quit" button).
func quit_game() -> void:
	get_tree().quit()


## Internal helper so deferred scene changes are clean.
func _change_scene(path: String) -> void:
	get_tree().change_scene_to_file(path)
