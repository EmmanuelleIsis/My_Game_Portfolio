extends AnimatableBody3D

@export var move_direction: Vector3 = Vector3(0, 1, 0)
@export var move_distance: float = 10.0
@export var travel_time: float = 3.0

func _ready() -> void:
	var start_pos := global_position
	var target_pos := start_pos + (move_direction.normalized() * move_distance)
	
	var tween := create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "global_position", target_pos, travel_time)
	tween.tween_property(self, "global_position", start_pos, travel_time)
