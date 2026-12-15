extends Label3D

@export var display_duration: float = 5.0
@export var fade_duration: float = 1.0

func _ready() -> void:
	show()
	
	# Wait for 5 seconds
	await get_tree().create_timer(display_duration).timeout
	
	# Smoothly fade alpha to 0 over 1 second, then hide
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, fade_duration)
	await tween.finished
	hide()
