
extends CharacterBody3D


# ==================================================
# CAMERA
# ==================================================

@export_group("Camera")

@export var mouse_sensitivity := 0.0008
@export var camera_tilt_min := -35.0
@export var camera_tilt_max := 25.0


# ==================================================
# MOVEMENT
# ==================================================

@export_group("Movement")

@export var walk_speed := 25.0
@export var run_speed := 35.0

@export var rotation_speed := 12.0

@export var acceleration := 26.0
@export var deceleration := 32.0

@export var jump_impulse := 13.5
@export var gravity_multiplier := 1.35


# ==================================================
# ANIMATIONS
# ==================================================

@export_group("Animations")

@export var animation_blend := 0.3
@export var walk_animation_speed := 1.0
@export var run_animation_speed := 2.25


# ==================================================
# HAZARDS & RESPAWN
# ==================================================

@export_group("Hazards & Respawn")

@export var fall_death_y_level := -10.0


# ==================================================
# NODE REFERENCES
# ==================================================

@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D

# AnimationPlayer is inside the Node child in your Scene Tree.
@onready var anim_player: AnimationPlayer = get_node_or_null(
    "AnimationPlayer"
) as AnimationPlayer

@onready var skeleton: Skeleton3D = $Skeleton3D


# ==================================================
# PHYSICS
# ==================================================

var gravity: float
var spawn_position: Vector3

var player_animator: PlayerAnimator


# ==================================================
# INITIALIZATION
# ==================================================

func _ready() -> void:

	add_to_group("player")

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	spawn_position = global_position

	gravity = (
		ProjectSettings.get_setting(
            "physics/3d/default_gravity"
		) * gravity_multiplier
	)

	floor_max_angle = deg_to_rad(60.0)
	floor_stop_on_slope = true
	floor_snap_length = 0.4
	floor_block_on_wall = true

	if spring_arm:
		spring_arm.add_excluded_object(get_rid())

	# Initialize animation controller.

	if anim_player == null:
		push_error("AnimationPlayer not found. Check Node/AnimationPlayer.")
		return

	player_animator = PlayerAnimator.new()
	add_child(player_animator)

	player_animator.setup(
		anim_player,
		animation_blend,
		walk_animation_speed,
		run_animation_speed,
		jump_impulse,
		gravity
	)


# ==================================================
# CAMERA INPUT
# ==================================================

func _unhandled_input(event: InputEvent) -> void:

	if event.is_action_pressed("ui_accept"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion:

		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:

			# Camera horizontal rotation.

			camera_pivot.rotation.y -= (
				event.relative.x * mouse_sensitivity
			)

			# Camera vertical rotation.

			camera_pivot.rotation.x -= (
				event.relative.y * mouse_sensitivity
			)

			camera_pivot.rotation.x = clamp(
				camera_pivot.rotation.x,
				deg_to_rad(camera_tilt_min),
				deg_to_rad(camera_tilt_max)
			)


# ==================================================
# PHYSICS PROCESS
# ==================================================

func _physics_process(delta: float) -> void:

	# FALL DETECTION

	if global_position.y < fall_death_y_level:
		respawn()
		return


	# GRAVITY

	if not is_on_floor():

		velocity.y -= gravity * delta

	elif velocity.y < 0.0:

		velocity.y = -0.1


	# JUMP

	if Input.is_action_just_pressed("jump") and is_on_floor():

		velocity.y = jump_impulse


	# MOVEMENT INPUT

	var input_dir := Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
        "move_backward"
	)


	# SPRINTING

	var is_sprinting := (
		Input.is_action_pressed("run")
		and Input.is_action_pressed("move_forward")
	)

	var current_speed := (
		run_speed if is_sprinting else walk_speed
	)


	# CAMERA-RELATIVE MOVEMENT

	var direction := Vector3.ZERO
	var local_direction := Vector3.ZERO

	if camera_pivot:

		var camera_forward := -camera_pivot.global_basis.z
		var camera_right := camera_pivot.global_basis.x

		camera_forward.y = 0.0
		camera_right.y = 0.0

		camera_forward = camera_forward.normalized()
		camera_right = camera_right.normalized()

		direction = (
			camera_right * input_dir.x
			- camera_forward * input_dir.y
		).normalized()


	# SMOOTH MOVEMENT

	var horizontal_velocity := Vector3(
		velocity.x,
		0.0,
		velocity.z
	)

	var target_velocity := direction * current_speed

	var movement_rate := (
		acceleration
		if direction.length() > 0.01
		else deceleration
	)

	horizontal_velocity = horizontal_velocity.move_toward(
		target_velocity,
		movement_rate * delta
	)

	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z


	# CHARACTER VISUAL ROTATION

	if direction.length() > 0.01 and skeleton:

		local_direction = global_basis.inverse() * direction

		var target_angle := atan2(
			local_direction.x,
			local_direction.z
		)

		var turn_weight := 1.0 - exp(-rotation_speed * delta)

		skeleton.rotation.y = lerp_angle(
			skeleton.rotation.y,
			target_angle,
			turn_weight
		)


	# APPLY PHYSICS MOVEMENT

	move_and_slide()


	# UPDATE ANIMATIONS

	if player_animator:

		player_animator.update_animation(
			is_on_floor(),
			velocity.y,
			Vector2(velocity.x, velocity.z).length(),
			is_sprinting
		)


# ==================================================
# RESPAWN
# ==================================================

func respawn() -> void:

	global_position = spawn_position

	velocity = Vector3.ZERO

	if player_animator:

		player_animator.current_anim = ""
		player_animator.play_animation("Idle")
