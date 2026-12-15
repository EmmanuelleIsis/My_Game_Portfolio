extends Node

var click_player: AudioStreamPlayer
const CLICK_SOUND := preload("res://Assets/SFX/mixkit-select-click-1109.wav") # Replace with your SFX path

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS # Works even while paused!
	click_player = AudioStreamPlayer.new()
	click_player.stream = CLICK_SOUND
	click_player.volume_db = -4.0
	add_child(click_player)
	
	# Automatically attach click SFX to every button currently in the scene & any added later
	get_tree().node_added.connect(_on_node_added)
	_connect_existing_buttons(get_tree().root)

func _connect_existing_buttons(node: Node) -> void:
	for child in node.get_children():
		if child is BaseButton:
			child.pressed.connect(_play_click)
		_connect_existing_buttons(child)

func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		node.pressed.connect(_play_click)

func _play_click() -> void:
	if click_player.stream:
		click_player.play()
