extends CharacterBody2D
## Player.gd
## =================================================================
## A standard 2D platformer character with DOUBLE JUMP support.
## - Gravity + jump (up to 2 mid-air jumps) + horizontal movement.
## - Drives an AnimationTree state machine (idle/run/jump/fall/hurt/death).
## - take_damage() routes all damage through the GameManager.
##
## EXPECTED SCENE STRUCTURE:
##   Player (CharacterBody2D)  [this script]
##   ├── Sprite2D (or AnimatedSprite2D)
##   ├── CollisionShape2D
##   ├── AnimationPlayer      (holds the actual animation clips)
##   ├── AnimationTree        (state machine that plays those clips)
##   ├── AttackHitBox (Area2D)
##   │    └── CollisionShape2D
##   └── Camera2D
##
## INPUT ACTIONS USED (added to project.godot automatically):
##   move_left, move_right, jump, attack
## =================================================================

# --- TUNABLE MOVEMENT VALUES ------------------------------------
@export var speed: float = 130.0          # Horizontal run speed (px/sec)
@export var jump_velocity: float = -450.0  # Negative = upward (px/sec)
@export var gravity: float = 900.0         # Downward acceleration (px/sec^2)

# --- DOUBLE JUMP ------------------------------------------------
## Maximum number of jumps before the player must land again.
## 1 = normal single jump. 2 = double jump. Change to 3 for triple, etc.
@export var max_jumps: int = 2
## Multiplier applied to the second (and subsequent) jumps.
## 0.85 makes the double jump slightly weaker, which feels natural.
@export var double_jump_power: float = 0.85

# --- ATTACK -----------------------------------------------------
@export var attack_duration: float = 0.4   # How long the attack swing lasts (sec)

# --- DAMAGE -----------------------------------------------------
# After a non-fatal hit the player is briefly invincible so a single
# touch can't drain all health in a few frames (the cause of "instant"
# game overs). During this window the sprite flashes.
@export var invincibility_time: float = 1.0

# --- NODE REFERENCES --------------------------------------------
# % means "scene unique name". Right-click a node in the editor and
# choose "Access as Unique Name" to use this syntax.
@onready var sprite: Node2D = %Sprite2D
@onready var anim_tree: AnimationTree = %AnimationTree
# The playback object lets us travel between AnimationNodeStateMachine states.
@onready var state_machine: AnimationNodeStateMachinePlayback = anim_tree["parameters/playback"]
# Reference to the AnimationPlayer so we can seek animations (used for double jump).
@onready var anim_player: AnimationPlayer = $AnimationPlayer
# Area2D placed in front of the player; only active during an attack swing.
@onready var attack_hitbox: Area2D = $AttackHitBox
@onready var attack_hitbox_shape: CollisionShape2D = $AttackHitBox/CollisionShape2D

# Prevents taking damage repeatedly in the same frame / while already dying.
var is_dead: bool = false
# True during the post-hit invincibility window.
var is_invincible: bool = false
# True while the attack animation is playing.
var is_attacking: bool = false
# Counts down the remaining attack time.
var _attack_timer: float = 0.0
# Which way the player faces: 1 = right, -1 = left. Used to aim the hitbox.
var _facing: int = 1

## ---------------------------------------------------------------
## DOUBLE JUMP STATE
## ---------------------------------------------------------------
## Tracks how many jumps the player has used since the last time they
## were on the floor. When on the floor, this resets to 0 every frame.
var _jump_count: int = 0
## True only on the exact frame the player performs a double jump. Used
## by the animation logic to restart the "jump" animation mid-air so the
## player gets visual feedback that the double jump fired.
var _just_double_jumped: bool = false


func _ready() -> void:
	# The AnimationTree must be active to drive animations.
	anim_tree.active = true


func _physics_process(delta: float) -> void:
	# If dead, stop processing movement so the death anim can play out.
	if is_dead:
		return

	# --- ATTACK TIMER -------------------------------------------
	# Count down an in-progress attack and end it when time runs out.
	if is_attacking:
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_end_attack()

	# --- GRAVITY ------------------------------------------------
	# Apply gravity every frame the player is in the air.
	if not is_on_floor():
		velocity.y += gravity * delta

	# --- FLOOR RESET (DOUBLE JUMP) ------------------------------
	# Reset jump count every frame the player is grounded.
	if is_on_floor():
		_jump_count = 0

	# --- ATTACK INPUT -------------------------------------------
	# Start an attack when grounded and not already attacking.
	if Input.is_action_just_pressed("attack") and not is_attacking and is_on_floor():
		_start_attack()

	# --- JUMP / DOUBLE JUMP -------------------------------------
	# Allow jumping as long as we haven't exhausted all allowed jumps.
	# First jump:  _jump_count == 0 and is_on_floor() -> standard jump.
	# Double jump: _jump_count == 1 and NOT on floor  -> mid-air jump.
	_just_double_jumped = false  # Reset flag each frame.
	if Input.is_action_just_pressed("jump") and _jump_count < max_jumps:
		if _jump_count == 0 and is_on_floor():
			# --- FIRST JUMP (normal) ---
			velocity.y = jump_velocity
			_jump_count = 1
		elif _jump_count >= 1 and not is_on_floor():
			# --- DOUBLE JUMP (or subsequent jumps) ---
			# Reset vertical velocity so the arc feels clean even if
			# the player was already falling fast.
			velocity.y = jump_velocity * double_jump_power
			_jump_count += 1
			_just_double_jumped = true
			# NOTE: If you add a "double_jump" state to your AnimationTree,
			# uncomment the line below and comment out the one in
			# _update_animation that restarts "jump":
			# state_machine.travel("double_jump")

	# --- HORIZONTAL MOVEMENT ------------------------------------
	# get_axis returns -1 (left), 0 (none), or +1 (right).
	var direction: float = Input.get_axis("move_left", "move_right")
	if direction != 0.0:
		velocity.x = direction * speed
		# Remember and face the movement direction.
		_facing = int(sign(direction))
		sprite.scale.x = abs(sprite.scale.x) * _facing
		# Keep the attack hitbox in front of the player.
		attack_hitbox_shape.position.x = abs(attack_hitbox_shape.position.x) * _facing
	else:
		# Smoothly stop (use move_toward for a tiny bit of deceleration).
		velocity.x = move_toward(velocity.x, 0.0, speed)

	# --- APPLY MOVEMENT -----------------------------------------
	move_and_slide()

	# --- UPDATE ANIMATIONS --------------------------------------
	_update_animation(direction)


## Decides which AnimationTree state to travel to based on physics.
func _update_animation(direction: float) -> void:
	# The attack animation takes priority while it is playing.
	if is_attacking:
		state_machine.travel("attack")
		return

	if not is_on_floor():
		# In the air: rising = jump, falling = fall.
		if velocity.y < 0.0:
			# If we JUST double-jumped, seek the AnimationPlayer back to
			# the start of the "jump" clip so the player sees a fresh
			# "launch" effect. We avoid state_machine.start() because
			# it resets the state machine and briefly sets hframes to 0.
			if _just_double_jumped:
				state_machine.travel("jump")
				anim_player.seek(0.0)
			else:
				state_machine.travel("jump")
		else:
			state_machine.travel("fall")
	else:
		# On the ground: moving = run, still = idle.
		if direction != 0.0:
			state_machine.travel("run")
		else:
			state_machine.travel("idle")


## =================================================================
## ATTACK
## Plays the attack animation and enables a short-lived hitbox in front
## of the player. The player is briefly invulnerable during the swing
## ("active frames"), so landing a hit on a touching enemy is safe.
## =================================================================
func _start_attack() -> void:
	is_attacking = true
	_attack_timer = attack_duration
	# Aim the hitbox in the direction the player faces, then enable it.
	attack_hitbox_shape.position.x = abs(attack_hitbox_shape.position.x) * _facing
	attack_hitbox.monitoring = true
	state_machine.travel("attack")


func _end_attack() -> void:
	is_attacking = false
	attack_hitbox.monitoring = false


## Connected to AttackHitBox "body_entered".
## Defeats any enemy/boss whose body enters the swing.
func _on_attack_hit_box_body_entered(body: Node2D) -> void:
	if body.has_method("take_hit"):
		body.take_hit()


## =================================================================
## DAMAGE / DEATH
## Called by enemies, the boss, and traps.
##   amount        -> how much health to remove.
##   instant_kill  -> traps set this true to bypass health and kill outright.
## =================================================================
func take_damage(amount: int = 1, instant_kill: bool = false) -> void:
	# Ignore hits if we're already dying.
	if is_dead:
		return

	# Ignore contact damage during the attack swing ("active frames"),
	# unless it's an instant-kill hazard like spikes.
	if is_attacking and not instant_kill:
		return

	# Ignore normal hits while invincible. Spikes (instant_kill) still apply.
	if is_invincible and not instant_kill:
		return

	if instant_kill:
		_die()
		return

	# Route the damage through the GameManager. It returns true if this
	# hit reduced health to zero.
	var fatal: bool = GameManager.player_took_damage(amount)
	if fatal:
		_die()
	else:
		# Survived the hit -> play a quick "hurt" reaction and go invincible.
		state_machine.travel("hurt")
		_start_invincibility()


## Grants temporary invincibility and flashes the sprite so the player
## gets clear visual feedback and can't be chain-damaged to death.
func _start_invincibility() -> void:
	is_invincible = true
	# Flash the sprite between dim and normal for the duration.
	var flash := create_tween().set_loops(int(invincibility_time / 0.2))
	flash.tween_property(sprite, "modulate:a", 0.3, 0.1)
	flash.tween_property(sprite, "modulate:a", 1.0, 0.1)
	# Clear invincibility after the window ends.
	await get_tree().create_timer(invincibility_time).timeout
	is_invincible = false
	sprite.modulate.a = 1.0


## Plays the death animation, then the GameManager swaps to Game Over.
func _die() -> void:
	is_dead = true
	velocity = Vector2.ZERO
	state_machine.travel("death")
	# GameManager.player_died() handles the actual scene change. We call it
	# here too in case the death came from an instant-kill trap (which does
	# not go through player_took_damage).
	GameManager.player_died()
