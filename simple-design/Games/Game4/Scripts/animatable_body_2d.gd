extends AnimatableBody2D

@export var speed: float = 0.6
@export var amplitude: float = 200.0
var time: float = 0.0
var initial_x: float = 0.0


func _ready():
	initial_x = position.x
	
	var triangle_material = PhysicsMaterial.new()
	triangle_material.bounce = 0.6
	triangle_material.friction = 0.0
	physics_material_override = triangle_material	

func _physics_process(delta):
	time += delta
	# The sin() function creates a perfect loop from -1 to 1
	var movement = sin(time * speed) * amplitude
	position.x = initial_x + movement
