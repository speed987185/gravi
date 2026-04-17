
extends CanvasLayer

@onready var color_rect: ColorRect = ColorRect.new()
@onready var anim_player: AnimationPlayer = AnimationPlayer.new()

var is_transitioning: bool = false

func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Create fade overlay
	color_rect.color = Color(0, 0, 0, 0)
	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	color_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(color_rect)

	# Create animation player
	add_child(anim_player)
	_create_animations()

func _create_animations() -> void:
	# Fade in animation (screen becomes visible - black fades away)
	var fade_in := Animation.new()
	fade_in.length = 0.5
	var track_idx := fade_in.add_track(Animation.TYPE_VALUE)
	fade_in.track_set_path(track_idx, ^".:color")
	fade_in.track_insert_key(track_idx, 0.0, Color(0, 0, 0, 1))
	fade_in.track_insert_key(track_idx, 0.5, Color(0, 0, 0, 0))
	fade_in.track_set_interpolation_type(track_idx, Animation.INTERPOLATION_CUBIC)

	# Fade out animation (screen goes black)
	var fade_out := Animation.new()
	fade_out.length = 0.5
	track_idx = fade_out.add_track(Animation.TYPE_VALUE)
	fade_out.track_set_path(track_idx, ^".:color")
	fade_out.track_insert_key(track_idx, 0.0, Color(0, 0, 0, 0))
	fade_out.track_insert_key(track_idx, 0.5, Color(0, 0, 0, 1))
	fade_out.track_set_interpolation_type(track_idx, Animation.INTERPOLATION_CUBIC)

	var lib := AnimationLibrary.new()
	lib.add_animation("fade_in", fade_in)
	lib.add_animation("fade_out", fade_out)
	anim_player.add_animation_library("", lib)

func change_scene(scene_path: String) -> void:
	if is_transitioning:
		return
	is_transitioning = true
	color_rect.mouse_filter = Control.MOUSE_FILTER_STOP

	# Fade out
	anim_player.play("fade_out")
	await anim_player.animation_finished

	# Change scene
	get_tree().change_scene_to_file(scene_path)

	# Wait a frame for scene to load
	await get_tree().process_frame

	# Fade in
	anim_player.play("fade_in")
	await anim_player.animation_finished

	color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	is_transitioning = false

func fade_in() -> void:
	anim_player.play("fade_in")
	await anim_player.animation_finished

func fade_out() -> void:
	anim_player.play("fade_out")
	await anim_player.animation_finished
