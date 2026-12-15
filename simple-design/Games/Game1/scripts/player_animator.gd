
extends Node
class_name PlayerAnimator

var anim_player: AnimationPlayer

var animation_blend := 0.25
var walk_animation_speed := 1.0
var run_animation_speed := 1.15
var jump_animation_speed := 1.0
var fall_animation_speed := 1.0

var current_anim := ""


func setup(
	player_animation: AnimationPlayer,
	blend: float,
	walk_speed: float,
	run_speed: float,
	jump_impulse: float,
	gravity: float
) -> void:
	anim_player = player_animation

	animation_blend = blend
	walk_animation_speed = walk_speed
	run_animation_speed = run_speed

	if jump_impulse <= 0.0 or gravity <= 0.0:
		push_error("Jump impulse and gravity must be positive.")
		return

	var time_to_apex := jump_impulse / gravity
	if anim_player.has_animation("JumpingUp(1)"):
		var jump_animation := anim_player.get_animation("JumpingUp(1)")
		jump_animation_speed = jump_animation.length / time_to_apex

	if anim_player.has_animation("FallingToLanding(1)"):
		var fall_animation := anim_player.get_animation("FallingToLanding(1)")
		fall_animation_speed = fall_animation.length / time_to_apex

	play_animation("Idle")


func update_animation(
	is_on_ground: bool,
	vertical_velocity: float,
	horizontal_speed: float,
	is_sprinting: bool
) -> void:

	if not is_on_ground:

		if vertical_velocity > 0.0:
			play_animation("JumpingUp(1)")
		else:
			play_animation("FallingToLanding(1)")

	elif horizontal_speed > 0.5:

		if is_sprinting:
			play_animation("Running")
		else:
			play_animation("Walking(1)")

	else:
		play_animation("Idle")


func play_animation(anim_name: String) -> void:

	if not anim_player:
		return

	if current_anim == anim_name:
		return

	if not anim_player.has_animation(anim_name):
		push_warning("Animation not found: " + anim_name)
		return

	var was_airborne := (
		current_anim == "JumpingUp(1)"
		or current_anim == "FallingToLanding(1)"
	)
	var is_airborne := (
		anim_name == "JumpingUp(1)"
		or anim_name == "FallingToLanding(1)"
	)

	current_anim = anim_name

	match anim_name:
		"Walking(1)":
			anim_player.speed_scale = walk_animation_speed

		"Running":
			anim_player.speed_scale = run_animation_speed

		"JumpingUp(1)":
			anim_player.speed_scale = jump_animation_speed

		"FallingToLanding(1)":
			anim_player.speed_scale = fall_animation_speed

		_:
			anim_player.speed_scale = 1.0

	var blend_time := 0.1 if was_airborne or is_airborne else animation_blend
	anim_player.play(anim_name, blend_time)
