# safe_area_container.gd
# ---------------------------------------------------------------------------
# A MarginContainer that keeps its children inside the phone's "safe area":
# the part of the screen not covered by the notch / camera at the top or the
# home bar at the bottom.
#
# How to use it: put a SafeAreaContainer (it shows up in the "Add Child Node"
# list under that name) at the root of your UI, set its layout to
# "Full Rect", and put buttons and labels inside it. Backgrounds and the game
# world should NOT go inside: they should fill the whole screen, edge to edge.
#
# The phone tells us the safe area with DisplayServer.get_display_safe_area()
# in real screen pixels. Our game, however, works in "units" of the 720x1280
# base resolution, so we convert pixels to units before using them.
# ---------------------------------------------------------------------------
class_name SafeAreaContainer
extends MarginContainer

## Extra space (in game units) between the safe area and the UI, so text
## never sits right against the edge of the screen.
@export var extra_margin := 24

## For testing on the Mac: pretend the window is an iPhone with a notch,
## so you can see how the UI moves. Has no effect on real phones.
@export var simulate_notch_on_desktop := false

# Rough iPhone insets (top notch, bottom home bar) in game units, used only
# when simulate_notch_on_desktop is on.
const SIMULATED_TOP := 110.0
const SIMULATED_BOTTOM := 64.0


func _init() -> void:
	# The container itself should never swallow taps (only its children,
	# like buttons, should react). Without this, taps on empty parts of the
	# screen would never reach the game world.
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	# Recalculate whenever the screen size changes (e.g. phone rotates).
	get_viewport().size_changed.connect(_update_margins)
	_update_margins()


func _update_margins() -> void:
	var insets := get_safe_insets()
	add_theme_constant_override("margin_top", int(insets.top) + extra_margin)
	add_theme_constant_override("margin_bottom", int(insets.bottom) + extra_margin)
	add_theme_constant_override("margin_left", int(insets.left) + extra_margin)
	add_theme_constant_override("margin_right", int(insets.right) + extra_margin)


# How much each edge of the screen is covered, in game units.
func get_safe_insets() -> Dictionary:
	var insets := { "top": 0.0, "bottom": 0.0, "left": 0.0, "right": 0.0 }

	if OS.has_feature("mobile"):
		# Real phone (iOS or Android).
		var window := get_window()
		if window.size.x <= 0:
			return insets   # window not ready yet

		# The safe area as a rectangle in screen pixels...
		var safe := DisplayServer.get_display_safe_area()
		# ...and the window (on a phone: the whole screen) in screen pixels.
		var screen := Rect2i(window.position, window.size)

		# How many game units fit in one screen pixel.
		var units_per_pixel := get_viewport_rect().size.x / float(window.size.x)

		insets.top = maxf(0.0, safe.position.y - screen.position.y) * units_per_pixel
		insets.left = maxf(0.0, safe.position.x - screen.position.x) * units_per_pixel
		insets.bottom = maxf(0.0, screen.end.y - safe.end.y) * units_per_pixel
		insets.right = maxf(0.0, screen.end.x - safe.end.x) * units_per_pixel

	elif simulate_notch_on_desktop:
		insets.top = SIMULATED_TOP
		insets.bottom = SIMULATED_BOTTOM

	return insets
