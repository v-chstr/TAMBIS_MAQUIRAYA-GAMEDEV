extends Area2D
## AdvancedTrap.gd
## =================================================================
## A dynamic trap that MOVES along a path or oscillates back and forth,
## instantly killing or damaging the player on contact.
##
## Two movement modes are supported:
##
## ► MODE 1 – SINE WAVE (default, no extra nodes needed)
##   The trap slides back and forth (like a saw blade on a rail or a
##   swinging axe). You configure the axis, distance, and speed in the
##   Inspector. Great for horizontal or vertical hazards.
##
## ► MODE 2 – PATH FOLLOW (precise patrol routes)
##   Attach this scene as a child of a Path2D → PathFollow2D node pair.
##   The trap will follow the drawn curve automatically.
##   See setup instructions below.
##
## EXPECTED SCENE STRUCTURE (Mode 1 – Sine Wave):
##   AdvancedTrap (Area2D)  [this script]
##   ├── Sprite2D            (saw_blade.png / axe.png / your sprite)
##   └── CollisionShape2D    (match the sprite shape)
##
## EXPECTED SCENE STRUCTURE (Mode 2 – Path Follow):
##   Level (Node2D)
##   └── TrapPath (Path2D)          ← draw the route in the editor
##        └── TrapFollow (PathFollow2D)
##             └── AdvancedTrap (Area2D)  [this script, move_mode = PATH_FOLLOW]
##                  ├── Sprite2D
##                  └── CollisionShape2D
##
## SETUP CHECKLIST:
##   1. Create an Area2D named "AdvancedTrap" (or instance the scene).
##   2. Attach this script.
##   3. Add a Sprite2D with your trap graphic.
##   4. Add a CollisionShape2D that matches the sprite.
##   5. Set the Area2D Collision Mask to include the player's physics
##      layer (layer 2).
##   6. Connect the Area2D "body_entered" signal:
##        body_entered -> _on_body_entered
##   7. Choose your move_mode in the Inspector:
##      - SINE_WAVE: set travel_distance, move_speed, and move_axis.
##      - PATH_FOLLOW: parent this node under a PathFollow2D that's
##        inside a Path2D, and set path_speed.
##   8. (OPTIONAL) Enable spin_enabled for a rotating saw-blade look.
##
## PATH FOLLOW QUICK GUIDE:
##   If you want the trap to follow a custom route:
##   a) In the Level scene, add a Path2D node.
##   b) Select it, open the Path2D toolbar at the top, and draw
##      control points for the route you want.
##   c) Add a PathFollow2D child to the Path2D.
##      - Set "Loop" = ON if you want continuous looping.
##      - Set "Rotates" = OFF unless you want the trap to rotate
##        with the curve direction.
##   d) Instance your AdvancedTrap scene as a child of PathFollow2D.
##   e) In this script, set move_mode = PATH_FOLLOW and path_speed.
## =================================================================

# --- MOVEMENT MODE -----------------------------------------------
enum MoveMode { SINE_WAVE, PATH_FOLLOW }
## Choose SINE_WAVE for simple back-and-forth, or PATH_FOLLOW if this
## node is parented under a Path2D → PathFollow2D.
@export var move_mode: MoveMode = MoveMode.SINE_WAVE

# --- DAMAGE ------------------------------------------------------
## If true, touching this trap instantly kills the player (classic spikes).
## If false, it deals `damage` health points instead.
@export var instant_kill: bool = true
@export var damage: int = 1

# --- SINE WAVE SETTINGS -----------------------------------------
enum MoveAxis { HORIZONTAL, VERTICAL }
## Which axis the trap slides along (HORIZONTAL = X, VERTICAL = Y).
@export var move_axis: MoveAxis = MoveAxis.HORIZONTAL
## How far (in pixels) the trap travels from its starting position
## in each direction. Total travel = 2 × travel_distance.
@export var travel_distance: float = 100.0
## How fast the sine cycle runs. Higher = faster.
@export var move_speed: float = 2.0

# --- PATH FOLLOW SETTINGS ---------------------------------------
## Speed (in pixels/sec) the PathFollow2D progresses along the Path2D.
## Only used when move_mode == PATH_FOLLOW.
@export var path_speed: float = 100.0

# --- VISUAL SPIN (saw blade effect) -----------------------------
## If true, the sprite rotates continuously (perfect for saw blades).
@export var spin_enabled: bool = false
## Rotation speed in degrees per second.
@export var spin_speed: float = 360.0

# --- INTERNAL STATE ----------------------------------------------
var _origin: Vector2 = Vector2.ZERO
var _time: float = 0.0
## Cached reference to the PathFollow2D parent (resolved at _ready).
var _path_follow: PathFollow2D = null


func _ready() -> void:
	# Store the starting position for sine-wave calculations.
	_origin = position

	# If using PATH_FOLLOW mode, grab a reference to the parent PathFollow2D.
	if move_mode == MoveMode.PATH_FOLLOW:
		var parent := get_parent()
		if parent is PathFollow2D:
			_path_follow = parent as PathFollow2D
		else:
			push_warning(
				"AdvancedTrap: move_mode is PATH_FOLLOW but the parent (%s) "
				% parent.name + "is not a PathFollow2D. Falling back to SINE_WAVE."
			)
			move_mode = MoveMode.SINE_WAVE


func _physics_process(delta: float) -> void:
	_time += delta

	# --- MOVEMENT -----------------------------------------------
	match move_mode:
		MoveMode.SINE_WAVE:
			_move_sine_wave()
		MoveMode.PATH_FOLLOW:
			_move_path_follow(delta)

	# --- SPIN (optional) ----------------------------------------
	if spin_enabled:
		rotation_degrees += spin_speed * delta


## =================================================================
## SINE WAVE movement.
## Uses sin() to produce smooth, continuous back-and-forth motion.
## The trap oscillates between (_origin - travel_distance) and
## (_origin + travel_distance) along the chosen axis.
## =================================================================
func _move_sine_wave() -> void:
	var offset: float = sin(_time * move_speed) * travel_distance
	match move_axis:
		MoveAxis.HORIZONTAL:
			position.x = _origin.x + offset
			position.y = _origin.y
		MoveAxis.VERTICAL:
			position.x = _origin.x
			position.y = _origin.y + offset


## =================================================================
## PATH FOLLOW movement.
## Advances the PathFollow2D progress, which moves this node along
## the Path2D curve automatically.
## =================================================================
func _move_path_follow(delta: float) -> void:
	if _path_follow:
		_path_follow.progress += path_speed * delta


## =================================================================
## DAMAGE
## Connect the Area2D "body_entered" signal to this function.
## =================================================================
func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		body.take_damage(damage, instant_kill)
