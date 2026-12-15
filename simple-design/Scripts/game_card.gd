extends Control

@export var title: String = "Game Title"
@export_multiline var description: String = "A short description of the game and controls."
@export var thumbnail_texture: Texture2D
@export_file("*.tscn") var game_scene_path: String = ""

@onready var thumbnail_rect: TextureRect = %Thumbnail
@onready var title_label: Label = %GameTitle
@onready var desc_label: Label = %GameDescription
@onready var play_button: Button = %PlayButton

func _ready() -> void:
	title_label.text = title
	desc_label.text = description
	if thumbnail_texture:
		thumbnail_rect.texture = thumbnail_texture
	play_button.pressed.connect(_on_play_pressed)

func _on_play_pressed() -> void:
	if game_scene_path != "":
		get_tree().change_scene_to_file(game_scene_path)
	else:
		push_warning("No game scene assigned to " + title)
