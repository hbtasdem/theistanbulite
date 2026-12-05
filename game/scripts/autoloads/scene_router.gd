# scene_router.gd  (autoload name: SceneRouter)
# ---------------------------------------------------------------------------
# Changes scenes with a soft fade (or, rarely, instantly: swap_scene_now).
# Use it instead of
# get_tree().change_scene_to_file() everywhere:
#
#     SceneRouter.change_scene("res://scenes/chapter_00_plane/plane_cabin.tscn")
#
# How it works: this node is a CanvasLayer drawn on top of everything
# (layer 100). It holds one full-screen "curtain" ColorRect that is normally
# invisible. To change scenes we:
#   1. fade the curtain in   (screen goes dark)
#   2. swap the scene behind it
#   3. fade the curtain out  (new scene appears)
#
# While this happens, all input is switched off, so a quick double tap can't
# press a button twice or start a second scene change.
# ---------------------------------------------------------------------------
extends CanvasLayer

const FADE_SECONDS := 0.4
# The same night blue as the boot splash, so it feels soft rather than black.
const CURTAIN_COLOR := Color(0.105882, 0.0862745, 0.164706)

var _curtain: ColorRect
var _is_changing := false


func _ready() -> void:
	layer = 100   # higher layers are drawn on top; 100 leaves room below
	# Keep working even if the game is paused (e.g. a pause menu changes scene).
	process_mode = Node.PROCESS_MODE_ALWAYS

	_curtain = ColorRect.new()
	_curtain.name = "Curtain"
	_curtain.color = CURTAIN_COLOR
	_curtain.modulate.a = 0.0                             # start invisible
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE   # let taps through
	_curtain.set_anchors_preset(Control.PRESET_FULL_RECT) # cover the screen
	add_child(_curtain)


# True while a fade is running. Other scripts can check this if needed.
func is_changing() -> bool:
	return _is_changing


# Fade out, switch to the scene at `path`, fade back in.
func change_scene(path: String) -> void:
	if _is_changing:
		return   # already on the way somewhere: ignore the extra request
	if not ResourceLoader.exists(path):
		push_error("SceneRouter: no scene at '%s'" % path)
		return

	_is_changing = true
	_set_input_blocked(true)

	await _fade_curtain_to(1.0)

	var error := get_tree().change_scene_to_file(path)
	if error == OK:
		# The swap happens at the end of the frame; wait until it's done.
		await get_tree().scene_changed
	else:
		push_error("SceneRouter: could not load '%s' (error %d)" % [path, error])

	await _fade_curtain_to(0.0)

	_set_input_blocked(false)
	_is_changing = false


# Switch to another scene INSTANTLY, with no fade, in the same frame.
# Only for scenes built to look the same at that moment (e.g. walking off
# the plane into the IST hall: both scenes contain the same jet bridge).
# Give it a scene that is already loaded (see ResourceLoader.load_threaded_request).
func swap_scene_now(packed: PackedScene) -> void:
	var tree := get_tree()
	var old_scene := tree.current_scene
	var new_scene := packed.instantiate()
	# Take the old scene out first, so the two never show at the same time.
	if old_scene:
		tree.root.remove_child(old_scene)
		old_scene.queue_free()
	tree.root.add_child(new_scene)
	tree.current_scene = new_scene


# Smoothly animate the curtain's opacity (0 = invisible, 1 = solid).
func _fade_curtain_to(alpha: float) -> void:
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_curtain, "modulate:a", alpha, FADE_SECONDS)
	await tween.finished


# Two layers of protection:
#   - the curtain catches taps on screen (so buttons below can't be pressed)
#   - the whole game window ignores input events (also stops scripts that
#     read input directly in _input or _unhandled_input)
func _set_input_blocked(blocked: bool) -> void:
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP if blocked else Control.MOUSE_FILTER_IGNORE
	get_tree().root.set_disable_input(blocked)
