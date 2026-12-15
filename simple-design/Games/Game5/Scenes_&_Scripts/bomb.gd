extends RigidBody2D
class_name Bomb  

signal bomb_explode  

@export var explosion_radius := 100  
@export var fall_speed := 30.0  
@export var gravity_scale_factor := 0.3 
@export var rotation_speed := 0.30  

@onready var explosion_timer: Timer = $ExplosionTimer
@onready var explosion_area: Area2D = $ExplosionArea
@onready var sprite: Sprite2D = $Sprite2D  
@onready var animated_sprite: AnimatedSprite2D = $Explosion 

var exploded = false  

func _ready():
	gravity_scale = gravity_scale_factor  

	explosion_timer.start()  
	explosion_timer.timeout.connect(_on_explosion_timer_timeout)  

	animated_sprite.animation_finished.connect(_on_animated_sprite_2d_animation_finished)  

func _physics_process(delta):
	if not exploded:  
		linear_velocity.y += fall_speed * delta  
		rotation_degrees += rotation_speed * delta * 60  

func _on_explosion_timer_timeout():
	bomb_explode.emit()  
	trigger_death()  

func trigger_death():
	if exploded:
		return  

	exploded = true  

	gravity_scale = 0
	linear_velocity = Vector2.ZERO
	angular_velocity = 0  
	freeze = true  

	for body in explosion_area.get_overlapping_bodies():
		if body.is_in_group("Enemies"):  
			if body.has_method("take_damage"):
				body.take_damage()  
				
		elif body.is_in_group("Tank"):  
			if body.has_method("take_damage"):
				body.take_damage()  
				
			else:
				body.queue_free()  

	if sprite and animated_sprite:
		sprite.visible = false
		animated_sprite.visible = true
		animated_sprite.play("default")  
	else:
		push_error("Sprite2D or AnimatedSprite2D is missing from Bomb.tscn!")

func _on_animated_sprite_2d_animation_finished():
	queue_free()  
