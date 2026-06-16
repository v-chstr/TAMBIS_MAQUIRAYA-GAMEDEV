extends CharacterBody2D
## Enemy.gd
## =================================================================
## An advanced patrolling mob with AGGRO DETECTION and MELEE ATTACK.
##
## Behaviour:
##   PATROL  -> walks back and forth (default).
##   CHASE   -> player entered the AggroZone; enemy runs toward player.
##   ATTACK  -> player is within melee range; enemy stops and swings on
##              a timer, activating a hitbox that damages the player.
##   COOLDOWN-> after each attack swing, a short wait before the next.
##
## EXPECTED SCENE STRUCTURE (you will need to add new child nodes):
##   Enemy (CharacterBody2D)  [this script]
##   ├── Sprite2D / AnimatedSprite2D       [unique name %Sprite2D]
##   ├── CollisionShape2D                  (physics body)
##   ├── HitBox (Area2D)                   (existing – bump damage on touch)
##   │    └── CollisionShape2D
##   ├── AggroZone (Area2D)        *** NEW – detection radius ***
##   │    └── CollisionShape2D     (CircleShape2D, radius ≈ 120-180 px)
##   └── AttackHitBox (Area2D)     *** NEW – melee swing hitbox ***
##        └── CollisionShape2D     (small rect in front of enemy)
##
## SETUP CHECKLIST:
##   1. Create a child Area2D named "AggroZone".
##      - Add a CollisionShape2D child with a CircleShape2D (radius ~150 px).
##      - Set its Collision Mask to include the player's physics layer (layer 2).
##      - Connect signal "body_entered"  -> _on_aggro_zone_body_entered
##      - Connect signal "body_exited"   -> _on_aggro_zone_body_exited
##
##   2. Create a child Area2D named "AttackHitBox".
##      - Add a CollisionShape2D child (RectangleShape2D, ~40×50 px).
##      - Position it in front of the enemy (e.g., x = 30).
##      - Set its Collision Mask to include the player's physics layer (layer 2).
##      - Set "Monitoring" = OFF (the script enables it during the attack).
##      - Connect signal "body_entered"  -> _on_attack_hit_box_body_entered
##
##   3. Keep the existing "HitBox" Area2D and its signal as-is. It still
##      deals bump damage if the player literally runs into the enemy
##      while it's not attacking.
## =================================================================

# --- STATES ------------------------------------------------------
enum State { PATROL, CHASE, ATTACK, COOLDOWN }

# --- TUNABLES ---------------------------------------------------
@export var speed: float = 40.0           # Patrol movement speed.
@export var chase_speed: float = 70.0     # Speed while chasing the player.
@export var gravity: float = 900.0        # So it sticks to the ground.
@export var damage: int = 1               # Damage dealt to the player on bump.
@export var attack_damage: int = 1        # Damage dealt by the melee attack.
## How far to walk before turning around during PATROL.
@export var patrol_distance: float = 80.0
## How long the melee attack hitbox stays active (seconds).
@export var attack_swing_time: float = 0.3
## How long the enemy waits after an attack before it can attack again.
@export var attack_cooldown: float = 1.0
## How close the player must be (in pixels) before the enemy attacks
## instead of chasing. Keep this smaller than the AggroZone radius.
@export var melee_range: float = 50.0

# --- NODE REFERENCES --------------------------------------------
@onready var sprite: Node2D = %Sprite2D
## *** YOU MUST ADD these two child nodes (see setup checklist above) ***
@onready var attack_hitbox: Area2D = $AttackHitBox
@onready var attack_hitbox_shape: CollisionShape2D = $AttackHitBox/CollisionShape2D

# --- INTERNAL STATE ---------------------------------------------
var _start_x: float = 0.0
var _direction: int = 1   # 1 = right, -1 = left
var _state: int = State.PATROL

## Reference to the player node while it's inside the AggroZone.
## null when the player is out of range.
var _target: CharacterBody2D = null

## Timers managed manually in _physics_process for simplicity.
var _attack_timer: float = 0.0    # Counts down the active attack swing.
var _cooldown_timer: float = 0.0  # Counts down between attacks.
## Prevents dealing damage multiple times during a single swing.
var _has_hit_player: bool = false


func _ready() -> void:
	_start_x = global_position.x
	# Make sure the attack hitbox starts disabled.
	attack_hitbox.monitoring = false


func _physics_process(delta: float) -> void:
	# --- GRAVITY ------------------------------------------------
	if not is_on_floor():
		velocity.y += gravity * delta

	# --- STATE MACHINE ------------------------------------------
	match _state:
		State.PATROL:
			_process_patrol(delta)
		State.CHASE:
			_process_chase(delta)
		State.ATTACK:
			_process_attack(delta)
		State.COOLDOWN:
			_process_cooldown(delta)

	move_and_slide()


## =================================================================
## PATROL – walks back and forth, same as the original behaviour.
## =================================================================
func _process_patrol(_delta: float) -> void:
	velocity.x = _direction * speed

	# Turn around if we've walked past the patrol limit OR hit a wall.
	if absf(global_position.x - _start_x) >= patrol_distance or is_on_wall():
		_flip()


## =================================================================
## CHASE – runs toward the player. Switches to ATTACK when close.
## =================================================================
func _process_chase(_delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		# Player left or was freed -> go back to patrolling.
		_enter_patrol()
		return

	# Direction toward the player.
	var dir_to_player: float = sign(_target.global_position.x - global_position.x)
	if dir_to_player != 0:
		_direction = int(dir_to_player)
		sprite.scale.x = abs(sprite.scale.x) * _direction

	# Check distance to player; switch to attack if close enough.
	var distance: float = absf(_target.global_position.x - global_position.x)
	if distance <= melee_range:
		_enter_attack()
		return

	velocity.x = _direction * chase_speed


## =================================================================
## ATTACK – stops moving and activates the melee hitbox for a short
##          duration. The enemy doesn't move during the swing.
##          We actively check for overlapping bodies each frame because
##          body_entered does NOT fire for bodies already inside the
##          Area2D when monitoring is toggled from false to true.
## =================================================================
func _process_attack(delta: float) -> void:
	# Enemy stands still while attacking.
	velocity.x = 0.0

	# Actively check for the player inside the attack hitbox every
	# frame, since the body_entered signal is unreliable when
	# monitoring is toggled on while a body is already overlapping.
	if not _has_hit_player and attack_hitbox.monitoring:
		for body in attack_hitbox.get_overlapping_bodies():
			if body.is_in_group("player") and body.has_method("take_damage"):
				body.take_damage(attack_damage)
				_has_hit_player = true
				break

	_attack_timer -= delta
	if _attack_timer <= 0.0:
		# Swing is over -> disable hitbox and go to cooldown.
		attack_hitbox.monitoring = false
		_enter_cooldown()


## =================================================================
## COOLDOWN – brief pause after an attack before the enemy can act
##            again. If the player is still in aggro range, it will
##            re-enter CHASE (or ATTACK if still in melee range).
## =================================================================
func _process_cooldown(delta: float) -> void:
	velocity.x = 0.0

	_cooldown_timer -= delta
	if _cooldown_timer <= 0.0:
		if _target != null and is_instance_valid(_target):
			# Player is still nearby -> chase again (or attack immediately).
			var distance: float = absf(_target.global_position.x - global_position.x)
			if distance <= melee_range:
				_enter_attack()
			else:
				_state = State.CHASE
		else:
			_enter_patrol()


## =================================================================
## STATE TRANSITIONS
## =================================================================
func _enter_patrol() -> void:
	_state = State.PATROL
	_target = null
	_start_x = global_position.x


func _enter_attack() -> void:
	_state = State.ATTACK
	_attack_timer = attack_swing_time
	_has_hit_player = false
	# Aim the attack hitbox toward the player.
	if _target and is_instance_valid(_target):
		_direction = int(sign(float(_target.global_position.x - global_position.x)))
		if _direction == 0:
			_direction = 1
		sprite.scale.x = abs(sprite.scale.x) * _direction
	attack_hitbox_shape.position.x = abs(attack_hitbox_shape.position.x) * _direction
	attack_hitbox.monitoring = true
	# Visual feedback: quick red flash during the swing.
	modulate = Color(1, 0.6, 0.6)
	create_tween().tween_property(self, "modulate", Color.WHITE, attack_swing_time)


func _enter_cooldown() -> void:
	_state = State.COOLDOWN
	_cooldown_timer = attack_cooldown


## =================================================================
## SIGNAL CALLBACKS (connect these in the Godot editor)
## =================================================================

## Reverse direction and flip the sprite (used during PATROL).
func _flip() -> void:
	_direction *= -1
	_start_x = global_position.x
	sprite.scale.x = abs(sprite.scale.x) * _direction


## -----------------------------------------------------------------
## AGGRO ZONE SIGNALS
## Connect AggroZone (Area2D) "body_entered" -> _on_aggro_zone_body_entered
## Connect AggroZone (Area2D) "body_exited"  -> _on_aggro_zone_body_exited
## -----------------------------------------------------------------

## Called when ANY physics body enters the AggroZone.
func _on_aggro_zone_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_target = body as CharacterBody2D
		# Only switch to CHASE if we're not mid-attack.
		if _state == State.PATROL:
			_state = State.CHASE

## Called when the player leaves the AggroZone.
func _on_aggro_zone_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_target = null
		# Return to patrol (unless mid-attack/cooldown, which will
		# handle the return themselves when their timer expires).
		if _state == State.CHASE:
			_enter_patrol()


## -----------------------------------------------------------------
## EXISTING HITBOX (bump damage) – keep the same signal connection.
## Connect HitBox (Area2D) "body_entered" -> _on_hit_box_body_entered
## -----------------------------------------------------------------
func _on_hit_box_body_entered(body: Node2D) -> void:
	# Only react to the player. Uses a group so we don't depend on node names.
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage)


## -----------------------------------------------------------------
## ATTACK HITBOX (melee swing damage).
## Connect AttackHitBox (Area2D) "body_entered" -> _on_attack_hit_box_body_entered
## -----------------------------------------------------------------
func _on_attack_hit_box_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(attack_damage)


## -----------------------------------------------------------------
## Called by the player's attack hitbox. A basic enemy dies in one hit.
## -----------------------------------------------------------------
func take_hit() -> void:
	queue_free()
