
extends Node
class_name HunterAnimator

# ==================================================
# ANIMATION PLAYER
# ==================================================

@export_group("Animation Player")
@export var anim_player: AnimationPlayer

# ==================================================
# ANIMATION NAMES
# ==================================================

@export_group("Animation Names")

@export var idle_animation: StringName = &"Idle"
@export var walk_animation: StringName = &"Walking"
@export var chase_animation: StringName = &"Running"
@export var attack_animation: StringName = &"Attack"

# ==================================================
# SETTINGS
# ==================================================

@export_group("Animation Settings")

@export_range(0.0, 1.0, 0.05)
var crossfade_time: float = 0.2

@export var debug_animations: bool = true

# ==================================================
# INTERNAL STATE
# ==================================================

var current_animation: StringName = &""
var animations_ready: bool = false


# ==================================================
# READY
# ==================================================

func _ready() -> void:
	_find_animation_player()

	if anim_player == null:
		push_error(
			"HUNTER ANIMATOR: Could not find an AnimationPlayer."
		)
		return

	print(
		"HUNTER ANIMATOR: Available animations: ",
		anim_player.get_animation_list()
	)

	_validate_animations()
	animations_ready = true


# ==================================================
# FIND ANIMATION PLAYER
# ==================================================

func _find_animation_player() -> void:
	if anim_player != null and is_instance_valid(anim_player):
		return

	var root := get_parent()

	if root == null:
		return

	anim_player = root.find_child(
		"AnimationPlayer",
		true,
		false
	) as AnimationPlayer

	if anim_player == null:
		push_warning(
			"HUNTER ANIMATOR: AnimationPlayer was not found "
			+ "under the Hunter node."
		)


# ==================================================
# VALIDATE ANIMATIONS
# ==================================================

func _validate_animations() -> void:
	_check_animation(idle_animation)
	_check_animation(walk_animation)
	_check_animation(chase_animation)
	_check_animation(attack_animation)


func _check_animation(animation_name: StringName) -> bool:
	if anim_player == null:
		return false

	if not anim_player.has_animation(animation_name):
		push_warning(
			"HUNTER ANIMATOR: Missing animation: "
			+ String(animation_name)
		)
		return false

	if debug_animations:
		print(
			"HUNTER ANIMATOR: Found animation: ",
			animation_name
		)

	return true


# ==================================================
# PLAY ANIMATION
# ==================================================

func play_animation(animation_name: StringName) -> bool:
	if anim_player == null or not is_instance_valid(anim_player):
		_find_animation_player()

	if anim_player == null:
		push_error(
			"HUNTER ANIMATOR: AnimationPlayer is unavailable."
		)
		return false

	if not anim_player.has_animation(animation_name):
		push_warning(
			"HUNTER ANIMATOR: Cannot play missing animation: "
			+ String(animation_name)
		)
		return false

	# Do not restart an animation that is already playing.
	if (
		anim_player.current_animation == animation_name
		and anim_player.is_playing()
	):
		current_animation = animation_name
		return true

	current_animation = animation_name

	anim_player.play(
		animation_name,
		crossfade_time
	)

	if debug_animations:
		print(
			"HUNTER ANIMATOR: Playing ",
			animation_name
		)

	return true


# ==================================================
# IDLE
# ==================================================

func play_idle() -> void:
	play_animation(idle_animation)


# ==================================================
# WALKING
# ==================================================

func play_walk() -> void:
	play_animation(walk_animation)


# ==================================================
# CHASING
# ==================================================

func play_chase() -> void:
	play_animation(chase_animation)


# ==================================================
# ATTACK
# ==================================================

func play_attack() -> void:
	if not play_animation(attack_animation):
		push_warning(
			"HUNTER ANIMATOR: Attack animation could not start."
		)


# ==================================================
# STOP
# ==================================================

func stop_animation() -> void:
	if anim_player == null or not is_instance_valid(anim_player):
		return

	anim_player.stop()
	current_animation = &""


# ==================================================
# GET CURRENT ANIMATION
# ==================================================

func get_current_animation() -> StringName:
	if anim_player == null or not is_instance_valid(anim_player):
		return &""

	return anim_player.current_animation
