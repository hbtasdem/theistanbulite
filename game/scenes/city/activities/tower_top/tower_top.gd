# tower_top.gd
# ---------------------------------------------------------------------------
# The top of Galata Tower: the balcony on a clear day, with the whole city
# around you. This is where Hezârfen Ahmed Çelebi is said to have jumped
# from, in the 1630s, and flown across the Bosphorus to Üsküdar on wings he
# made himself (a legend: we only have the traveller Evliya Çelebi's word).
#
#   Drag sideways to walk around the balcony and look at the city: Beyoğlu,
#   the Bosphorus and Üsküdar, Sultanahmet, Eminönü and the Galata Bridge,
#   Süleymaniye.
#
#   Facing Üsküdar, swipe up to throw a paper glider at the Maiden's Tower.
#   It glides up first, then slowly glides down, leaving a dashed trail in
#   the sky. A strong, quick swipe lands it right by the Maiden's Tower; a
#   gentle one splashes down before it.
#
# Nothing can go wrong: every throw gets a friendly line.
# ---------------------------------------------------------------------------
extends MiniActivity

const CARD := Color("fff8e8")
const INK := Color("2b2238")

const FLIGHT_SECONDS := 3.6       # from your hand to the splash
const MAIDEN_AT := 0.35           # where the Maiden's Tower is, round the balcony
const THROW_FROM := 0.34          # you can throw when facing about here...
const THROW_RANGE := 0.06         # ...give or take this much

# What you see in each direction, going round: [where (0..1 round the
# balcony), name]. 0 is north.
const PLACES := [
	[0.0, "Beyoğlu"], [0.18, "Beyoğlu"], [0.32, "Üsküdar"], [0.46, "Sultanahmet"],
	[0.59, "Eminönü"], [0.67, "Süleymaniye"], [0.82, "Beyoğlu"],
]
# Half the circle (from the Golden Horn in the west, round through the north,
# to the Bosphorus in the east) looks over Beyoğlu's roofs, not water.
const ROOFS_FROM := 0.76
const ROOFS_TO := 0.24

var _view: ViewFromTheTop
var _hint: Label
var _done_buttons: HBoxContainer

## Which way you're facing, 0..1 round the balcony (0.25 = Üsküdar, east).
var facing := THROW_FROM

# The glider.
var flight_time := 0.0            # seconds since the throw
var closeness := 0.0              # 1 = lands right by the Maiden's Tower
var flying := false
var landed := false


func _ready() -> void:
	super._ready()
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = CARD
	style.set_corner_radius_all(36)
	style.content_margin_left = 32
	style.content_margin_right = 32
	style.content_margin_top = 28
	style.content_margin_bottom = 28
	card.add_theme_stylebox_override("panel", style)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(card)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	card.add_child(column)
	column.add_child(_label("The top of Galata Tower", 38))
	column.add_child(_label("Across the water is Üsküdar, where Hezârfen is said to have landed. " +
		"Throw a paper glider for him!", 24))

	_view = ViewFromTheTop.new()
	_view.activity = self
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.custom_minimum_size = Vector2(0, 520)
	column.add_child(_view)

	_hint = _label("", 26)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.custom_minimum_size = Vector2(0, 150)   # room for the longest line, so the view never jumps
	column.add_child(_hint)

	_done_buttons = HBoxContainer.new()
	_done_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_done_buttons.add_theme_constant_override("separation", 16)
	column.add_child(_done_buttons)
	_done_buttons.add_child(_button("Throw another", _new_glider))
	_done_buttons.add_child(_button("Go back down", finish))

	_new_glider()


# A fresh glider in your hand.
func _new_glider() -> void:
	flight_time = 0.0
	flying = false
	landed = false
	_show_buttons(false)
	_view.clear_trail()
	_update_hint()


# Show or hide "Throw another" and "Go back down". Hidden, they still keep
# their space, so the view doesn't change size (and the trail stays put).
func _show_buttons(on: bool) -> void:
	_done_buttons.modulate.a = 1.0 if on else 0.0
	for button: Button in _done_buttons.get_children():
		button.disabled = not on


# The hint while the glider is in your hand: it depends on where you face.
func _update_hint() -> void:
	if flying or landed:
		return
	if can_throw():
		_hint.text = "Swipe up to throw at the Maiden's Tower. Drag sideways to look around."
	else:
		_hint.text = "Enjoy the view! Walk back round to Üsküdar to throw your glider."


# You can only throw towards Üsküdar and the Maiden's Tower.
func can_throw() -> bool:
	return absf(wrapf(facing - THROW_FROM, -0.5, 0.5)) <= THROW_RANGE


# Walk round the balcony by `amount` (a fraction of the way round).
func turn(amount: float) -> void:
	facing = wrapf(facing + amount, 0.0, 1.0)
	_update_hint()


# The name of what you see in direction `f` (the nearest place).
func place_name(f: float) -> String:
	var best: String = PLACES[0][1]
	var best_gap := 2.0
	for place in PLACES:
		var gap := absf(wrapf(f - place[0], -0.5, 0.5))
		if gap < best_gap:
			best_gap = gap
			best = place[1]
	return best


# Is direction `f` over Beyoğlu's roofs (rather than water)?
func over_roofs(f: float) -> bool:
	return f >= ROOFS_FROM or f < ROOFS_TO


# Throw it. `power` is 0..1 (how long and quick the swipe was).
func throw(power: float) -> void:
	if flying or landed or not can_throw():
		return
	power = clampf(power, 0.0, 1.0)
	closeness = clampf(0.35 + power * 0.7, 0.0, 1.0)
	flight_time = 0.0
	flying = true
	_hint.text = "Wheee!"


## How far along the flight it is, 0 (in your hand) to 1 (splash).
func progress() -> float:
	return clampf(flight_time / FLIGHT_SECONDS, 0.0, 1.0)


func _process(delta: float) -> void:
	if flying:
		flight_time += delta
		if flight_time >= FLIGHT_SECONDS:
			_land()
	elif landed:
		flight_time += delta   # keeps counting, so the trail can fade out
	_view.queue_redraw()


func _land() -> void:
	flying = false
	landed = true
	flight_time = FLIGHT_SECONDS
	var text := ""
	if closeness >= 0.95:
		text = "Bullseye! Your glider landed right by the Maiden's Tower."
	elif closeness >= 0.75:
		text = "So close! It splashed down just before the Maiden's Tower."
	else:
		text = "It glided out over the Bosphorus and splashed down. Swipe harder to reach the Maiden's Tower!"
	text += " Hezârfen, they say, flew even further: all the way to Üsküdar."
	_hint.text = text
	_show_buttons(true)


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	return label


func _button(text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(220, 96)
	button.pressed.connect(on_press)
	return button


# ---------------------------------------------------------------------------
# The view from the balcony on a clear day (placeholder drawing). It's one
# long picture that goes all the way round (PANORAMA view-widths long), and
# the part you're facing is shown. Half of it is water and the old city:
#
#   the Bosphorus and Üsküdar, with the Maiden's Tower - Topkapı, Hagia
#   Sophia and the Blue Mosque - the Galata Bridge to Eminönü and Yeni
#   Mosque - Süleymaniye - the Haliç Bridge over the Golden Horn
#
# and the other half is Beyoğlu's roofs, on our side of the water.
#
# Karaköy's rooftops and the balcony railing are in front of it all.
#
# The glider is drawn pointing up and away from you, so you see its whole
# body: two white wings with dusty-pink folds and the keel in the middle.
# In your hand it's big. Thrown, it glides up into the sky, then slowly
# glides down to the water by the Maiden's Tower, getting smaller all the
# way. Its dashed trail stays in the sky and fades after
# the splash.
# ---------------------------------------------------------------------------
class ViewFromTheTop extends Control:
	const PANORAMA := 4.0                # how many view-widths make the full circle
	const SKY_TOP := Color("5fb8ec")
	const SKY_LOW := Color("d2effc")
	const CLOUD := Color("ffffff")
	const SUN := Color("fff6c2")
	const WATER := Color("2f8fc6")
	const WATER_FAR := Color("7cc6e8")
	const SPARKLE := Color("e6f7ff")
	const ASIA := Color("9dbfa8")         # Üsküdar's hills, hazy in the distance
	const FAR_HOUSES: Array[Color] = [Color("f4efe4"), Color("f2c7a0"), Color("e8a28a"), Color("f7e3b0")]
	# Our side's buildings: walls and roof tiles, as seen in the photos, a
	# little brighter.
	const WALLS: Array[Color] = [Color("f1e6d3"), Color("f6f2ea"), Color("f0cbbf"), Color("eac27c"), Color("f4e0a8"),
		Color("dcd7cf"), Color("e9a98f"), Color("cfe0ea"), Color("d6e8da"), Color("f7d6c6")]
	const TILES: Array[Color] = [Color("cf5d3b"), Color("bb5238"), Color("dc7550"), Color("b0493a"), Color("d86a44")]
	const FLAT_ROOF := Color("cfc9c0")
	const WINDOW := Color("4f5f73")
	const TREE := Color("8fb98a")
	const NET := Color(0.23, 0.2, 0.25, 0.25)
	const STONE := Color("d8d0c2")
	const ROOF_ROWS := 12
	const WATER_BAND := 0.13             # the water's depth on screen, as a part of the view's height
	const OLD_CITY := Color("b9cfa0")     # the historic peninsula
	const HAGIA_SOPHIA := Color("e2a08a")  # its famous pinkish-red walls
	const BLUE_MOSQUE := Color("c9d3dc")
	const DOME := Color("8fa3b8")
	const LABEL := Color("2b5a78")
	const RAILING := Color("3b2f3c")
	const PAPER := Color("ffffff")
	const FOLD := Color("d9b3ae")        # the dusty pink of the folds
	const OUTLINE := Color("2b2238")
	const RISE := 0.35                   # the part of the flight spent going up
	const WING_SPAN := 0.38              # half its wingspan in your hand, as a part of the view's width
	const NOSE_HEIGHT := 0.46            # how tall it is in your hand, as a part of the view's height
	const TRAIL_FADE := 2.5              # seconds the trail takes to fade after the splash

	var activity
	var _press_at := Vector2.ZERO
	var _press_time := 0
	var _turning := false                # this drag walks round the balcony
	# The glider's trail: where it has been, as fractions of the panorama's
	# width and the view's height (so it stays put in the sky if you look
	# around, or if the view changes size), and how wide.
	var _trail: Array[Vector3] = []

	func _ready() -> void:
		clip_contents = true   # the panorama and the glider stay inside the view

	func clear_trail() -> void:
		_trail.clear()

	func _panorama_width() -> float:
		return size.x * PANORAMA

	func _gui_input(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button and button.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if button.pressed:
				_press_at = button.position
				_press_time = Time.get_ticks_msec()
				_turning = false
				return
			if _turning:
				_turning = false
				return
			# Released without turning: was it a swipe up?
			var swipe := button.position - _press_at
			if swipe.y > -40.0:
				return   # too short, or not upwards
			var seconds := maxf((Time.get_ticks_msec() - _press_time) / 1000.0, 0.05)
			var length := clampf(-swipe.y / (size.y * 0.6), 0.0, 1.0)
			var quickness := clampf(0.25 / seconds, 0.0, 1.0)
			activity.throw(length * 0.6 + quickness * 0.4)
			return
		# Dragging sideways walks you round the balcony.
		var motion := event as InputEventMouseMotion
		if motion and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			accept_event()
			var moved := motion.position - _press_at
			if not _turning and absf(moved.x) > 24.0 and absf(moved.x) > absf(moved.y):
				_turning = true
			if _turning:
				activity.turn(-motion.relative.x / _panorama_width())

	# Where things are, from this view's size.
	func _horizon() -> float:
		return size.y * 0.42

	func _railing_top() -> float:
		return size.y * 0.92

	# How deep the band of water is, between the far shore and ours.
	func _water_depth() -> float:
		return size.y * WATER_BAND

	# A panorama x -> where it is on screen right now.
	func _to_screen(p: Vector2) -> Vector2:
		var wide := _panorama_width()
		return Vector2(size.x / 2.0 + wrapf(p.x / wide - activity.facing, -0.5, 0.5) * wide, p.y)

	# How much direction `f` (0..1 round) looks over Beyoğlu's hill instead of
	# water: 1 inside ROOFS_FROM..ROOFS_TO, fading out at the edges.
	func _beyoglu_amount(f: float) -> float:
		var into := minf(wrapf(f - activity.ROOFS_FROM, 0.0, 1.0), wrapf(activity.ROOFS_TO - f, 0.0, 1.0))
		var span: float = wrapf(activity.ROOFS_TO - activity.ROOFS_FROM, 0.0, 1.0)
		if wrapf(f - activity.ROOFS_FROM, 0.0, 1.0) > span:
			return 0.0   # outside Beyoğlu
		return smoothstep(0.0, 0.05, into)

	# Where our side's rooftops end and the water begins, at panorama x: a
	# band of water below the horizon, except over Beyoğlu, where the roofs go
	# all the way to the horizon.
	func _shore_y(x: float) -> float:
		var b := _beyoglu_amount(x / _panorama_width())
		return lerpf(_horizon() + _water_depth(), _horizon() - 2.0, b)

	# The Maiden's Tower, in panorama coordinates (where the glider aims).
	func _maiden_pos() -> Vector2:
		return Vector2(activity.MAIDEN_AT * _panorama_width(), _horizon() + _water_depth() * 0.45)

	# Where the glider's tail is, at `u` (0 = in your hand, 1 = splash), in
	# panorama coordinates. It glides UP first, to a high point above where
	# it will land, then slowly glides DOWN to the water. It hardly moves
	# sideways: nearly straight from your hand towards the Maiden's Tower.
	func _flight_point(u: float) -> Vector2:
		var wide := _panorama_width()
		var start := Vector2(activity.THROW_FROM * wide, size.y * 0.97)
		var tower := _maiden_pos() + Vector2(-26, 4)
		var c: float = activity.closeness
		# Shorter throws land nearer you: in the water just off our shore.
		var end_x := lerpf(start.x, tower.x, 0.4 + 0.6 * c)
		var end: Vector2 = Vector2(end_x, lerpf(_shore_y(end_x) - 4.0, tower.y, c))
		# (Drifting just a little to the side over the top, so the way up and
		# the way down don't draw over each other: the trail is a slim arc.)
		var x := lerpf(start.x, end.x, u) + sin(u * PI) * 25.0
		# The high point: up in the sky above the landing spot, reached at RISE.
		var peak_y := end.y - 130.0 * (0.6 + 0.4 * c)
		var y := 0.0
		if u < RISE:
			# Up: quick off your hand, slowing as it reaches the top.
			var t := u / RISE
			y = lerpf(start.y, peak_y, 1.0 - pow(1.0 - t, 2.0))
		else:
			# Down: easing over the top, then a long, slow glide to the water.
			var t := (u - RISE) / (1.0 - RISE)
			y = lerpf(peak_y, end.y, smoothstep(0.0, 1.0, t))
		return Vector2(x, y)

	# How big the glider is at `u`: 1 in your hand, very small far away.
	func _glider_scale(u: float) -> float:
		return pow(1.0 - u, 2.4) * 0.97 + 0.03

	# How it's turned at `u`: a very slight rock as it goes over the top and
	# glides down.
	func _glider_turn(u: float) -> float:
		return sin(u * TAU) * 0.1

	func _draw() -> void:
		var w := size.x
		var horizon := _horizon()
		var wide := _panorama_width()

		# The sky, the same all round: deep blue at the top, pale lower down.
		for k in 10:
			var t := k / 10.0
			draw_rect(Rect2(0, horizon * t, w, horizon / 10.0 + 1.0), SKY_TOP.lerp(SKY_LOW, t))
		# The water, the same all round (the rooftops cover most of it):
		# lighter far away, deeper blue close up.
		draw_rect(Rect2(0, horizon, w, size.y - horizon), WATER)
		for k in 5:
			var t := k / 5.0
			draw_rect(Rect2(0, horizon + t * _water_depth() * 0.6, w, _water_depth() * 0.13), WATER_FAR.lerp(WATER, t))

		# The panorama, shifted so the way you're facing is in the middle. It
		# goes round, so it's drawn up to three times side by side. It's drawn
		# in layers (far away first, then each row of roofs, nearest last), each
		# layer for all the copies, so nearer things are always in front.
		var start: float = w / 2.0 - activity.facing * wide
		var offsets: Array[float] = []
		for k in [-1, 0, 1]:
			var offset: float = start + k * wide
			if offset + wide > -200.0 and offset < w + 200.0:
				offsets.append(offset)
		for offset in offsets:
			draw_set_transform(Vector2(offset, 0))
			_draw_far(wide, horizon, offset)
		for row in ROOF_ROWS:
			for offset in offsets:
				draw_set_transform(Vector2(offset, 0))
				_draw_roof_row(row, wide, horizon, offset)
		for offset in offsets:
			draw_set_transform(Vector2(offset, 0))
			_draw_place_labels(wide, horizon)
		draw_set_transform(Vector2.ZERO)

		# The glider's trail in the sky, and the splash where it came down.
		_draw_trail()
		if activity.landed:
			var splash := _to_screen(_flight_point(1.0))
			var grow: float = minf((activity.flight_time - activity.FLIGHT_SECONDS) * 2.0, 1.0)
			draw_arc(splash, 4.0 + 8.0 * grow, 0, TAU, 24, PAPER, 2.0)
			draw_arc(splash, 7.0 + 14.0 * grow, 0, TAU, 24, SPARKLE, 1.5)

		_draw_railing(start)

		# Which way you're facing, at the top.
		_draw_facing_label()

		# Last, so it's in front of everything while it's still close to you.
		_draw_glider()

	# Everything far away, in panorama coordinates: clouds, the far shores
	# with their mosques, the water with its ships, and the bridges.
	func _draw_far(wide: float, horizon: float, offset: float) -> void:
		var h := size.y
		var water := _water_depth()
		var rng := RandomNumberGenerator.new()

		# The sun, in the south, and clouds all round.
		draw_circle(Vector2(wide * 0.5, horizon * 0.18), 22, SUN)
		rng.seed = 3
		for k in 9:
			var c := Vector2(wide * (k + rng.randf()) / 9.0, horizon * rng.randf_range(0.1, 0.45))
			var r := rng.randf_range(16.0, 28.0)
			draw_circle(c, r, CLOUD)
			draw_circle(c + Vector2(r * 1.1, 6), r * 0.8, CLOUD)
			draw_circle(c + Vector2(-r * 1.1, 8), r * 0.7, CLOUD)
			draw_rect(Rect2(c.x - r * 1.7, c.y + 4, r * 3.6, r * 0.75), CLOUD)

		# Sparkles on the water band.
		rng.seed = 5
		for k in 120:
			var p := Vector2(rng.randf() * wide, horizon + 6 + rng.randf() * water)
			draw_line(p, p + Vector2(3.0 + (p.y - horizon) * 0.08, 0), SPARKLE, 1.5)

		# East: the Asian side across the Bosphorus, low and hazy, with
		# Üsküdar's mosque, and the Maiden's Tower in the water.
		_draw_hills(wide * 0.12, wide * 0.42, horizon, 8.0, ASIA, rng, 70)
		_draw_mosque(Vector2(wide * 0.32, horizon), 0.6, 2, ASIA.darkened(0.25), ASIA.darkened(0.25))
		var maiden := _maiden_pos()
		draw_colored_polygon(Iso.ellipse(maiden, 10, 3), Color("d8c7ae"))
		draw_rect(Rect2(maiden.x - 6, maiden.y - 7, 12, 7), Color("f4efe4"))
		draw_rect(Rect2(maiden.x - 2.5, maiden.y - 19, 5, 12), Color("f4efe4"))
		draw_colored_polygon(PackedVector2Array([Vector2(maiden.x - 4, maiden.y - 19),
			Vector2(maiden.x + 4, maiden.y - 19), Vector2(maiden.x, maiden.y - 27)]), Color("7a8ea3"))

		# South to west, across the water: the old city. Topkapı's green
		# point, Hagia Sophia and the Blue Mosque, Yeni Mosque at Eminönü,
		# Süleymaniye on its hill, and more domes along the Golden Horn.
		var old_city := PackedVector2Array([Vector2(wide * 0.4, horizon + water * 0.35)])
		for k in 17:
			var x := lerpf(wide * 0.41, wide * 0.8, k / 16.0)
			old_city.append(Vector2(x, horizon - 8.0 - 7.0 * sin(k * 0.8)))
		old_city.append(Vector2(wide * 0.81, horizon + water * 0.35))
		draw_colored_polygon(old_city, OLD_CITY)
		rng.seed = 13
		for k in 120:
			var hx := rng.randf_range(wide * 0.44, wide * 0.79)
			draw_rect(Rect2(hx, horizon - rng.randf_range(0, 10), 4, 3), FAR_HOUSES[k % FAR_HOUSES.size()])
		for k in 7:
			draw_circle(Vector2(wide * 0.405 + k * 10, horizon - 3 - (k % 2) * 3), 7, OLD_CITY.darkened(0.3))
		draw_rect(Rect2(wide * 0.412, horizon - 10, 40, 8), Color("f4efe4"))
		_draw_mosque(Vector2(wide * 0.455, horizon - 4), 0.8, 4, HAGIA_SOPHIA, HAGIA_SOPHIA.darkened(0.15))
		_draw_mosque(Vector2(wide * 0.49, horizon - 6), 0.8, 6, BLUE_MOSQUE, DOME)
		_draw_mosque(Vector2(wide * 0.595, horizon + 4), 0.8, 2, BLUE_MOSQUE, DOME)
		_draw_mosque(Vector2(wide * 0.645, horizon - 12), 1.0, 4, BLUE_MOSQUE, DOME)
		_draw_mosque(Vector2(wide * 0.73, horizon - 8), 0.6, 2, BLUE_MOSQUE, DOME)
		# Further up the Golden Horn, low hills on both sides.
		_draw_hills(wide * 0.78, wide * 0.86, horizon, 5.0, ASIA, rng, 15)

		# Ships: a cruise ship by Galataport, ferries crossing, a small boat.
		_draw_ship(Vector2(wide * 0.2, horizon + water * 0.75), 1.6, true)
		for ferry in [Vector2(0.28, 0.5), Vector2(0.38, 0.7), Vector2(0.53, 0.55), Vector2(0.68, 0.8)]:
			_draw_ship(Vector2(wide * ferry.x, horizon + water * ferry.y), 0.8, false)

		# The bridges over the Golden Horn, crossing the water at an angle:
		# the Galata Bridge to Eminönü, then the Haliç Bridge with its white
		# towers, then the Atatürk Bridge.
		_draw_low_bridge(Vector2(wide * 0.54, horizon + water + 4), Vector2(wide * 0.6, horizon + water * 0.2), 12.0)
		_draw_halic_bridge(Vector2(wide * 0.65, horizon + water + 2), Vector2(wide * 0.7, horizon + water * 0.25))
		_draw_low_bridge(Vector2(wide * 0.715, horizon + water * 0.9), Vector2(wide * 0.74, horizon + water * 0.4), 4.0)

		# Far behind Beyoğlu: a few high-rises in the haze.
		for tower in [Vector2(0.92, 34), Vector2(0.95, 46), Vector2(0.97, 28), Vector2(1.04, 40), Vector2(1.06, 30)]:
			draw_rect(Rect2(wide * tower.x, horizon - tower.y, 12, tower.y), Color("b7c6d3"))

	# Place names, on top of everything in the panorama.
	func _draw_place_labels(wide: float, horizon: float) -> void:
		var font := get_theme_default_font()
		_draw_label(font, "Üsküdar", Vector2(wide * 0.32, horizon - 40))
		_draw_label(font, "Sultanahmet", Vector2(wide * 0.47, horizon - 42))
		_draw_label(font, "Eminönü", Vector2(wide * 0.595, horizon - 30))
		_draw_label(font, "Süleymaniye", Vector2(wide * 0.645, horizon - 62))
		_draw_label(font, "Galata Bridge", Vector2(wide * 0.585, horizon + _water_depth() * 0.75))
		_draw_label(font, "Haliç Bridge", Vector2(wide * 0.69, horizon + _water_depth() * 0.8))
		_draw_label(font, "Beyoğlu", Vector2(wide * 1.0, horizon - 60))

	# One row of buildings on our side, seen from above: row 0 is far away
	# (tiny, near the horizon), the last row is right below the balcony. The
	# buildings are of every kind: tiled roofs and flat roofs, cream, white,
	# pink and ochre fronts with lots of windows, a narrow street now and
	# then, a tree or a minaret. Only buildings on land (below the shore) are
	# drawn, and only the ones on screen.
	func _draw_roof_row(row: int, wide: float, horizon: float, offset: float) -> void:
		var t := float(row) / (ROOF_ROWS - 1)
		var y := lerpf(horizon - 2.0, _railing_top() + 30.0, pow(t, 1.6))
		var k := lerpf(0.08, 1.0, pow(t, 1.3))           # how big things are in this row
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + row
		var x := -rng.randf() * 60.0 * k
		while x < wide:
			var bw := rng.randf_range(60.0, 120.0) * k
			var kind := rng.randf()
			var tall := rng.randf_range(0.7, 1.4)
			var wall: Color = WALLS[rng.randi() % WALLS.size()]
			var roof_color: Color = TILES[rng.randi() % TILES.size()]
			var here := x
			x += bw + rng.randf_range(0.0, 6.0) * k
			if here + offset > size.x + 10.0 or here + bw + offset < -10.0:
				continue   # off screen
			var shore := _shore_y(here + bw / 2.0)
			if y < shore + 4.0 * k:
				continue   # this spot is water, or the far shore
			# Near the water, keep the buildings low so they never hide it
			# (from up here we see the waterfront roofs, then the water).
			var height := 110.0 * k * tall
			if shore > _horizon() + 2.0:
				height = minf(height, y - shore - 2.0)
				if height < 18.0 * k:
					continue
			if kind < 0.08:
				continue   # a narrow street
			if kind < 0.14:
				# A tree in a courtyard.
				draw_circle(Vector2(here + bw / 2.0, y - 18.0 * k), 22.0 * k, TREE)
				draw_circle(Vector2(here + bw / 2.0 + 14.0 * k, y - 10.0 * k), 16.0 * k, TREE.darkened(0.1))
				continue
			_draw_building(here, y, bw, height, k, wall, roof_color, kind < 0.6)
			if kind > 0.985:
				# Now and then, a white minaret rising between the roofs.
				var mx := here + bw * 0.8
				draw_rect(Rect2(mx - 4 * k, y - 230 * k, 8 * k, 230 * k), Color("f4f1ea"))
				draw_colored_polygon(PackedVector2Array([Vector2(mx - 6 * k, y - 230 * k), Vector2(mx + 6 * k, y - 230 * k),
					Vector2(mx, y - 262 * k)]), Color("8fa3b8"))

	# A building seen from a little above: its front wall with windows, and
	# the top of its roof behind (tiled, or flat with a few boxes on it).
	func _draw_building(x: float, ground: float, bw: float, bh: float, k: float, wall: Color, roof_color: Color, tiled: bool) -> void:
		var top := ground - bh
		var depth := 34.0 * k                       # how much of the roof we see from up here
		draw_rect(Rect2(x, top, bw, bh), wall)
		draw_rect(Rect2(x + bw - 6.0 * k, top, 6.0 * k, bh), wall.darkened(0.12))   # a bit of shade on the side
		# Windows: rows of small dark windows, only where they'd be visible.
		if k > 0.3:
			var row_gap := 26.0 * k
			var col_gap := 18.0 * k
			var wy := top + 10.0 * k
			while wy < ground - 14.0 * k:
				var wx := x + 7.0 * k
				while wx < x + bw - 12.0 * k:
					draw_rect(Rect2(wx, wy, 7.0 * k, 11.0 * k), WINDOW)
					wx += col_gap
				wy += row_gap
		if tiled:
			# A hipped roof of red tiles, seen from above: a wide trapezoid.
			draw_colored_polygon(PackedVector2Array([Vector2(x - 2 * k, top), Vector2(x + bw + 2 * k, top),
				Vector2(x + bw * 0.82, top - depth), Vector2(x + bw * 0.18, top - depth)]), roof_color)
			draw_line(Vector2(x + bw * 0.18, top - depth), Vector2(x - 2 * k, top), roof_color.darkened(0.2), maxf(1.0, 2 * k))
			draw_line(Vector2(x + bw * 0.82, top - depth), Vector2(x + bw + 2 * k, top), roof_color.darkened(0.2), maxf(1.0, 2 * k))
		else:
			# A flat roof: a grey top with a low wall round it and a few boxes
			# (air conditioners, water tanks) on it.
			draw_rect(Rect2(x, top - depth * 0.7, bw, depth * 0.7), FLAT_ROOF)
			draw_rect(Rect2(x, top - depth * 0.7, bw, 3.0 * k), FLAT_ROOF.darkened(0.15))
			if k > 0.2:
				draw_rect(Rect2(x + bw * 0.2, top - depth * 0.55, 12 * k, 9 * k), Color("e8e6e1"))
				draw_rect(Rect2(x + bw * 0.6, top - depth * 0.6, 16 * k, 12 * k), Color("9aa0a8"))

	# Low hills on the horizon between x0 and x1, dotted with little houses.
	func _draw_hills(x0: float, x1: float, horizon: float, rise: float, color: Color, rng: RandomNumberGenerator, houses: int) -> void:
		var hills := PackedVector2Array([Vector2(x0, horizon + 2)])
		for k in 9:
			hills.append(Vector2(lerpf(x0, x1, k / 8.0), horizon - rise - rise * 0.7 * sin(k * 1.2 + 0.5)))
		hills.append(Vector2(x1, horizon + 2))
		draw_colored_polygon(hills, color)
		rng.seed = int(x0)
		for k in houses:
			var hx := rng.randf_range(x0 + 6, x1 - 6)
			draw_rect(Rect2(hx, horizon - rng.randf_range(1, rise), 4, 3), FAR_HOUSES[k % FAR_HOUSES.size()])

	# A ship on the water: a white hull and cabin; a cruise ship is long and
	# tall, a ferry small with a dark funnel.
	func _draw_ship(at: Vector2, k: float, cruise: bool) -> void:
		if cruise:
			draw_rect(Rect2(at.x - 40 * k, at.y - 6 * k, 80 * k, 6 * k), Color("f4f4f6"))
			draw_rect(Rect2(at.x - 30 * k, at.y - 14 * k, 62 * k, 8 * k), Color("f4f4f6"))
			draw_rect(Rect2(at.x - 30 * k, at.y - 11 * k, 62 * k, 1.5 * k), Color("7fa3c4"))
			draw_rect(Rect2(at.x + 14 * k, at.y - 20 * k, 6 * k, 6 * k), Color("3a6fa8"))
		else:
			draw_rect(Rect2(at.x - 12 * k, at.y - 5 * k, 24 * k, 5 * k), Color("f4efe4"))
			draw_rect(Rect2(at.x - 7 * k, at.y - 9 * k, 14 * k, 4 * k), Color("f4efe4"))
			draw_rect(Rect2(at.x - 1 * k, at.y - 13 * k, 3 * k, 4 * k), OUTLINE)
			draw_line(at + Vector2(-26 * k, 0), at + Vector2(-13 * k, 0), SPARKLE, 1.5)   # its wake

	# A low bridge across the water, from `near` to `far` (seen at an angle).
	func _draw_low_bridge(near: Vector2, far: Vector2, thick: float) -> void:
		# The deck gets thinner as it goes away from us.
		var d := far - near
		var side := Vector2(-d.y, d.x).normalized()
		var deck := PackedVector2Array([near - side * thick * 0.5, far - side * thick * 0.2,
			far + side * thick * 0.2, near + side * thick * 0.5])
		draw_colored_polygon(deck, Color("dcd6cc"))
		# Its shadow on the water, and lamp posts along it.
		draw_line(near + Vector2(0, thick * 0.6), far + Vector2(0, thick * 0.25), Color("8d8a86"), 2.0)
		for i in range(1, 7):
			var p := near.lerp(far, i / 7.0)
			var tall := lerpf(thick * 0.9, thick * 0.35, i / 7.0)
			draw_line(p, p - Vector2(0, tall), Color("7b7f86"), 1.2)

	# The Haliç (Golden Horn) Metro Bridge: a deck at an angle, with two
	# white towers and fans of cables.
	func _draw_halic_bridge(near: Vector2, far: Vector2) -> void:
		_draw_low_bridge(near, far, 5.0)
		for f in [0.35, 0.65]:
			var foot := near.lerp(far, f)
			var top := foot + Vector2(0, -38)
			draw_line(foot, top, Color("f8f8fa"), 2.5)
			for k in 4:
				var reach := (k + 1) * 0.07
				draw_line(top + Vector2(0, 3), near.lerp(far, f - reach), Color("e6e7ec"), 1.0)
				draw_line(top + Vector2(0, 3), near.lerp(far, f + reach), Color("e6e7ec"), 1.0)

	# A mosque seen from far away: a base, a big dome, and minarets.
	func _draw_mosque(at: Vector2, k: float, minarets: int, walls: Color, dome: Color) -> void:
		draw_rect(Rect2(at.x - 22 * k, at.y - 12 * k, 44 * k, 12 * k), walls)
		draw_circle(at + Vector2(0, -12 * k), 14 * k, dome)
		draw_circle(at + Vector2(-15 * k, -11 * k), 6 * k, dome)
		draw_circle(at + Vector2(15 * k, -11 * k), 6 * k, dome)
		for m in minarets:
			# Spread the minarets out evenly on both sides of the dome.
			var side := -1.0 if m % 2 == 0 else 1.0
			var x := at.x + side * (26.0 + 9.0 * int(m / 2)) * k
			var top := at.y - (44.0 - 4.0 * int(m / 2)) * k
			draw_rect(Rect2(x - 1.5 * k, top, 3 * k, at.y - top), walls)
			draw_colored_polygon(PackedVector2Array([Vector2(x - 2.5 * k, top), Vector2(x + 2.5 * k, top),
				Vector2(x, top - 9 * k)]), dome)

	# The balcony railing in front of you: a dark metal rail on curved posts
	# with a fine net between them, and now and then a stone pillar with a
	# stone ball on top. They slide past as you walk round.
	func _draw_railing(start: float) -> void:
		var w := size.x
		var rail := _railing_top()
		var top := rail - 70.0
		draw_rect(Rect2(0, rail, w, size.y - rail), Color("cbb89a"))      # the stone ledge
		# The net: a fine criss-cross between the rail and the ledge.
		var step := 14.0
		var shift := fposmod(start, step)
		var x := shift - 80.0
		while x < w + 80.0:
			draw_line(Vector2(x, top), Vector2(x + 70.0, rail), NET, 1.0)
			draw_line(Vector2(x + 70.0, top), Vector2(x, rail), NET, 1.0)
			x += step
		# Curved posts holding the rail.
		var gap := w / 5.0
		var post := fposmod(start, gap)
		while post < w + gap:
			var curve := PackedVector2Array()
			for k in 9:
				var t := k / 8.0
				curve.append(Vector2(post - 18.0 * sin(t * PI * 0.5), lerpf(rail, top, t)))
			draw_polyline(curve, RAILING, 4.0)
			post += gap
		draw_line(Vector2(0, top), Vector2(w, top), RAILING, 6.0)         # the rail
		# Stone pillars with balls on top.
		var pillar_gap := _panorama_width() / 6.0
		var pillar := fposmod(start + pillar_gap * 0.3, pillar_gap)
		while pillar < w + 60.0:
			draw_rect(Rect2(pillar - 26, top - 6, 52, size.y - top + 6), STONE)
			draw_rect(Rect2(pillar - 30, top - 12, 60, 10), STONE.lightened(0.1))
			draw_rect(Rect2(pillar + 14, top - 6, 12, size.y - top + 6), STONE.darkened(0.1))
			draw_rect(Rect2(pillar - 8, top - 30, 16, 20), STONE.darkened(0.05))   # the neck
			draw_circle(Vector2(pillar, top - 50), 26, STONE.lightened(0.05))
			draw_circle(Vector2(pillar + 8, top - 44), 16, STONE)                  # shading on the ball
			pillar += pillar_gap

	# A place's name, centred on `at`.
	func _draw_label(font: Font, text: String, at: Vector2) -> void:
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(font, at - Vector2(width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, LABEL)

	# "◀ Facing Üsküdar ▶" at the top of the view.
	func _draw_facing_label() -> void:
		var font := get_theme_default_font()
		var text := "◀  Facing %s  ▶" % activity.place_name(activity.facing)
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var box := Rect2(size.x / 2.0 - width / 2.0 - 16, 12, width + 32, 40)
		draw_rect(box, Color(1, 1, 1, 0.75))
		draw_string(font, Vector2(box.position.x + 16, box.position.y + 28), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, OUTLINE)

	# A saved trail point -> panorama coordinates, at the view's current size.
	func _trail_point(t: Vector3) -> Vector2:
		return Vector2(t.x * _panorama_width(), t.y * size.y)

	# The dashed trail behind the glider, like the dotted line in a doodle:
	# thicker close to you, thinner far away. It fades after the splash.
	func _draw_trail() -> void:
		if _trail.size() < 2:
			return
		var alpha := 0.9
		if activity.landed:
			alpha *= clampf(1.0 - (activity.flight_time - activity.FLIGHT_SECONDS) / TRAIL_FADE, 0.0, 1.0)
		if alpha <= 0.0:
			return
		var travelled := 0.0   # along the trail, to switch between dash and gap
		for k in _trail.size() - 1:
			var a := _to_screen(_trail_point(_trail[k]))
			var b := _to_screen(_trail_point(_trail[k + 1]))
			if absf(a.x - b.x) > size.x:
				continue   # (where the panorama wraps round)
			travelled += a.distance_to(b)
			if fmod(travelled, 22.0) < 13.0:   # 13 px dash, 9 px gap
				draw_line(a, b, Color(1, 1, 1, alpha), _trail[k].z)

	# How much we see it from behind, at `u`: 0 on the way up (nose up, its
	# whole body showing), turning to 1 as it glides down below us (the nose
	# shortens and we see its back: the tail and the middle fold).
	func _glider_pitch(u: float) -> float:
		return smoothstep(RISE, RISE + 0.4, u)

	# The paper glider, drawn with its tail at `at`. Nose up, you see its
	# body: the two wings meet at the nose, and the keel (the middle fold)
	# sits between them. Seen from behind (pitch 1), the nose is short, the
	# wings spread flat, and the keel hangs below them like a fin.
	func _draw_glider() -> void:
		if activity.landed:
			return   # it's in the water: only the splash shows
		var at := Vector2.ZERO
		var k := 1.0
		var turn := 0.0
		var pitch := 0.0
		if activity.flying:
			var u: float = activity.progress()
			var here := _flight_point(u)
			at = _to_screen(here)
			k = _glider_scale(u)
			turn = _glider_turn(u)
			pitch = _glider_pitch(u)
			_trail.append(Vector3(here.x / _panorama_width(), here.y / size.y, clampf(4.0 * k + 1.5, 1.5, 4.0)))
		elif activity.can_throw():
			at = Vector2(size.x * 0.5, size.y * 0.97 + sin(Time.get_ticks_msec() / 500.0) * 5.0)
		else:
			return   # facing elsewhere: the glider waits in your hand, out of sight
		var w := size.x * WING_SPAN
		var h := size.y * NOSE_HEIGHT
		draw_set_transform(at, turn, Vector2(k, k))
		# The shape, between nose-up (pitch 0) and from-behind (pitch 1).
		var nose := Vector2(0, -h * lerpf(1.0, 0.28, pitch))
		var tip_y := -h * 0.08 * pitch                                  # wing tips lift a little
		var middle := Vector2(0, -h * 0.04 * (1.0 - pitch))
		var keel_top := Vector2(0, -h * lerpf(0.62, 0.0, pitch))
		var keel_bottom := Vector2(0, h * lerpf(0.08, 0.3, pitch))
		var keel_side := w * lerpf(0.2, 0.09, pitch)
		var left := Vector2(-w, tip_y)
		var right := Vector2(w, tip_y)
		# The wings: white, with a dusty-pink band along the middle fold.
		draw_colored_polygon(PackedVector2Array([nose, left, middle]), PAPER)
		draw_colored_polygon(PackedVector2Array([nose, middle, right]), PAPER.darkened(0.04))
		draw_colored_polygon(PackedVector2Array([nose, Vector2(-w * 0.3, middle.y), middle]), FOLD.lightened(0.35))
		draw_colored_polygon(PackedVector2Array([nose, middle, Vector2(w * 0.3, middle.y)]), FOLD.lightened(0.2))
		# The keel: the middle fold, in pink. From behind it's the back of the
		# plane, hanging below the wings.
		var keel := PackedVector2Array([keel_top, Vector2(-keel_side, h * 0.02), keel_bottom, Vector2(keel_side, h * 0.02)])
		draw_colored_polygon(keel, FOLD)
		draw_colored_polygon(PackedVector2Array([keel_top, keel_bottom, Vector2(keel_side, h * 0.02)]), FOLD.darkened(0.12))
		# Bold cartoon outlines: the wings, the keel, and the middle fold line.
		# (The drawing is scaled by k, so divide: 4 px on screen up close,
		# thinner as it gets small.)
		var line := clampf(6.0 * k, 1.0, 4.0) / k
		draw_polyline(PackedVector2Array([left, nose, right, middle, left]), OUTLINE, line)
		var keel_outline := keel.duplicate()
		keel_outline.append(keel[0])
		draw_polyline(keel_outline, OUTLINE, line)
		draw_line(keel_top, keel_bottom, OUTLINE, line * 0.7)
		draw_set_transform(Vector2.ZERO)
