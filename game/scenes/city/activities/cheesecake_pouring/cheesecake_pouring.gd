# cheesecake_pouring.gd
# ---------------------------------------------------------------------------
# Pour warm chocolate over a San Sebastian cheesecake. This burnt-top
# cheesecake comes from San Sebastián in Spain's Basque Country, and it has
# become a favourite in Istanbul's cafés, often served with warm chocolate
# poured over it at the table.
#
#   Press on the cake and hold to pour. The chocolate falls where your
#   finger is, so move it around to cover the top. Pour a lot and it drips
#   down the sides.
#
# Like the tea, nothing can go wrong: a little drizzle, a perfect glossy
# coat and a chocolate flood are all good, each with its own friendly line.
# Then have another slice, or finish.
# ---------------------------------------------------------------------------
extends MiniActivity

const BINS := 12                 # the top of the cake, split into strips
const POUR_SPEED := 0.9          # how fast chocolate builds up under your finger
const SPREAD := 1                # chocolate also runs into the strips next door
const CARD := Color("fff8e8")
const INK := Color("2b2238")
const SIDES := Color("d79a5a")   # the golden-brown baked sides
const BURNT := Color("9a5426")   # the caramelised top (lighter than the chocolate)
const CHOCOLATE := Color("2e140a")
const CHOCOLATE_SHINE := Color("74412a")
const PLATE := Color("f4f1ea")

## How much chocolate is on each strip of the top (0..1.5).
var chocolate: Array[float] = []
var _pour_x := -1.0              # where the finger is (0..1 across), or -1
var _done := false

var _cake: CakeView
var _hint: Label
var _done_buttons: HBoxContainer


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
	column.add_child(_label("San Sebastian cheesecake", 38))
	column.add_child(_label("Burnt on top, creamy inside. In Istanbul's cafés it often comes " +
		"with warm chocolate poured right over it. Your turn!", 24))

	_cake = CakeView.new()
	_cake.activity = self
	_cake.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cake.custom_minimum_size = Vector2(0, 440)
	column.add_child(_cake)

	_hint = _label("", 26)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_hint)

	_done_buttons = HBoxContainer.new()
	_done_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_done_buttons.add_theme_constant_override("separation", 16)
	column.add_child(_done_buttons)
	_done_buttons.add_child(_button("Another slice", _start_cake))
	_done_buttons.add_child(_button("Done", finish))

	_start_cake()


func _start_cake() -> void:
	chocolate.clear()
	for i in BINS:
		chocolate.append(0.0)
	_done = false
	_pour_x = -1.0
	_done_buttons.visible = false
	_hint.text = "Press on the cake and hold to pour. Move your finger to cover the top."


func _process(delta: float) -> void:
	if _pour_x >= 0.0 and not _done:
		var bin := clampi(int(_pour_x * BINS), 0, BINS - 1)
		for i in range(bin - SPREAD, bin + SPREAD + 1):
			if i >= 0 and i < BINS:
				var share := 1.0 if i == bin else 0.35
				chocolate[i] = minf(chocolate[i] + POUR_SPEED * share * delta, 1.5)
	_cake.queue_redraw()


# The finger went down on the cake, moved, or lifted.
func pour_at(x: float) -> void:
	if not _done:
		_pour_x = x


func stop_pouring() -> void:
	if _pour_x < 0.0:
		return
	_pour_x = -1.0
	if _total() > 0.6:   # enough to call it a pour
		_done = true
		_done_buttons.visible = true
		_hint.text = _verdict()


func is_pouring() -> bool:
	return _pour_x >= 0.0


func _total() -> float:
	var sum := 0.0
	for amount in chocolate:
		sum += amount
	return sum


# A friendly word about the pour: how much of the top is covered, and
# how much chocolate there is overall.
func _verdict() -> String:
	var covered := 0
	for amount in chocolate:
		if amount > 0.25:
			covered += 1
	var coverage := float(covered) / BINS
	var average := _total() / BINS
	var text := ""
	if average > 1.0:
		text = "Chocolate flood! Nobody in Istanbul would complain. "
	elif coverage >= 0.75:
		text = "Perfect: glossy chocolate all over, dripping down the sides. "
	elif coverage < 0.4:
		text = "A little drizzle, so the burnt top still shines through. "
	else:
		text = "Rustic: chocolate here, caramel there. "
	return text + "Afiyet olsun!"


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
# The cheesecake on its plate, seen from the side and a little above
# (placeholder drawing). Pressing on it pours chocolate from a little jug
# that follows your finger.
# ---------------------------------------------------------------------------
class CakeView extends Control:
	var activity

	# How far below the middle line the front edge of an ellipse is, dx
	# from its centre.
	func _curve(dx: float, rx: float, ry: float) -> float:
		return ry * sqrt(maxf(0.0, 1.0 - (dx / rx) * (dx / rx)))

	# Each strip's chocolate, softened with its neighbours so the pool's
	# edge is smooth.
	func _smoothed() -> Array[float]:
		var result: Array[float] = []
		var n: int = activity.BINS
		for i in n:
			var a: float = activity.chocolate[i]
			var left: float = activity.chocolate[maxi(i - 1, 0)]
			var right: float = activity.chocolate[mini(i + 1, n - 1)]
			result.append(a * 0.6 + (left + right) * 0.2)
		return result

	# One pool of chocolate over the strips in `run`: its front follows the
	# cake's front edge, its back edge reaches further the more chocolate.
	func _draw_pool(run: Array[int], amounts: Array[float], cake: Rect2, cx: float, rx: float, ry: float, strip: float) -> void:
		var front_points := PackedVector2Array()
		var back_points := PackedVector2Array()
		for k in run.size() * 2 + 1:
			var t := run[0] + k * 0.5   # every half strip, for a smoother edge
			var x := clampf(cake.position.x + strip * t, cake.position.x + 2.0, cake.end.x - 2.0)
			var i := clampi(int(t), run[0], run[-1])
			var amount := minf(amounts[i], 1.0)
			var front := cake.position.y + _curve(x - cx, rx, ry) - 3.0
			var back := cake.position.y - _curve(x - cx, rx, ry)
			# The ends of the pool are rounded off.
			var end_soften := 1.0 if k > 0 and k < run.size() * 2 else 0.25
			front_points.append(Vector2(x, front))
			# (Always at least a little behind the front, so the shape never folds over.)
			var reach := minf(lerpf(front, back, (0.2 + amount * 0.7) * end_soften), front - 2.0 - 4.0 * end_soften)
			back_points.append(Vector2(x, reach))
		back_points.reverse()
		front_points.append_array(back_points)
		draw_colored_polygon(front_points, activity.CHOCOLATE)
		# A soft shine on the pool.
		var mid := front_points[front_points.size() / 4]
		draw_colored_polygon(Iso.ellipse(mid + Vector2(0, -ry * 0.25), strip * 0.6, ry * 0.08), activity.CHOCOLATE_SHINE)

	func _gui_input(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button and button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				activity.pour_at(_across(button.position.x))
			else:
				activity.stop_pouring()
			accept_event()
		var motion := event as InputEventMouseMotion
		if motion and activity.is_pouring():
			activity.pour_at(_across(motion.position.x))
			accept_event()

	# The cake's size and place, from this view's size.
	func _cake_rect() -> Rect2:
		var w := minf(size.x * 0.78, size.y * 1.1)
		var h := w * 0.36
		return Rect2((size.x - w) / 2.0, size.y * 0.42, w, h)

	# A screen x -> how far across the cake (0..1).
	func _across(x: float) -> float:
		var cake := _cake_rect()
		return clampf((x - cake.position.x) / cake.size.x, 0.0, 0.999)

	func _draw() -> void:
		var cake := _cake_rect()
		var cx := cake.get_center().x
		var rx := cake.size.x / 2.0
		var ry := rx * 0.32
		var top_y := cake.position.y
		var bottom_y := cake.end.y
		# The plate.
		draw_colored_polygon(Iso.ellipse(Vector2(cx, bottom_y + 10), rx * 1.25, ry * 1.25), PLATE.darkened(0.1))
		draw_colored_polygon(Iso.ellipse(Vector2(cx, bottom_y + 4), rx * 1.22, ry * 1.2), PLATE)
		# The baked sides: golden brown, darker towards the top.
		draw_rect(Rect2(cake.position.x, top_y, cake.size.x, cake.size.y), activity.SIDES)
		draw_colored_polygon(Iso.ellipse(Vector2(cx, bottom_y), rx, ry), activity.SIDES)
		draw_rect(Rect2(cake.position.x, top_y, cake.size.x, cake.size.y * 0.25), activity.SIDES.darkened(0.25))
		# The caramelised top, with a few darker patches.
		draw_colored_polygon(Iso.ellipse(Vector2(cx, top_y), rx, ry), activity.BURNT)
		for patch in [Vector2(-0.4, -0.2), Vector2(0.25, 0.1), Vector2(0.5, -0.35), Vector2(-0.1, 0.4)]:
			draw_colored_polygon(Iso.ellipse(Vector2(cx + patch.x * rx, top_y + patch.y * ry), rx * 0.16, ry * 0.18),
				activity.BURNT.darkened(0.25))

		# The chocolate: one glossy pool for each run of strips that has some,
		# reaching further back the more you poured, plus drips down the side.
		var strip: float = cake.size.x / activity.BINS
		var amounts := _smoothed()
		var run: Array[int] = []
		for i in activity.BINS + 1:
			if i < activity.BINS and amounts[i] > 0.05:
				run.append(i)
			elif not run.is_empty():
				_draw_pool(run, amounts, cake, cx, rx, ry, strip)
				run.clear()
		for i in activity.BINS:
			if amounts[i] > 0.6:   # a lot runs over the edge and down the side
				var x: float = cake.position.x + strip * (i + 0.5)
				var front := top_y + _curve(x - cx, rx, ry)
				var drip: float = (amounts[i] - 0.6) / 0.9 * cake.size.y * 0.85
				var w := strip * 0.36
				draw_rect(Rect2(x - w / 2.0, front - 4, w, drip), activity.CHOCOLATE)
				draw_circle(Vector2(x, front - 4 + drip), w * 0.65, activity.CHOCOLATE)

		# The jug and the stream while pouring.
		if activity.is_pouring():
			var x: float = cake.position.x + cake.size.x * activity._pour_x
			var spout := Vector2(x, top_y - ry - 120)
			draw_line(spout, Vector2(x, top_y - ry * 0.2), activity.CHOCOLATE, 7.0)
			# A little white jug, tipped over the cake, its spout over the stream.
			draw_set_transform(spout + Vector2(26, -46), -1.92)   # tipped about 110 degrees
			draw_rect(Rect2(-20, -30, 40, 52), Color("f2efe9"))                 # body
			draw_rect(Rect2(-22, -34, 44, 8), Color("d8d2c8"))                  # rim
			draw_arc(Vector2(24, -4), 13, -PI / 2.0, PI / 2.0, 12, Color("d8d2c8"), 5.0)   # handle
			draw_colored_polygon(PackedVector2Array([Vector2(-22, -34), Vector2(-34, -40), Vector2(-20, -26)]),
				Color("d8d2c8"))                                                 # spout
			draw_set_transform(Vector2.ZERO)
