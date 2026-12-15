extends Node

var airship_scene = preload("res://Scenes/Assignment2/airship.tscn")
var tank_scene = preload("res://Scenes/Assignment2/tank.tscn")

func _on_timer_timeout():
	if randi() % 5 > 3:
		spawn_airship()
	else:
		spawn_tank()

func spawn_airship():
	var new_airship = airship_scene.instantiate() as Area2D
	new_airship.position = $Marker2D.global_position + Vector2(0, randi_range(-100, 100))
	add_child(new_airship)

func spawn_tank():
	var new_tank = tank_scene.instantiate() as CharacterBody2D
	new_tank.position = $Marker2D.global_position + Vector2(0, randi_range(-100, 100)) + Vector2(0, 1000)
	add_child(new_tank)
