# tower_top.gd
# ---------------------------------------------------------------------------
# The top of Galata Tower: the balcony at sunset, looking across the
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
# The view from the balcony (placeholder drawing): a sunset sky, the
# Bosphorus, the Asian shore with Üsküdar's mosque, and the railing in
# front. The glider shrinks towards the horizon as it flies away.
# ---------------------------------------------------------------------------
class ViewFromTheTop extends Control:
	const SKY_TOP := Color("f6c48a")
	const SKY_LOW := Color("fbe3b8")
	const SUN := Color("fff1c9")
	const WATER := Color("e7a774")
	const WATER_FAR := Color("efc08f")
	const SHORE := Color("8a6a78")
	const SHORE_NEAR := Color("6e5465")
	const RAILING := Color("3b2f3c")
	const PAPER := Color("ffffff")

	var activity
	var _press_at := Vector2.ZERO

	func _ready() -> void:
		clip_contents = true   # the rooftops and the glider stay inside the view
	var _press_time := 0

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
		return size.y * 0.46

	func _railing_top() -> float:
		return size.y * 0.92

	# Where the glider is on screen, `distance` metres away and `height`
	# metres above the balcony. Further away = smaller and nearer the horizon.
	func _glider_at(distance: float, height: float) -> Vector3:
		var near := 1.0 / (1.0 + distance / 45.0)
		var hand := Vector2(size.x * 0.5, _railing_top() - 50)
		var y := lerpf(_horizon(), hand.y, near) - height * 4.0 * near
		var x: float = hand.x + activity.drift * distance * 0.6 * near
		return Vector3(x, y, near)   # z: how big it looks (1 = in your hand)

	func _draw() -> void:
		var w := size.x
		var horizon := _horizon()
		# The sky: warm, lighter towards the horizon, with a low sun.
		for k in 8:
			var t := k / 8.0
			draw_rect(Rect2(0, horizon * t, w, horizon / 8.0 + 1.0), SKY_TOP.lerp(SKY_LOW, t))
		draw_circle(Vector2(w * 0.78, horizon - 34), 26, SUN)
		# The water, with a few sparkles in the sun's path.
		draw_rect(Rect2(0, horizon, w, size.y - horizon), WATER)
		draw_rect(Rect2(0, horizon, w, 14), WATER_FAR)
		for k in 6:
			var y := horizon + 20.0 + k * 16.0
			draw_line(Vector2(w * 0.78 - 30 + k * 3, y), Vector2(w * 0.78 + 10 - k * 2, y), SUN, 2.0)
		# The Asian shore, with Üsküdar's hills and a mosque with two minarets.
		var shore := PackedVector2Array([Vector2(0, horizon)])
		for k in 9:
			shore.append(Vector2(w * k / 8.0, horizon - 10.0 - 8.0 * sin(k * 1.3)))
		shore.append(Vector2(w, horizon))
		draw_colored_polygon(shore, SHORE)
		var mosque := Vector2(w * 0.36, horizon - 14)
		draw_rect(Rect2(mosque.x - 22, mosque.y - 10, 44, 10), SHORE_NEAR)
		draw_circle(mosque + Vector2(0, -10), 13, SHORE_NEAR)
		for side in [-1, 1]:
			draw_rect(Rect2(mosque.x + side * 30 - 2, mosque.y - 40, 4, 40), SHORE_NEAR)
			draw_colored_polygon(PackedVector2Array([Vector2(mosque.x + side * 30 - 3, mosque.y - 40),
				Vector2(mosque.x + side * 30 + 3, mosque.y - 40), Vector2(mosque.x + side * 30, mosque.y - 50)]), SHORE_NEAR)
		var label_font := get_theme_default_font()
		draw_string(label_font, mosque + Vector2(-34, -58), "Üsküdar", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, SHORE_NEAR)
		# A ferry crossing.
		draw_rect(Rect2(w * 0.15, horizon + 40, 46, 10), Color("f4efe4"))
		draw_rect(Rect2(w * 0.15 + 12, horizon + 32, 20, 8), Color("f4efe4"))

		# Where it came down: rings on the water.
		if activity.landed:
			var splash := _glider_at(activity.distance, -activity.BALCONY_HEIGHT)
			var r: float = 18.0 * splash.z + 3.0
			draw_arc(Vector2(splash.x, splash.y), r, 0, TAU, 24, SUN, 2.0)
			draw_arc(Vector2(splash.x, splash.y), r * 1.8, 0, TAU, 24, SUN.darkened(0.1), 1.5)

		# Karaköy's rooftops far below, between you and the water.
		var roofs_y := _railing_top() - 6
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var x0 := -10.0
		while x0 < w:
			var bw := rng.randf_range(44, 80)
			var bh := rng.randf_range(60, 120)
			var wall: Color = [Color("f2a38a"), Color("f7e3b0"), Color("9fd8cf"), Color("f4b6c2"), Color("fbd38d")][rng.randi() % 5]
			draw_rect(Rect2(x0, roofs_y - bh, bw, bh + 6), wall.darkened(0.12))
			draw_colored_polygon(PackedVector2Array([Vector2(x0 - 3, roofs_y - bh), Vector2(x0 + bw / 2.0, roofs_y - bh - 18),
				Vector2(x0 + bw + 3, roofs_y - bh)]), Color("c8553d"))
			for row in int(bh / 30.0):
				for col in int(bw / 22.0):
					draw_rect(Rect2(x0 + 8 + col * 22, roofs_y - bh + 10 + row * 30, 7, 12), Color("335a80"))
			x0 += bw + rng.randf_range(2, 8)

		_draw_glider()

		# The balcony railing in front of you: a top rail and thin bars.
		var rail := _railing_top()
		draw_rect(Rect2(0, rail, w, size.y - rail), Color("cbb89a"))       # the stone ledge
		draw_rect(Rect2(0, rail - 34, w, 6), RAILING)                       # the top rail
		for k in 25:
			var x := w * k / 24.0
			draw_line(Vector2(x, rail - 30), Vector2(x, rail), RAILING, 2.5)

	# The paper glider: in your hand at the start, then flying away. The
	# further it is, the smaller it gets and the closer to the horizon.
	func _draw_glider() -> void:
		if activity.landed:
			return
		var at := _glider_at(activity.distance, activity.height)
		var x := at.x
		var y := at.y
		var s := 40.0 * at.z + 4.0
		var tilt: float = sin(Time.get_ticks_msec() / 300.0) * 0.15 if activity.flying else 0.0
		draw_set_transform(Vector2(x, y), tilt)
		# A simple paper plane, seen from behind: two wings and a keel.
		draw_colored_polygon(PackedVector2Array([Vector2(0, -s * 0.3), Vector2(-s, s * 0.25), Vector2(0, s * 0.1)]), PAPER)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -s * 0.3), Vector2(s, s * 0.25), Vector2(0, s * 0.1)]),
			PAPER.darkened(0.08))
		draw_colored_polygon(PackedVector2Array([Vector2(0, -s * 0.3), Vector2(0, s * 0.1), Vector2(s * 0.08, s * 0.4)]),
			PAPER.darkened(0.2))
		draw_set_transform(Vector2.ZERO)
