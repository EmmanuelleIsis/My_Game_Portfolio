extends Node3D

@export var boulder_scene: PackedScene = preload("res://Games/Game1/scenes/boulder.tscn")
@export var spawn_interval: float = 7.5
@export var warning_duration: float = 1.5

var timer: float = 0.0
var warning_started := false

@onready var warning_label: Label3D = $WarningLabel

func _ready() -> void:
	warning_label.hide()

func _process(delta: float) -> void:
	timer += delta

	var warning_start_time := maxf(spawn_interval - warning_duration, 0.0)
	if not warning_started and timer >= warning_start_time:
		warning_started = true
		warning_label.show()

	if timer >= spawn_interval:
		timer = 0.0
		warning_started = false
		warning_label.hide()
		spawn_boulder()

func spawn_boulder() -> void:
	if boulder_scene:
		var boulder := boulder_scene.instantiate() as RigidBody3D
		get_parent().add_child(boulder)
		boulder.global_position = global_position
