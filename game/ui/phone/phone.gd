# phone.gd  (scene: ui/phone/phone.tscn)
# ---------------------------------------------------------------------------
# The player's phone: a reusable piece of UI that holds "apps" (the boarding
# pass scanner now; later the map, tips and the clock).
#
# It has two places to be:
#   PEEK  half tucked in at the right edge of the screen, about 1/3 of the
#         screen tall. The game world stays tappable around it.
#   OPEN  big, in the middle of the screen, with the world dimmed behind.
#
# The player swipes it from the edge towards the middle to open it (the
# phone follows the finger), or simply taps it. Swiping it back to the
# right, or tapping the dimmed world, tucks it away again.
#
# APPS: set_app() puts the boarding pass on the screen. Once Deniz has sent
# her list (see scripts/autoloads/deniz.gd), the phone adds two more apps
# by itself, Messages and "for Deniz" (her list), and a row of tabs at the
# bottom of the screen to switch between them. show_app("messages") opens
# one from code.
#
# How to use it (put it in a CanvasLayer above the HUD):
#
#     var phone: Phone = preload("res://ui/phone/phone.tscn").instantiate()
#     some_canvas_layer.add_child(phone)
#     phone.set_app(TicketScannerApp.new())   # what the screen shows
#     phone.show_app("messages")              # switch app (once it exists)
#     phone.peek()                            # slide in at the edge
#     phone.opened.connect(...)               # also: tucked
#
# The phone is drawn at one fixed "design size" (DESIGN_SIZE) and simply
# scaled up or down, so apps can be laid out once, in design units.
# ---------------------------------------------------------------------------
class_name Phone
extends Control

signal opened   # the phone is now big in the middle
signal tucked   # the phone is back at the edge

const DESIGN_SIZE := Vector2(540, 1020)   # the phone's size before scaling
const BEZEL := 18.0                       # the dark rim around the screen
const BODY_COLOR := Color("221d30")
const SCREEN_COLOR := Color("f7f3ec")
const INK := Color("2b2238")
## How far the finger must travel (as a part of the screen width) to bring
## the phone all the way from the edge to the middle.
const DRAG_SHARE := 0.45
const TAB_BAR_HEIGHT := 88.0
const TAB_COLOR := Color("e9e2d6")
const TAB_ACTIVE := Color("2b2238")

## When true (the city), putting the phone away slides it right off the
## screen instead of leaving it peeking at the edge. Swiping in from the
## edge (the scene's job) or open() brings it back.
var hidden_when_tucked := false

var _body: Panel            # the phone itself (scaled and moved)
var _app_holder: Control    # the apps go in here
var _apps := {}             # app id -> its Control
var _tab_bar: HBoxContainer # one button per app (shown with 2+ apps)
var _tabs := {}             # app id -> its tab Button
var _tab_titles := {}       # app id -> the tab's title
var _current := ""          # the app on screen
var _status_time: Label
var _backdrop: ColorRect    # dims the world while the phone is open

# 0 = peeking at the edge, 1 = fully open. Everything is laid out from this.
var _t := 0.0
var _tween: Tween
var _dragging := false
var _press_point := Vector2.ZERO
var _press_t := 0.0
var _moved := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE   # only the phone itself catches taps

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.08, 0.06, 0.13, 0.55)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.gui_input.connect(_on_backdrop_input)
	add_child(_backdrop)

	_build_body()
	get_viewport().size_changed.connect(_layout)
	visible = false
	_layout()
	add_to_group("phone")
	Deniz.changed.connect(_sync_story_apps)
	opened.connect(_on_opened)


# --- Building the phone ------------------------------------------------------

func _build_body() -> void:
	_body = Panel.new()
	_body.size = DESIGN_SIZE
	_body.pivot_offset = DESIGN_SIZE / 2.0   # tilt and grow around the middle
	var body_style := StyleBoxFlat.new()
	body_style.bg_color = BODY_COLOR
	body_style.set_corner_radius_all(72)
	body_style.shadow_color = Color(0, 0, 0, 0.25)
	body_style.shadow_size = 18
	_body.add_theme_stylebox_override("panel", body_style)
	_body.gui_input.connect(_on_body_input)
	add_child(_body)

	# The screen, inside the dark rim.
	var screen := Panel.new()
	screen.position = Vector2(BEZEL, BEZEL)
	screen.size = DESIGN_SIZE - Vector2(BEZEL, BEZEL) * 2.0
	screen.clip_contents = true
	screen.mouse_filter = Control.MOUSE_FILTER_PASS   # let drags reach the body
	var screen_style := StyleBoxFlat.new()
	screen_style.bg_color = SCREEN_COLOR
	screen_style.set_corner_radius_all(56)
	screen.add_theme_stylebox_override("panel", screen_style)
	_body.add_child(screen)

	# Status bar: the in-game time on the left, a little camera "notch" in
	# the middle, the airport on the right.
	_status_time = _label("07:40", 24)
	_status_time.position = Vector2(46, 22)
	screen.add_child(_status_time)
	var notch := Panel.new()
	notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notch.size = Vector2(120, 30)
	notch.position = Vector2((screen.size.x - 120) / 2.0, 16)
	var notch_style := StyleBoxFlat.new()
	notch_style.bg_color = BODY_COLOR
	notch_style.set_corner_radius_all(15)
	notch.add_theme_stylebox_override("panel", notch_style)
	screen.add_child(notch)
	var place := _label("IST", 24)
	place.position = Vector2(screen.size.x - 96, 22)
	screen.add_child(place)

	_app_holder = Control.new()
	_app_holder.position = Vector2(0, 70)
	_app_holder.size = screen.size - Vector2(0, 70)
	_app_holder.mouse_filter = Control.MOUSE_FILTER_PASS
	screen.add_child(_app_holder)

	# The tabs along the bottom of the screen (hidden with only one app).
	_tab_bar = HBoxContainer.new()
	_tab_bar.position = Vector2(34, screen.size.y - TAB_BAR_HEIGHT - 6)
	_tab_bar.size = Vector2(screen.size.x - 68, TAB_BAR_HEIGHT - 16)
	_tab_bar.add_theme_constant_override("separation", 8)
	_tab_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	_tab_bar.visible = false
	screen.add_child(_tab_bar)


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# --- Public controls -----------------------------------------------------------

# Put the boarding pass app on the screen (replaces the one before). The
# app is a Control; it gets the whole area under the status bar (above the
# tabs, once there are any), in design units.
func set_app(app: Control) -> void:
	add_app("pass", "Pass", app)
	show_app("pass")
	_sync_story_apps()


# Add an app (or replace the one with the same id). It gets a tab.
func add_app(id: String, title: String, app: Control) -> void:
	if _apps.has(id):
		_apps[id].queue_free()
	else:
		var tab := Button.new()
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.focus_mode = Control.FOCUS_NONE
		tab.add_theme_font_size_override("font_size", 24)
		tab.mouse_filter = Control.MOUSE_FILTER_PASS
		tab.pressed.connect(func():
			AudioManager.play_sfx("ui_tap")
			show_app(id))
		_tab_bar.add_child(tab)
		_tabs[id] = tab
	_tab_titles[id] = title
	_apps[id] = app
	app.visible = false
	_app_holder.add_child(app)
	_fit_apps()


func has_app(id: String) -> bool:
	return _apps.has(id)


# Switch to an app by id ("pass", "messages", "list").
func show_app(id: String) -> void:
	if not _apps.has(id):
		return
	_current = id
	for app_id in _apps:
		_apps[app_id].visible = app_id == id
	if id == "messages" and is_open():
		Deniz.mark_read()
	_style_tabs()


# Once Deniz has sent her list, the phone gets Messages and her list.
func _sync_story_apps() -> void:
	if Deniz.has_list() and not has_app("messages"):
		add_app("messages", "Messages", DenizMessagesApp.new())
		add_app("list", "For Deniz", DenizListApp.new())
	_style_tabs()


func _fit_apps() -> void:
	_tab_bar.visible = _apps.size() > 1
	var area := _app_holder.size
	if _tab_bar.visible:
		area.y -= TAB_BAR_HEIGHT
	for id in _apps:
		_apps[id].size = area


func _style_tabs() -> void:
	for id in _tabs:
		var tab: Button = _tabs[id]
		var active: bool = id == _current
		var title: String = _tab_titles[id]
		if id == "messages" and Deniz.unread() > 0:
			title += " (%d)" % Deniz.unread()
		tab.text = title
		var style := StyleBoxFlat.new()
		style.bg_color = TAB_ACTIVE if active else TAB_COLOR
		style.set_corner_radius_all(30)
		style.content_margin_left = 8
		style.content_margin_right = 8
		for state in ["normal", "hover", "pressed", "focus"]:
			tab.add_theme_stylebox_override(state, style)
		var ink := Color.WHITE if active else INK
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			tab.add_theme_color_override(state, ink)


func _on_opened() -> void:
	if _current == "messages":
		Deniz.mark_read()
	elif Deniz.unread() > 0:
		show_app("messages")   # a new message: show it straight away
		Deniz.mark_read()


# Slide in at the right edge (from off-screen the first time).
func peek() -> void:
	if not visible:
		visible = true
		_t = -0.25   # start a bit further right, out of view
		_layout()
	_animate_to(0.0)


func open() -> void:
	visible = true
	_animate_to(1.0)


func tuck() -> void:
	if hidden_when_tucked:
		slide_out()
	else:
		_animate_to(0.0)


# Slide away off the right edge of the screen and hide (peek() brings it back).
func slide_out() -> void:
	await _animate_to(-0.3)
	visible = false


func is_open() -> bool:
	return visible and _t > 0.5


# Is this screen point on the phone (or is the phone open, covering all)?
# Scenes use this to ignore world taps that were meant for the phone.
func covers(point: Vector2) -> bool:
	if not visible:
		return false
	return is_open() or _body.get_global_rect().has_point(point)


# A little nudge to say "look at me" (e.g. "scan your ticket first").
func wiggle() -> void:
	if not visible or is_open() or _dragging:
		return
	var home := _body.position
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	for i in 2:
		tween.tween_property(_body, "position:x", home.x - 36.0, 0.14)
		tween.tween_property(_body, "position:x", home.x, 0.18)


# --- Layout: everything follows from _t -----------------------------------------

func _animate_to(target: float) -> void:
	if _tween:
		_tween.kill()
	var was_open := is_open()
	var seconds := 0.35 * absf(target - _t) + 0.1
	_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_set_t, _t, target, seconds)
	await _tween.finished
	if target >= 1.0 and not was_open:
		opened.emit()
	elif target <= 0.0 and was_open:
		tucked.emit()


func _set_t(value: float) -> void:
	_t = value
	_layout()


func _layout() -> void:
	if _body == null:
		return
	var screen := get_viewport_rect().size
	# OPEN: as big as fits nicely in the middle.
	var open_scale := minf(screen.x * 0.86 / DESIGN_SIZE.x, screen.y * 0.82 / DESIGN_SIZE.y)
	var open_pos := (screen - DESIGN_SIZE * open_scale) / 2.0
	# PEEK: 1/3 of the screen tall, half of it showing at the right edge.
	var peek_scale := (screen.y / 3.0) / DESIGN_SIZE.y
	var peek_size := DESIGN_SIZE * peek_scale
	var peek_pos := Vector2(screen.x - peek_size.x * 0.5, screen.y * 0.6 - peek_size.y / 2.0)

	var t := clampf(_t, -1.0, 1.0)
	var top_left: Vector2   # where the phone's top-left corner should appear
	var s: float
	if t < 0.0:   # sliding in from off-screen: same size as peeking
		s = peek_scale
		top_left = peek_pos + Vector2(-t * peek_size.x * 2.0, 0)
	else:
		s = lerpf(peek_scale, open_scale, t)
		top_left = peek_pos.lerp(open_pos, t)
	_body.scale = Vector2(s, s)
	# The phone grows around its middle (pivot_offset), so shift it to put
	# its top-left corner where we want it.
	_body.position = top_left - _body.pivot_offset * (1.0 - s)
	_body.rotation = deg_to_rad(lerpf(-8.0, 0.0, clampf(t, 0.0, 1.0)))   # a playful tilt at the edge

	_backdrop.modulate.a = clampf(t, 0.0, 1.0)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP if t > 0.5 else Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	if visible:
		_status_time.text = Layover.format_time(Layover.now())


# --- Touch: swipe or tap -------------------------------------------------------
# On phones, touches also arrive as mouse events, so we only need to handle
# the mouse here (and on the Mac, a mouse is a mouse).

func _on_body_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_dragging = true
			_moved = false
			_press_point = button.global_position   # where the finger went down
			_press_t = _t
			if _tween:
				_tween.kill()
		elif _dragging:
			_dragging = false
			_on_release()
		accept_event()
		return

	var motion := event as InputEventMouseMotion
	if motion and _dragging:
		var dx := motion.global_position.x - _press_point.x
		if absf(dx) > 16.0:
			_moved = true
		if _moved:
			# Dragging left opens, dragging right closes.
			var share := -dx / (get_viewport_rect().size.x * DRAG_SHARE)
			_set_t(clampf(_press_t + share, 0.0, 1.0))
		accept_event()


func _on_release() -> void:
	if not _moved:
		# A plain tap: open from the edge (taps on an open phone are for
		# the app's buttons, which handle them themselves).
		if _press_t < 0.5:
			AudioManager.play_sfx("ui_tap")
			open()
		return
	# After a swipe, snap to whichever end is closer to where it was heading.
	if _press_t < 0.5:
		_animate_to(1.0 if _t > 0.3 else 0.0)
	elif _t < 0.75:
		tuck()
	else:
		_animate_to(1.0)


# Tapping the dimmed world closes the phone.
func _on_backdrop_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed and is_open():
		tuck()
		accept_event()
