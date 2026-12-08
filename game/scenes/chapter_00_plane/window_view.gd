# window_view.gd
# ---------------------------------------------------------------------------
# A close-up of the player's window: an oval window frame filling most of the
# screen, with a soft morning view of Istanbul drawn in code behind it.
#
# Two uses:
#   await window_view.play_landing()   # the opening: descend, touch down, stop
#   window_view.open_for_looking()     # when the player taps their window;
#                                      # tap anywhere to close (emits `closed`)
#
# THE REVEAL. As the plane comes down (`descent` goes from 0 to 1), the city
# shows itself in layers, each fading and rising gently into view:
#   a. the Bosphorus, with ferries and small boats catching the light
#   b. the shore: hills covered in little houses, with a few trees
#   c. seagulls looping across the view
#   d. the landmarks: the Bosphorus Bridge over a gap in the hills, a
#      waterfront palace (inspired by Dolmabahçe) with its clock tower,
#      and one mosque on a hill in the distance
# Then the runway slides in and we touch down.
#
# Everything is drawn in _draw(), back to front: sky, sun, clouds, far hills,
# mosque, bridge, shore, palace, water, boats, runway, wing, gulls, and finally
# the cabin wall with its oval hole.
# ---------------------------------------------------------------------------
class_name WindowView
extends Control

signal closed

# --- Colours: a clear, soft morning ---
const SKY_TOP := Color("4a8bcb")
const SKY_MID := Color("8fc3ea")
const SKY_LOW := Color("dbeef8")
const HORIZON_WARMTH := Color(0.98, 0.9, 0.78, 0.7)
const SUN := Color("fff6dc")
const CLOUD := Color(1, 1, 1, 0.9)
const FAR_HILLS := Color("a9c1d6")     # hazy blue: far away
const HAZE_MOSQUE := Color("8fa6bd")   # the distant mosque, softened by haze
const HILL_BACK := Color("9fb688")    # muted green: the ground between houses
const HILL_FRONT := Color("6c9f60")
const TREE_COLORS: Array[Color] = [Color("4f8a4a"), Color("5e9a52"), Color("467c45")]
# Istanbul's houses: soft pastel walls with red-tiled roofs.
const HOUSE_COLORS: Array[Color] = [
	Color("f4ead6"), Color("eccfb0"), Color("f2dcc8"), Color("e8d9a8"), Color("dfe3e6"), Color("e6b99c"),
]
const ROOF := Color("c0654a")
const HOUSE_WINDOW := Color("8296aa")
const BRIDGE := Color("7d92a8")
const PALACE := Color("f3ead8")
const PALACE_SHADE := Color("d9cdb6")
const PALACE_WINDOW := Color("9fb2c4")
const WATER_TOP := Color("86b9de")
const WATER_LOW := Color("2f6e9e")
const GLINT := Color(1.0, 0.98, 0.88)
const GULL := Color("f7f8fa")
const GULL_EDGE := Color("6f7f90")
const RUNWAY := Color("5a5f6b")
const WING := Color("dfe3ea")
const CABIN_WALL := Color("eef0f2")   # cool light grey, like the 3D cabin
const WASH := Color("d6eaf8")   # bright morning light: the same blue as the 3D cabin windows
const FRAME_INNER := Color("dfe3e7")
const FRAME_OUTER := Color("c3c8ce")

# --- Timing of the landing (seconds) ---
const DESCENT_SECONDS := 7.0      # the slow reveal
const BRAKE_SECONDS := 2.8        # rolling to a stop after touchdown
const CRUISE_SPEED := 300.0       # how fast the scenery slides past

# When each layer appears, as part of the descent (0 = start, 1 = touchdown):
# [starts showing, fully shown].
const REVEAL_WATER := Vector2(0.0, 0.12)
const REVEAL_SHORE := Vector2(0.14, 0.38)
const REVEAL_GULLS := Vector2(0.34, 0.52)
const REVEAL_BRIDGE := Vector2(0.44, 0.66)
const REVEAL_PALACE := Vector2(0.52, 0.78)

# The shore drifts by slowly. This is roughly the `scroll` value when the
# plane has stopped; the palace sits in the middle of the window then.
const PARKED_SCROLL := 2400.0
const SHORE_DRIFT := 0.12         # the shore moves 12% as fast as `scroll`
# Where things stand along the shore, in pixels from the window's middle
# once the plane has stopped (negative = left).
const PALACE_X := -60.0
const BRIDGE_X := 200.0           # the middle of the gap in the hills
const BRIDGE_GAP := Vector2(40.0, 100.0)   # hills are flat within 40 px, full height past 100

# Boats on the water: x (pixels), depth (0 = far, 1 = near), kind, own speed.
# The first two are far enough away to stay in view above the runway (and
# right of the wing) once the plane has stopped; the nearer ones pass by during the descent.
const BOATS: Array[Dictionary] = [
	{ "x": 1502.0, "depth": 0.15, "kind": "ferry", "speed": 10.0 },
	{ "x": 1711.0, "depth": 0.28, "kind": "boat", "speed": -8.0 },
	{ "x": 1500.0, "depth": 0.7, "kind": "ferry", "speed": 8.0 },
	{ "x": 400.0, "depth": 0.55, "kind": "boat", "speed": 14.0 },
	{ "x": 1150.0, "depth": 0.45, "kind": "ferry", "speed": -6.0 },
]
# Clouds: x (pixels), height above the horizon, size.
const CLOUDS: Array[Vector3] = [
	Vector3(0, 300, 1.0), Vector3(520, 380, 0.7), Vector3(980, 260, 0.85), Vector3(1350, 340, 0.6),
]
# Seagulls: where they loop (fractions of the window), loop size, speed, phase, size.
const GULLS: Array[Dictionary] = [
	{ "at": Vector2(-0.25, -0.18), "loop": 46.0, "speed": 0.7, "phase": 0.0, "size": 20.0 },
	{ "at": Vector2(0.15, -0.28), "loop": 34.0, "speed": 0.9, "phase": 2.0, "size": 15.0 },
	{ "at": Vector2(0.3, -0.08), "loop": 56.0, "speed": 0.6, "phase": 4.0, "size": 24.0 },
	{ "at": Vector2(-0.05, -0.36), "loop": 28.0, "speed": 1.1, "phase": 1.0, "size": 12.0 },
]

# Animated values (tweened by play_landing):
var scroll := 0.0       # how far the scenery has slid past, in pixels
var speed := 0.0        # pixels per second
var descent := 0.0      # 0 = high up, 1 = on the ground
var runway := 0.0       # 0 = no runway in view, 1 = fully in view
var bank := 0.0         # tilt of the plane in radians

var _time := 0.0        # seconds since shown (for gulls, glints, clouds)
var _shake_time := 0.0
var _shake_strength := 0.0
var _closable := false
var _wash := 0.0        # 0..1: the view washing out to plain light (see pull_out)
var _title: Label
var _close_hint: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # the cabin can't be tapped through it

	_title = _make_label("Chapter 0\nLanding in Istanbul", 46)
	_title.anchor_top = 0.80
	_title.anchor_bottom = 0.95
	_close_hint = _make_label("Tap anywhere to close", 28)
	_close_hint.anchor_top = 0.86
	_close_hint.anchor_bottom = 0.92
	_title.modulate.a = 0.0
	_close_hint.visible = false
	visible = false


func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.anchor_right = 1.0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color("4a3a5a"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


# The opening scene: a slow descent that reveals the city layer by layer,
# then touchdown (a small shake) and rolling to a stop. Use with `await`.
func play_landing() -> void:
	visible = true
	modulate.a = 1.0
	scale = Vector2.ONE
	_closable = false
	scroll = 0.0
	speed = CRUISE_SPEED
	descent = 0.0
	runway = 0.0
	bank = deg_to_rad(3.0)
	AudioManager.play_loop("engine_hum")

	# Chapter title fades in, then out.
	var title := create_tween()
	title.tween_property(_title, "modulate:a", 1.0, 0.8).set_delay(0.4)
	title.tween_property(_title, "modulate:a", 0.0, 0.8).set_delay(2.4)

	# Coming down. `descent` grows steadily, so each layer gets its moment;
	# the runway slides in at the very end.
	var approach := create_tween().set_parallel()
	approach.tween_property(self, "bank", 0.0, 3.0).set_trans(Tween.TRANS_SINE)
	approach.tween_property(self, "descent", 1.0, DESCENT_SECONDS)
	approach.tween_property(self, "runway", 1.0, 1.8).set_delay(DESCENT_SECONDS - 1.8) \
		.set_trans(Tween.TRANS_SINE)
	await approach.finished

	# Touchdown!
	AudioManager.play_sfx("touchdown")
	shake(14.0, 0.7)

	# Brakes: slow down to a stop.
	var brake := create_tween()
	brake.tween_property(self, "speed", 0.0, BRAKE_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await brake.finished
	AudioManager.stop_loop("engine_hum")
	await get_tree().create_timer(0.4).timeout


# Fade the window close-up away, so the 3D cabin behind it shows. Two steps:
#   1. the view washes out to plain morning light (the 3D window's colour),
#   2. then the wall and that light fade away, revealing the real cabin.
# Step 1 matters: if the city were still drawn while fading, the parts
# hidden under the wall would show through. Use with `await`.
func pull_out(seconds: float) -> void:
	var tween := create_tween()
	tween.tween_property(self, "_wash", 1.0, seconds * 0.4).set_trans(Tween.TRANS_SINE)
	tween.tween_property(self, "modulate:a", 0.0, seconds * 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	visible = false
	_wash = 0.0


# Show the parked view (after landing) until the player taps to close.
func open_for_looking() -> void:
	speed = 0.0
	scroll = PARKED_SCROLL
	descent = 1.0
	runway = 1.0
	bank = 0.0
	scale = Vector2.ONE
	_wash = 0.0
	modulate.a = 0.0
	visible = true
	_close_hint.visible = true
	create_tween().tween_property(self, "modulate:a", 1.0, 0.35)
	# Don't close on the same tap that opened it.
	await get_tree().create_timer(0.3).timeout
	_closable = true


func shake(strength: float, seconds: float) -> void:
	_shake_strength = strength
	_shake_time = seconds


func _gui_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap == null or not tap.pressed:
		return
	accept_event()
	if not _closable:
		return
	_closable = false
	_close_hint.visible = false
	await pull_out(0.4)   # the same wash-and-fade as after landing, just quicker
	closed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	scroll += speed * delta
	_shake_time = maxf(0.0, _shake_time - delta)
	queue_redraw()


# How much of a layer shows right now: 0 (hidden) to 1 (fully shown).
func _reveal(window: Vector2) -> float:
	return smoothstep(window.x, window.y, descent)


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

# The window opening: a rounded oval (like a real plane window), centred a
# little above the middle of the screen.
func _window_rect() -> Rect2:
	var w := size.x * 0.82
	var h := minf(size.y * 0.64, w * 1.45)
	return Rect2(Vector2((size.x - w) / 2.0, size.y * 0.44 - h / 2.0), Vector2(w, h))


# Points around a "superellipse": between an oval and a rounded rectangle.
func _window_shape(rect: Rect2, grow := 0.0, steps := 72) -> PackedVector2Array:
	var center := rect.get_center()
	var rx := rect.size.x / 2.0 + grow
	var ry := rect.size.y / 2.0 + grow
	var pts := PackedVector2Array()
	for i in steps:
		var t := TAU * i / steps
		var c := cos(t)
		var s := sin(t)
		pts.append(center + Vector2(signf(c) * pow(absf(c), 0.75) * rx, signf(s) * pow(absf(s), 0.75) * ry))
	return pts


func _draw() -> void:
	var win := _window_rect()
	var shake_offset := Vector2.ZERO
	if _shake_time > 0.0:
		var s := _shake_strength * (_shake_time / 0.7)
		shake_offset = Vector2(randf_range(-s, s), randf_range(-s, s))

	# --- The outside world, drawn around the window's centre (0, 0), tilted
	# by the bank and shaken by touchdown. Skipped once fully washed out. ---
	if _wash < 1.0:
		draw_set_transform(win.get_center() + shake_offset, bank, Vector2.ONE)
		_draw_world(win)
	draw_set_transform(shake_offset, 0.0, Vector2.ONE)

	# --- Bright light washing over the view (only during pull_out) ---
	if _wash > 0.0:
		draw_colored_polygon(_window_shape(win), Color(WASH, _wash))

	# --- The cabin wall around the window (with an oval hole) ---
	_draw_wall_with_hole(win)
	var frame := _window_shape(win, 10)
	frame.append(frame[0])
	draw_polyline(frame, FRAME_INNER, 22.0, true)
	var outer := _window_shape(win, 26)
	outer.append(outer[0])
	draw_polyline(outer, FRAME_OUTER, 8.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# Everything outside the window, back to front.
func _draw_world(win: Rect2) -> void:
	var view := Rect2(-win.size * 0.75, win.size * 1.5)   # a bit bigger than the window
	# High up we look down on lots of water; lower down the shore rises.
	var horizon := lerpf(-win.size.y * 0.2, win.size.y * 0.04, descent)
	var grow := lerpf(0.8, 1.15, descent)   # things look bigger as we get closer
	# The shore drifts slowly left; at PARKED_SCROLL it's centred.
	var shore_x := (PARKED_SCROLL - scroll) * SHORE_DRIFT

	_draw_sky(view, horizon)
	_draw_clouds(horizon)
	_draw_far_hills(view, horizon, shore_x)
	_draw_distant_mosque(Vector2(shore_x * 0.5 - win.size.x * 0.39, horizon - 34.0), grow * 0.55)
	_draw_bridge(Vector2(shore_x + BRIDGE_X, horizon), grow)
	_draw_shore(view, horizon, shore_x, grow)
	_draw_palace(Vector2(shore_x + PALACE_X, horizon), grow)
	_draw_water(view, horizon, win)
	_draw_boats(horizon, win, grow)
	_draw_runway(view, win)
	_draw_wing(win)
	_draw_gulls(win)


# A quad with a colour at the top and another at the bottom (a gradient).
func _gradient(left: float, right: float, top: float, bottom: float, top_color: Color, bottom_color: Color) -> void:
	draw_polygon(PackedVector2Array([
		Vector2(left, top), Vector2(right, top), Vector2(right, bottom), Vector2(left, bottom)]),
		PackedColorArray([top_color, top_color, bottom_color, bottom_color]))


# --- Sky -----------------------------------------------------------------

func _draw_sky(view: Rect2, horizon: float) -> void:
	var l := view.position.x
	var r := view.end.x
	_gradient(l, r, view.position.y, horizon - 240.0, SKY_TOP, SKY_MID)
	_gradient(l, r, horizon - 240.0, horizon, SKY_MID, SKY_LOW)
	# A little warmth just above the horizon.
	_gradient(l, r, horizon - 50.0, horizon, Color(HORIZON_WARMTH, 0.0), HORIZON_WARMTH)

	# The early morning sun: pale, low, with a soft glow.
	var sun := Vector2(-view.size.x * 0.22, horizon - 170.0)
	for i in 4:
		draw_circle(sun, 48.0 + i * 30.0, Color(SUN, 0.12))
	draw_circle(sun, 40.0, SUN)


# A cloud is a few overlapping circles with a flat bottom.
func _draw_clouds(horizon: float) -> void:
	for cloud in CLOUDS:
		var x := fposmod(cloud.x - scroll * 0.04 + _time * 5.0, 1600.0) - 800.0
		var p := Vector2(x, horizon - cloud.y)
		var s := cloud.z
		draw_circle(p + Vector2(-34, 0) * s, 22.0 * s, CLOUD)
		draw_circle(p + Vector2(0, -12) * s, 32.0 * s, CLOUD)
		draw_circle(p + Vector2(34, -2) * s, 24.0 * s, CLOUD)
		draw_rect(Rect2(p + Vector2(-56, 0) * s, Vector2(112, 20) * s), CLOUD)


# --- Shore (layer b) ----------------------------------------------------------

# The height of the shore hills at position x along the shore. Near BRIDGE_X
# the hills dip down to the water: that's where the Bosphorus runs on
# into the distance, under the bridge.
func _hill_height(x: float) -> float:
	var dip := smoothstep(BRIDGE_GAP.x, BRIDGE_GAP.y, absf(x - BRIDGE_X))
	return (34.0 + 16.0 * sin(x * 0.011) + 10.0 * sin(x * 0.027 + 1.0)) * dip


func _draw_far_hills(view: Rect2, horizon: float, shore_x: float) -> void:
	var r := _reveal(REVEAL_SHORE)
	if r <= 0.0:
		return
	var pts := PackedVector2Array()
	var x := view.position.x
	while x <= view.end.x + 30.0:
		var wx := x - shore_x * 0.5
		pts.append(Vector2(x, horizon - (52.0 + 20.0 * sin(wx * 0.006)) * r))
		x += 30.0
	pts.append(Vector2(view.end.x + 30.0, horizon))
	pts.append(Vector2(view.position.x, horizon))
	draw_colored_polygon(pts, Color(FAR_HILLS, r))


func _draw_shore(view: Rect2, horizon: float, shore_x: float, grow: float) -> void:
	var r := _reveal(REVEAL_SHORE)
	if r <= 0.0:
		return
	# The green hills rise up from the shoreline as they're revealed.
	var pts := PackedVector2Array()
	var x := view.position.x
	while x <= view.end.x + 20.0:
		pts.append(Vector2(x, horizon - _hill_height(x - shore_x) * grow * r))
		x += 20.0
	pts.append(Vector2(view.end.x + 20.0, horizon))
	pts.append(Vector2(view.position.x, horizon))
	draw_colored_polygon(pts, Color(HILL_BACK, r))

	# Two rows of houses: one along the hill tops, one lower down by the
	# water. Every few spots is a tree instead, for a bit of green.
	var step := 22.0
	var first := floorf((view.position.x - shore_x) / step)
	for row in 2:
		for i in range(int(first), int(first) + int(view.size.x / step) + 2):
			var wx := i * step + row * step * 0.5   # the lower row sits in between
			var hill := _hill_height(wx) * grow * r
			if hill < 8.0:
				continue                              # no houses in the bridge's gap
			var hx := shore_x + wx
			var hy := horizon - (hill if row == 0 else hill * 0.45)
			if posmod(i * 3 + row, 5) == 0:
				var size := (8.0 + float(posmod(i * 7, 4)) * 2.0) * grow * r
				draw_circle(Vector2(hx, hy + size * 0.5), size, Color(TREE_COLORS[posmod(i, 3)], r))
			else:
				_draw_house(Vector2(hx, hy + 4.0 * grow), i * 2 + row, grow * r, r)

	# A darker strip of shoreline in front.
	draw_rect(Rect2(view.position.x, horizon - 8.0 * r, view.size.x, 8.0 * r), Color(HILL_FRONT, r))


# A little house: a box in a pastel colour, sometimes with a red roof, and a
# row of windows. `n` picks its size and colour, so each house stays the
# same as the shore drifts by. `at` is the middle of its base.
func _draw_house(at: Vector2, n: int, s: float, a: float) -> void:
	var w := (14.0 + float(posmod(n * 5, 4)) * 3.0) * s
	var h := (12.0 + float(posmod(n * 7, 5)) * 4.0) * s
	draw_rect(Rect2(at.x - w / 2.0, at.y - h, w, h), Color(HOUSE_COLORS[posmod(n, HOUSE_COLORS.size())], a))
	if posmod(n, 3) != 0:   # two out of three have a pointy red roof
		draw_colored_polygon(PackedVector2Array([
			Vector2(at.x - w / 2.0 - 1.0, at.y - h), Vector2(at.x + w / 2.0 + 1.0, at.y - h),
			Vector2(at.x, at.y - h - w * 0.35)]), Color(ROOF, a))
	var wx := at.x - w / 2.0 + 3.0 * s
	while wx < at.x + w / 2.0 - 4.0 * s:
		draw_rect(Rect2(wx, at.y - h + 4.0 * s, 2.5 * s, 3.5 * s), Color(HOUSE_WINDOW, a * 0.8))
		wx += 6.0 * s


# --- Landmarks (layer d): bridge, palace and mosque ---------------------------

# The Bosphorus Bridge: two tall towers with a long cable sagging between
# them, thin hangers down to the road deck. Drawn BEHIND the shore, so the
# ends of the deck disappear into the hills. `at` is the middle of its base.
func _draw_bridge(at: Vector2, s: float) -> void:
	var r := _reveal(REVEAL_BRIDGE)
	if r <= 0.0:
		return
	var color := Color(BRIDGE, r)
	var base := at + Vector2(0, (1.0 - r) * 20.0)   # rises gently into place
	var deck_y := base.y - 26.0 * s
	var top_y := base.y - 104.0 * s
	var left := base.x - 58.0 * s
	var right := base.x + 58.0 * s

	# The road deck, running on into the hills on both sides.
	draw_rect(Rect2(base.x - 130.0 * s, deck_y, 260.0 * s, 4.0 * s), color)

	# The main cable: a gentle curve from tower top to tower top, dipping
	# almost down to the deck in the middle. Hangers drop from it.
	var cable := PackedVector2Array()
	for i in 21:
		var u := i / 20.0                       # 0 at the left tower, 1 at the right
		var sag := 1.0 - pow(2.0 * u - 1.0, 2)   # 0 at the towers, 1 in the middle
		cable.append(Vector2(lerpf(left, right, u), lerpf(top_y, deck_y - 6.0 * s, sag)))
	draw_polyline(cable, color, 2.0, true)
	for i in range(1, 20):
		draw_line(cable[i], Vector2(cable[i].x, deck_y), Color(BRIDGE, r * 0.5), 1.0)
	# Side cables, from each tower top down to the deck in the hills.
	draw_line(Vector2(left, top_y), Vector2(base.x - 120.0 * s, deck_y), color, 2.0, true)
	draw_line(Vector2(right, top_y), Vector2(base.x + 120.0 * s, deck_y), color, 2.0, true)

	# The two towers: a pair of legs joined by cross beams.
	for x in [left, right]:
		draw_rect(Rect2(x - 4.0 * s, top_y - 4.0 * s, 3.0 * s, base.y - top_y + 4.0 * s), color)
		draw_rect(Rect2(x + 1.0 * s, top_y - 4.0 * s, 3.0 * s, base.y - top_y + 4.0 * s), color)
		for beam_y in [top_y - 4.0 * s, top_y + 30.0 * s, deck_y + 4.0 * s]:
			draw_rect(Rect2(x - 4.0 * s, beam_y, 8.0 * s, 3.0 * s), color)


# A long, low waterfront palace, inspired by Dolmabahçe: two long wings with
# rows of windows, a taller middle with a triangular top, end pavilions,
# and a slim clock tower beside it. `at` is the middle of its base.
func _draw_palace(at: Vector2, grow: float) -> void:
	var r := _reveal(REVEAL_PALACE)
	if r <= 0.0:
		return
	var s := grow
	var base := at + Vector2(0, (1.0 - r) * 24.0)   # rises gently into place
	var a := r
	var wall := Color(PALACE, a)
	var shade := Color(PALACE_SHADE, a)

	# Long wings.
	draw_rect(Rect2(base.x - 115 * s, base.y - 26 * s, 230 * s, 26 * s), wall)
	draw_rect(Rect2(base.x - 115 * s, base.y - 5 * s, 230 * s, 5 * s), shade)
	draw_rect(Rect2(base.x - 115 * s, base.y - 28 * s, 230 * s, 3 * s), shade)   # roof line
	# End pavilions.
	for side in [-1.0, 1.0]:
		draw_rect(Rect2(base.x + side * 115 * s - 14 * s, base.y - 34 * s, 28 * s, 34 * s), wall)
	# The taller middle, with a triangular top.
	draw_rect(Rect2(base.x - 32 * s, base.y - 44 * s, 64 * s, 44 * s), wall)
	draw_colored_polygon(PackedVector2Array([
		Vector2(base.x - 36 * s, base.y - 44 * s), Vector2(base.x + 36 * s, base.y - 44 * s),
		Vector2(base.x, base.y - 58 * s)]), shade)
	# Rows of tall windows.
	var x := base.x - 106 * s
	while x < base.x + 104 * s:
		draw_rect(Rect2(x, base.y - 20 * s, 4 * s, 9 * s), Color(PALACE_WINDOW, a))
		x += 11 * s
	# The clock tower, a little to the right.
	var tower := base.x + 148 * s
	draw_rect(Rect2(tower - 6 * s, base.y - 62 * s, 12 * s, 62 * s), wall)
	draw_circle(Vector2(tower, base.y - 46 * s), 3.5 * s, Color(PALACE_WINDOW, a))   # clock face
	draw_circle(Vector2(tower, base.y - 64 * s), 7 * s, shade)                        # little dome
	draw_line(Vector2(tower, base.y - 70 * s), Vector2(tower, base.y - 78 * s), shade, 2.0)


# One mosque far away on a hill, soft and blue with haze.
func _draw_distant_mosque(at: Vector2, s: float) -> void:
	var r := _reveal(REVEAL_PALACE)
	if r <= 0.0:
		return
	var color := Color(HAZE_MOSQUE, r)
	var base := at + Vector2(0, (1.0 - r) * 16.0)
	draw_rect(Rect2(base.x - 60 * s, base.y - 34 * s, 120 * s, 34 * s), color)
	_half_ellipse(base + Vector2(-34 * s, -34 * s), 22 * s, 18 * s, color)   # side domes
	_half_ellipse(base + Vector2(34 * s, -34 * s), 22 * s, 18 * s, color)
	draw_rect(Rect2(base.x - 30 * s, base.y - 48 * s, 60 * s, 14 * s), color)
	_half_ellipse(base + Vector2(0, -48 * s), 36 * s, 32 * s, color)          # main dome
	for side in [-1.0, 1.0]:                                                   # minarets
		var mx: float = base.x + side * 78 * s
		var top := base.y - 120 * s
		draw_rect(Rect2(mx - 4 * s, top, 8 * s, base.y - top), color)
		draw_colored_polygon(PackedVector2Array([
			Vector2(mx - 5 * s, top), Vector2(mx + 5 * s, top), Vector2(mx, top - 22 * s)]), color)


func _half_ellipse(base_center: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var t := PI + PI * i / 16.0
		pts.append(base_center + Vector2(cos(t) * rx, sin(t) * ry))
	draw_colored_polygon(pts, color)


# --- Water and boats (layer a) --------------------------------------------------

func _draw_water(view: Rect2, horizon: float, win: Rect2) -> void:
	var r := _reveal(REVEAL_WATER)
	var top := WATER_TOP.lerp(SKY_LOW, 1.0 - r)   # misty at first, then clear blue
	_gradient(view.position.x, view.end.x, horizon, view.end.y, top, WATER_LOW.lerp(SKY_LOW, 1.0 - r))
	# Sunlight sparkling on the water: short lines that twinkle.
	for i in 30:
		var x := fposmod(i * 197.0 - scroll * 0.5, view.size.x + 200.0) + view.position.x - 100.0
		var y := horizon + 10.0 + float(i % 7) * (win.size.y * 0.06)
		var twinkle := 0.35 + 0.35 * sin(_time * 3.0 + i)
		draw_line(Vector2(x, y), Vector2(x + 18.0 + (i % 3) * 10.0, y), Color(GLINT, twinkle * r), 3.0)
	# A soft reflection of the palace under it.
	var p := _reveal(REVEAL_PALACE)
	if p > 0.0:
		var shore_x := (PARKED_SCROLL - scroll) * SHORE_DRIFT
		draw_rect(Rect2(shore_x + PALACE_X - 115.0, horizon + 2.0, 230.0, 14.0), Color(PALACE, 0.22 * p))


func _draw_boats(horizon: float, win: Rect2, grow: float) -> void:
	var r := _reveal(REVEAL_WATER)
	if r <= 0.0:
		return
	var water_bottom := win.size.y * 0.5
	for boat in BOATS:
		var depth: float = boat["depth"]
		# Nearer boats look bigger and slide past faster.
		var s := lerpf(0.9, 2.0, depth) * grow
		var x := fposmod(boat["x"] - scroll * 0.35 * (0.4 + depth) + _time * boat["speed"], 2000.0) - 1000.0
		var y := lerpf(horizon + 14.0, water_bottom, depth)
		var heading := signf(boat["speed"])
		if boat["kind"] == "ferry":
			_draw_ferry(Vector2(x, y), s, heading, r)
		else:
			_draw_small_boat(Vector2(x, y), s, heading, r)


# A Bosphorus ferry: white hull with a dark stripe, two decks, a funnel.
func _draw_ferry(at: Vector2, s: float, heading: float, a: float) -> void:
	_draw_wake(at, s * 1.4, heading, a)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-40, -8) * s, at + Vector2(40, -8) * s,
		at + Vector2(34, 0) * s, at + Vector2(-34, 0) * s]), Color(1, 1, 1, a))
	draw_rect(Rect2(at + Vector2(-37, -4) * s, Vector2(74, 3) * s), Color("2b3a55", a))
	for i in 9:   # a row of round portholes along the hull
		draw_circle(at + Vector2(-28 + i * 7, -6.2) * s, 1.1 * s, Color(PALACE_WINDOW, a))
	draw_rect(Rect2(at + Vector2(-28, -16) * s, Vector2(56, 8) * s), Color(1, 1, 1, a))
	draw_rect(Rect2(at + Vector2(-25, -13) * s, Vector2(50, 2.5) * s), Color(PALACE_WINDOW, a))
	draw_rect(Rect2(at + Vector2(-16, -22) * s, Vector2(32, 6) * s), Color(1, 1, 1, a))
	draw_rect(Rect2(at + Vector2(-3, -30) * s, Vector2(6, 8) * s), Color("e9e1cf", a))
	draw_rect(Rect2(at + Vector2(-3, -31) * s, Vector2(6, 2) * s), Color("2b3a55", a))
	# A glint of sunlight along the top.
	var shine := 0.4 + 0.4 * sin(_time * 2.5 + at.x * 0.01)
	draw_line(at + Vector2(-28, -16) * s, at + Vector2(28, -16) * s, Color(GLINT, shine * a), 2.0)


func _draw_small_boat(at: Vector2, s: float, heading: float, a: float) -> void:
	_draw_wake(at, s, heading, a)
	# Pointy at the front: flip the shape when heading left.
	var flip := Vector2(heading if heading != 0.0 else 1.0, 1.0)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-16, -5) * flip * s, at + Vector2(18, -5) * flip * s,
		at + Vector2(12, 0) * flip * s, at + Vector2(-12, 0) * flip * s]), Color(1, 1, 1, a))
	draw_rect(Rect2(at + Vector2(-6, -10) * s, Vector2(10, 5) * s), Color("e9e1cf", a))


# White lines trailing behind a boat.
func _draw_wake(at: Vector2, s: float, heading: float, a: float) -> void:
	var back := -heading if heading != 0.0 else 1.0
	for i in 2:
		var y := at.y - 1.0 + i * 3.0 * s
		draw_line(Vector2(at.x + back * 30 * s, y), Vector2(at.x + back * (60 + i * 14) * s, y + i * 2.0),
			Color(1, 1, 1, 0.45 * a), 2.0)


# --- Seagulls (layer c) -------------------------------------------------------

func _draw_gulls(win: Rect2) -> void:
	var r := _reveal(REVEAL_GULLS)
	if r <= 0.0:
		return
	for gull in GULLS:
		var t: float = _time * gull["speed"] + gull["phase"]
		# A lazy figure-eight loop around each gull's spot.
		var center: Vector2 = gull["at"] * win.size
		var loop: float = gull["loop"]
		var p := center + Vector2(cos(t) * loop, sin(t * 2.0) * loop * 0.4)
		_draw_gull(p, gull["size"], sin(_time * 6.0 + gull["phase"]), r)


# A gull is a soft "M": two wings that flap up and down.
func _draw_gull(at: Vector2, size: float, flap: float, a: float) -> void:
	var lift := flap * size * 0.35
	var wing := PackedVector2Array([
		at + Vector2(-size, -lift), at + Vector2(-size * 0.45, -size * 0.35 - lift * 0.5), at,
		at + Vector2(size * 0.45, -size * 0.35 - lift * 0.5), at + Vector2(size, -lift)])
	draw_polyline(wing, Color(GULL_EDGE, 0.8 * a), size * 0.22 + 2.0, true)
	draw_polyline(wing, Color(GULL, a), size * 0.22, true)


# --- Runway and wing --------------------------------------------------------------

func _draw_runway(view: Rect2, win: Rect2) -> void:
	if runway <= 0.0:
		return
	var top := lerpf(view.end.y, win.size.y * 0.24, runway)
	draw_rect(Rect2(view.position.x, top, view.size.x, view.end.y - top), RUNWAY)
	draw_rect(Rect2(view.position.x, top, view.size.x, 6), Color("8cb87a"))   # grass edge
	# Edge lights and centre-line dashes, rushing past.
	for i in 40:
		var x := fposmod(i * 120.0 - scroll * 1.6, view.size.x + 240.0) + view.position.x - 120.0
		draw_circle(Vector2(x, top + 14.0), 5.0, Color("ffe7a3"))
		draw_rect(Rect2(x, top + 70.0, 60.0, 8.0), Color(1, 1, 1, 0.8))


# A plane wing coming in from the lower left: the classic window-seat view.
func _draw_wing(win: Rect2) -> void:
	var w := win.size
	var wing := PackedVector2Array([
		Vector2(-w.x * 0.9, w.y * 0.36), Vector2(-w.x * 0.05, w.y * 0.16),
		Vector2(w.x * 0.05, w.y * 0.17), Vector2(-w.x * 0.55, w.y * 0.6)])
	draw_colored_polygon(wing, WING)
	draw_line(wing[0], wing[1], WING.lightened(0.5), 4.0, true)
	draw_line(wing[1], wing[2], WING.darkened(0.2), 4.0, true)


# --- The wall ---------------------------------------------------------------------

# The wall is drawn as two shapes, the top half and bottom half, each with
# a half-oval bite taken out. Together they leave an oval hole in the middle.
func _draw_wall_with_hole(win: Rect2) -> void:
	var outside := Rect2(Vector2(-60, -60), size + Vector2(120, 120))
	var hole := _window_shape(win, 0, 72)
	var cy := win.get_center().y
	var half := hole.size() / 2

	# Top half: wall corners, then the upper half of the hole, right to left.
	var top := PackedVector2Array([
		Vector2(outside.position.x, cy), outside.position,
		Vector2(outside.end.x, outside.position.y), Vector2(outside.end.x, cy)])
	for i in half + 1:
		top.append(hole[(hole.size() - i) % hole.size()])
	draw_colored_polygon(top, CABIN_WALL)

	# Bottom half: the lower half of the hole, left to right, then the corners.
	var bottom := PackedVector2Array()
	for i in range(half, -1, -1):
		bottom.append(hole[i])
	bottom.append_array(PackedVector2Array([
		Vector2(outside.end.x, cy), outside.end,
		Vector2(outside.position.x, outside.end.y), Vector2(outside.position.x, cy)]))
	draw_colored_polygon(bottom, CABIN_WALL)
