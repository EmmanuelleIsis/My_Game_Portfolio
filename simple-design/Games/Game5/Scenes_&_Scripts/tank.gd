extends CharacterBody2D
class_name Tank  

const SPEED = 100.0

@onready var main_game = get_node("/root/MainGame")  
@onready var sprite = $Tank  

func _physics_process(delta):
	if not is_on_floor():
		velocity += get_gravity() * delta

	var direction = -1
	if direction:
		velocity.x = direction * SPEED

	move_and_slide()

	if position.x < -50:
		main_game.remove_heart()  
		queue_free()  

func take_damage():
	queue_free()  
