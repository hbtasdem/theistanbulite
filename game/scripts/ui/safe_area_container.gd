class_name SafeAreaContainer
extends MarginContainer
## Keeps its children inside the phone's "safe area", so the notch,
## camera hole and home bar never cover buttons or text.
##
## How to use: make this the full-screen parent of your UI, then put your
## buttons and labels inside it. Backgrounds should go OUTSIDE (behind it)
## so they still fill the whole screen, edge to edge.
##
## DisplayServer.get_display_safe_area() gives the safe area in real screen
## pixels. Our game draws at 720x1280 and is scaled to fit the screen, so we
## convert those pixels into game units before using them as margins.

## Extra space (in game units) added on every side, on top of the safe area.
@export var extra_margin := 16

## Pretend the phone has a notch and home bar, so you can check the layout
## while testing on your Mac (real safe areas only exist on phones).
@export var simulate_notch_on_desktop := false


func _ready() -> void:
	# Fill the whole screen.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Recalculate whenever the window or screen size changes (e.g. rotation).
	get_viewport().size_changed.connect(_update_margins)
	_update_margins()


func _update_margins() -> void:
	# Default: no notch, just the extra margin.
	var left := 0.0
	var top := 0.0
	var right := 0.0
	var bottom := 0.0

	# Only phones (Android and iOS) report a real safe area.
	var is_phone := OS.has_feature("mobile")
	if is_phone:
		var window_size := Vector2(DisplayServer.window_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		# How many game units one screen pixel is worth.
		var visible_size := get_viewport().get_visible_rect().size
		var pixel_to_game := visible_size / window_size
		left = safe.position.x * pixel_to_game.x
		top = safe.position.y * pixel_to_game.y
		right = (window_size.x - safe.end.x) * pixel_to_game.x
		bottom = (window_size.y - safe.end.y) * pixel_to_game.y
	elif simulate_notch_on_desktop:
		# Roughly an iPhone notch at the top and home bar at the bottom.
		top = 90.0
		bottom = 60.0

	add_theme_constant_override("margin_left", int(left) + extra_margin)
	add_theme_constant_override("margin_top", int(top) + extra_margin)
	add_theme_constant_override("margin_right", int(right) + extra_margin)
	add_theme_constant_override("margin_bottom", int(bottom) + extra_margin)
