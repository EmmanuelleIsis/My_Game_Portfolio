extends Area3D

@onready var end_game_ui: CanvasLayer = $EndgameUI

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("player"):
		return

	add_to_group("game_completed")
	end_game_ui.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
