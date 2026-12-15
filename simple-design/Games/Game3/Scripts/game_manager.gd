
extends Node

const HUNTER_SCRIPT := preload("res://Games/Game3/Scripts/hunter.gd")

var _configuration_queued: bool = false
var _configured_hunters: Dictionary = {}


# ==================================================
# READY
# ==================================================

func _ready() -> void:
	if not get_tree().scene_changed.is_connected(_on_scene_changed):
		get_tree().scene_changed.connect(_on_scene_changed)

	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)

	_queue_scene_configuration()


# ==================================================
# SCENE CHANGES
# ==================================================

func _on_scene_changed(_scene: Node = null) -> void:
	var current := get_tree().current_scene
	if current == null or not current.scene_file_path.begins_with("res://Games/Game3/"):
		return
	_configured_hunters.clear()
	_queue_scene_configuration()


func _on_node_added(node: Node) -> void:
	var scene := get_tree().current_scene

	if scene == null:
		return

	if node != scene and not scene.is_ancestor_of(node):
		return

	if (
		node is CharacterBody3D
		or node is Area3D
		or node is Marker3D
	):
		_queue_scene_configuration()


# ==================================================
# QUEUE CONFIGURATION
# ==================================================

func _queue_scene_configuration() -> void:
	if _configuration_queued:
		return

	_configuration_queued = true
	call_deferred("_configure_current_scene")


# ==================================================
# CONFIGURE CURRENT SCENE
# ==================================================

func _configure_current_scene() -> void:
	# Allow the level's _ready() functions to finish first.
	await get_tree().process_frame

	var scene := get_tree().current_scene

	if scene == null:
		_configuration_queued = false
		return

	var players := _find_players(scene)
	var safe_zones := _find_safe_zones(scene)
	var waypoints := _find_waypoints(scene)

	var hunters := _nodes_in_group(scene, "hunters")

	for node in hunters:
		if not is_instance_valid(node):
			continue

		if not (node is CharacterBody3D):
			continue

		if node.get_script() != HUNTER_SCRIPT:
			continue

		# These Hunters are configured by their own level scripts.
		# Never overwrite their player, safe zones, or navigation setup.
		if node.is_in_group("level_managed_hunters"):
			continue

		var hunter := node as CharacterBody3D

		var player := _nearest_player(
			hunter,
			players
		)

		var safe_zone: Area3D = null

		if not safe_zones.is_empty():
			safe_zone = safe_zones[0]

		var hunter_id := hunter.get_instance_id()

		var signature := _configuration_signature(
			player,
			safe_zones,
			waypoints
		)

		# Avoid resetting patrol and chase configuration unnecessarily.
		if _configured_hunters.get(hunter_id, "") == signature:
			continue

		# Pass ALL safe zones to Hunter.
		hunter.call(
			"configure_for_game",
			player,
			safe_zone,
			waypoints,
			safe_zones
		)

		_configured_hunters[hunter_id] = signature

		if hunter.has_method("_try_initialize_navigation"):
			hunter.call("_try_initialize_navigation")

	_configuration_queued = false


# ==================================================
# CONFIGURATION SIGNATURE
# ==================================================

func _configuration_signature(
	player: Node3D,
	safe_zones: Array[Area3D],
	points: Array[Marker3D]
) -> String:

	var ids := PackedStringArray()

	if is_instance_valid(player):
		ids.append(str(player.get_instance_id()))
	else:
		ids.append("no_player")

	for zone in safe_zones:
		if is_instance_valid(zone):
			ids.append("zone_" + str(zone.get_instance_id()))

	for point in points:
		if is_instance_valid(point):
			ids.append("point_" + str(point.get_instance_id()))

	return ":".join(ids)


# ==================================================
# FIND PLAYERS
# ==================================================

func _find_players(scene: Node) -> Array[Node3D]:
	var players: Array[Node3D] = []

	for node in _nodes_in_group(scene, "players"):
		if node is Node3D:
			players.append(node as Node3D)

	# Fallback if the Player is not in the players group.
	if players.is_empty():
		var player := scene.find_child(
			"Player",
			true,
			false
		)

		if player is Node3D:
			players.append(player as Node3D)

			if not player.is_in_group("players"):
				player.add_to_group("players")

	return players


# ==================================================
# FIND SAFE ZONES
# ==================================================

func _find_safe_zones(scene: Node) -> Array[Area3D]:
	var safe_zones: Array[Area3D] = []

	for node in _nodes_in_group(scene, "safe_zones"):
		if node is Area3D:
			safe_zones.append(node as Area3D)

	# Fallback for a single SafeZone not yet assigned to a group.
	if safe_zones.is_empty():
		var safe_zone := scene.find_child(
			"SafeZone",
			true,
			false
		)

		if safe_zone is Area3D:
			safe_zones.append(safe_zone as Area3D)

			if not safe_zone.is_in_group("safe_zones"):
				safe_zone.add_to_group("safe_zones")

	return safe_zones


# ==================================================
# FIND PATROL WAYPOINTS
# ==================================================

func _find_waypoints(scene: Node) -> Array[Marker3D]:
	var waypoints: Array[Marker3D] = []

	var markers := scene.find_children(
		"*",
		"Marker3D",
		true,
		false
	)

	for node in markers:
		var marker := node as Marker3D

		if not is_instance_valid(marker):
			continue

		var parent := marker.get_parent()
		var belongs_to_waypoint_container := false

		var ancestor := parent

		while ancestor != null and ancestor != scene:
			if (
				ancestor.name == "Waypoints"
				or ancestor.is_in_group("hunter_waypoint_container")
			):
				belongs_to_waypoint_container = true
				break

			ancestor = ancestor.get_parent()

		if (
			marker.is_in_group("hunter_waypoints")
			or belongs_to_waypoint_container
		):
			waypoints.append(marker)

	# Keep waypoint order consistent.
	waypoints.sort_custom(
		func(a: Marker3D, b: Marker3D) -> bool:
			return str(a.get_path()) < str(b.get_path())
	)

	return waypoints


# ==================================================
# GROUP SEARCH
# ==================================================

func _nodes_in_group(
	scene: Node,
	group_name: String
) -> Array[Node]:

	var nodes: Array[Node] = []

	for node in get_tree().get_nodes_in_group(group_name):
		if node == scene or scene.is_ancestor_of(node):
			nodes.append(node)

	return nodes


# ==================================================
# FIND NEAREST PLAYER
# ==================================================

func _nearest_player(
	hunter: Node3D,
	players: Array[Node3D]
) -> Node3D:

	var nearest: Node3D = null
	var nearest_distance := INF

	for candidate in players:
		if not is_instance_valid(candidate):
			continue

		var distance := hunter.global_position.distance_squared_to(
			candidate.global_position
		)

		if distance < nearest_distance:
			nearest = candidate
			nearest_distance = distance

	return nearest
