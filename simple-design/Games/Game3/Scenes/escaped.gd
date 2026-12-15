
extends Node3D

# ==================================================
# REFERENCES
# ==================================================

@onready var message_label: Label3D = get_node_or_null(
	"WelcomeSign/Message"
) as Label3D

# ==================================================
# SETTINGS
# ==================================================

@export_group("Ending Sequence")
@export var initial_delay: float = 2.0
@export var typing_speed: float = 0.055
@export var message_display_time: float = 3.0
@export var pause_between_messages: float = 1.8
@export var final_message_time: float = 2.0

@export_group("UI Appearance")
@export var panel_color: Color = Color(0.015, 0.02, 0.035, 0.88)
@export var accent_color: Color = Color(0.35, 0.9, 0.65, 1.0)
@export var text_color: Color = Color(0.95, 0.97, 1.0, 1.0)

# ==================================================
# ENDING MESSAGES
# ==================================================

const MESSAGES: Array[String] = [
	"CONGRATULATIONS!\n\nYou are among the few who escaped the Hunter.",
	"",
	"You thought it was over?\n\nYou were only escaping the beginning...",
	"",
	"Beyond these trees lies a forest\nwhere things far worse than the Hunter roam.",
	"",
	"They have been waiting for you.",
	"",
	"GOOD LUCK ESCAPING."
]

# ==================================================
# UI REFERENCES
# ==================================================

var ending_ui: CanvasLayer
var background: ColorRect
var main_panel: PanelContainer
var heading_label: Label
var story_label: Label
var footer_label: Label

var ending_started: bool = false

# ==================================================
# READY
# ==================================================

func _ready() -> void:
	if message_label == null:
		push_error(
			"Ending Scene: Could not find WelcomeSign/Message Label3D."
		)
		return

	_setup_3d_message()
	_build_ending_ui()

	message_label.text = ""
	story_label.text = ""

	await get_tree().create_timer(initial_delay).timeout

	await _play_ending_sequence()


# ==================================================
# CONFIGURE 3D WELCOME SIGN
# ==================================================

func _setup_3d_message() -> void:
	message_label.visible = true
	message_label.text = ""
	message_label.modulate = Color.WHITE
	message_label.outline_size = 12
	message_label.outline_modulate = Color(0.0, 0.0, 0.0, 0.9)

# ==================================================
# BUILD ENDING UI
# ==================================================

func _build_ending_ui() -> void:
	ending_ui = CanvasLayer.new()
	ending_ui.name = "EndingHUD"
	ending_ui.layer = 10
	add_child(ending_ui)

	# Main panel.
	main_panel = PanelContainer.new()
	main_panel.set_anchors_preset(Control.PRESET_CENTER)
	main_panel.position = Vector2(-430, -170)
	main_panel.size = Vector2(860, 340)
	ending_ui.add_child(main_panel)

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = panel_color
	panel_style.border_color = Color(
		accent_color.r,
		accent_color.g,
		accent_color.b,
		0.65
	)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(16)
	panel_style.set_content_margin_all(30)

	main_panel.add_theme_stylebox_override(
		"panel",
		panel_style
	)

	# Vertical layout.
	var layout := VBoxContainer.new()
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_theme_constant_override("separation", 24)
	main_panel.add_child(layout)

	# Small heading.
	heading_label = Label.new()
	heading_label.text = "HIDE AND GET OUT"
	heading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading_label.add_theme_font_size_override("font_size", 22)
	heading_label.add_theme_color_override(
		"font_color",
		accent_color
	)
	layout.add_child(heading_label)

	# Story text.
	story_label = Label.new()
	story_label.text = ""
	story_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	story_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	story_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_label.custom_minimum_size = Vector2(760, 150)
	story_label.add_theme_font_size_override("font_size", 27)
	story_label.add_theme_color_override(
		"font_color",
		text_color
	)
	story_label.add_theme_color_override(
		"font_shadow_color",
		Color.BLACK
	)
	story_label.add_theme_constant_override("shadow_offset_x", 2)
	story_label.add_theme_constant_override("shadow_offset_y", 2)
	layout.add_child(story_label)

	# Footer.
	footer_label = Label.new()
	footer_label.text = "YOUR STORY CONTINUES..."
	footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_label.add_theme_font_size_override("font_size", 14)
	footer_label.add_theme_color_override(
		"font_color",
		Color(0.65, 0.7, 0.78, 1.0)
	)
	layout.add_child(footer_label)


# ==================================================
# PLAY ENDING SEQUENCE
# ==================================================

func _play_ending_sequence() -> void:
	if ending_started:
		return

	ending_started = true

	for index in range(MESSAGES.size()):
		var current_message: String = MESSAGES[index]

		# Empty entries create dramatic pauses.
		if current_message.is_empty():
			await get_tree().create_timer(
				pause_between_messages
			).timeout
			continue

		await _type_message(current_message)

		# Keep the last message visible.
		if index < MESSAGES.size() - 1:
			await get_tree().create_timer(
				message_display_time
			).timeout

	# Final warning remains visible.
	footer_label.text = "THE END... FOR NOW."

	await get_tree().create_timer(
		final_message_time
	).timeout


# ==================================================
# TYPEWRITER EFFECT
# ==================================================

func _type_message(message: String) -> void:
	story_label.text = ""
	message_label.text = ""

	for index in range(message.length()):
		var character := message.substr(index, 1)

		story_label.text += character
		message_label.text += character

		await get_tree().create_timer(
			typing_speed
		).timeout


# ==================================================
# OPTIONAL CLEANUP
# ==================================================

func _exit_tree() -> void:
	ending_started = false
