# tower_top.gd
# ---------------------------------------------------------------------------
# The top of Galata Tower: the balcony on a clear day, looking across the
# Bosphorus to Üsküdar. This is where Hezârfen Ahmed Çelebi is said to have
# jumped from, in the 1630s, and flown to Üsküdar on wings he made himself
# (a legend: we only have the traveller Evliya Çelebi's word for it).
#
#   Swipe up to throw a paper glider. A longer, faster swipe throws it
#   further. It glides away over the water until it comes down, and you see
#   how far it got. Your best throw is remembered.
#
# Nothing can go wrong: every throw gets a friendly line, and none of them
# reaches Üsküdar (only Hezârfen did, as the story goes).
# ---------------------------------------------------------------------------
extends MiniActivity

const CARD := Color("fff8e8")
const INK := Color("2b2238")

# The flight, in metres. The balcony is about 50 m above the ground.
const BALCONY_HEIGHT := 50.0
const GLIDE_RATIO := 4.5          # metres forward for each metre it sinks
const CRUISE_SPEED := 7.0         # metres per second, once the throw wears off
const TIME_SCALE := 3.0           # the flight plays faster than real time
const USKUDAR_METRES := 3500      # about how far it is to Üsküdar

var _view: ViewFromTheTop
var _hint: Label
var _done_buttons: HBoxContainer

# The glider: how far away it is, how high (from the balcony), and how fast.
var distance := 0.0
var height := 0.0
var speed := 0.0
var climb := 0.0                  # up or down speed
var drift := 0.0                  # sideways, just for looks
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
	distance = 0.0
	height = 0.0
	speed = 0.0
	climb = 0.0
	drift = 0.0
	flying = false
	landed = false
	_done_buttons.visible = false
	_hint.text = "Swipe up to throw. A longer, faster swipe throws it further."


# Throw it. `power` is 0..1 (how long and fast the swipe was), `aim` is
# -1..1 (how far left or right it leaned).
func throw(power: float, aim: float) -> void:
	if flying or landed:
		return
	power = clampf(power, 0.0, 1.0)
	speed = lerpf(8.0, 22.0, power)
	climb = lerpf(0.5, 4.0, power)
	drift = aim * 6.0
	flying = true
	_hint.text = "Fly, little glider!"


func _process(delta: float) -> void:
	if flying:
		var dt := delta * TIME_SCALE
		# The throw wears off, then it glides: a little forward speed, sinking
		# slowly. A light wind lifts it now and then.
		speed = move_toward(speed, CRUISE_SPEED, 2.5 * dt)
		var gust := sin(distance * 0.05) * 0.6
		climb = move_toward(climb, -speed / GLIDE_RATIO + gust, 1.2 * dt)
		distance += speed * dt
		height += climb * dt
		if height <= -BALCONY_HEIGHT:
			height = -BALCONY_HEIGHT
			_land()
	_view.queue_redraw()


func _land() -> void:
	flying = false
	landed = true
	var metres := int(distance)
	var best := int(GameState.data.get("glider_best", 0))
	var text := "Your glider flew %d m towards Üsküdar." % metres
	if metres > best:
		GameState.data["glider_best"] = metres
		GameState.save_game()
		if best > 0:
			text += " Your best yet!"
	else:
		text += " (Your best: %d m.)" % best
	text += " Hezârfen, they say, made it all the way: about %s km!" % str(USKUDAR_METRES / 1000.0)
	_hint.text = text
	_done_buttons.visible = true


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
# The view from the balcony on a clear day (placeholder drawing): blue sky,
# the Bosphorus with its ferries, Üsküdar across the water, the Maiden's
# Tower, Hagia Sophia and the Blue Mosque on the right, and Karaköy's
# rooftops below the railing.
#
# The glider starts big, right in front of you, and gets smaller as it flies
# away towards the horizon.
# ---------------------------------------------------------------------------
class ViewFromTheTop extends Control:
	const SKY_TOP := Color("5fb8ec")
	const SKY_LOW := Color("d2effc")
	const CLOUD := Color("ffffff")
	const SUN := Color("fff6c2")
	const WATER := Color("2f8fc6")
	const WATER_FAR := Color("7cc6e8")
	const SPARKLE := Color("e6f7ff")
	const ASIA := Color("9dbfa8")         # Üsküdar's hills, hazy in the distance
	const ASIA_HOUSES: Array[Color] = [Color("f4efe4"), Color("f2c7a0"), Color("e8a28a"), Color("f7e3b0")]
	const OLD_CITY := Color("b9cfa0")     # the historic peninsula, a little nearer
	const HAGIA_SOPHIA := Color("e2a08a")  # its famous pinkish-red walls
	const BLUE_MOSQUE := Color("c9d3dc")
	const DOME := Color("8fa3b8")
	const RAILING := Color("3b2f3c")
	const PAPER := Color("ffffff")
	const GLIDER_SIZE := 150.0           # its half wingspan in your hand, in pixels

	var activity
	var _press_at := Vector2.ZERO
	var _press_time := 0

	func _ready() -> void:
		clip_contents = true   # the rooftops and the glider stay inside the view

	func _gui_input(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button == null or button.button_index != MOUSE_BUTTON_LEFT:
			return
		accept_event()
		if button.pressed:
			_press_at = button.position
			_press_time = Time.get_ticks_msec()
			return
		# Released: was it a swipe up?
		var swipe := button.position - _press_at
		if swipe.y > -40.0:
			return   # too short, or not upwards
		var seconds := maxf((Time.get_ticks_msec() - _press_time) / 1000.0, 0.05)
		var length := clampf(-swipe.y / (size.y * 0.6), 0.0, 1.0)
		var quickness := clampf(0.25 / seconds, 0.0, 1.0)
		activity.throw(length * 0.6 + quickness * 0.4, clampf(swipe.x / 300.0, -1.0, 1.0))

	# Where things are, from this view's size.
	func _horizon() -> float:
		return size.y * 0.42

	func _railing_top() -> float:
		return size.y * 0.92

	# Where the glider is on screen, `distance` metres away and `height`
	# metres above the balcony. z is how big it looks: 1 in your hand, and
	# quickly smaller as it flies off towards the horizon.
	func _glider_at(distance: float, height: float) -> Vector3:
		var near := 1.0 / (1.0 + distance / 8.0)
		var hand := Vector2(size.x * 0.5, _railing_top() - 20)
		var y := lerpf(_horizon() + 6.0, hand.y, near) - height * 4.0 * near
		var x: float = hand.x + activity.drift * distance * 0.6 * near
		return Vector3(x, y, near)

	func _draw() -> void:
		var w := size.x
		var horizon := _horizon()
		var font := get_theme_default_font()

		# The sky: deep blue at the top, pale near the horizon, a few clouds.
		for k in 10:
			var t := k / 10.0
			draw_rect(Rect2(0, horizon * t, w, horizon / 10.0 + 1.0), SKY_TOP.lerp(SKY_LOW, t))
		draw_circle(Vector2(w * 0.86, horizon * 0.18), 22, SUN)
		for cloud in [Vector3(0.18, 0.22, 1.0), Vector3(0.62, 0.12, 0.8), Vector3(0.45, 0.4, 0.6)]:
			var c := Vector2(w * cloud.x, horizon * cloud.y)
			var r: float = 26.0 * cloud.z
			draw_circle(c, r, CLOUD)
			draw_circle(c + Vector2(r * 1.1, 6), r * 0.8, CLOUD)
			draw_circle(c + Vector2(-r * 1.1, 8), r * 0.7, CLOUD)
			draw_rect(Rect2(c.x - r * 1.7, c.y + 4, r * 3.6, r * 0.75), CLOUD)

		# The Bosphorus: lighter far away, deep blue close up, sparkling.
		draw_rect(Rect2(0, horizon, w, size.y - horizon), WATER)
		for k in 6:
			var t := k / 6.0
			draw_rect(Rect2(0, horizon + t * 60.0, w, 11), WATER_FAR.lerp(WATER, t))
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for k in 40:
			var p := Vector2(rng.randf() * w, horizon + 20 + rng.randf() * (size.y * 0.42))
			var len := 4.0 + (p.y - horizon) * 0.06
			draw_line(p, p + Vector2(len, 0), SPARKLE, 2.0)

		# Across the water: Üsküdar, on the Asian side. Hazy hills dotted with
		# houses, and a mosque by the shore.
		var asia := PackedVector2Array([Vector2(-10, horizon + 2)])
		for k in 7:
			asia.append(Vector2(w * 0.62 * k / 6.0, horizon - 14.0 - 10.0 * sin(k * 1.2 + 0.5)))
		asia.append(Vector2(w * 0.66, horizon + 2))
		draw_colored_polygon(asia, ASIA)
		for k in 22:
			var hx := rng.randf_range(4, w * 0.6)
			var hy := horizon - rng.randf_range(2, 14)
			draw_rect(Rect2(hx, hy, 5, 4), ASIA_HOUSES[k % ASIA_HOUSES.size()])
		_draw_mosque(Vector2(w * 0.3, horizon - 2), 0.8, 2, ASIA.darkened(0.25), ASIA.darkened(0.25))
		draw_string(font, Vector2(w * 0.3 - 34, horizon - 52), "Üsküdar", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("2b5a78"))

		# The Maiden's Tower, on its little island in the water.
		var maiden := Vector2(w * 0.42, horizon + 26)
		draw_colored_polygon(Iso.ellipse(maiden, 16, 4), Color("d8c7ae"))
		draw_rect(Rect2(maiden.x - 10, maiden.y - 10, 20, 10), Color("f4efe4"))
		draw_rect(Rect2(maiden.x - 4, maiden.y - 28, 8, 18), Color("f4efe4"))
		draw_colored_polygon(PackedVector2Array([Vector2(maiden.x - 6, maiden.y - 28),
			Vector2(maiden.x + 6, maiden.y - 28), Vector2(maiden.x, maiden.y - 40)]), Color("7a8ea3"))

		# On the right, nearer: the old city, with Hagia Sophia and the Blue Mosque.
		var old_city := PackedVector2Array([Vector2(w * 0.6, horizon + 40), Vector2(w * 0.66, horizon - 4),
			Vector2(w * 0.8, horizon - 16), Vector2(w + 10, horizon - 20), Vector2(w + 10, horizon + 40)])
		draw_colored_polygon(old_city, OLD_CITY)
		_draw_mosque(Vector2(w * 0.74, horizon - 4), 1.2, 4, HAGIA_SOPHIA, HAGIA_SOPHIA.darkened(0.15))
		_draw_mosque(Vector2(w * 0.9, horizon - 10), 1.2, 6, BLUE_MOSQUE, DOME)
		draw_string(font, Vector2(w * 0.68, horizon + 34), "Sultanahmet", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("2b5a78"))

		# Ferries crossing, with white wakes, and a few seagulls.
		for ferry in [Vector2(0.14, 0.12), Vector2(0.58, 0.3)]:
			var f := Vector2(w * ferry.x, horizon + size.y * ferry.y * 0.5)
			var k: float = 1.0 + ferry.y * 2.0   # nearer ferries look bigger
			draw_line(f + Vector2(-40 * k, 6 * k), f + Vector2(-4, 6 * k), SPARKLE, 3.0)
			draw_rect(Rect2(f.x, f.y, 40 * k, 8 * k), Color("f4efe4"))
			draw_rect(Rect2(f.x + 8 * k, f.y - 7 * k, 22 * k, 7 * k), Color("f4efe4"))
			draw_rect(Rect2(f.x + 16 * k, f.y - 13 * k, 5 * k, 6 * k), Color("2b2238"))
		for gull in [Vector2(0.3, 0.55), Vector2(0.36, 0.5), Vector2(0.7, 0.32)]:
			var g := Vector2(w * gull.x, horizon * gull.y)
			draw_polyline(PackedVector2Array([g + Vector2(-9, -4), g, g + Vector2(9, -4)]), Color("f8fbff"), 2.5)

		# Where it came down: rings on the water.
		if activity.landed:
			var splash := _glider_at(activity.distance, -activity.BALCONY_HEIGHT)
			var r: float = 18.0 * splash.z + 4.0
			draw_arc(Vector2(splash.x, splash.y), r, 0, TAU, 24, PAPER, 2.0)
			draw_arc(Vector2(splash.x, splash.y), r * 1.8, 0, TAU, 24, SPARKLE, 1.5)

		# Karaköy's rooftops far below, between you and the water.
		var roofs_y := _railing_top() - 6
		rng.seed = 11
		var x0 := -10.0
		while x0 < w:
			var bw := rng.randf_range(44, 80)
			var bh := rng.randf_range(60, 120)
			var wall: Color = [Color("f6c86b"), Color("f2a38a"), Color("9fd8cf"), Color("f4b6c2"), Color("f7e3b0"), Color("b9d9f2")][rng.randi() % 6]
			draw_rect(Rect2(x0, roofs_y - bh, bw, bh + 6), wall)
			draw_colored_polygon(PackedVector2Array([Vector2(x0 - 3, roofs_y - bh), Vector2(x0 + bw / 2.0, roofs_y - bh - 18),
				Vector2(x0 + bw + 3, roofs_y - bh)]), Color("e0623f"))
			for row in int(bh / 30.0):
				for col in int(bw / 22.0):
					draw_rect(Rect2(x0 + 8 + col * 22, roofs_y - bh + 10 + row * 30, 7, 12), Color("335a80"))
			x0 += bw + rng.randf_range(2, 8)

		# The balcony railing in front of you: a top rail and thin bars.
		var rail := _railing_top()
		draw_rect(Rect2(0, rail, w, size.y - rail), Color("cbb89a"))       # the stone ledge
		draw_rect(Rect2(0, rail - 34, w, 6), RAILING)                       # the top rail
		for k in 25:
			var x := w * k / 24.0
			draw_line(Vector2(x, rail - 30), Vector2(x, rail), RAILING, 2.5)

		# Last, so it's in front of everything while it's still close to you.
		_draw_glider()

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

	# The paper glider, seen from behind: two wings and a keel. In your hand
	# it's big; the further it flies, the smaller it gets.
	func _draw_glider() -> void:
		if activity.landed:
			return
		var at := _glider_at(activity.distance, activity.height)
		var s := GLIDER_SIZE * at.z + 4.0
		var tilt: float = sin(Time.get_ticks_msec() / 300.0) * 0.15 if activity.flying else 0.0
		draw_set_transform(Vector2(at.x, at.y), tilt)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -s * 0.3), Vector2(-s, s * 0.25), Vector2(0, s * 0.1)]), PAPER)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -s * 0.3), Vector2(s, s * 0.25), Vector2(0, s * 0.1)]),
			PAPER.darkened(0.08))
		draw_colored_polygon(PackedVector2Array([Vector2(0, -s * 0.3), Vector2(0, s * 0.1), Vector2(s * 0.08, s * 0.4)]),
			PAPER.darkened(0.2))
		# A thin outline, so it shows against the sky and the clouds.
		draw_polyline(PackedVector2Array([Vector2(-s, s * 0.25), Vector2(0, -s * 0.3), Vector2(s, s * 0.25),
			Vector2(0, s * 0.1), Vector2(-s, s * 0.25)]), Color("8fa3b8"), maxf(1.0, s * 0.02))
		draw_set_transform(Vector2.ZERO)
