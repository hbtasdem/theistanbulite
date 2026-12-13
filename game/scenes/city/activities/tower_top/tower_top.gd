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
	const HOUSES: Array[Color] = [Color("f6c86b"), Color("f2a38a"), Color("9fd8cf"), Color("f4b6c2"),
		Color("f7e3b0"), Color("b9d9f2")]
	const FAR_HOUSES: Array[Color] = [Color("f4efe4"), Color("f2c7a0"), Color("e8a28a"), Color("f7e3b0")]
	const OLD_CITY := Color("b9cfa0")     # the historic peninsula
	const HAGIA_SOPHIA := Color("e2a08a")  # its famous pinkish-red walls
	const BLUE_MOSQUE := Color("c9d3dc")
	const DOME := Color("8fa3b8")
	const ROOF := Color("e0623f")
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

	# A panorama x -> where it is on screen right now.
	func _to_screen(p: Vector2) -> Vector2:
		var wide := _panorama_width()
		return Vector2(size.x / 2.0 + wrapf(p.x / wide - activity.facing, -0.5, 0.5) * wide, p.y)

	# Where the glider's tail is, at `u` (0 = in your hand, 1 = splash), in
	# panorama coordinates. It glides UP first, to a high point above where
	# it will land, then slowly glides DOWN to the water. It hardly moves
	# sideways: nearly straight from your hand towards the Maiden's Tower.
	func _flight_point(u: float) -> Vector2:
		var wide := _panorama_width()
		var horizon := _horizon()
		var start := Vector2(activity.THROW_FROM * wide, size.y * 0.97)
		var tower := Vector2(activity.MAIDEN_AT * wide - 26, horizon + 24)
		var c: float = activity.closeness
		# Shorter throws land nearer you (lower down), short of the tower.
		var end: Vector2 = Vector2(lerpf(start.x, tower.x, 0.4 + 0.6 * c), lerpf(horizon + 160, tower.y, c))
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

		# The water, the same all round (Beyoğlu's roofs cover it in the north):
		# lighter far away, deep blue close up.
		draw_rect(Rect2(0, horizon, w, size.y - horizon), WATER)
		for k in 6:
			var t := k / 6.0
			draw_rect(Rect2(0, horizon + t * 60.0, w, 11), WATER_FAR.lerp(WATER, t))

		# The panorama, shifted so the way you're facing is in the middle. It
		# goes round, so it's drawn up to three times side by side.
		var start: float = w / 2.0 - activity.facing * wide
		for k in [-1, 0, 1]:
			var offset: float = start + k * wide
			if offset + wide * 1.15 < 0.0 or offset - wide * 0.15 > w:
				continue
			draw_set_transform(Vector2(offset, 0))
			_draw_panorama(wide, horizon)
		draw_set_transform(Vector2.ZERO)

		# The glider's trail in the sky, and the splash where it came down.
		_draw_trail()
		if activity.landed:
			var splash := _to_screen(_flight_point(1.0))
			var grow: float = minf((activity.flight_time - activity.FLIGHT_SECONDS) * 2.0, 1.0)
			draw_arc(splash, 6.0 + 10.0 * grow, 0, TAU, 24, PAPER, 2.5)
			draw_arc(splash, 10.0 + 18.0 * grow, 0, TAU, 24, SPARKLE, 1.5)

		# The balcony railing in front of you. Its bars slide past as you walk round.
		var rail := _railing_top()
		draw_rect(Rect2(0, rail, w, size.y - rail), Color("cbb89a"))       # the stone ledge
		draw_rect(Rect2(0, rail - 34, w, 6), RAILING)                       # the top rail
		var gap := w / 24.0
		var bar := fposmod(start, gap)
		while bar < w:
			draw_line(Vector2(bar, rail - 30), Vector2(bar, rail), RAILING, 2.5)
			bar += gap

		# Which way you're facing, at the top.
		_draw_facing_label()

		# Last, so it's in front of everything while it's still close to you.
		_draw_glider()

	# The whole circle, in panorama coordinates (0 to `wide`, a little more
	# at the end so the join doesn't show).
	func _draw_panorama(wide: float, horizon: float) -> void:
		var h := size.y
		var font := get_theme_default_font()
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

		# Sparkles on the water.
		rng.seed = 5
		for k in 140:
			var p := Vector2(rng.randf() * wide, horizon + 20 + rng.randf() * (h * 0.42))
			if activity.over_roofs(p.x / wide):
				continue
			var length := 4.0 + (p.y - horizon) * 0.06
			draw_line(p, p + Vector2(length, 0), SPARKLE, 2.0)

		# East: Üsküdar on the Asian side, hazy hills dotted with houses, and
		# the Maiden's Tower on its little island.
		_draw_hills(wide * 0.2, wide * 0.42, horizon, 14.0, ASIA, rng, 50)
		_draw_mosque(Vector2(wide * 0.32, horizon - 2), 0.8, 2, ASIA.darkened(0.25), ASIA.darkened(0.25))
		_draw_label(font, "Üsküdar", Vector2(wide * 0.32, horizon - 52))
		var maiden := Vector2(wide * activity.MAIDEN_AT, horizon + 26)
		draw_colored_polygon(Iso.ellipse(maiden, 16, 4), Color("d8c7ae"))
		draw_rect(Rect2(maiden.x - 10, maiden.y - 10, 20, 10), Color("f4efe4"))
		draw_rect(Rect2(maiden.x - 4, maiden.y - 28, 8, 18), Color("f4efe4"))
		draw_colored_polygon(PackedVector2Array([Vector2(maiden.x - 6, maiden.y - 28),
			Vector2(maiden.x + 6, maiden.y - 28), Vector2(maiden.x, maiden.y - 40)]), Color("7a8ea3"))

		# South to west: the old city, a little nearer, across the water.
		var old_city := PackedVector2Array([Vector2(wide * 0.4, horizon + 40)])
		for k in 13:
			var x := lerpf(wide * 0.41, wide * 0.7, k / 12.0)
			old_city.append(Vector2(x, horizon - 12.0 - 10.0 * sin(k * 0.9)))
		old_city.append(Vector2(wide * 0.71, horizon + 40))
		draw_colored_polygon(old_city, OLD_CITY)
		# Topkapı Palace among its trees, on the point.
		for k in 6:
			draw_circle(Vector2(wide * 0.415 + k * 14, horizon - 6 - (k % 2) * 4), 9, OLD_CITY.darkened(0.25))
		draw_rect(Rect2(wide * 0.42, horizon - 14, 60, 12), Color("f4efe4"))
		draw_rect(Rect2(wide * 0.42 + 40, horizon - 26, 6, 12), Color("f4efe4"))
		_draw_mosque(Vector2(wide * 0.46, horizon - 4), 1.2, 4, HAGIA_SOPHIA, HAGIA_SOPHIA.darkened(0.15))
		_draw_mosque(Vector2(wide * 0.5, horizon - 8), 1.2, 6, BLUE_MOSQUE, DOME)
		_draw_label(font, "Sultanahmet", Vector2(wide * 0.48, horizon + 32))
		# Süleymaniye, big on its hill above the Golden Horn.
		_draw_mosque(Vector2(wide * 0.645, horizon - 14), 1.4, 4, BLUE_MOSQUE, DOME)
		_draw_label(font, "Süleymaniye", Vector2(wide * 0.645, horizon - 84))
		# Eminönü: Yeni Mosque by the water, and the Galata Bridge leading to
		# it from Karaköy, right below you.
		_draw_mosque(Vector2(wide * 0.595, horizon + 14), 1.1, 2, BLUE_MOSQUE, DOME)
		_draw_label(font, "Eminönü", Vector2(wide * 0.595, horizon - 50))
		_draw_bridge(Vector2(wide * 0.575, h * 0.86), Vector2(wide * 0.6, horizon + 30))
		_draw_label(font, "Galata Bridge", Vector2(wide * 0.555, h * 0.62))
		# Further up the Golden Horn: the Haliç Bridge, with its white towers,
		# and the water running inland between low hills.
		_draw_halic_bridge(wide * 0.665, wide * 0.71, horizon + 20)
		_draw_label(font, "Haliç Bridge", Vector2(wide * 0.69, horizon + 52))
		_draw_hills(wide * 0.7, wide * 0.78, horizon, 6.0, ASIA, rng, 10)

		# North: Beyoğlu, on our side of the water, all the way to the horizon.
		_draw_beyoglu(wide, horizon, rng)
		_draw_label(font, "Beyoğlu", Vector2(wide * 1.0, horizon - 40))

		# Ferries crossing, with white wakes, and a few seagulls.
		for ferry in [Vector3(0.28, 0.12, 1.0), Vector3(0.4, 0.3, -1.0), Vector3(0.53, 0.22, 1.0), Vector3(0.66, 0.34, -1.0)]:
			var f := Vector2(wide * ferry.x, horizon + h * ferry.y * 0.5)
			var k: float = 1.0 + ferry.y * 2.0   # nearer ferries look bigger
			var back: float = -ferry.z           # the wake trails behind
			draw_line(f + Vector2(back * 44 * k, 6 * k), f + Vector2(back * 4, 6 * k), SPARKLE, 3.0)
			draw_rect(Rect2(f.x - 20 * k, f.y, 40 * k, 8 * k), Color("f4efe4"))
			draw_rect(Rect2(f.x - 11 * k, f.y - 7 * k, 22 * k, 7 * k), Color("f4efe4"))
			draw_rect(Rect2(f.x - 2 * k, f.y - 13 * k, 5 * k, 6 * k), OUTLINE)
		rng.seed = 9
		for k in 10:
			var g := Vector2(rng.randf() * wide, horizon * rng.randf_range(0.3, 0.7))
			draw_polyline(PackedVector2Array([g + Vector2(-9, -4), g, g + Vector2(9, -4)]), Color("f8fbff"), 2.5)

		# Karaköy's rooftops far below, between you and the view.
		var roofs_y := _railing_top() - 6
		rng.seed = 11
		var x0 := -10.0
		while x0 < wide + 90.0:
			var bw := rng.randf_range(44, 80)
			var bh := rng.randf_range(60, 120)
			draw_rect(Rect2(x0, roofs_y - bh, bw, bh + 6), HOUSES[rng.randi() % HOUSES.size()])
			draw_colored_polygon(PackedVector2Array([Vector2(x0 - 3, roofs_y - bh), Vector2(x0 + bw / 2.0, roofs_y - bh - 18),
				Vector2(x0 + bw + 3, roofs_y - bh)]), ROOF)
			for row in int(bh / 30.0):
				for col in int(bw / 22.0):
					draw_rect(Rect2(x0 + 8 + col * 22, roofs_y - bh + 10 + row * 30, 7, 12), Color("335a80"))
			x0 += bw + rng.randf_range(2, 8)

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
			draw_rect(Rect2(hx, horizon - rng.randf_range(2, rise), 5, 4), FAR_HOUSES[k % FAR_HOUSES.size()])

	# The top edge of Beyoğlu's hill at panorama x: up near the horizon in
	# the middle, sloping down to the water at both ends (the shore).
	func _beyoglu_top(x: float, wide: float, horizon: float) -> float:
		var x0: float = wide * activity.ROOFS_FROM
		var x1: float = wide * (1.0 + activity.ROOFS_TO)
		var slope := wide * 0.08
		var inland := clampf(minf(x - x0, x1 - x) / slope, 0.0, 1.0)
		# (A gentle curve: the shore runs diagonally down to the bottom.)
		return lerpf(_railing_top(), horizon - 20, sqrt(inland))

	# Beyoğlu, to the north: buildings on the hill, smaller towards the
	# horizon. Not a solid wall: the buildings vary in size, colour and
	# roof, with streets in between and trees here and there. It covers the
	# water from ROOFS_FROM round to ROOFS_TO (half the circle).
	func _draw_beyoglu(wide: float, horizon: float, rng: RandomNumberGenerator) -> void:
		const WALLS: Array[Color] = [Color("efe6d8"), Color("d9cfc0"), Color("f2c7a0"), Color("e8a28a"),
			Color("c9d3dc"), Color("f6c86b"), Color("b9d9f2"), Color("f4b6c2"), Color("e3d5b8"), Color("cfc6bb")]
		const TREE := Color("8fb98a")
		var x0: float = wide * activity.ROOFS_FROM
		var x1: float = wide * (1.0 + activity.ROOFS_TO)
		# The hill, sloping down to the shore at both ends.
		var hill := PackedVector2Array([Vector2(x0, size.y)])
		for k in 41:
			var x := lerpf(x0, x1, k / 40.0)
			hill.append(Vector2(x, _beyoglu_top(x, wide, horizon)))
		hill.append(Vector2(x1, size.y))
		draw_colored_polygon(hill, Color("e9dcc8"))
		rng.seed = 21
		for row in 6:
			var t := row / 5.0
			var y := lerpf(horizon - 4, _railing_top() - 70, pow(t, 1.3))
			var scale := lerpf(0.3, 1.0, t)           # far rows are smaller
			var x := x0 + rng.randf() * 60.0 * scale
			while x < x1:
				var kind := rng.randf()
				var bw := rng.randf_range(30, 70) * scale
				if y < _beyoglu_top(x, wide, horizon) + 8.0:
					x += bw   # past the shore: no buildings in the water
					continue
				if kind < 0.25:
					x += rng.randf_range(30, 70) * scale   # a street, or an open space
					continue
				if kind < 0.42:
					# A few trees.
					for k in 3:
						draw_circle(Vector2(x + k * 13 * scale, y - 10 * scale - (k % 2) * 6 * scale), 12 * scale, TREE)
					x += 46 * scale
					continue
				var bh := rng.randf_range(30, 100) * scale
				var wall := WALLS[rng.randi() % WALLS.size()]
				draw_rect(Rect2(x, y - bh, bw, bh), wall)
				if kind < 0.75:
					# An old house with a tiled roof.
					draw_colored_polygon(PackedVector2Array([Vector2(x - 2, y - bh), Vector2(x + bw / 2.0, y - bh - 14 * scale),
						Vector2(x + bw + 2, y - bh)]), ROOF.lerp(Color("b5452f"), rng.randf()))
				else:
					# A flat-roofed apartment, with a water tank on top.
					draw_rect(Rect2(x - 1, y - bh - 3 * scale, bw + 2, 3 * scale), wall.darkened(0.2))
					draw_rect(Rect2(x + bw * 0.6, y - bh - 9 * scale, 8 * scale, 6 * scale), Color("8a8f99"))
				# Windows, on the nearer, bigger buildings.
				if scale > 0.5:
					for wy in range(int(10 * scale), int(bh - 8 * scale), int(22 * scale)):
						for wx in range(int(6 * scale), int(bw - 8 * scale), int(16 * scale)):
							draw_rect(Rect2(x + wx, y - bh + wy, 6 * scale, 9 * scale), Color("5a6f8a"))
				x += bw + rng.randf_range(8, 30) * scale

	# The Haliç (Golden Horn) Metro Bridge, seen from the side, far away: a
	# long low deck with two white towers and fans of cables.
	func _draw_halic_bridge(x0: float, x1: float, y: float) -> void:
		draw_rect(Rect2(x0, y - 3, x1 - x0, 4), Color("e8e8ea"))
		for f in [0.35, 0.65]:
			var top := Vector2(lerpf(x0, x1, f), y - 46)
			draw_line(Vector2(top.x, y), top, Color("f4f4f6"), 3.0)
			for k in 5:
				var reach := (k + 1) * (x1 - x0) * 0.06
				draw_line(top + Vector2(0, 4), Vector2(top.x - reach, y - 2), Color("dcdde2"), 1.0)
				draw_line(top + Vector2(0, 4), Vector2(top.x + reach, y - 2), Color("dcdde2"), 1.0)

	# The Galata Bridge, from near (below you) to far (at Eminönü), with a
	# row of fishermen along it.
	func _draw_bridge(near: Vector2, far: Vector2) -> void:
		draw_colored_polygon(PackedVector2Array([near + Vector2(-34, 0), far + Vector2(-6, 0),
			far + Vector2(6, 0), near + Vector2(34, 0)]), Color("c9c4bc"))
		for k in 12:
			var p := near.lerp(far, (k + 0.5) / 12.0)
			var s := lerpf(3.0, 1.0, (k + 0.5) / 12.0)
			draw_rect(Rect2(p.x - 12 * s - 2 * s, p.y - 6 * s, 3 * s, 6 * s), OUTLINE)            # a fisherman
			draw_line(p + Vector2(-12 * s, -6 * s), p + Vector2(-26 * s, -16 * s), OUTLINE, 1.0)   # their rod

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
