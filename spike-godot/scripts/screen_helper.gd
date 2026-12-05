# screen_helper.gd
# ---------------------------------------------------------------------------
# Small helpers about the screen:
#   - fit_to_css_pixels(): makes 1 game unit = 1 CSS pixel, like Phaser's RESIZE
#   - safe_area():         the space taken by the notch and the home bar
#   - startup_ms():        time from page load (web) or app start (desktop)
#
# JavaScriptBridge only exists in web builds, so every use of it is behind
# OS.has_feature("web").
# ---------------------------------------------------------------------------
class_name ScreenHelper
extends RefCounted


# The project uses stretch mode "canvas_items" with aspect "expand": the game
# draws in "units", and Godot scales units to the window. The base size
# (390 x 844 in project.godot) decides how big a unit is.
#
# Here we set the base size to the window size divided by the screen's pixel
# ratio (2 or 3 on phones). Then 1 unit = 1 CSS pixel on every screen, in
# portrait and landscape, so text and buttons stay the same comfortable size
# and the zoom values match the Phaser spike exactly.
# Call it at start-up and whenever the window size changes.
static func fit_to_css_pixels(window: Window) -> void:
	var pixel_ratio := DisplayServer.screen_get_scale()
	if pixel_ratio <= 0.0:
		pixel_ratio = 1.0

	var base := Vector2i((Vector2(window.size) / pixel_ratio).round())
	if base.x < 1 or base.y < 1:
		return   # minimised window

	# Only change it when it is different, because changing it makes the
	# window send "size_changed" again.
	if window.content_scale_size != base:
		window.content_scale_size = base


# Desktop only (Mac, Windows, Linux), once at start-up: on a high-DPI screen
# such as a Retina Mac (pixel ratio 2), a 390 x 844 pixel window is only half
# the size of a phone. Make the window pixel_ratio times bigger, so it looks
# like a phone-sized browser window. (On the web and on phones the browser or
# the OS already sizes the game, so this does nothing there.)
static func scale_desktop_window(window: Window) -> void:
	if not OS.has_feature("pc") or OS.has_feature("web"):
		return
	var pixel_ratio := DisplayServer.screen_get_scale()
	if pixel_ratio <= 1.0:
		return

	var usable := DisplayServer.screen_get_usable_rect()
	var size := Vector2i(Vector2(window.size) * pixel_ratio).min(usable.size)
	window.size = size
	window.position = usable.position + Vector2i(Vector2(usable.size - size) / 2.0)


# The safe area insets in units: { top, right, bottom, left }.
static func safe_area(viewport: Viewport) -> Dictionary:
	var insets := { "top": 0.0, "right": 0.0, "bottom": 0.0, "left": 0.0 }
	var visible_size := viewport.get_visible_rect().size

	if OS.has_feature("web"):
		# The browser knows the insets as CSS env(safe-area-inset-...) values.
		# JavaScript can't read env() directly, so we put them on an invisible
		# element as padding and measure that (same trick as the Phaser spike).
		# This only works because the web page uses viewport-fit=cover
		# (see the head include in export_presets.cfg).
		var js := """
			(function () {
				var probe = document.getElementById('safe-area-probe');
				if (!probe) {
					probe = document.createElement('div');
					probe.id = 'safe-area-probe';
					probe.style.cssText = 'position:fixed;top:0;left:0;width:0;height:0;visibility:hidden;pointer-events:none;' +
						'padding:env(safe-area-inset-top,0px) env(safe-area-inset-right,0px) env(safe-area-inset-bottom,0px) env(safe-area-inset-left,0px)';
					document.body.appendChild(probe);
				}
				var s = getComputedStyle(probe);
				return [s.paddingTop, s.paddingRight, s.paddingBottom, s.paddingLeft, window.innerWidth].map(parseFloat).join(',');
			})()
		"""
		var result = JavaScriptBridge.eval(js)
		if typeof(result) == TYPE_STRING:
			var v: Array[float] = []
			for part in String(result).split(","):
				v.append(part.to_float())
			# CSS px -> units (the same thing once fit_to_css_pixels has run).
			var units_per_css_px := visible_size.x / v[4] if v[4] > 0 else 1.0
			insets.top = v[0] * units_per_css_px
			insets.right = v[1] * units_per_css_px
			insets.bottom = v[2] * units_per_css_px
			insets.left = v[3] * units_per_css_px

	elif OS.has_feature("mobile"):
		# Native Android / iOS: Godot gives the safe rectangle in screen pixels.
		var window := viewport.get_window()
		var safe := DisplayServer.get_display_safe_area()
		var win := Rect2i(window.position, window.size)
		var units_per_px := visible_size.x / float(window.size.x)
		insets.top = maxf(0, safe.position.y - win.position.y) * units_per_px
		insets.left = maxf(0, safe.position.x - win.position.x) * units_per_px
		insets.bottom = maxf(0, win.end.y - safe.end.y) * units_per_px
		insets.right = maxf(0, win.end.x - safe.end.x) * units_per_px

	return insets


# Milliseconds since the page started loading (web) or since the game
# started (desktop). Used for the "first frame" number in the debug overlay.
static func startup_ms() -> int:
	if OS.has_feature("web"):
		var now = JavaScriptBridge.eval("performance.now()")
		if now != null:
			return int(now)
	return Time.get_ticks_msec()
