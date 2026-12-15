extends CanvasLayer

const PORTFOLIO_SCENE_PATH: String = "res://Scenes/portfolio_menu.tscn" # Update if your path differs

@onready var overlay: Control = %Overlay
@onready var resume_button: Button = %ResumeButton
@onready var restart_button: Button = %RestartButton
@onready var exit_button: Button = %ExitButton


var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	overlay.hide()
	resume_button.pressed.connect(_on_resume_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	exit_button.pressed.connect(_on_exit_pressed)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"): # ESC key by default
		# Do not open the pause menu while on the main portfolio screen
		var current := get_tree().current_scene
		if current and current.scene_file_path == PORTFOLIO_SCENE_PATH:
			return
		
		toggle_pause()
		get_viewport().set_input_as_handled()

func toggle_pause() -> void:
	if get_tree().paused:
		_on_resume_pressed()
	else:
		_previous_mouse_mode = Input.mouse_mode
		get_tree().paused = true
		overlay.show()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _on_resume_pressed() -> void:
	overlay.hide()
	get_tree().paused = false
	Input.mouse_mode = _previous_mouse_mode

func _on_restart_pressed() -> void:
	overlay.hide()
	get_tree().paused = false
	get_tree().reload_current_scene()

func _on_exit_pressed() -> void:
	overlay.hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(PORTFOLIO_SCENE_PATH)
