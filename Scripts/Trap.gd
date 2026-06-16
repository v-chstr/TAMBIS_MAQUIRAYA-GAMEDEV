extends Area2D
## Trap.gd
## =================================================================
## A hazard (spikes, lava, pit, etc.). Touching it hurts or instantly
## kills the player.
##
## EXPECTED SCENE STRUCTURE:
##   Trap (Area2D)  [this script]
##   ├── Sprite2D (e.g. floor_spikes.png)
##   └── CollisionShape2D
##
## SETUP:
##   - Area2D "Monitoring" = ON.
##   - Set its Collision Mask to include the player's physics layer.
##   - Connect the Area2D "body_entered" -> _on_body_entered.
## =================================================================

# If true, ANY touch instantly kills the player regardless of health
# (classic spikes). If false, it just deals `damage`.
@export var instant_kill: bool = false
@export var damage: int = 1


## Connect the Area2D "body_entered" signal here.
func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, instant_kill)
