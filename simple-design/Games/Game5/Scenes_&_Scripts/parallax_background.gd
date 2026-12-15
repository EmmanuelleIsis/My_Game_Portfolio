extends ParallaxBackground

@export var speed := 500 #  scrolling speed

func _process(delta):
	scroll_offset.x -= speed * delta  # Moves background leftward
