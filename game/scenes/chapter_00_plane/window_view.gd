# window_view.gd
# ---------------------------------------------------------------------------
# A close-up of the player's window: an oval window frame filling most of the
# screen, with a golden-hour Istanbul skyline (domes, minarets, water) drawn
# in code behind it.
#
# Two uses:
#   await window_view.play_landing()   # the opening: slide, touch down, slow
#   window_view.open_for_looking()     # when the player taps their window;
#                                      # tap anywhere to close (emits `closed`)
#
# Everything is drawn in _draw(), back to front: sky, sun, far hills,
# skyline, water, runway, wing, then the cabin wall with its oval hole.
# ---------------------------------------------------------------------------
class_name WindowView
extends Control

signal closed

const SKY_TOP := Color("40305e")
const SKY_MID := Color("e8875a")
const SKY_LOW := Color("f7c873")
const SUN := Color("fff0c2")
const HILLS := Color("b07a8f")
const SKYLINE := Color("5b3a5e")
const WATER_TOP := Color("d88f72")
const WATER_LOW := Color("6c4f86")
const RUNWAY := Color("4a4552")
const WING := Color("d9d4de")
const CABIN_WALL := Color("ede7dd")
const FRAME_INNER := Color("cfc6b8")
const FRAME_OUTER := Color("b9afa3")

const PATTERN_WIDTH := 2480.0   # the skyline repeats every this many pixels

# Animated values (tweened by play_landing):
var scroll := 0.0       # how far the scenery has slid past, in pixels
var speed := 0.0        # pixels per second
var descent := 0.0      # 0 = high up, 1 = on the ground
var runway := 0.0       # 0 = no runway in view, 1 = fully in view
var bank := 0.0         # tilt of the plane in radians

var _shake_time := 0.0
var _shake_strength := 0.0
var _closable := false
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


# The opening scene: the city slides past, the plane comes down and touches
# down (a small shake), then rolls to a stop. Use with `await`.
func play_landing() -> void:
	visible = true
	modulate.a = 1.0
	scale = Vector2.ONE
	_closable = false
	scroll = 0.0
	speed = 520.0
	descent = 0.0
	runway = 0.0
	bank = deg_to_rad(4.0)
	AudioManager.play_loop("engine_hum")

	# Chapter title fades in, then out.
	var title := create_tween()
	title.tween_property(_title, "modulate:a", 1.0, 0.8).set_delay(0.4)
	title.tween_property(_title, "modulate:a", 0.0, 0.8).set_delay(2.4)

	# Coming down: level the wings, sink towards the city, runway appears.
	var approach := create_tween().set_parallel()
	approach.tween_property(self, "bank", 0.0, 3.0).set_trans(Tween.TRANS_SINE)
	approach.tween_property(self, "descent", 1.0, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	approach.tween_property(self, "runway", 1.0, 2.0).set_delay(3.0).set_trans(Tween.TRANS_SINE)
	approach.tween_property(self, "speed", 900.0, 5.0)
	await approach.finished

	# Touchdown!
	AudioManager.play_sfx("touchdown")
	shake(16.0, 0.7)

	# Brakes: slow down to a stop.
	var brake := create_tween()
	brake.tween_property(self, "speed", 0.0, 3.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await brake.finished
	AudioManager.stop_loop("engine_hum")
	await get_tree().create_timer(0.5).timeout


# Shrink and fade the window away, so the cabin behind it shows ("pull out").
func pull_out(seconds: float) -> void:
	pivot_offset = size / 2.0
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "scale", Vector2(0.3, 0.3), seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(self, "modulate:a", 0.0, seconds * 0.8).set_delay(seconds * 0.2)
	await tween.finished
	visible = false
	scale = Vector2.ONE


# Show the parked view (after landing) until the player taps to close.
func open_for_looking() -> void:
	speed = 0.0
	descent = 1.0
	runway = 1.0
	bank = 0.0
	scale = Vector2.ONE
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
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.3)
	await tween.finished
	visible = false
	_close_hint.visible = false
	closed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	scroll += speed * delta
	_shake_time = maxf(0.0, _shake_time - delta)
	queue_redraw()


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

	# --- The outside world, tilted by the bank and shaken by touchdown ---
	draw_set_transform(win.get_center() + shake_offset, bank, Vector2.ONE)
	var view := Rect2(-win.size * 0.75, win.size * 1.5)    # a bit bigger than the window
	var horizon := lerpf(-win.size.y * 0.02, win.size.y * 0.12, descent)
	_draw_sky(view, horizon)
	_draw_hills(view, horizon)
	_draw_skyline(view, horizon)
	_draw_water(view, horizon)
	_draw_runway(view, win)
	_draw_wing(win)
	draw_set_transform(shake_offset, 0.0, Vector2.ONE)

	# --- The cabin wall around the window (with an oval hole) ---
	_draw_wall_with_hole(win)
	var frame := _window_shape(win, 10)
	frame.append(frame[0])
	draw_polyline(frame, FRAME_INNER, 22.0, true)
	var outer := _window_shape(win, 26)
	outer.append(outer[0])
	draw_polyline(outer, FRAME_OUTER, 8.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_sky(view: Rect2, horizon: float) -> void:
	var top := view.position.y
	draw_polygon(PackedVector2Array([
		Vector2(view.position.x, top), Vector2(view.end.x, top),
		Vector2(view.end.x, horizon - 160), Vector2(view.position.x, horizon - 160)]),
		PackedColorArray([SKY_TOP, SKY_TOP, SKY_MID, SKY_MID]))
	draw_polygon(PackedVector2Array([
		Vector2(view.position.x, horizon - 160), Vector2(view.end.x, horizon - 160),
		Vector2(view.end.x, horizon), Vector2(view.position.x, horizon)]),
		PackedColorArray([SKY_MID, SKY_MID, SKY_LOW, SKY_LOW]))
	# The low sun, with a soft glow.
	var sun := Vector2(view.size.x * 0.12, horizon - 110)
	for i in 4:
		draw_circle(sun, 60.0 + i * 34.0, Color(SUN, 0.10))
	draw_circle(sun, 52.0, SUN)


func _draw_hills(view: Rect2, horizon: float) -> void:
	var pts := PackedVector2Array()
	var shift := fmod(scroll * 0.15, 900.0)
	var x := view.position.x
	while x <= view.end.x + 30.0:
		var wx := x + shift
		pts.append(Vector2(x, horizon - 40.0 - 24.0 * sin(wx * 0.004) - 14.0 * sin(wx * 0.011)))
		x += 30.0
	pts.append(Vector2(view.end.x + 30.0, horizon))
	pts.append(Vector2(view.position.x, horizon))
	draw_colored_polygon(pts, Color(HILLS, 0.7))


# The skyline, placed by hand so it always reads as Istanbul: mosques with
# domes and minarets, low buildings, and one Galata-style tower.
# x = where it starts, w = width, h = height (pixels at normal size).
const SKYLINE_LAYOUT: Array[Dictionary] = [
	{ "kind": "block", "x": 0, "w": 60, "h": 30 },
	{ "kind": "mosque", "x": 80, "w": 230, "h": 70, "minarets": 4 },
	{ "kind": "block", "x": 340, "w": 70, "h": 38 },
	{ "kind": "block", "x": 415, "w": 50, "h": 26 },
	{ "kind": "tower", "x": 500, "w": 48, "h": 110 },
	{ "kind": "block", "x": 570, "w": 80, "h": 34 },
	{ "kind": "mosque", "x": 690, "w": 180, "h": 58, "minarets": 2 },
	{ "kind": "block", "x": 900, "w": 60, "h": 28 },
	{ "kind": "block", "x": 965, "w": 90, "h": 42 },
	{ "kind": "mosque", "x": 1100, "w": 250, "h": 76, "minarets": 4 },
	{ "kind": "block", "x": 1390, "w": 50, "h": 30 },
	{ "kind": "block", "x": 1445, "w": 70, "h": 44 },
	{ "kind": "mosque", "x": 1560, "w": 160, "h": 54, "minarets": 2 },
	{ "kind": "block", "x": 1750, "w": 80, "h": 32 },
	{ "kind": "block", "x": 1840, "w": 60, "h": 24 },
	{ "kind": "mosque", "x": 1940, "w": 210, "h": 66, "minarets": 4 },
	{ "kind": "block", "x": 2180, "w": 70, "h": 38 },
	{ "kind": "block", "x": 2260, "w": 90, "h": 28 },
	{ "kind": "block", "x": 2370, "w": 60, "h": 46 },
]


func _draw_skyline(view: Rect2, horizon: float) -> void:
	var size_scale := lerpf(0.85, 1.25, descent)   # the city grows as we come down
	var pattern := PATTERN_WIDTH * size_scale
	var shift := fmod(scroll * 0.5, pattern)
	# Draw the repeating pattern enough times to cover the whole view.
	var start := view.position.x - shift
	while start < view.end.x:
		for building in SKYLINE_LAYOUT:
			var left: float = start + float(building["x"]) * size_scale
			var width: float = building["w"] * size_scale
			if left + width < view.position.x - 60.0 or left > view.end.x + 60.0:
				continue
			var height: float = building["h"] * size_scale
			match building["kind"]:
				"mosque":
					_draw_mosque(left, horizon, width, height, building["minarets"], size_scale)
				"tower":
					_draw_tower(left, horizon, width, height)
				_:
					draw_rect(Rect2(left, horizon - height, width, height), SKYLINE.lightened(0.06))
		start += pattern


func _draw_mosque(left: float, ground: float, w: float, h: float, minarets: int, s: float) -> void:
	var cx := left + w / 2.0
	var base_top := ground - h * 0.55
	draw_rect(Rect2(left + w * 0.12, base_top, w * 0.76, h * 0.55), SKYLINE)
	# Two small side domes and one big main dome on a short drum.
	_half_ellipse(Vector2(cx - w * 0.24, base_top), w * 0.13, w * 0.11, SKYLINE)
	_half_ellipse(Vector2(cx + w * 0.24, base_top), w * 0.13, w * 0.11, SKYLINE)
	draw_rect(Rect2(cx - w * 0.22, base_top - h * 0.18, w * 0.44, h * 0.18), SKYLINE)
	_half_ellipse(Vector2(cx, base_top - h * 0.18), w * 0.23, w * 0.2, SKYLINE)
	draw_line(Vector2(cx, base_top - h * 0.18 - w * 0.2), Vector2(cx, base_top - h * 0.18 - w * 0.2 - 12 * s), SKYLINE, 2.0)
	# Minarets: thin towers with a little balcony and a pointed cap.
	var spots := [0.03, 0.97] if minarets == 2 else [0.0, 0.1, 0.9, 1.0]
	for f in spots:
		var mx: float = left + w * f
		var top := ground - h * 1.9
		draw_rect(Rect2(mx - 4 * s, top, 8 * s, ground - top), SKYLINE)
		draw_rect(Rect2(mx - 7 * s, top + (ground - top) * 0.3, 14 * s, 4 * s), SKYLINE)
		draw_colored_polygon(PackedVector2Array([
			Vector2(mx - 5 * s, top), Vector2(mx + 5 * s, top), Vector2(mx, top - 26 * s)]), SKYLINE)


func _draw_tower(left: float, ground: float, w: float, h: float) -> void:
	draw_rect(Rect2(left, ground - h, w, h), SKYLINE)
	draw_colored_polygon(PackedVector2Array([
		Vector2(left - 4, ground - h), Vector2(left + w + 4, ground - h),
		Vector2(left + w / 2.0, ground - h - w * 0.9)]), SKYLINE)


func _half_ellipse(base_center: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 17:
		var t := PI + PI * i / 16.0
		pts.append(base_center + Vector2(cos(t) * rx, sin(t) * ry))
	draw_colored_polygon(pts, color)


func _draw_water(view: Rect2, horizon: float) -> void:
	draw_polygon(PackedVector2Array([
		Vector2(view.position.x, horizon), Vector2(view.end.x, horizon),
		Vector2(view.end.x, view.end.y), Vector2(view.position.x, view.end.y)]),
		PackedColorArray([WATER_TOP, WATER_TOP, WATER_LOW, WATER_LOW]))
	# Sun glints on the water, sliding past faster than the city (closer).
	for i in 26:
		var spacing := 130.0
		var x := fposmod(i * spacing * 1.7 - scroll * 0.9, view.size.x + 200.0) + view.position.x - 100.0
		var y := horizon + 14.0 + (i % 6) * 22.0
		draw_line(Vector2(x, y), Vector2(x + 26.0 + (i % 3) * 14.0, y), Color(SUN, 0.55), 3.0)


func _draw_runway(view: Rect2, win: Rect2) -> void:
	if runway <= 0.0:
		return
	var top := lerpf(view.end.y, win.size.y * 0.24, runway)
	draw_rect(Rect2(view.position.x, top, view.size.x, view.end.y - top), RUNWAY)
	draw_rect(Rect2(view.position.x, top, view.size.x, 6), RUNWAY.lightened(0.25))
	# Edge lights and centre-line dashes, rushing past.
	for i in 40:
		var x := fposmod(i * 120.0 - scroll * 1.6, view.size.x + 240.0) + view.position.x - 120.0
		draw_circle(Vector2(x, top + 14.0), 5.0, Color("ffd27a"))
		draw_rect(Rect2(x, top + 70.0, 60.0, 8.0), Color(1, 1, 1, 0.75))


# A plane wing coming in from the lower left: the classic window-seat view.
func _draw_wing(win: Rect2) -> void:
	var w := win.size
	var wing := PackedVector2Array([
		Vector2(-w.x * 0.9, w.y * 0.36), Vector2(-w.x * 0.05, w.y * 0.16),
		Vector2(w.x * 0.05, w.y * 0.17), Vector2(-w.x * 0.55, w.y * 0.6)])
	draw_colored_polygon(wing, WING)
	draw_line(wing[0], wing[1], WING.lightened(0.4), 4.0, true)
	draw_line(wing[1], wing[2], WING.darkened(0.2), 4.0, true)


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
