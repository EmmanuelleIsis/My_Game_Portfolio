extends Area2D

@export var speed := 600.0
@export var damage := 1

var direction: Vector2 = Vector2.RIGHT
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

func _ready():
	sprite.play()

func _process(delta):
	position += direction * speed * delta

func _on_visible_on_screen_notifier_2d_screen_exited():
	queue_free()

func _on_body_entered(body):
	print("Laser hit:", body.name)  # Debugging log

	if body is Enemy:  # Only apply damage to enemies
		body.die()
		queue_free()  # Destroy the laser after hitting the airship

func _on_area_entered(area: Area2D) -> void:
	if area is Enemy:
		area.die() 
		queue_free()
