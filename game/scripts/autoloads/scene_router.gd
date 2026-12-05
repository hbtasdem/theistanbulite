extends Node
## SceneRouter: changes scenes with a soft fade.
##
## This script is an "autoload", so any script can call:
##     SceneRouter.go_to("res://scenes/chapter_00_plane/plane_cabin.tscn")
##
## How it works:
##   1. A full-screen colored rectangle sits on a CanvasLayer drawn on top
##      of everything else. Normally it is fully transparent.
##   2. go_to() fades the rectangle in, swaps the scene, then fades it out.
##   3. While fading, the rectangle catches every tap, so a player who taps
##      twice can't trigger a button in the old or new scene by accident.
##
## Tip: for game-world taps, use _unhandled_input() in your scripts (not
## _input()). Taps the overlay catches never reach _unhandled_input().

## Emitted when a fade starts (the screen begins to darken).
signal transition_started(path: String)
## Emitted when the new scene is fully visible again.
signal transition_finished(path: String)

## How long each half of the fade takes, in seconds.
const FADE_DURATION := 0.35
## The fade color: a deep Istanbul-night blue rather than harsh black.
const FADE_COLOR := Color("1d2340")
## CanvasLayers with a higher layer number are drawn on top.
## 100 keeps the fade above any game UI we add later.
const FADE_LAYER := 100

var _layer: CanvasLayer
var _overlay: ColorRect
var _is_transitioning := false


func _ready() -> void:
	# Keep fading even if the game is paused (for example by a pause menu).
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Build the overlay in code, so the autoload needs no scene file.
	_layer = CanvasLayer.new()
	_layer.layer = FADE_LAYER
	add_child(_layer)

	_overlay = ColorRect.new()
	_overlay.color = FADE_COLOR
	_overlay.modulate.a = 0.0  # start fully transparent
	# Stretch the rectangle over the whole screen, whatever its size.
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# IGNORE = taps pass straight through while we're not fading.
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_overlay)


## True while a fade is running. Other scripts can check this.
func is_transitioning() -> bool:
	return _is_transitioning


## Fades out, switches to the scene at `path`, and fades back in.
## Calls made while a fade is already running are ignored.
func go_to(path: String) -> void:
	if _is_transitioning:
		return
	if not ResourceLoader.exists(path):
		push_error("SceneRouter: scene not found: %s" % path)
		return

	_is_transitioning = true
	transition_started.emit(path)
	_block_input(true)

	# 1. Fade to color.
	await _fade_to(1.0)

	# 2. Swap scenes. Godot does the swap at the end of the frame, and
	#    emits `scene_changed` once the new scene is ready.
	var error := get_tree().change_scene_to_file(path)
	if error == OK:
		await get_tree().scene_changed
	else:
		push_error("SceneRouter: could not change to %s (error %d)" % [path, error])

	# 3. Fade back in to show the new scene.
	await _fade_to(0.0)

	_block_input(false)
	_is_transitioning = false
	transition_finished.emit(path)


## Animates the overlay's transparency to `target_alpha` (0 = clear, 1 = solid).
func _fade_to(target_alpha: float) -> void:
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_overlay, "modulate:a", target_alpha, FADE_DURATION)
	await tween.finished


## STOP = the overlay "eats" taps and clicks so nothing underneath gets them.
## IGNORE = taps go through to the scene as normal.
func _block_input(blocked: bool) -> void:
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP if blocked else Control.MOUSE_FILTER_IGNORE
