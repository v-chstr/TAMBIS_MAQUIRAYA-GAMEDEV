extends CharacterBody2D
## Boss.gd
## =================================================================
## A bigger, faster, harder-hitting variant of the basic Enemy.
## Behaviour is intentionally simple (per the assignment):
##   - Patrols faster and over a wider area.
##   - Deals more damage (enough to one-shot the player on Hard).
##
## This is a standalone script (not inheriting Enemy.gd) so it stays
## easy to read and tweak independently. Scene structure matches Enemy.
##
## EXPECTED SCENE STRUCTURE:
##   Boss (CharacterBody2D)  [this script]
##   ├── Sprite2D / AnimatedSprite2D   (scale it up to look "boss-sized")
##   ├── CollisionShape2D
##   └── HitBox (Area2D)
##        └── CollisionShape2D
## =================================================================

# --- TUNABLES (note the larger numbers vs Enemy.gd) -------------
@export var speed: float = 90.0       # Faster than a normal enemy.
@export var gravity: float = 900.0
@export var damage: int = 2           # Hits harder.
@export var patrol_distance: float = 160.0  # Roams a wider area.
# How many player hits the boss can take before dying.
@export var max_hits: int = 5

@onready var sprite: Node2D = %Sprite2D

var _start_x: float = 0.0
var _direction: int = 1
var _hits_taken: int = 0
var _anim_timer: float = 0.0


func _ready() -> void:
	_start_x = global_position.x


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += gravity * delta

	velocity.x = _direction * speed

	# Flip if we reach patrol distance, hit a wall, OR are about to fall off a ledge
	if absf(global_position.x - _start_x) >= patrol_distance or %WallCheck.is_colliding() or (not %LedgeCheck.is_colliding() and is_on_floor()):
		_flip()

	_anim_timer += delta
	if _anim_timer > 0.1:
		sprite.frame = (sprite.frame + 1) % 8
		_anim_timer = 0.0

	move_and_slide()


func _flip() -> void:
	_direction *= -1
	_start_x = global_position.x
	sprite.scale.x = abs(sprite.scale.x) * _direction
	%WallCheck.target_position.x = abs(%WallCheck.target_position.x) * _direction
	%LedgeCheck.position.x = abs(%LedgeCheck.position.x) * _direction


## Connect the HitBox (Area2D) "body_entered" signal here.
func _on_hit_box_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage)


## Called by the player's attack hitbox. The boss takes several hits,
## flashing red on each one, before it is finally defeated.
func take_hit() -> void:
	_hits_taken += 1
	modulate = Color(1, 0.4, 0.4)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.2)
	if _hits_taken >= max_hits:
		queue_free()
