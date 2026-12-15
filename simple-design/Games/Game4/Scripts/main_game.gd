extends Node2D

const BOARD_CENTER_X := 365.0
const BOARD_CENTER_Y := 340.0
const MOBILE_VIEW_ZOOM := Vector2(0.85, 0.85) # Increase to 1.0 if board looks small, or lower to 0.75 if tall

var score = 0
var peg_scene = preload("res://Games/Game4/Scenes/peg.tscn")
var stuck_time := 0.0
const STUCK_SPEED_THRESHOLD := 10.0
const STUCK_TIME_LIMIT := 2.0 
var ball_in_play = false
var launch_point: Vector2
var ball: RigidBody2D = null

var ball_scene = preload("res://Games/Game4/Scenes/Ball.tscn")


func _ready():
	_setup_mobile_viewport_framing()

	# Center the launch point
	launch_point = Vector2(BOARD_CENTER_X, 100)
	spawn_pegs()

	# Initialize score label
	$ScoreLabel.text = "Score: %d" % score
	
	create_ready_ball()


func _setup_mobile_viewport_framing() -> void:
	# 1. Center camera on the portrait Plinko board
	var cam := Camera2D.new()
	cam.position = Vector2(BOARD_CENTER_X, BOARD_CENTER_Y)
	cam.zoom = MOBILE_VIEW_ZOOM
	cam.enabled = true
	add_child(cam)

	# 2. Dark widescreen backdrop behind the mobile board
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -1
	add_child(bg_layer)

	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.08, 0.12, 1.0)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_layer.add_child(bg)


func _process(delta):
	if not ball_in_play or ball == null:
		return

	# Check ball speed
	var speed = ball.linear_velocity.length()

	if speed < STUCK_SPEED_THRESHOLD:
		stuck_time += delta
	else:
		stuck_time = 0.0

	# If stuck too long → recycle
	if stuck_time >= STUCK_TIME_LIMIT:
		create_ready_ball()
		stuck_time = 0.0


# The ball that will hang at the top of the scene
func create_ready_ball():
	if ball:
		ball.queue_free()

	ball = ball_scene.instantiate()
	add_child(ball)

	ball.global_position = launch_point
	ball.linear_velocity = Vector2.ZERO
	ball.angular_velocity = 0
	ball.gravity_scale = 0

	ball_in_play = false


# Scoring
func add_score(amount):
	score += amount
	$ScoreLabel.text = "Score: %d" % score


# Ball Launching
func _input(event):
	if get_tree().paused:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not ball_in_play:
			launch_ball(get_global_mouse_position())


func launch_ball(target_pos: Vector2):
	ball_in_play = true
	
	# reset stuck timer
	stuck_time = 0.0

	# Enable gravity so it starts falling
	ball.gravity_scale = 0.3

	# Horizontal influence only (never shoot upward)
	var x_force = clamp(target_pos.x - launch_point.x, -200, 200)
	ball.apply_central_impulse(Vector2(x_force, 0))


# Peg Spawning
func spawn_pegs():
	var total_rows = 5
	var spacing = 45
	var v_spacing = 50
	var start_y = 220

	var screen_center_x = BOARD_CENTER_X

	for i in range(total_rows):
		var count = 13 if (i % 2 == 0) else 14
		var row_width = (count - 1) * spacing
		var row_start_x = screen_center_x - (row_width / 2.0)

		for j in range(count):
			var new_peg = peg_scene.instantiate()
			new_peg.position = Vector2(
				row_start_x + j * spacing,
				start_y + i * v_spacing
			)
			add_child(new_peg)


# Signals from zones
func _on_green_zone_body_entered(body: Node2D) -> void:
	if body == ball:
		add_score(3)
		create_ready_ball()

func _on_orange_zone_1_body_entered(body: Node2D) -> void:
	if body == ball:
		add_score(-1)
		create_ready_ball()

func _on_orange_zone_2_body_entered(body: Node2D) -> void:
	if body == ball:
		add_score(-1)
		create_ready_ball()
