# follow_camera.gd
# ---------------------------------------------------------------------------
# A Camera2D that smoothly follows a target node and never shows much more
# than `bounds` (the interesting part of the world).
#
#     camera.target = avatar
#     camera.bounds = Rect2(-800, -300, 1500, 900)
#
# If the screen is bigger than `bounds` in one direction, the camera simply
# centres on `bounds` in that direction instead of following.
#
# Set `also_show` to a second node (e.g. the thing a hint points at) and the
# camera aims halfway between the two, so both tend to be on screen.
# ---------------------------------------------------------------------------
class_name FollowCamera
extends Camera2D

## The node to follow. Leave empty to keep the camera still.
@export var target: Node2D
## Extra shift from the target, in world pixels (negative y = look higher).
@export var target_offset := Vector2(0, -60)
## How quickly the camera catches up (bigger = snappier).
@export var follow_speed := 5.0
## The world area the camera may show.
@export var bounds := Rect2(-1000, -1000, 2000, 2000)
## Optional second node to keep in view (null = just follow the target).
var also_show: Node2D


func _ready() -> void:
	snap_to_target()


# Jump straight to the target (no smooth movement), e.g. at scene start.
func snap_to_target() -> void:
	if target:
		position = _clamped(_goal())


func _process(delta: float) -> void:
	if not target:
		return
	var goal := _clamped(_goal())
	# Move a fraction of the remaining distance each frame: fast when far,
	# gentle when close. The exp() makes it the same at any frame rate.
	position = position.lerp(goal, 1.0 - exp(-follow_speed * delta))


# Where we'd like to look: the target, or halfway to `also_show`.
func _goal() -> Vector2:
	var goal := target.global_position + target_offset
	if also_show and is_instance_valid(also_show) and also_show.is_visible_in_tree():
		goal = goal.lerp(also_show.global_position, 0.5)
	return goal


# Keep the visible area inside `bounds`.
func _clamped(goal: Vector2) -> Vector2:
	var half_view := get_viewport_rect().size / zoom / 2.0
	var result := goal
	for axis in 2:
		var lo := bounds.position[axis] + half_view[axis]
		var hi := bounds.end[axis] - half_view[axis]
		result[axis] = (lo + hi) / 2.0 if lo > hi else clampf(goal[axis], lo, hi)
	return result
