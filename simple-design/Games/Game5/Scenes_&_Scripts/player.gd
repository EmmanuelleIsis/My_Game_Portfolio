extends CharacterBody2D

signal laser_shoot(laser_scene, location)
signal bomb_dropped(bomb_scene, location)


@export var laser_scene: PackedScene

const SPEED := 300.0
const FIRE_COOLDOWN := 0.5

var can_shoot := true

@export var bomb_scene: PackedScene
const BOMB_COOLDOWN := 1.0
var can_drop_bomb := true

func _physics_process(delta):
	# 1. Handle Movement
	var direction: Vector2 = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if direction:
		velocity = direction * SPEED
	else:
		velocity = Vector2.ZERO

	move_and_slide()
	
	var screen_size = get_viewport().get_visible_rect().size
	position.x = clamp(position.x, 80, screen_size.x)
	
	# This keeps the player within your 1152x648 camera view
	var margin = 32 
	position.x = clamp(position.x, margin, 1152 - margin)
	position.y = clamp(position.y, margin, 648 - margin)

	# 3. Handle Shooting
	if Input.is_action_pressed("shoot") and can_shoot:
		shoot_laser()
	
	# Handle the bombing
	if Input.is_action_just_pressed("drop_bomb") and can_drop_bomb:
		drop_bomb()

func shoot_laser():
	can_shoot = false

	var laser = laser_scene.instantiate()
	# Ensure you have a Marker2D node named 'LaserSpawn' as a child of the player
	if has_node("LaserSpawn"):
		laser.global_position = $LaserSpawn.global_position
	else:
		laser.global_position = global_position
		
	laser.direction = Vector2.RIGHT # Adjust if your laser moves differently
	get_tree().current_scene.add_child(laser)

	await get_tree().create_timer(FIRE_COOLDOWN).timeout
	can_shoot = true
	
func drop_bomb():
		can_drop_bomb = false
		
		var bomb = bomb_scene.instantiate()
		bomb.global_position = $BombSpawn.global_position
		get_tree().current_scene.add_child(bomb)
		
		await get_tree().create_timer(BOMB_COOLDOWN).timeout
		can_drop_bomb = true
