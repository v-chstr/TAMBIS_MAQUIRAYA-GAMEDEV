extends Area2D
## HeartItem.gd
## =================================================================
## A collectible heart that restores 1 health point to the player.
##
## EXPECTED SCENE STRUCTURE:
##   HeartItem (Area2D)  [this script]
##   ├── Sprite2D               (heart.png or heart_animated_1.png)
##   ├── CollisionShape2D       (small circle or rect covering the heart)
##   └── PickupSound (AudioStreamPlayer2D)  *** OPTIONAL ***
##
## SETUP CHECKLIST:
##   1. Create an Area2D node named "HeartItem".
##   2. Attach this script to it.
##   3. Add a Sprite2D child and assign one of the heart textures:
##        - res://assets/items/heart.png
##        - res://assets/items/heart_animated_1.png
##   4. Add a CollisionShape2D child (CircleShape2D radius ~12 px).
##   5. Set the Area2D Collision Mask to include the player's physics
##      layer (layer 2) so it can detect the player's CharacterBody2D.
##   6. Connect the Area2D "body_entered" signal:
##        body_entered -> _on_body_entered
##   7. (OPTIONAL) Add an AudioStreamPlayer2D child named "PickupSound".
##      Assign a short .wav or .ogg pickup SFX to its "Stream" property.
##      If present, it will play automatically on pickup.
##
## NOTES:
##   - The script calls GameManager.heal_player(heal_amount). Make sure
##     you've added that function to GameManager.gd (see the companion
##     code update provided alongside this script).
##   - The item deletes itself after being picked up.
##   - A gentle bobbing animation runs automatically (no AnimationPlayer
##     needed). Set bob_enabled = false in the inspector to disable it.
## =================================================================

# --- TUNABLES ---------------------------------------------------
## How many health points this heart restores.
@export var heal_amount: int = 1

## Enable a gentle up-and-down bobbing animation.
@export var bob_enabled: bool = true
## How many pixels the heart bobs above and below its starting position.
@export var bob_height: float = 4.0
## How fast the bobbing cycle is (higher = faster).
@export var bob_speed: float = 3.0

# --- INTERNAL ---------------------------------------------------
## The Y position this node was placed at in the editor. The bob
## oscillates around this value.
var _base_y: float = 0.0
## Accumulator for the sine-wave bob.
var _bob_time: float = 0.0
## Set to true once the player touches the item so we don't process
## the pickup twice if two physics frames overlap.
var _picked_up: bool = false

## Optional pickup sound. Uses $PickupSound if the node exists.
@onready var _pickup_sound: AudioStreamPlayer2D = $PickupSound if has_node("PickupSound") else null


func _ready() -> void:
	_base_y = position.y


func _physics_process(delta: float) -> void:
	# --- BOBBING ANIMATION --------------------------------------
	# A simple sine wave moves the heart up and down so it looks alive
	# and catches the player's eye. No AnimationPlayer needed.
	if bob_enabled:
		_bob_time += delta * bob_speed
		position.y = _base_y + sin(_bob_time) * bob_height


## =================================================================
## PICKUP
## Connect the Area2D "body_entered" signal to this function.
## =================================================================
func _on_body_entered(body: Node2D) -> void:
	# Guard: only react once and only to the player.
	if _picked_up:
		return
	if not body.is_in_group("player"):
		return

	_picked_up = true

	# --- HEAL THE PLAYER ----------------------------------------
	# Route through the GameManager so the HUD updates automatically.
	GameManager.heal_player(heal_amount)
	print("HeartItem picked up! Restored ", heal_amount, " HP.")

	# --- PLAY PICKUP SOUND (optional) ---------------------------
	if _pickup_sound and _pickup_sound.stream:
		# Reparent the sound so it keeps playing after we free the item.
		# Otherwise queue_free() would cut the sound short.
		_pickup_sound.reparent(get_tree().current_scene)
		_pickup_sound.finished.connect(_pickup_sound.queue_free)
		_pickup_sound.play()

	# --- VISUAL FEEDBACK ----------------------------------------
	# A quick scale-up + fade-out tween before deleting.
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "scale", scale * 1.5, 0.15)
	tween.tween_property(self, "modulate:a", 0.0, 0.15)
	tween.chain().tween_callback(queue_free)
