extends Control
class_name InstructionsPopup

var instructions_text: String = ""

var dimmer: ColorRect
var instructions_panel: PanelContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	dimmer = ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.0, 0.0, 0.0, 0.68)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	dimmer.hide()
	add_child(dimmer)

	instructions_panel = PanelContainer.new()
	instructions_panel.set_anchors_preset(Control.PRESET_CENTER)
	instructions_panel.position = Vector2(-300, -180)
	instructions_panel.size = Vector2(600, 360)
	instructions_panel.hide()
	add_child(instructions_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	instructions_panel.add_child(margin)

	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 16)
	margin.add_child(contents)

	var title := Label.new()
	title.text = "LEVEL INSTRUCTIONS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	contents.add_child(title)

	var instructions := Label.new()
	instructions.text = instructions_text
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instructions.size_flags_vertical = Control.SIZE_EXPAND_FILL
	instructions.add_theme_font_size_override("font_size", 17)
	contents.add_child(instructions)

	var close_button := Button.new()
	close_button.text = "Close"
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(_close_instructions)
	contents.add_child(close_button)

	var instructions_button := Button.new()
	instructions_button.text = "Instructions"
	instructions_button.position = Vector2(24, 18)
	instructions_button.size = Vector2(140, 42)
	instructions_button.pressed.connect(_toggle_instructions)
	add_child(instructions_button)


func _toggle_instructions() -> void:
	if instructions_panel.visible:
		_close_instructions()
		return

	dimmer.show()
	instructions_panel.show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _input(event: InputEvent) -> void:
	if not instructions_panel.visible or not event.is_action_pressed("ui_cancel"):
		return

	_close_instructions()
	get_viewport().set_input_as_handled()


func _close_instructions() -> void:
	instructions_panel.hide()
	dimmer.hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
