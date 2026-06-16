extends CanvasLayer
## HealthHUD.gd
## =================================================================
## Displays the player's health as heart icons in the upper-left
## corner of the screen. Automatically adapts to the difficulty:
##   EASY -> 3 hearts | HARD -> 1 heart
##
## Listens to GameManager.health_changed to update in real time.
##
## EXPECTED SCENE STRUCTURE:
##   HealthHUD (CanvasLayer)  [this script]
##   └── MarginContainer
##        └── HBoxContainer   <- hearts are added here as children
##
## SETUP:
##   Instance this scene (HealthHUD.tscn) inside your Level scene.
##   No signals to connect — it auto-connects to GameManager.
## =================================================================

## Path to the heart texture used for each icon.
@export var heart_texture: Texture2D = preload("res://assets/items/heart.png")
## Size of each heart icon in pixels (width and height).
@export var heart_size: Vector2 = Vector2(32, 32)
## Spacing between hearts (set via HBoxContainer theme override).
@export var heart_spacing: int = 6

## The container that holds the heart TextureRect nodes.
@onready var heart_container: HBoxContainer = $MarginContainer/HBoxContainer


func _ready() -> void:
	# Build the initial set of hearts based on the GameManager's state.
	_rebuild_hearts(GameManager.current_health, GameManager.max_health)
	# Listen for health changes (damage, healing, difficulty reset).
	GameManager.health_changed.connect(_on_health_changed)


## Called whenever GameManager emits health_changed.
func _on_health_changed(new_health: int, max_health: int) -> void:
	_rebuild_hearts(new_health, max_health)


## Clears all existing heart icons and creates new ones.
## Filled hearts = current HP, empty (dimmed) hearts = lost HP.
func _rebuild_hearts(current: int, maximum: int) -> void:
	# Remove any old hearts.
	for child in heart_container.get_children():
		child.queue_free()

	# Create one TextureRect per max-health point.
	for i in range(maximum):
		var heart := TextureRect.new()
		heart.texture = heart_texture
		heart.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		heart.custom_minimum_size = heart_size
		heart.expand_mode = TextureRect.EXPAND_IGNORE_SIZE

		if i < current:
			# Filled heart — full opacity.
			heart.modulate = Color(1, 1, 1, 1)
		else:
			# Lost heart — dim and semi-transparent so the player
			# can see how many slots they had.
			heart.modulate = Color(0.2, 0.2, 0.2, 0.5)

		heart_container.add_child(heart)
