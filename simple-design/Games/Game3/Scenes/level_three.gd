
extends Node3D

const INSTRUCTIONS_POPUP_SCRIPT = preload("res://Games/Game3/Scripts/instructions_popup.gd")

# ==================================================
# LILY STATES
# ==================================================

enum LilyState {
	IDLE,
	WALK,
	RUN,
	FLOAT
}

# ==================================================
# REFERENCES
# ==================================================

@export_group("Characters")
@export var player: CharacterBody3D
@export var lily: CharacterBody3D
@export var hunter: CharacterBody3D

@export_group("Environment")
@export var floor_root: Node3D

@export_group("UI")
@export var dialogue: CanvasLayer

@export_group("Door")
@export var door: Node3D

# ==================================================
# LILY SETTINGS
# ==================================================

@export_group("Lily")
@export var interaction_distance: float = 2.5
@export var follow_distance: float = 1.4
@export var follow_speed: float = 1.8
@export var guide_speed: float = 2.8

# ==================================================
# STORY SETTINGS
# ==================================================

@export_group("Story")
@export var story_min_time: float = 15.0
@export var story_max_time: float = 25.0
@export var dialogue_duration: float = 6.0

# ==================================================
# HUNTER SETTINGS
# ==================================================

@export_group("Hunter Patrol")
@export var hunter_patrol_speed: float = 2.0
@export var patrol_point_count: int = 12
@export var hunter_min_wait_time: float = 1.0
@export var hunter_max_wait_time: float = 3.0

# ==================================================
# SAFE ZONE SETTINGS
# ==================================================

@export_group("Safe Zone")
@export var safe_zone_size: Vector3 = Vector3(4.0, 2.5, 4.0)
@export var safe_zone_height: float = 1.25
@export var safe_zone_green: Color = Color(0.1, 1.0, 0.15, 0.32)
@export var safe_zone_inactive: Color = Color(0.1, 0.35, 1.0, 0.18)
@export var safe_zone_emission_energy: float = 1.5
@export var safe_zone_relocation_delay: float = 2.0

var safe_zone: Area3D # Currently active/selected zone for the Hunter script.
var safe_zones: Array[Area3D] = []
var active_safe_zone: Area3D
var safe_zone_position: Vector3
var safe_zone_protected: bool = false

# ==================================================
# DOOR SETTINGS
# ==================================================

@export_group("Door Code")
@export var door_interaction_distance: float = 3.0
@export var correct_code: String = "1913"
@export_file("*.tscn") var next_scene: String = "res://Games/Game3/Scenes/escaped.tscn"

# ==================================================
# INTERNAL VARIABLES
# ==================================================

var navigation_agent: NavigationAgent3D
var hunter_navigation_agent: NavigationAgent3D

var hunter_patrol_points: Array[Marker3D] = []

var generated_nodes: Node3D
var navigation_region: NavigationRegion3D

var door_prompt: Label
var keypad_layer: CanvasLayer
var code_input: LineEdit
var keypad_message: Label

var keypad_open: bool = false
var is_talking: bool = false
var game_finished: bool = false

var dialogue_timer: float = 0.0
var story_timer: float = 0.0
var next_story_time: float = 20.0

var used_hints: Array[String] = []

var lily_guiding: bool = false
var lily_target_position: Vector3

const HUNTER_WARNING_DISTANCE: float = 18.0
const HUNTER_WARNING_RESET_DISTANCE: float = 20.0
const HUNTER_WARNING_REPEAT_SECONDS: float = 7.0

const EXIT_HINTS: Array[String] = [
	"Look for the final planetary clue near the exit.",
	"The four-digit escape code is connected to the number 1913.",
	"The escape code is 1913."
]

var hud: CanvasLayer
var status_label: Label
var hunter_indicator_label: Label
var fps_label: Label
var prompt_label: Label
var puzzle_panel: PanelContainer
var answer_input: LineEdit
var feedback_label: Label
var hint_button: Button
var restart_panel: PanelContainer

var hint_count: int = 0
var hunter_was_near: bool = false
var hunter_warning_cooldown: float = 0.0
var fps_timer: float = 0.0

# ==================================================
# PLANETARY HINTS
# ==================================================

const PLANETARY_HINTS: Array[String] = [
	"Mercury is the smallest planet, but its day lasts longer than its year.",
	"One planet rotates in the opposite direction to most planets. It is named after the Roman goddess of beauty.",
	"Only one known planet has liquid oceans on its surface and an atmosphere that supports life.",
	"Mars has a rusty appearance and is home to a volcano taller than any mountain on Earth.",
	"One giant planet has a storm that has lasted for centuries.",
	"Saturn's rings are made mostly of ice and rock, and the planet is less dense than water."
]

# ==================================================
# LILY STORIES
# ==================================================

const LILY_STORIES: Array[String] = [
	"Sometimes I wonder what the world looks like beyond these walls.",
	"I used to look at the stars and imagine that every planet held a different secret.",
	"People think the silence here is peaceful. It isn't.",
	"I remember looking up at the night sky. I always wondered what was waiting out there.",
	"Some secrets are hidden in places nobody thinks to look.",
	"Keep going. I have a feeling the answers are closer than you think."
]

# ==================================================
# READY
# ==================================================

func _ready() -> void:
	randomize()

	if player == null:
		player = get_node_or_null("Player") as CharacterBody3D

	if lily == null:
		lily = get_node_or_null("Ghost_Lily") as CharacterBody3D

	if hunter == null:
		hunter = get_node_or_null("Hunter") as CharacterBody3D

	if floor_root == null:
		floor_root = get_node_or_null("Floor_1") as Node3D

	if dialogue == null:
		dialogue = get_node_or_null("GhostDialogue") as CanvasLayer

	if door == null:
		door = get_node_or_null("Sketchfab_Scene") as Node3D

	if player == null:
		push_error("Level Three: Player reference is missing.")
		return

	if lily == null:
		push_error("Level Three: Lily reference is missing.")
		return

	if hunter == null:
		push_error("Level Three: Hunter reference is missing.")
		return

	hunter.add_to_group("level_managed_hunters")

	if not hunter.is_in_group("hunters"):
		hunter.add_to_group("hunters")

	if floor_root == null:
		push_error("Level Three: Floor_1 reference is missing.")
		return

	if dialogue == null:
		push_error("Level Three: GhostDialogue reference is missing.")
		return

	if door == null:
		push_error("Level Three: Door reference is missing.")
		return

	navigation_agent = lily.get_node_or_null(
		"NavigationAgent3D"
	) as NavigationAgent3D

	if navigation_agent == null:
		push_error("Lily needs a NavigationAgent3D child.")
		return

	generated_nodes = Node3D.new()
	generated_nodes.name = "GeneratedGameplay"
	add_child(generated_nodes)

	await get_tree().physics_frame

	navigation_region = _find_navigation_region(floor_root)

	if navigation_region == null:
		push_error("Floor_1 needs a NavigationRegion3D with a baked NavigationMesh.")
		return

	if navigation_region.navigation_mesh == null:
		push_error("Floor_1 NavigationRegion3D has no NavigationMesh.")
		return

	var navigation_map: RID = navigation_region.get_navigation_map()

	while (
		navigation_map.is_valid()
		and NavigationServer3D.map_get_iteration_id(navigation_map) == 0
	):
		await get_tree().physics_frame

	if not navigation_map.is_valid():
		push_error("Level Three navigation map is not ready.")
		return

	_create_hunter_patrol_points()
	_setup_existing_safe_zones()

	await _setup_hunter()

	if dialogue.has_method("hide_message"):
		dialogue.call("hide_message")

	_build_hud()
	_create_escape_puzzle()
	_schedule_next_story()

	if hunter.has_signal("player_caught"):
		if not hunter.is_connected("player_caught", _on_player_caught):
			hunter.connect("player_caught", _on_player_caught)

	if player.has_method("set_controls_enabled"):
		player.call("set_controls_enabled", true)

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ==================================================
# FIND NAVIGATION REGION
# ==================================================

func _find_navigation_region(root: Node) -> NavigationRegion3D:
	if root is NavigationRegion3D:
		return root as NavigationRegion3D

	for child in root.get_children():
		var result := _find_navigation_region(child)
		if result != null:
			return result

	return null


# ==================================================
# GET RANDOM NAVIGATION POSITION
# ==================================================

func _get_random_navigation_position() -> Vector3:
	if navigation_region == null:
		return Vector3.ZERO

	var nav_mesh := navigation_region.navigation_mesh

	if nav_mesh == null:
		return Vector3.ZERO

	var vertices := nav_mesh.get_vertices()

	if vertices.is_empty():
		return navigation_region.global_position

	var minimum := Vector3(INF, INF, INF)
	var maximum := Vector3(-INF, -INF, -INF)

	for vertex in vertices:
		var world_vertex := navigation_region.to_global(vertex)

		minimum.x = minf(minimum.x, world_vertex.x)
		minimum.z = minf(minimum.z, world_vertex.z)

		maximum.x = maxf(maximum.x, world_vertex.x)
		maximum.z = maxf(maximum.z, world_vertex.z)

	var navigation_map := navigation_region.get_navigation_map()

	if not navigation_map.is_valid():
		return navigation_region.global_position

	for attempt in range(40):
		var candidate := Vector3(
			randf_range(minimum.x, maximum.x),
			navigation_region.global_position.y,
			randf_range(minimum.z, maximum.z)
		)

		var closest := NavigationServer3D.map_get_closest_point(
			navigation_map,
			candidate
		)

		if closest.distance_to(candidate) < 1.5:
			return closest

	var random_index := randi_range(0, vertices.size() - 1)
	return navigation_region.to_global(vertices[random_index])


# ==================================================
# CREATE HUNTER PATROL POINTS
# ==================================================

func _create_hunter_patrol_points() -> void:
	hunter_patrol_points.clear()

	var points_container := Node3D.new()
	points_container.name = "HunterPatrolPoints"
	generated_nodes.add_child(points_container)

	for index in range(patrol_point_count):
		var point := Marker3D.new()
		point.name = "PatrolPoint_%02d" % index

		var point_position := _get_random_navigation_position()

		points_container.add_child(point)
		point.global_position = point_position

		hunter_patrol_points.append(point)

	print("Hunter patrol points created: ", hunter_patrol_points.size())


# ==================================================
# EXISTING SAFE ZONES: DISCOVER + GREEN GLOW
# ==================================================

func _setup_existing_safe_zones() -> void:
	safe_zones.clear()
	var container := get_node_or_null("SafeZones")
	if container == null:
		push_error("Level Three: expected a SafeZones node containing SafeZoneA-D.")
		return

	for zone_name in ["SafeZoneA", "SafeZoneB", "SafeZoneC", "SafeZoneD"]:
		var zone := container.get_node_or_null(zone_name) as Area3D
		if zone == null:
			push_warning("Level Three: missing Area3D: SafeZones/%s" % zone_name)
			continue
		safe_zones.append(zone)
		zone.monitoring = true
		zone.monitorable = true
		_apply_green_glow_recursive(zone)

	if safe_zones.is_empty():
		push_error("Level Three: no existing Area3D safe zones were found.")
		return

	safe_zone = safe_zones[0]
	active_safe_zone = safe_zone
	safe_zone_position = safe_zone.global_position
	print("Existing safe zones configured: ", safe_zones.size())


func _apply_green_glow_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			var surface_count := mesh_instance.mesh.get_surface_count()
			if surface_count > 0:
				for surface_index in range(surface_count):
					var source_material := mesh_instance.get_surface_override_material(surface_index)
					if source_material == null:
						source_material = mesh_instance.mesh.surface_get_material(surface_index)
					var glowing := _make_green_glow_material(source_material)
					mesh_instance.set_surface_override_material(surface_index, glowing)
			elif mesh_instance.material_override == null:
				mesh_instance.material_override = _make_green_glow_material(null)
		else:
			mesh_instance.material_override = _make_green_glow_material(mesh_instance.material_override)

	for child in node.get_children():
		_apply_green_glow_recursive(child)


func _make_green_glow_material(source: Material) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	if source is StandardMaterial3D:
		material = (source as StandardMaterial3D).duplicate() as StandardMaterial3D
	elif source is BaseMaterial3D:
		material = StandardMaterial3D.new()
		material.albedo_color = (source as BaseMaterial3D).albedo_color

	material.albedo_color = Color(0.08, 1.0, 0.12, 0.30)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = Color(0.05, 1.0, 0.08, 1.0)
	material.emission_energy_multiplier = safe_zone_emission_energy
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func _get_zone_collision_shape(zone: Area3D) -> CollisionShape3D:
	return _find_collision_shape_recursive(zone)


func _find_collision_shape_recursive(node: Node) -> CollisionShape3D:
	for child in node.get_children():
		if child is CollisionShape3D:
			return child as CollisionShape3D
		var nested := _find_collision_shape_recursive(child)
		if nested != null:
			return nested
	return null


# ==================================================
# WHOLE BODY SAFE ZONE CHECK
# ==================================================

func _is_character_fully_inside_safe_zone(
	character: CharacterBody3D,
	zone: Area3D
) -> bool:
	if character == null or zone == null:
		return false
	var safe_shape := _get_zone_collision_shape(zone)
	if safe_shape == null or safe_shape.shape == null:
		return false
	var body_shape := character.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if body_shape == null or body_shape.shape == null:
		return false

	var body_extents := Vector3.ZERO
	var body_basis := body_shape.global_transform.basis
	if body_shape.shape is CapsuleShape3D:
		var capsule := body_shape.shape as CapsuleShape3D
		var radius_scale := maxf(body_basis.x.length(), body_basis.z.length())
		body_extents.x = capsule.radius * radius_scale
		body_extents.z = capsule.radius * radius_scale
		body_extents.y = maxf(capsule.height * body_basis.y.length() * 0.5, body_extents.x)
	elif body_shape.shape is BoxShape3D:
		body_extents = (body_shape.shape as BoxShape3D).size * 0.5
	else:
		return false

	var local_center := safe_shape.to_local(body_shape.global_position)
	if safe_shape.shape is BoxShape3D:
		var safe_extents := (safe_shape.shape as BoxShape3D).size * 0.5
		return (
			absf(local_center.x) + body_extents.x <= safe_extents.x
			and absf(local_center.y) + body_extents.y <= safe_extents.y
			and absf(local_center.z) + body_extents.z <= safe_extents.z
		)
	if safe_shape.shape is SphereShape3D:
		var radius := (safe_shape.shape as SphereShape3D).radius
		return local_center.length() + body_extents.length() <= radius
	return false


func _find_shared_safe_zone() -> Area3D:
	for zone in safe_zones:
		if _is_character_fully_inside_safe_zone(player, zone) and _is_character_fully_inside_safe_zone(lily, zone):
			return zone
	return null


func _get_nearest_safe_zone_position(from_position: Vector3) -> Vector3:
	if safe_zones.is_empty():
		return from_position
	var nearest := safe_zones[0]
	var best_distance := from_position.distance_squared_to(nearest.global_position)
	for zone in safe_zones:
		var distance := from_position.distance_squared_to(zone.global_position)
		if distance < best_distance:
			best_distance = distance
			nearest = zone
	return nearest.global_position


# ==================================================
# SAFE ZONE PROTECTION
# ==================================================

func _update_safe_zone(_delta: float) -> void:
	if player == null or lily == null or hunter == null:
		return
	if not is_instance_valid(player) or not is_instance_valid(lily):
		return

	var shared_zone := _find_shared_safe_zone()
	var now_protected := shared_zone != null
	if now_protected:
		active_safe_zone = shared_zone
		safe_zone = shared_zone
		safe_zone_position = shared_zone.global_position
		# Update the Hunter's zone reference as the pair move between the four areas.
		hunter.set("safe_zone", shared_zone)
		hunter.set("enable_safe_zone", true)
	elif safe_zone_protected:
		hunter.set("enable_safe_zone", false)
	hunter.set("safe_zone", safe_zone)

	if now_protected != safe_zone_protected:
		safe_zone_protected = now_protected
		if now_protected:
			print("Safe zone activated: ", shared_zone.name, ". Player and Lily protected.")
		else:
			print("Safe zone protection ended.")

	if not now_protected:
		safe_zone_position = _get_nearest_safe_zone_position(lily.global_position)


# ==================================================
# HUNTER INITIALIZATION
# ==================================================

func _setup_hunter() -> void:
	if hunter == null or not is_instance_valid(hunter):
		push_error("Level Three: Hunter reference is invalid.")
		return

	if not hunter.is_node_ready():
		await hunter.ready

	hunter.add_to_group("level_managed_hunters")

	if not hunter.is_in_group("hunters"):
		hunter.add_to_group("hunters")

	hunter_navigation_agent = hunter.get_node_or_null(
		"NavigationAgent3D"
	) as NavigationAgent3D

	if hunter_navigation_agent == null:
		push_error("Level Three: Hunter needs a NavigationAgent3D child.")
		return

	if not hunter.has_method("configure_for_game"):
		push_error("Level Three: Hunter script needs configure_for_game().")
		return

	if navigation_region == null:
		push_error("Level Three: NavigationRegion3D is missing.")
		return

	var navigation_map: RID = navigation_region.get_navigation_map()

	if not navigation_map.is_valid():
		push_error("Level Three: Hunter navigation map is invalid.")
		return

	while (
		navigation_map.is_valid()
		and NavigationServer3D.map_get_iteration_id(navigation_map) == 0
	):
		await get_tree().physics_frame

	if not navigation_map.is_valid():
		push_error("Level Three: Hunter navigation map became invalid.")
		return

	hunter.set("waypoints", hunter_patrol_points)

	hunter.call(
		"configure_for_game",
		player,
		safe_zone,
		hunter_patrol_points
	)

	hunter.set("walk_speed", hunter_patrol_speed)
	hunter.set("chase_speed", 5.0)
	hunter.set(
		"wait_time",
		randf_range(hunter_min_wait_time, hunter_max_wait_time)
	)
	hunter.set("enable_player_detection", true)
	hunter.set("enable_attack", true)
	hunter.set("enable_safe_zone", false)
	hunter.set("safe_zone", safe_zone)

	await get_tree().physics_frame
	await get_tree().physics_frame

	if hunter.has_method("start_hunt"):
		hunter.call("start_hunt")
	else:
		push_error("Level Three: Hunter script is missing start_hunt().")


# ==================================================
# PHYSICS PROCESS
# ==================================================

func _physics_process(delta: float) -> void:
	if player == null or lily == null or game_finished:
		return

	_update_safe_zone(delta)
	_update_lily()
	_update_hunter_indicator(delta)


# ==================================================
# PROCESS
# ==================================================

func _process(delta: float) -> void:
	if game_finished:
		return

	_update_door_prompt()

	fps_timer += delta

	if fps_timer >= 0.5:
		fps_timer = 0.0

		if fps_label != null and is_instance_valid(fps_label):
			fps_label.text = "FPS: %d" % Engine.get_frames_per_second()

	if keypad_open:
		return

	if is_talking:
		dialogue_timer -= delta

		if dialogue_timer <= 0.0:
			is_talking = false
			dialogue_timer = 0.0

			if dialogue != null and dialogue.has_method("hide_message"):
				dialogue.call("hide_message")

		return

	_update_stories(delta)


# ==================================================
# INPUT - INTERACTION AND KEYPAD
# ==================================================

func _input(event: InputEvent) -> void:
	if game_finished:
		return

	# ESC closes the keypad first.
	if keypad_open:
		var cancel_pressed := event.is_action_pressed("ui_cancel")

		if event is InputEventKey:
			if event.pressed and not event.echo:
				cancel_pressed = cancel_pressed or event.keycode == KEY_ESCAPE

		if cancel_pressed:
			_close_keypad()
			get_viewport().set_input_as_handled()

		return

	# E opens the exit keypad or interacts with Lily.
	var interact_pressed := event.is_action_pressed("interact")

	if event is InputEventKey:
		if event.pressed and not event.echo:
			if event.keycode == KEY_E or event.physical_keycode == KEY_E:
				interact_pressed = true

	if not interact_pressed:
		return

	if _is_near_door():
		_open_keypad()
		get_viewport().set_input_as_handled()
		return

	if _is_near_lily():
		_give_random_hint()
		get_viewport().set_input_as_handled()


# ==================================================
# PAUSE MENU - ESC KEY
# ==================================================

func _unhandled_input(event: InputEvent) -> void:
	if game_finished:
		return

	# The keypad handles ESC in _input().
	if keypad_open:
		return

	if not event.is_action_pressed("ui_cancel"):
		return

	if player == null or not is_instance_valid(player):
		return

	if player.has_method("toggle_pause_menu"):
		player.call("toggle_pause_menu")
	else:
		push_warning(
			"Level Three: Player is missing toggle_pause_menu()."
		)

	get_viewport().set_input_as_handled()


# ==================================================
# LILY MOVEMENT AND GUIDANCE
# ==================================================

func _update_lily() -> void:
	if navigation_agent == null or lily == null or player == null:
		return

	if is_talking or keypad_open:
		_stop_lily()
		_set_lily_state(LilyState.FLOAT)
		return

	var hunter_is_chasing := false

	if hunter != null and is_instance_valid(hunter):
		hunter_is_chasing = int(hunter.get("current_state")) == 2

	if hunter_is_chasing and not safe_zone_protected:
		lily_guiding = true
		lily_target_position = safe_zone_position

		var distance_to_zone := _xz_distance(
			lily.global_position,
			lily_target_position
		)

		if distance_to_zone > 1.0:
			_set_lily_state(LilyState.RUN)
			navigation_agent.target_position = lily_target_position
			_move_lily_toward_target(guide_speed)
		else:
			_stop_lily()
			_set_lily_state(LilyState.IDLE)

		return

	lily_guiding = false

	var follow_target := player.global_position - (
		player.global_transform.basis.z * follow_distance
	)

	follow_target.y = lily.global_position.y

	var distance := _xz_distance(
		lily.global_position,
		follow_target
	)

	if distance <= follow_distance:
		_stop_lily()
		_set_lily_state(LilyState.IDLE)
	else:
		_set_lily_state(LilyState.WALK)
		navigation_agent.target_position = follow_target
		_move_lily_toward_target(follow_speed)


func _move_lily_toward_target(speed: float) -> void:
	if navigation_agent == null or lily == null:
		return

	var next_position := navigation_agent.get_next_path_position()
	var direction := next_position - lily.global_position
	direction.y = 0.0

	if direction.length() <= 0.05:
		lily.velocity.x = 0.0
		lily.velocity.z = 0.0
	else:
		direction = direction.normalized()
		lily.velocity.x = direction.x * speed
		lily.velocity.z = direction.z * speed

		lily.look_at(
			lily.global_position - direction,
			Vector3.UP
		)

	lily.move_and_slide()


func _stop_lily() -> void:
	if lily == null:
		return

	lily.velocity.x = 0.0
	lily.velocity.z = 0.0
	lily.move_and_slide()


func _set_lily_state(state: int) -> void:
	if lily != null and lily.has_method("change_state"):
		lily.call("change_state", state)


func _xz_distance(first: Vector3, second: Vector3) -> float:
	return Vector2(
		first.x - second.x,
		first.z - second.z
	).length()


# ==================================================
# LILY INTERACTION
# ==================================================

func _is_near_lily() -> bool:
	if player == null or lily == null:
		return false

	return player.global_position.distance_to(
		lily.global_position
	) <= interaction_distance


func _give_random_hint() -> void:
	if used_hints.size() >= 3:
		_show_lily_message(
			"I've already shared my three clues. Think carefully about what I've told you.",
			dialogue_duration
		)
		return

	var available_hints: Array[String] = []

	for hint in PLANETARY_HINTS:
		if not used_hints.has(hint):
			available_hints.append(hint)

	if available_hints.is_empty():
		return

	var selected_hint: String = available_hints.pick_random()
	used_hints.append(selected_hint)

	_show_lily_message(
		selected_hint,
		dialogue_duration
	)


# ==================================================
# AUTOMATIC LILY STORIES
# ==================================================

func _update_stories(delta: float) -> void:
	if is_talking or keypad_open:
		return

	story_timer += delta

	if story_timer >= next_story_time:
		story_timer = 0.0
		_schedule_next_story()

		_show_lily_message(
			LILY_STORIES.pick_random(),
			dialogue_duration
		)


func _schedule_next_story() -> void:
	next_story_time = randf_range(
		story_min_time,
		story_max_time
	)


# ==================================================
# LILY DIALOGUE
# ==================================================

func _show_lily_message(message: String, duration: float) -> void:
	if is_talking:
		return

	is_talking = true
	dialogue_timer = duration

	_set_lily_state(LilyState.FLOAT)

	if dialogue != null and dialogue.has_method("show_hint"):
		dialogue.call("show_hint", message)


# ==================================================
# DOOR DISTANCE
# ==================================================

func _is_near_door() -> bool:
	if player == null or door == null:
		return false

	var player_position := Vector2(
		player.global_position.x,
		player.global_position.z
	)

	var door_position := Vector2(
		door.global_position.x,
		door.global_position.z
	)

	return player_position.distance_to(
		door_position
	) <= door_interaction_distance


# ==================================================
# DOOR PROMPT
# ==================================================

func _create_door_prompt() -> void:
	# The prompt is created by _build_hud().
	pass


func _update_door_prompt() -> void:
	if prompt_label == null or not is_instance_valid(prompt_label):
		return

	if not keypad_open and _is_near_door():
		prompt_label.text = "Press E to answer the escape question."
		prompt_label.show()
	else:
		prompt_label.hide()


# ==================================================
# LEVEL THREE HUD
# ==================================================

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.name = "LevelThreeHUD"
	hud.layer = 5
	add_child(hud)

	var instructions_popup = INSTRUCTIONS_POPUP_SCRIPT.new()
	instructions_popup.set("instructions_text", (
		"OBJECTIVE\n"
		+ "1. Stay with Lily and ask her for planetary clues.\n"
		+ "2. Watch for the Hunter indicator and move with Lily to the green safe zone.\n"
		+ "3. Reach the exit and answer the escape question with the four-digit code."
	))
	hud.add_child(instructions_popup)

	# Status information.
	status_label = Label.new()
	status_label.position = Vector2(24, 132)
	status_label.size = Vector2(1100, 40)
	status_label.add_theme_font_size_override("font_size", 18)
	status_label.add_theme_color_override("font_color", Color.WHITE)
	status_label.text = "Find Lily's planetary clues, avoid the Hunter, and reach the exit."
	hud.add_child(status_label)

	# Hunter warning.
	hunter_indicator_label = Label.new()
	hunter_indicator_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hunter_indicator_label.position = Vector2(-350, 210)
	hunter_indicator_label.size = Vector2(700, 36)
	hunter_indicator_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hunter_indicator_label.add_theme_font_size_override("font_size", 20)
	hunter_indicator_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.35, 0.25)
	)
	hunter_indicator_label.add_theme_color_override(
		"font_shadow_color",
		Color(0.0, 0.0, 0.0, 0.95)
	)
	hunter_indicator_label.add_theme_constant_override("shadow_offset_x", 2)
	hunter_indicator_label.add_theme_constant_override("shadow_offset_y", 2)
	hunter_indicator_label.hide()
	hud.add_child(hunter_indicator_label)

	# Controls.
	var controls := Label.new()
	controls.text = (
		"WASD / Arrows: Move    Mouse: Look    Space: Jump    "
		+ "E: Interact    Hold R: Look Behind    "
		+ "Click: Capture Mouse    ESC: Pause Menu"
	)
	controls.position = Vector2(24, 176)
	controls.size = Vector2(1400, 30)
	controls.add_theme_font_size_override("font_size", 16)
	controls.add_theme_color_override("font_color", Color.WHITE)
	controls.add_theme_color_override(
		"font_shadow_color",
		Color(0.0, 0.0, 0.0, 0.9)
	)
	controls.add_theme_constant_override("shadow_offset_x", 1)
	controls.add_theme_constant_override("shadow_offset_y", 1)
	hud.add_child(controls)

	# FPS counter.
	fps_label = Label.new()
	fps_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fps_label.position = Vector2(-250, 18)
	fps_label.size = Vector2(226, 28)
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.add_theme_font_size_override("font_size", 18)
	fps_label.add_theme_color_override(
		"font_color",
		Color(0.5, 1.0, 0.62)
	)
	hud.add_child(fps_label)

	# Crosshair.
	var crosshair := Label.new()
	crosshair.text = "+"
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = Vector2(-8, -14)
	crosshair.size = Vector2(16, 28)
	crosshair.add_theme_font_size_override("font_size", 24)
	crosshair.add_theme_color_override("font_color", Color.WHITE)
	hud.add_child(crosshair)

	# Interaction prompt.
	prompt_label = Label.new()
	prompt_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_label.position = Vector2(-360, -84)
	prompt_label.size = Vector2(720, 42)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 20)
	prompt_label.add_theme_color_override("font_color", Color.WHITE)
	prompt_label.add_theme_color_override(
		"font_shadow_color",
		Color.BLACK
	)
	prompt_label.add_theme_constant_override("shadow_offset_x", 2)
	prompt_label.add_theme_constant_override("shadow_offset_y", 2)
	prompt_label.hide()
	hud.add_child(prompt_label)


# ==================================================
# ESCAPE PUZZLE UI
# ==================================================

func _create_escape_puzzle() -> void:
	puzzle_panel = PanelContainer.new()
	puzzle_panel.name = "EscapePuzzlePanel"
	puzzle_panel.set_anchors_preset(Control.PRESET_CENTER)
	puzzle_panel.position = Vector2(-320, -190)
	puzzle_panel.size = Vector2(640, 380)
	puzzle_panel.hide()
	hud.add_child(puzzle_panel)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.045, 0.07, 0.97)
	panel_style.border_color = Color(0.25, 0.75, 0.55, 1.0)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(12)
	panel_style.set_content_margin_all(22)
	puzzle_panel.add_theme_stylebox_override("panel", panel_style)

	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 14)
	puzzle_panel.add_child(contents)

	var heading := Label.new()
	heading.text = "THE FINAL ESCAPE"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 26)
	heading.add_theme_color_override(
		"font_color",
		Color(0.45, 1.0, 0.72)
	)
	contents.add_child(heading)

	var question := Label.new()
	question.text = (
		"ESCAPE QUESTION\n"
		+ "What is the four-digit code that unlocks the final exit?\n"
		+ "Use Lily's planetary clues to help you."
	)
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.add_theme_font_size_override("font_size", 18)
	question.add_theme_color_override("font_color", Color.WHITE)
	contents.add_child(question)

	answer_input = LineEdit.new()
	answer_input.placeholder_text = "Enter the four-digit answer"
	answer_input.max_length = 4
	answer_input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	answer_input.add_theme_font_size_override("font_size", 22)
	answer_input.text_submitted.connect(_on_code_submitted)
	contents.add_child(answer_input)

	feedback_label = Label.new()
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback_label.add_theme_font_size_override("font_size", 16)
	feedback_label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.85, 0.45)
	)
	contents.add_child(feedback_label)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	contents.add_child(buttons)

	var submit_button := Button.new()
	submit_button.text = "ESCAPE"
	submit_button.custom_minimum_size = Vector2(120, 42)
	submit_button.pressed.connect(_submit_code)
	buttons.add_child(submit_button)

	hint_button = Button.new()
	hint_button.custom_minimum_size = Vector2(120, 42)
	hint_button.pressed.connect(_give_escape_hint)
	buttons.add_child(hint_button)

	var close_button := Button.new()
	close_button.text = "CLOSE"
	close_button.custom_minimum_size = Vector2(120, 42)
	close_button.pressed.connect(_close_keypad)
	buttons.add_child(close_button)

	_update_escape_hint_button()


# ==================================================
# HUNTER INDICATOR
# ==================================================

func _update_hunter_indicator(delta: float) -> void:
	if (
		hunter == null
		or not is_instance_valid(hunter)
		or player == null
		or not is_instance_valid(player)
		or hunter_indicator_label == null
		or not is_instance_valid(hunter_indicator_label)
		or status_label == null
		or not is_instance_valid(status_label)
	):
		return

	hunter_warning_cooldown = maxf(
		0.0,
		hunter_warning_cooldown - delta
	)

	var distance := player.global_position.distance_to(
		hunter.global_position
	)

	var hunter_is_chasing := int(hunter.get("current_state")) == 2

	if distance <= HUNTER_WARNING_DISTANCE:
		if not hunter_was_near or hunter_warning_cooldown <= 0.0:
			hunter_was_near = true
			hunter_warning_cooldown = HUNTER_WARNING_REPEAT_SECONDS

			hunter_indicator_label.text = (
				"WARNING: THE HUNTER IS %.0f METRES AWAY!" % distance
			)

			hunter_indicator_label.show()
			status_label.text = "Lily is guiding you. Get to the green safe zone!"

	elif distance >= HUNTER_WARNING_RESET_DISTANCE:
		hunter_was_near = false

		if not hunter_is_chasing:
			hunter_indicator_label.hide()


# ==================================================
# ESCAPE HINTS
# ==================================================

func _give_escape_hint() -> void:
	if hint_count >= EXIT_HINTS.size():
		feedback_label.text = "Lily has shared all three escape hints."
		return

	feedback_label.text = EXIT_HINTS[hint_count]
	hint_count += 1
	_update_escape_hint_button()


func _update_escape_hint_button() -> void:
	if hint_button != null and is_instance_valid(hint_button):
		hint_button.text = "Ask Lily (%d/3)" % hint_count


# ==================================================
# PLAYER CAUGHT
# ==================================================

func _on_player_caught() -> void:
	if game_finished:
		return

	game_finished = true
	keypad_open = false

	if puzzle_panel != null:
		puzzle_panel.hide()

	if prompt_label != null:
		prompt_label.hide()

	if status_label != null:
		status_label.text = "The Hunter caught you. Restart Level Three to try again."

	if player != null and player.has_method("set_controls_enabled"):
		player.call("set_controls_enabled", false)

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show_restart_panel()


func _show_restart_panel() -> void:
	if restart_panel != null and is_instance_valid(restart_panel):
		restart_panel.show()
		return

	if hud == null:
		return

	restart_panel = PanelContainer.new()
	restart_panel.set_anchors_preset(Control.PRESET_CENTER)
	restart_panel.position = Vector2(-220, -100)
	restart_panel.size = Vector2(440, 200)
	hud.add_child(restart_panel)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.06, 0.025, 0.03, 0.98)
	panel_style.border_color = Color(0.9, 0.2, 0.2, 1.0)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(12)
	panel_style.set_content_margin_all(20)
	restart_panel.add_theme_stylebox_override("panel", panel_style)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	restart_panel.add_child(layout)

	var message := Label.new()
	message.text = "YOU WERE CAUGHT\nTry again?"
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.add_theme_font_size_override("font_size", 24)
	message.add_theme_color_override(
		"font_color",
		Color(1.0, 0.35, 0.35)
	)
	layout.add_child(message)

	var restart_button := Button.new()
	restart_button.text = "RESTART LEVEL"
	restart_button.custom_minimum_size = Vector2(180, 44)
	restart_button.pressed.connect(_restart_level)
	layout.add_child(restart_button)


func _restart_level() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var error := get_tree().reload_current_scene()

	if error != OK:
		push_error("Could not restart Level Three. Error: %d" % error)


# ==================================================
# ESCAPE QUESTION / ANSWER
# ==================================================

func _open_keypad() -> void:
	if keypad_open or game_finished:
		return

	if puzzle_panel == null or answer_input == null:
		push_error("Level Three keypad has not been initialized.")
		return

	keypad_open = true
	puzzle_panel.show()
	prompt_label.hide()
	answer_input.text = ""
	feedback_label.text = ""

	if player != null and player.has_method("set_controls_enabled"):
		player.call("set_controls_enabled", false)

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	answer_input.grab_focus()

	_stop_lily()
	_set_lily_state(LilyState.FLOAT)


func _close_keypad() -> void:
	if not keypad_open:
		return

	keypad_open = false

	if puzzle_panel != null:
		puzzle_panel.hide()

	if player != null and player.has_method("set_controls_enabled"):
		player.call("set_controls_enabled", true)

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if is_talking:
		_set_lily_state(LilyState.FLOAT)
	else:
		_set_lily_state(LilyState.IDLE)


func _on_code_submitted(_submitted_text: String) -> void:
	_submit_code()


func _submit_code() -> void:
	if not keypad_open or game_finished:
		return

	if answer_input == null or feedback_label == null:
		return

	var entered_code := answer_input.text.strip_edges()

	if (
		entered_code.length() != correct_code.length()
		or not entered_code.is_valid_int()
	):
		feedback_label.text = "Enter exactly four digits."
		return

	if entered_code != correct_code:
		feedback_label.text = "Incorrect answer. Ask Lily for another clue."
		answer_input.select_all()
		return

	game_finished = true
	keypad_open = false

	if puzzle_panel != null:
		puzzle_panel.hide()

	if prompt_label != null:
		prompt_label.hide()

	if status_label != null:
		status_label.text = "ACCESS GRANTED. YOU ESCAPED!"

	if player != null and player.has_method("set_controls_enabled"):
		player.call("set_controls_enabled", false)

	if (
		hunter != null
		and is_instance_valid(hunter)
		and hunter.has_method("stop_hunt")
	):
		hunter.call("stop_hunt")

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var result := get_tree().change_scene_to_file(next_scene)

	if result != OK:
		game_finished = false

		if status_label != null:
			status_label.text = "The code was correct, but the escape scene could not load."

		push_error(
			"Could not load scene: %s (error %d)" % [next_scene, result]
		)

		if player != null and player.has_method("set_controls_enabled"):
			player.call("set_controls_enabled", true)
