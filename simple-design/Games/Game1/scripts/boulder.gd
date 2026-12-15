extends RigidBody3D

func _ready():
	# If your collision shape/area is an Area3D child named Area3D:
	if has_node("Area3D"):
		$Area3D.body_entered.connect(_on_body_entered)
	else:
		body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node):
	if body.has_method("respawn"):
		body.respawn()
