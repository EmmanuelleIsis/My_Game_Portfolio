extends Node2D
class_name MainGame

var player = null

@onready var laser_container = $LaserContainer
@onready var bomb_container = $BombContainer
@onready var heart_container = $Hearts

var remaining_hearts: int

func _ready():
	# Get the player node
	player = get_node_or_null("Player")

	if player:
		# Connect signals to the CORRECT functions
		player.laser_shoot.connect(_on_player_laser_shoot)
		player.bomb_dropped.connect(_on_player_bomb_dropped)

	# Count hearts at start
	remaining_hearts = heart_container.get_child_count()


func remove_heart():
	if remaining_hearts > 0:
		var heart_to_remove = heart_container.get_child(remaining_hearts - 1)
		if heart_to_remove:
			heart_to_remove.queue_free()

		remaining_hearts -= 1

	# Lose condition
	if remaining_hearts == 0:
		get_tree().quit()


func _on_player_laser_shoot(laser_scene, location):
	var laser = laser_scene.instantiate()
	laser.global_position = location
	laser_container.add_child(laser)


func _on_player_bomb_dropped(bomb_scene, location):
	var bomb = bomb_scene.instantiate()
	bomb.global_position = location
	bomb_container.add_child(bomb)
