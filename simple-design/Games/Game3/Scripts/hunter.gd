
extends CharacterBody3D

signal player_caught

enum State {
	IDLE,
	WALKING,
	CHASING,
	ATTACKING,
	END
}

# ==================================================
# STATE
# ==================================================

@export_group("Hunter State")
@export var current_state: State = State.IDLE
@export var hunt_started: bool = false

var hunt_stopped := false
var nav_ready := false
var _attack_finished := false


# ==================================================
# TEST CONFIGURATION
# ==================================================

@export_group("Test Configuration")
@export var enable_player_detection := true
@export var enable_safe_zone := true
@export var enable_attack := true
@export var debug_navigation := false


# ==================================================
# DETECTION
# ==================================================

@export_group("Detection")
@export var player: Node3D
@export var sight_range := 15.0
@export var field_of_view := 110.0
@export var eye_height := 1.2
@export var player_eye_height := 0.45
@export var detection_requires_line_of_sight := true


# ==================================================
# SAFE ZONES
# ==================================================

@export_group("Safe Zones")
@export var safe_zone: Area3D
@export var safe_zones: Array[Area3D] = []
@export var randomize_safe_zone := true

var player_inside_safe_zone := false


# ==================================================
# CHASE
# ==================================================

@export_group("Chasing")
@export var chase_speed := 5.0
@export var chase_update_interval := 0.2
@export var chase_target_threshold := 0.2

var chase_update_timer := 0.0
var last_chase_target_position := Vector3.ZERO


# ==================================================
# ATTACK
# ==================================================

@export_group("Attack")
@export var attack_range := 1.2
@export var attack_duration := 2.5

var attack_timer := 0.0
var attack_uses_animation_signal := false


# ==================================================
# PATROL
# ==================================================

@export_group("Patrol")
@export var waypoints: Array[Marker3D] = []
@export var walk_speed := 2.0
@export var wait_time := 0.0

var current_waypoint_index := -1
var wait_timer := 0.0
var is_waiting := false
var target_position := Vector3.ZERO


# ==================================================
# RANDOM IDLE
# ==================================================

@export_group("Random Idle")
@export var random_idle_min_interval := 10.0
@export var random_idle_max_interval := 24.0
@export var random_idle_duration := 3.0

var random_idle_timer := 0.0
var random_idle_remaining := 0.0


# ==================================================
# HUNT START
# ==================================================

@export_group("Hunt Start")
@export var auto_start_delay := 1.5

var start_timer := 0.0


# ==================================================
# MOVEMENT
# ==================================================

@export_group("Movement")
@export var turn_speed := 8.0
@export var accel_speed := 14.0
@export var face_positive_z := true
@export var direct_movement_fallback := true

var gravity: float = ProjectSettings.get_setting(
	"physics/3d/default_gravity"
)


# ==================================================
# ANIMATION
# ==================================================

@export_group("Animation")

@onready var hunter_animator: HunterAnimator = get_node_or_null(
	"HunterAnimator"
) as HunterAnimator

var animation_player: AnimationPlayer

var idle_animation: StringName = &"Idle"
var walking_animation: StringName = &"Walking"
var running_animation: StringName = &"Running"

# Correct animation name from AnimationPlayer.
var attack_animation: StringName = &"Attack"

var current_animation: StringName = &""


# ==================================================
# INTERNAL
# ==================================================

var game_over_label: Label
var nav_agent: NavigationAgent3D

var _direct_target_position := Vector3.ZERO
var _using_direct_movement := false


# ==================================================
# READY
# ==================================================

func _ready() -> void:
	randomize()
	add_to_group("hunters")

	_setup_animation_controller()
	_add_visibility_light()
	_setup_navigation_agent()
	_discover_safe_zones()

	if animation_player != null:
		_validate_animations()

		if not animation_player.animation_finished.is_connected(
			_on_animation_finished
		):
			animation_player.animation_finished.connect(
				_on_animation_finished
			)
	else:
		push_warning("HUNTER: AnimationPlayer was not found.")

	if enable_attack:
		create_game_over_hud()

	current_state = State.IDLE
	start_timer = auto_start_delay

	await get_tree().physics_frame

	_try_initialize_navigation()

	if hunt_started and not hunt_stopped:
		start_hunt()


# ==================================================
# ANIMATION CONTROLLER SETUP
# ==================================================

func _setup_animation_controller() -> void:
	if hunter_animator == null:
		push_error(
			"HUNTER: HunterAnimator node was not found. "
			+ "Check the Hunter scene hierarchy."
		)
		return

	animation_player = hunter_animator.anim_player

	if animation_player == null:
		push_error(
			"HUNTER: HunterAnimator could not find AnimationPlayer."
		)
		return

	if debug_navigation:
		print(
			"HUNTER: AnimationPlayer found: ",
			animation_player.get_path()
		)


func _validate_animations() -> void:
	if animation_player == null:
		return

	var required_animations: Array[StringName] = [
		idle_animation,
		walking_animation,
		running_animation,
		attack_animation
	]

	for animation_name in required_animations:
		if not animation_player.has_animation(animation_name):
			push_warning(
				"HUNTER: Missing animation: ",
				animation_name
			)
		elif debug_navigation:
			print(
				"HUNTER: Found animation: ",
				animation_name
			)


func play_hunter_animation(animation_name: StringName) -> void:
	if animation_player == null:
		return

	if not animation_player.has_animation(animation_name):
		return

	if (
		animation_player.current_animation == animation_name
		and animation_player.is_playing()
	):
		current_animation = animation_name
		return

	current_animation = animation_name
	animation_player.play(animation_name)


# ==================================================
# NAVIGATION AGENT
# ==================================================

func _setup_navigation_agent() -> void:
	nav_agent = get_node_or_null(
		"NavigationAgent3D"
	) as NavigationAgent3D

	if nav_agent == null:
		nav_agent = NavigationAgent3D.new()
		nav_agent.name = "NavigationAgent3D"
		add_child(nav_agent)

	nav_agent.path_desired_distance = 0.35
	nav_agent.target_desired_distance = 0.5
	nav_agent.path_max_distance = 1.5
	nav_agent.radius = 0.35
	nav_agent.debug_enabled = debug_navigation


# ==================================================
# NAVIGATION
# ==================================================

func _try_initialize_navigation() -> bool:
	if nav_agent == null:
		return false

	var map_rid := nav_agent.get_navigation_map()

	if not map_rid.is_valid():
		nav_ready = false
		return false

	if NavigationServer3D.map_get_iteration_id(map_rid) <= 0:
		nav_ready = false
		return false

	nav_ready = true
	return true


func prepare_level_navigation(map_rid: RID) -> bool:
	if nav_agent == null:
		_setup_navigation_agent()

	if not map_rid.is_valid():
		push_error("HUNTER: Invalid navigation map.")
		return false

	nav_ready = false
	nav_agent.set_navigation_map(map_rid)

	for attempt in range(180):
		if not is_inside_tree():
			return false

		if NavigationServer3D.map_get_iteration_id(map_rid) > 0:
			nav_ready = true

			if debug_navigation:
				print("HUNTER: Level navigation map ready.")

			if hunt_started and not hunt_stopped:
				if current_state == State.CHASING:
					if player != null and is_instance_valid(player):
						_set_navigation_target(player.global_position)
				else:
					_begin_patrol()

			return true

		await get_tree().physics_frame

	push_error("HUNTER: Navigation map synchronization timed out.")
	return false


func _set_navigation_target(world_target: Vector3) -> bool:
	_direct_target_position = world_target
	_using_direct_movement = false

	if nav_agent == null:
		_using_direct_movement = direct_movement_fallback
		return false

	var map_rid := nav_agent.get_navigation_map()

	if not map_rid.is_valid():
		nav_ready = false
		_using_direct_movement = direct_movement_fallback
		return false

	if NavigationServer3D.map_get_iteration_id(map_rid) <= 0:
		nav_ready = false
		_using_direct_movement = direct_movement_fallback
		return false

	nav_ready = true

	var closest_point := NavigationServer3D.map_get_closest_point(
		map_rid,
		world_target
	)

	nav_agent.target_position = closest_point

	return true


func _navigation_has_path() -> bool:
	if nav_agent == null or not nav_ready:
		return false

	var map_rid := nav_agent.get_navigation_map()

	if not map_rid.is_valid():
		return false

	if NavigationServer3D.map_get_iteration_id(map_rid) <= 0:
		return false

	return not nav_agent.is_navigation_finished()


func _get_movement_target(fallback_position: Vector3) -> Vector3:
	if _using_direct_movement or not _navigation_has_path():
		return fallback_position

	return nav_agent.get_next_path_position()


# ==================================================
# PHYSICS
# ==================================================

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	if not nav_ready:
		_try_initialize_navigation()

	if hunt_stopped:
		_stop_horizontal_movement(delta)
		move_and_slide()
		return

	if not hunt_started:
		start_timer -= delta

		if start_timer <= 0.0:
			start_hunt()

	if (
		hunt_started
		and enable_player_detection
		and current_state != State.ATTACKING
		and current_state != State.END
		and current_state != State.CHASING
		and player != null
		and is_instance_valid(player)
		and can_see_player()
	):
		_begin_chasing()

	match current_state:
		State.IDLE:
			handle_idle_state(delta)

		State.WALKING:
			handle_walking_state(delta)

		State.CHASING:
			handle_chasing_state(delta)

		State.ATTACKING:
			handle_attacking_state(delta)

		State.END:
			velocity.x = 0.0
			velocity.z = 0.0

	move_and_slide()


func _stop_horizontal_movement(delta: float) -> void:
	velocity.x = move_toward(
		velocity.x,
		0.0,
		accel_speed * delta
	)

	velocity.z = move_toward(
		velocity.z,
		0.0,
		accel_speed * delta
	)


func _move_toward_world_position(
	world_target: Vector3,
	speed: float,
	delta: float
) -> bool:
	var direction := world_target - global_position
	direction.y = 0.0

	if direction.length() <= 0.35:
		_stop_horizontal_movement(delta)
		return false

	direction = direction.normalized()

	var desired_velocity := direction * speed

	velocity.x = move_toward(
		velocity.x,
		desired_velocity.x,
		accel_speed * delta
	)

	velocity.z = move_toward(
		velocity.z,
		desired_velocity.z,
		accel_speed * delta
	)

	rotate_towards(direction, delta)

	return true


# ==================================================
# IDLE
# ==================================================

func handle_idle_state(delta: float) -> void:
	_stop_horizontal_movement(delta)
	play_hunter_animation(idle_animation)

	if not hunt_started:
		return

	if enable_player_detection and can_see_player():
		_begin_chasing()
	elif not waypoints.is_empty():
		_begin_patrol()


# ==================================================
# PATROL
# ==================================================

func _begin_patrol() -> void:
	if not hunt_started or hunt_stopped:
		return

	if waypoints.is_empty():
		current_state = State.IDLE
		return

	current_state = State.WALKING
	is_waiting = false
	wait_timer = 0.0

	_find_nearest_waypoint()


func handle_walking_state(delta: float) -> void:
	if not hunt_started:
		current_state = State.IDLE
		return

	if enable_player_detection and can_see_player():
		_begin_chasing()
		return

	if is_waiting:
		is_waiting = false

	if waypoints.is_empty():
		current_state = State.IDLE
		play_hunter_animation(idle_animation)
		return

	var next_position := _get_movement_target(target_position)

	var moved := _move_toward_world_position(
		next_position,
		walk_speed,
		delta
	)

	if not moved:
		_reach_waypoint()
		return

	play_hunter_animation(walking_animation)


func _reach_waypoint() -> void:
	if waypoints.is_empty():
		current_state = State.IDLE
		return

	set_next_waypoint()


func _find_nearest_waypoint() -> void:
	var valid_waypoints: Array[Marker3D] = []

	for waypoint in waypoints:
		if is_instance_valid(waypoint):
			valid_waypoints.append(waypoint)

	waypoints = valid_waypoints

	if waypoints.is_empty():
		current_state = State.IDLE
		return

	var nearest_index := 0
	var nearest_distance := INF

	for i in range(waypoints.size()):
		var distance := global_position.distance_to(
			waypoints[i].global_position
		)

		if distance < nearest_distance:
			nearest_distance = distance
			nearest_index = i

	current_waypoint_index = nearest_index
	target_position = waypoints[nearest_index].global_position

	_set_navigation_target(target_position)


func set_next_waypoint() -> void:
	var valid_waypoints: Array[Marker3D] = []

	for waypoint in waypoints:
		if is_instance_valid(waypoint):
			valid_waypoints.append(waypoint)

	waypoints = valid_waypoints

	if waypoints.is_empty():
		current_state = State.IDLE
		return

	if current_waypoint_index < 0:
		current_waypoint_index = 0
	else:
		current_waypoint_index = (
			current_waypoint_index + 1
		) % waypoints.size()

	target_position = waypoints[
		current_waypoint_index
	].global_position

	_set_navigation_target(target_position)


func _schedule_random_idle() -> void:
	random_idle_timer = randf_range(
		maxf(random_idle_min_interval, 0.0),
		maxf(random_idle_min_interval, random_idle_max_interval)
	)

	random_idle_remaining = 0.0


# ==================================================
# CHASE
# ==================================================

func _begin_chasing() -> void:
	if player == null or not is_instance_valid(player):
		return

	if enable_safe_zone and is_player_in_any_safe_zone():
		return

	current_state = State.CHASING
	hunt_started = true
	is_waiting = false

	random_idle_remaining = 0.0
	chase_update_timer = 0.0
	last_chase_target_position = player.global_position

	_set_navigation_target(player.global_position)

	play_hunter_animation(running_animation)

	if debug_navigation:
		print("HUNTER: CHASING PLAYER.")


func start_chase(target_player: Node3D = null) -> void:
	if target_player != null:
		player = target_player

	hunt_started = true
	hunt_stopped = false

	if player == null or not is_instance_valid(player):
		push_warning("HUNTER: start_chase called without a player.")
		return

	_try_initialize_navigation()

	if can_see_player():
		_begin_chasing()


func handle_chasing_state(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return_to_patrol()
		return

	if enable_safe_zone and is_player_in_any_safe_zone():
		return_to_patrol()
		return

	if enable_player_detection and not can_see_player():
		return_to_patrol()
		return

	var to_player := player.global_position - global_position
	to_player.y = 0.0

	var distance := to_player.length()

	if enable_attack and distance <= attack_range:
		_stop_horizontal_movement(delta)

		if distance > 0.01:
			rotate_towards(to_player.normalized(), delta)

		start_attack()
		return

	chase_update_timer -= delta

	if (
		chase_update_timer <= 0.0
		or last_chase_target_position.distance_to(
			player.global_position
		) >= chase_target_threshold
	):
		_set_navigation_target(player.global_position)

		last_chase_target_position = player.global_position
		chase_update_timer = chase_update_interval

	var next_position := _get_movement_target(
		player.global_position
	)

	var moved := _move_toward_world_position(
		next_position,
		chase_speed,
		delta
	)

	if moved:
		play_hunter_animation(running_animation)
	else:
		_stop_horizontal_movement(delta)
		play_hunter_animation(idle_animation)


func return_to_patrol() -> void:
	if hunt_stopped:
		return

	if enable_safe_zone and is_player_in_any_safe_zone():
		current_state = State.WALKING
		_stop_horizontal_movement(0.1)
		_begin_patrol()
		return

	current_state = State.WALKING
	is_waiting = false
	wait_timer = 0.0

	chase_update_timer = 0.0
	last_chase_target_position = Vector3.ZERO

	_find_nearest_waypoint()

	if waypoints.is_empty():
		current_state = State.IDLE
		play_hunter_animation(idle_animation)
		return

	play_hunter_animation(walking_animation)


# ==================================================
# ATTACK
# ==================================================

func start_attack() -> void:
	if current_state == State.ATTACKING:
		return

	if current_state == State.END:
		return

	current_state = State.ATTACKING

	velocity.x = 0.0
	velocity.z = 0.0

	_attack_finished = false
	attack_uses_animation_signal = false

	if (
		animation_player != null
		and is_instance_valid(animation_player)
		and animation_player.has_animation(attack_animation)
	):
		attack_uses_animation_signal = true

		var attack_clip := animation_player.get_animation(
			attack_animation
		)

		attack_timer = maxf(
			attack_clip.length + 0.5,
			0.5
		)

		# Play the correctly named Attack animation.
		animation_player.play(attack_animation)
		current_animation = attack_animation

		if debug_navigation:
			print(
				"HUNTER: Playing attack animation: ",
				attack_animation
			)

	else:
		attack_timer = maxf(attack_duration, 0.1)

		push_warning(
			"HUNTER: Animation 'Attack' not found. "
			+ "Using timer fallback."
		)


func handle_attacking_state(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0

	if not enable_attack:
		return_to_patrol()
		return

	if enable_safe_zone and is_player_in_any_safe_zone():
		return_to_patrol()
		return

	attack_timer -= delta

	if attack_timer <= 0.0:
		finish_attack()


func _on_animation_finished(anim_name: StringName) -> void:
	if current_state != State.ATTACKING:
		return

	if anim_name == attack_animation:
		if debug_navigation:
			print("HUNTER: Attack animation finished.")

		finish_attack()


func finish_attack() -> void:
	if current_state != State.ATTACKING or _attack_finished:
		return

	if enable_safe_zone and is_player_in_any_safe_zone():
		return_to_patrol()
		return

	_attack_finished = true
	current_state = State.END
	velocity = Vector3.ZERO

	if animation_player != null:
		animation_player.stop()

	if player != null and is_instance_valid(player):
		for node in player.find_children(
			"*",
			"VisualInstance3D",
			true,
			false
		):
			(node as VisualInstance3D).visible = false

		disable_player_collisions(player)
		player.set_process(false)
		player.set_physics_process(false)

	show_game_over()
	player_caught.emit()


func disable_player_collisions(node: Node) -> void:
	for child in node.get_children():
		if child is CollisionShape3D:
			child.disabled = true
		elif child is CollisionPolygon3D:
			child.disabled = true

		disable_player_collisions(child)


# ==================================================
# DETECTION
# ==================================================

func can_see_player() -> bool:
	if player == null or not is_instance_valid(player):
		return false

	if enable_safe_zone and is_player_in_any_safe_zone():
		return false

	if global_position.distance_to(player.global_position) > sight_range:
		return false

	var direction := player.global_position - global_position
	direction.y = 0.0

	if direction.length_squared() < 0.001:
		return true

	direction = direction.normalized()

	var forward := -global_transform.basis.z

	if face_positive_z:
		forward = global_transform.basis.z

	forward.y = 0.0

	if forward.length_squared() < 0.001:
		return true

	forward = forward.normalized()

	var angle := rad_to_deg(
		acos(
			clampf(
				forward.dot(direction),
				-1.0,
				1.0
			)
		)
	)

	if angle > field_of_view * 0.5:
		return false

	if not detection_requires_line_of_sight:
		return true

	var eye_position := global_position + Vector3.UP * eye_height
	var player_position := player.global_position + Vector3.UP * player_eye_height

	var query := PhysicsRayQueryParameters3D.create(
		eye_position,
		player_position
	)

	query.exclude = [get_rid()]
	query.collision_mask = 0xFFFFFFFF

	var result := get_world_3d().direct_space_state.intersect_ray(query)

	if result.is_empty():
		return true

	var collider := result.get("collider") as Node

	if collider == player:
		return true

	return collider != null and player.is_ancestor_of(collider)


# ==================================================
# SAFE ZONES
# ==================================================

func _discover_safe_zones() -> void:
	var discovered: Array[Area3D] = []

	for node in get_tree().get_nodes_in_group("safe_zones"):
		if node is Area3D and is_instance_valid(node):
			discovered.append(node)

	for zone in safe_zones:
		if is_instance_valid(zone) and not discovered.has(zone):
			discovered.append(zone)

	if safe_zone != null and is_instance_valid(safe_zone):
		if not discovered.has(safe_zone):
			discovered.append(safe_zone)

	safe_zones = discovered

	if safe_zones.is_empty():
		enable_safe_zone = false

		push_warning(
			"HUNTER: No safe zones found in group 'safe_zones'."
		)
		return

	enable_safe_zone = true

	if randomize_safe_zone:
		safe_zone = safe_zones.pick_random()
	else:
		safe_zone = safe_zones[0]

	_setup_safe_zone()

	if debug_navigation:
		print(
			"HUNTER: Found ",
			safe_zones.size(),
			" safe zones."
		)


func assign_safe_zones(zones: Array[Area3D]) -> void:
	safe_zones.clear()

	for zone in zones:
		if is_instance_valid(zone):
			safe_zones.append(zone)

	if safe_zones.is_empty():
		safe_zone = null
		enable_safe_zone = false
		return

	enable_safe_zone = true

	if randomize_safe_zone:
		safe_zone = safe_zones.pick_random()
	else:
		safe_zone = safe_zones[0]

	_setup_safe_zone()


func _setup_safe_zone() -> void:
	for zone in safe_zones:
		if not is_instance_valid(zone):
			continue

		zone.monitoring = true

		if player is PhysicsBody3D:
			zone.collision_mask |= player.collision_layer

	if safe_zone != null and is_instance_valid(safe_zone):
		safe_zone.monitoring = true


func is_player_in_any_safe_zone() -> bool:
	if player == null or not is_instance_valid(player):
		return false

	if not (player is PhysicsBody3D):
		return false

	for zone in safe_zones:
		if not is_instance_valid(zone):
			continue

		if zone.overlaps_body(player):
			return true

	if safe_zone != null and is_instance_valid(safe_zone):
		if safe_zone.overlaps_body(player):
			return true

	return false


func is_player_in_safe_zone() -> bool:
	return is_player_in_any_safe_zone()


# ==================================================
# ROTATION
# ==================================================

func rotate_towards(direction: Vector3, delta: float) -> void:
	if direction.length_squared() < 0.001:
		return

	var desired_yaw: float

	if face_positive_z:
		desired_yaw = atan2(direction.x, direction.z)
	else:
		desired_yaw = atan2(-direction.x, -direction.z)

	global_rotation.y = lerp_angle(
		global_rotation.y,
		desired_yaw,
		clampf(turn_speed * delta, 0.0, 1.0)
	)


# ==================================================
# CONFIGURATION
# ==================================================

func configure_for_game(
	target_player: Node3D,
	protected_zone: Area3D,
	patrol_points: Array[Marker3D],
	all_safe_zones: Array[Area3D] = []
) -> void:
	player = target_player

	if not all_safe_zones.is_empty():
		assign_safe_zones(all_safe_zones)

	elif protected_zone != null:
		safe_zone = protected_zone

		if not safe_zones.has(protected_zone):
			safe_zones.append(protected_zone)

		enable_safe_zone = true
		_setup_safe_zone()

	else:
		_discover_safe_zones()

	enable_player_detection = player != null
	enable_attack = true

	if not patrol_points.is_empty():
		waypoints = patrol_points

	if enable_attack and game_over_label == null:
		create_game_over_hud()

	if debug_navigation:
		print("HUNTER: Configured. Player=", player)
		print("HUNTER: Patrol points=", waypoints.size())
		print("HUNTER: Safe zones=", safe_zones.size())

	if hunt_started and not hunt_stopped:
		if can_see_player():
			_begin_chasing()
		else:
			_begin_patrol()


# ==================================================
# START / STOP
# ==================================================

func start_hunt() -> void:
	hunt_stopped = false
	hunt_started = true
	start_timer = 0.0

	if not nav_ready:
		_try_initialize_navigation()

	if (
		enable_player_detection
		and player != null
		and is_instance_valid(player)
		and can_see_player()
	):
		_begin_chasing()

	elif not waypoints.is_empty():
		_begin_patrol()

	else:
		current_state = State.IDLE
		play_hunter_animation(idle_animation)

	if debug_navigation:
		print("HUNTER: Hunt started. State=", current_state)


func stop_hunt() -> void:
	hunt_started = false
	hunt_stopped = true
	current_state = State.IDLE
	is_waiting = false
	start_timer = 0.0
	random_idle_remaining = 0.0

	velocity.x = 0.0
	velocity.z = 0.0

	play_hunter_animation(idle_animation)


# ==================================================
# MODEL / LIGHT
# ==================================================

func _add_visibility_light() -> void:
	if get_node_or_null("HunterVisibilityLight") != null:
		return

	var light := OmniLight3D.new()
	light.name = "HunterVisibilityLight"
	light.position.y = 1.25
	light.light_color = Color(1.0, 0.78, 0.62)
	light.light_energy = 1.5
	light.omni_range = 9.0
	light.shadow_enabled = false

	add_child(light)


# ==================================================
# GAME OVER HUD
# ==================================================

func create_game_over_hud() -> void:
	if game_over_label != null:
		return

	var canvas := CanvasLayer.new()
	canvas.name = "GameHUD"
	add_child(canvas)

	game_over_label = Label.new()
	game_over_label.name = "GameOverLabel"
	game_over_label.text = "GAME OVER\nYou were killed."
	game_over_label.set_anchors_preset(Control.PRESET_CENTER)
	game_over_label.position = Vector2(-250, -80)
	game_over_label.size = Vector2(500, 160)
	game_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_over_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	game_over_label.add_theme_font_size_override("font_size", 40)
	game_over_label.add_theme_color_override("font_color", Color.RED)
	game_over_label.visible = false

	canvas.add_child(game_over_label)


func show_game_over() -> void:
	if game_over_label == null:
		create_game_over_hud()

	game_over_label.visible = true
