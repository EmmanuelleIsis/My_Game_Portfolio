extends CanvasLayer

@onready var pause_title: Label = $CenterContainer/VBoxContainer/PauseTitle
@onready var resume_button: Button = $CenterContainer/VBoxContainer/ResumeButton
@onready var exit_button: Button = $CenterContainer/VBoxContainer/ExitButton


func _ready() -> void:
	resume_button.pressed.connect(_on_resume_pressed)
	exit_button.pressed.connect(_on_exit_pressed)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return

	if visible:
		if not _is_game_completed():
			_resume_game()
	else:
		_open_menu()

	get_viewport().set_input_as_handled()


func _open_menu() -> void:
	var game_completed := _is_game_completed()
	pause_title.text = "COURSE COMPLETED" if game_completed else "PAUSED"
	resume_button.visible = not game_completed
	visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if game_completed:
		exit_button.grab_focus()
	else:
		resume_button.grab_focus()


func _resume_game() -> void:
	if _is_game_completed():
		return

	get_tree().paused = false
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_resume_pressed() -> void:
	_resume_game()


func _on_exit_pressed() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://Scenes/portfolio_menu.tscn") # Use your exact portfolio scene path



func _is_game_completed() -> bool:
	return not get_tree().get_nodes_in_group("game_completed").is_empty()
