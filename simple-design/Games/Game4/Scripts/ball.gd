extends RigidBody2D


# Called when the node enters the scene tree for the first time.
func _ready():
	var ball_material = PhysicsMaterial.new()
	
	# Set the bounce
	ball_material.bounce = 0.6
	ball_material.friction = 0.1
	physics_material_override = ball_material
