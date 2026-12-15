extends Area2D
class_name Enemy  

@export var speed: float = 200.0
var direction: Vector2 = Vector2.LEFT
var health: int = 3  

@onready var main_game = get_node("/root/MainGame")  

func _ready():
	var tween_sprite = create_tween()
	tween_sprite.set_loops()
	tween_sprite.tween_property($Sprite2D, "position", Vector2(0,100), 2)
	tween_sprite.tween_property($Sprite2D, "position", Vector2(0,-100), 2)

	var tween_collision = create_tween()
	tween_collision.set_loops()
	tween_collision.tween_property($CollisionShape2D, "position", Vector2(0,100), 2)
	tween_collision.tween_property($CollisionShape2D, "position", Vector2(0,-100), 2)

func _physics_process(delta):
	position += direction * speed * delta

	if position.x < -50:
		main_game.remove_heart()  
		queue_free()  

func take_damage(amount := 1):
	health -= amount

	if health <= 0:
		trigger_death()

func trigger_death():
	$Sprite2D.visible = false
	$AnimatedSprite2D.visible = true
	$AnimatedSprite2D.play("default")

func _on_animated_sprite_2d_animation_finished():
	queue_free()  
	
func die():
	take_damage()  
