# camera_rig.gd
# ---------------------------------------------------------------------------
# The Camera2D: follows the avatar, works out the zoom for the screen size,
# and keeps the view from scrolling far past the square.
#
# All zoom values and framing rules are the same as in the Phaser spike
# (Game.js), so both versions frame the scene the same way.
# Zoom 1 = 1 world pixel per unit (and 1 unit = 1 CSS pixel, see
# screen_helper.gd). A tile is 64 world pixels wide.
# Bigger zoom = closer, like in Phaser.
# ---------------------------------------------------------------------------
class_name CameraRig
extends Camera2D

# The part of the world the camera may show (world pixels): the square plus a
# little margin, and a band of sky above it with the skyline in it.
const WORLD_VIEW := Rect2(-480, -300, 960, 800)   # x, y, width, height

# ---- Zoom settings: tweak these to fine-tune the framing ----------------------
const PORTRAIT_TILES_ACROSS := 8.5   # default portrait framing: tiles across the screen width
const LANDSCAPE_TILES_ACROSS := 12.0 # default landscape framing: tiles across the width...
const LANDSCAPE_ROWS_TALL := 9.0     # ...but always at least this many tile rows (32 px) tall
const DEFAULT_MAX := 1.6             # the default framing never zooms in more than this
const CLOSE_TILES_ACROSS := 5.0      # "close" limit: tiles across the screen's SHORT side
const CLOSE_MAX := 2.5               # ...but never more zoom than this
const ZOOM_SMOOTHING := 0.3          # 0..1, how quickly the zoom eases to its target (per 60 fps frame)
# The "whole map" limit fits all of WORLD_VIEW on screen.

# The view is never allowed to be wider than this (world px), so the skyline
# (three copies, about 5,400 px together) always fills the background.
const MAX_VIEW_W := 4000.0

# Where the avatar sits on screen: a little below the centre (a fraction of
# the view height), so there is room above for the sky and the tower's roof.
const FOLLOW_BELOW_CENTRE_PORTRAIT := 0.1
const FOLLOW_BELOW_CENTRE_LANDSCAPE := 0.06

# When the view is taller than WORLD_VIEW, this share of the spare height
# goes above the map (sky) and the rest below (sea).
const SPARE_HEIGHT_ABOVE := 0.6

# How quickly the camera catches up with the avatar. 4.8 is about the same
# as Phaser's follow lerp of 0.08 per frame.
const FOLLOW_SPEED := 4.8

var target: Walker          # who to follow (set by main.gd with follow())

var zoom_min := 0.5         # "whole map"
var zoom_default := 1.0     # the starting framing
var zoom_max := 2.0         # "close"
var zoom_target := 1.0      # where the zoom is easing to

# The player's own zoom, as a multiple of the default framing (1 = default).
# Kept as a multiple so it survives rotating the phone.
var zoom_factor := 1.0


func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed = FOLLOW_SPEED

	# When the window changes size or the phone rotates, work it all out again.
	get_viewport().size_changed.connect(layout)
	layout()


# Start following a walker, jumping straight to it.
func follow(walker: Walker) -> void:
	target = walker
	layout()
	global_position = _follow_point()
	reset_smoothing()


# The size of the screen in units.
func screen_size() -> Vector2:
	return get_viewport_rect().size


# The three zoom levels for a screen of this size (in units / CSS px).
func _compute_zoom_levels(size: Vector2) -> void:
	var portrait := size.y >= size.x

	var by_default: float
	if portrait:
		by_default = size.x / (PORTRAIT_TILES_ACROSS * 64)
	else:
		by_default = minf(size.x / (LANDSCAPE_TILES_ACROSS * 64), size.y / (LANDSCAPE_ROWS_TALL * 32))
	by_default = minf(by_default, DEFAULT_MAX)

	zoom_min = maxf(minf(size.x / WORLD_VIEW.size.x, size.y / WORLD_VIEW.size.y), size.x / MAX_VIEW_W)
	zoom_max = maxf(minf(minf(size.x, size.y) / (CLOSE_TILES_ACROSS * 64), CLOSE_MAX), by_default)
	zoom_default = clampf(by_default, zoom_min, zoom_max)


# Called at start-up and on every resize / rotation.
func layout() -> void:
	_compute_zoom_levels(screen_size())
	zoom_target = clampf(zoom_default * zoom_factor, zoom_min, zoom_max)
	zoom = Vector2(zoom_target, zoom_target)
	_frame()


# Ask for a new zoom (from pinch or wheel). It is kept between the
# "whole map" and "close" levels. instant = skip the easing.
func set_zoom_target(z: float, instant: bool = false) -> void:
	zoom_target = clampf(z, zoom_min, zoom_max)
	zoom_factor = zoom_target / zoom_default
	if instant:
		zoom = Vector2(zoom_target, zoom_target)
		_frame()


# Multiply the zoom (e.g. 1.1 = 10% closer).
func zoom_by(factor: float) -> void:
	set_zoom_target(zoom_target * factor)


func _process(delta: float) -> void:
	# Ease the zoom towards the target.
	if absf(zoom.x - zoom_target) > 0.0005:
		var t := 1.0 - pow(1.0 - ZOOM_SMOOTHING, delta * 60.0)
		var z := lerpf(zoom.x, zoom_target, t)
		zoom = Vector2(z, z)
		_frame()

	# Follow the avatar (Camera2D's smoothing makes it ease along behind).
	if target:
		global_position = _follow_point()


# The camera centre that puts the avatar a little below the middle of the screen.
func _follow_point() -> Vector2:
	var portrait := screen_size().y >= screen_size().x
	var below := FOLLOW_BELOW_CENTRE_PORTRAIT if portrait else FOLLOW_BELOW_CENTRE_LANDSCAPE
	var view_h := screen_size().y / zoom.y
	return target.lifted_position() - Vector2(0, view_h * below)


# The limits depend on how much of the world is in view, so they are
# updated whenever the zoom changes.
func _frame() -> void:
	var view := screen_size() / zoom.x
	var area := WORLD_VIEW

	# If the view is bigger than the area in one direction, widen the limits
	# so the square stays centred (and vertically, give most of the spare
	# room to the sky).
	if view.x > area.size.x:
		area.position.x -= (view.x - area.size.x) / 2.0
		area.size.x = view.x
	if view.y > area.size.y:
		area.position.y -= (view.y - area.size.y) * SPARE_HEIGHT_ABOVE
		area.size.y = view.y

	limit_left = floori(area.position.x)
	limit_top = floori(area.position.y)
	limit_right = ceili(area.end.x)
	limit_bottom = ceili(area.end.y)


# The part of the world on screen right now (world pixels).
func view_rect() -> Rect2:
	var view := screen_size() / zoom.x
	return Rect2(get_screen_center_position() - view / 2.0, view)
