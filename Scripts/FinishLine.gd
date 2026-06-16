extends Area2D
## FinishLine.gd
## =================================================================
## The win trigger placed at the end of the level (e.g. the flag).
## When the player enters it, the GameManager loads the Win screen.
##
## EXPECTED SCENE STRUCTURE:
##   FinishLine (Area2D)  [this script]
##   ├── Sprite2D (e.g. flag.png)
##   └── CollisionShape2D
##
## SETUP:
##   - Area2D "Monitoring" = ON.
##   - Collision Mask set to detect the player's physics layer.
##   - Connect the Area2D "body_entered" -> _on_body_entered.
## =================================================================

# Guard so we only ever trigger the win once.
var _triggered: bool = false


func _on_body_entered(body: Node2D) -> void:
	if _triggered:
		return
	if body.is_in_group("player"):
		_triggered = true
		GameManager.win_game()
