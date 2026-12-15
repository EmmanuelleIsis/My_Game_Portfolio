extends Node

var airship_scene = preload("res://Games/Game5/Scenes_&_Scripts/airship.tscn")
var tank_scene = preload("res://Games/Game5/Scenes_&_Scripts/tank.tscn")

@onready var spawn_marker = $SpawnMarker

func _on_timer_timeout():
	if randi() % 10 > 3:
		spawn_airship()
	else:
		spawn_tank()

func spawn_airship():
	var new_airship = airship_scene.instantiate() as Area2D
	new_airship.position = spawn_marker.global_position + Vector2(0, randi_range(-100, 100))
	add_child(new_airship)

func spawn_tank():
	var new_tank = tank_scene.instantiate() as CharacterBody2D
	new_tank.position = spawn_marker.global_position + Vector2(0, 1000)
	add_child(new_tank)
