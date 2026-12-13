# cheesecake_pouring.gd
# ---------------------------------------------------------------------------
# Pour warm chocolate over a San Sebastian cheesecake. This burnt-top
# cheesecake comes from San Sebastián in Spain's Basque Country, and it has
# become a favourite in Istanbul's cafés, often served with warm chocolate
# poured over it at the table.
#
#   You get one slice on a plate. Press on it and hold to pour: the
#   chocolate lands in the middle of the top, under your finger, and spreads
#   out evenly from there. Move along to cover the top. Once it reaches the
#   front edge, it runs down the creamy cut side.
#
# Like the tea, nothing can go wrong: a little drizzle, a perfect glossy
# coat and a chocolate flood are all good, each with its own friendly line.
# Then have another slice, or finish.
# ---------------------------------------------------------------------------
extends MiniActivity

const BINS := 12                 # the top of the slice, split into strips
const POUR_SPEED := 0.9          # how fast chocolate builds up under your finger
const SPREAD := [1.0, 0.55, 0.2] # how much lands on the strip under the stream, the next one, and the one after
const CARD := Color("fff8e8")
const INK := Color("2b2238")
const FILLING := Color("f7e6a8")      # the creamy inside, seen on the cut side
const GOLDEN := Color("c98a45")       # the baked top edge
const BURNT := Color("4a2412")        # the dark, almost black outer crust
const CHOCOLATE := Color("6e3a1c")    # warm milk chocolate
const CHOCOLATE_SHINE := Color("a8693f")
const JUG := Color("3d6fd1")          # a blue jug, like the cafés use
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
	column.add_child(_label("Burnt outside, creamy inside. In Istanbul's cafés a slice often comes " +
		"with warm chocolate poured right over it at the table. Your turn!", 24))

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
	_hint.text = "Press on the slice and hold to pour. Move your finger along to cover the top."


func _process(delta: float) -> void:
	if _pour_x >= 0.0 and not _done:
		var bin := clampi(int(_pour_x * BINS), 0, BINS - 1)
		# Most lands under the stream, and some runs out to each side.
		for step in range(-2, 3):
			var i := bin + step
			if i >= 0 and i < BINS:
				var share: float = SPREAD[absi(step)]
				chocolate[i] = minf(chocolate[i] + POUR_SPEED * share * delta, 1.5)
	_cake.queue_redraw()


# The finger went down on the slice, moved, or lifted.
func pour_at(x: float) -> void:
	if not _done:
		_pour_x = clampf(x, 0.04, 0.96)   # keep the stream over the slice, not off its ends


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
		if amount > 0.1:   # (that much already shows as chocolate)
			covered += 1
	var coverage := float(covered) / BINS
	var average := _total() / BINS
	var text := ""
	if average > 1.0:
		text = "Chocolate flood! Nobody in Istanbul would complain. "
	elif coverage >= 0.75:
		text = "Perfect: a glossy coat over the top, running down the creamy side. "
	elif coverage < 0.4:
		text = "A little drizzle, so the golden top still shows. "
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
# One slice on a plate, its creamy cut side facing you (placeholder
# drawing). The thin end points left; the dark outer crust is on the right.
# The top is split into BINS strips, from the thin end all the way to the
# back of the crust. Chocolate on a strip covers that part of the top and
# runs down the side below it (the creamy cut side, or the dark crust at the
# back): the more chocolate, the further down it runs.
# ---------------------------------------------------------------------------
class CakeView extends Control:
	const JUG_SCALE := 2.2
	var activity

	# The cut side's rectangle, from this view's size.
	func _cake_rect() -> Rect2:
		var w := minf(size.x * 0.56, size.y * 0.8)
		var h := w * 0.72
		return Rect2((size.x - w) / 2.0 - w * 0.08, maxf(size.y * 0.5, 290.0), w, h)

	# How far the top goes back (up on screen) at the crust end.
	func _depth(cake: Rect2) -> float:
		return cake.size.x * 0.24

	# How wide the crust looks, going back on the right.
	func _crust(cake: Rect2) -> float:
		return _depth(cake) * 0.6

	# The whole top, from the thin end to the back of the crust.
	func _top_width(cake: Rect2) -> float:
		return cake.size.x + _crust(cake)

	# The top's front edge at screen x: the cut side's top edge, then (past
	# the cut side) the crust's top edge, which goes up and back.
	func _front_y(x: float, cake: Rect2) -> float:
		if x <= cake.end.x:
			return cake.position.y
		return cake.position.y - _depth(cake) * minf((x - cake.end.x) / _crust(cake), 1.0)

	# Halfway between the top's front and back edges: where the stream lands.
	func _middle_y(x: float, cake: Rect2) -> float:
		return lerpf(_front_y(x, cake), _back_y(x, cake), 0.5)

	# The top's back edge at screen x: a straight line from the thin end
	# up to the back of the crust.
	func _back_y(x: float, cake: Rect2) -> float:
		var t := clampf((x - cake.position.x) / _top_width(cake), 0.0, 1.0)
		return cake.position.y - _depth(cake) * t

	# A screen x -> how far along the top (0..1).
	func _across(x: float) -> float:
		var cake := _cake_rect()
		return clampf((x - cake.position.x) / _top_width(cake), 0.0, 0.999)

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

	# Each strip's chocolate, softened with its neighbours so the edges of
	# the chocolate are smooth.
	func _smoothed() -> Array[float]:
		var result: Array[float] = []
		var n: int = activity.BINS
		for i in n:
			var a: float = activity.chocolate[i]
			var left: float = activity.chocolate[maxi(i - 1, 0)]
			var right: float = activity.chocolate[mini(i + 1, n - 1)]
			result.append(a * 0.5 + (left + right) * 0.25)
		return result

	func _draw() -> void:
		var cake := _cake_rect()
		var left := cake.position.x
		var right := cake.end.x
		var top := cake.position.y
		var bottom := cake.end.y
		var depth := _depth(cake)
		var crust := depth * 0.6   # how wide the outer crust looks

		# The plate, under the whole slice.
		var plate_center := Vector2((left + right + crust) / 2.0, bottom - depth * 0.35)
		var plate_rx := (right + crust - left) * 0.72
		draw_colored_polygon(Iso.ellipse(plate_center + Vector2(0, 8), plate_rx, plate_rx * 0.3), activity.PLATE.darkened(0.12))
		draw_colored_polygon(Iso.ellipse(plate_center, plate_rx, plate_rx * 0.3), activity.PLATE)

		# The outer crust on the right: dark and burnt, going back.
		draw_colored_polygon(PackedVector2Array([
			Vector2(right, top), Vector2(right + crust, top - depth),
			Vector2(right + crust, bottom - depth), Vector2(right, bottom)]), activity.BURNT)
		# The top: golden, darker towards the crust.
		draw_colored_polygon(PackedVector2Array([
			Vector2(left, top), Vector2(right, top), Vector2(right + crust, top - depth)]), activity.GOLDEN)
		draw_colored_polygon(PackedVector2Array([
			Vector2(right - cake.size.x * 0.18, top), Vector2(right, top),
			Vector2(right + crust, top - depth), Vector2(right + crust * 0.5, top - depth * 0.8)]),
			activity.GOLDEN.darkened(0.35))
		# The creamy cut side, with a golden-brown edge at the top and the bottom.
		draw_rect(Rect2(left, top, cake.size.x, cake.size.y), activity.FILLING)
		draw_rect(Rect2(left, top, cake.size.x, 6), activity.GOLDEN)
		draw_rect(Rect2(left, bottom - 5, cake.size.x, 5), activity.GOLDEN.lightened(0.15))
		draw_rect(Rect2(right - 10, top, 10, cake.size.y), activity.BURNT.lightened(0.15))   # crust seen edge-on
		# A few tiny air bubbles in the cream.
		for bubble in [Vector2(0.2, 0.55), Vector2(0.45, 0.75), Vector2(0.7, 0.45), Vector2(0.33, 0.3), Vector2(0.8, 0.8)]:
			draw_circle(cake.position + cake.size * bubble, 2.5, activity.FILLING.darkened(0.08))

		# The chocolate: for each run of strips with some, one glossy shape
		# that covers part of the top and runs down the cut side.
		var strip: float = _top_width(cake) / activity.BINS
		var amounts := _smoothed()
		var run: Array[int] = []
		for i in activity.BINS + 1:
			if i < activity.BINS and amounts[i] > 0.05:
				run.append(i)
			elif not run.is_empty():
				_draw_chocolate(run, amounts, cake, strip)
				run.clear()

		# The jug and the stream while pouring.
		if activity.is_pouring():
			var x: float = left + _top_width(cake) * activity._pour_x
			var spout := Vector2(x, top - depth - 110)
			draw_line(spout, Vector2(x, _middle_y(x, cake)), activity.CHOCOLATE, 9.0)
			# A blue jug, tipped over the slice, its spout over the stream. It is
			# drawn small and scaled up, so it is about as big as the slice.
			draw_set_transform(spout + Vector2(26, -46) * JUG_SCALE, -1.92, Vector2.ONE * JUG_SCALE)   # tipped about 110 degrees
			draw_rect(Rect2(-20, -30, 40, 52), activity.JUG)                          # body
			draw_rect(Rect2(-22, -34, 44, 8), activity.JUG.darkened(0.2))             # rim
			draw_arc(Vector2(24, -4), 13, -PI / 2.0, PI / 2.0, 12, activity.JUG.darkened(0.2), 5.0)   # handle
			draw_colored_polygon(PackedVector2Array([Vector2(-22, -34), Vector2(-34, -40), Vector2(-20, -26)]),
				activity.JUG.darkened(0.2))                                            # spout
			draw_set_transform(Vector2.ZERO)

	# The chocolate at position t along the top (in strips), blended
	# smoothly between the middles of the strips.
	func _amount_at(t: float, amounts: Array[float]) -> float:
		var n := amounts.size()
		var f := clampf(t - 0.5, 0.0, n - 1.0)
		var i := mini(int(f), n - 2)
		return lerpf(amounts[i], amounts[i + 1], f - i)

	# The chocolate over the strips in `run`. It starts as a pool in the
	# middle of the top, where the stream lands, and grows evenly towards
	# the back and the front. Once it reaches the front edge it runs down the
	# side, so it is one shape that folds over the edge, like a real pour.
	func _draw_chocolate(run: Array[int], amounts: Array[float], cake: Rect2, strip: float) -> void:
		var upper := PackedVector2Array()
		var lower := PackedVector2Array()
		var flows: Array[float] = []
		var points: Array[Vector2] = []   # each step's x and front edge, for the drops and the shine
		var steps := run.size() * 4   # every quarter strip, for smooth edges
		for k in steps + 1:
			var t := run[0] + k * 0.25
			var x := clampf(cake.position.x + strip * t, cake.position.x + 2.0, cake.position.x + _top_width(cake) - 2.0)
			var front := _front_y(x, cake)
			points.append(Vector2(x, front))
			var amount := _amount_at(t, amounts)
			# The ends of the shape are rounded off.
			var edge := minf(k, steps - k) / 2.0
			var soften := clampf(sqrt(edge), 0.25, 1.0)
			var middle := _middle_y(x, cake)
			# Towards the back: the more chocolate, the closer to the back edge.
			var back_reach := lerpf(middle, _back_y(x, cake), clampf(amount * 1.2, 0.0, 0.92) * soften)
			upper.append(Vector2(x, minf(back_reach, middle - 1.5)))
			# Towards the front: once it gets there, it runs down the side.
			var forward := clampf(amount * 1.6, 0.0, 1.0) * soften
			var flow := 0.0
			var bottom := lerpf(middle, front, forward)
			if forward >= 1.0:
				flow = cake.size.y * 0.85 * clampf((amount - 0.62) / 0.85, 0.0, 1.0)
				bottom = front + maxf(flow, 3.0)
			flows.append(flow)
			lower.append(Vector2(x, maxf(bottom, middle + 1.5)))
		lower.reverse()
		upper.append_array(lower)
		draw_colored_polygon(upper, activity.CHOCOLATE)
		# A rounded drop wherever the chocolate runs lowest.
		var longest := 0
		for k in flows.size():
			if flows[k] > flows[longest]:
				longest = k
			var lower_than_left := k == 0 or flows[k] >= flows[k - 1]
			var lower_than_right := k == flows.size() - 1 or flows[k] > flows[k + 1]
			if flows[k] > 16.0 and lower_than_left and lower_than_right:
				draw_circle(points[k] + Vector2(0, flows[k] - 2.0), strip * 0.3, activity.CHOCOLATE)
		# Glossy shine: a soft streak on top, and one down the longest flow.
		var mid := upper[steps / 4]
		draw_line(mid + Vector2(-strip * 0.5, 3), mid + Vector2(strip * 0.5, 0), activity.CHOCOLATE_SHINE, 3.0)
		if flows[longest] > 30.0:
			var shine := points[longest] + Vector2(-strip * 0.4, 0)
			draw_line(shine + Vector2(0, 10), shine + Vector2(0, flows[longest] * 0.6), activity.CHOCOLATE_SHINE, 3.0)
