# tea_pouring.gd
# ---------------------------------------------------------------------------
# Pour a glass of Turkish tea (çay), the way it's really made: tea is
# brewed strong in the small top pot of a double teapot (a çaydanlık), and
# each glass is part strong tea, part hot water from the big pot below.
#
#   1. Hold "Pour tea" to pour the strong tea. Let go when you like.
#   2. Hold "Add hot water" to top it up. Leave a little room at the top.
#
# How much tea you poured decides the colour: light (açık), the classic
# deep red known as "tavşan kanı" (rabbit's blood), or strong (koyu).
# Every glass is a good glass: nothing to fail, just a little feedback.
# Then pour another, or finish.
# ---------------------------------------------------------------------------
extends MiniActivity

const POUR_SPEED := 0.22             # glass fractions per second
# Tea colours from light to strong: pale amber, the classic deep red
# ("tavşan kanı"), and nearly brown-black.
const LIGHT_TEA := Color("e0a25a")
const RED_TEA := Color("a8321c")
const STRONG_TEA := Color("4a1206")
const SAUCER := Color("c8343c")
const SAUCER_RIM := Color("e8c26a")
const CARD := Color("fff8e8")
const INK := Color("2b2238")

var tea := 0.0      # how full the glass is with strong tea (0..1)
var water := 0.0    # ...and with hot water
var _pouring := ""  # "tea", "water" or "" (not pouring)
var _step := 1      # 1 = pour tea, 2 = add water, 3 = done

var _glass: GlassView
var _hint: Label
var _pour_button: Button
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
	column.add_child(_label("Pour a glass of çay", 38))
	var intro := _label("Tea is brewed strong in the small top pot of a double teapot (a çaydanlık). " +
		"Each glass is part strong tea, part hot water from the big pot below.", 24)
	column.add_child(intro)

	_glass = GlassView.new()
	_glass.activity = self
	_glass.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_glass.custom_minimum_size = Vector2(0, 420)
	column.add_child(_glass)

	_hint = _label("", 26)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_hint)

	_pour_button = Button.new()
	_pour_button.custom_minimum_size = Vector2(0, 110)
	_pour_button.button_down.connect(func(): _pouring = "tea" if _step == 1 else "water")
	_pour_button.button_up.connect(_stop_pouring)
	column.add_child(_pour_button)

	_done_buttons = HBoxContainer.new()
	_done_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_done_buttons.add_theme_constant_override("separation", 16)
	column.add_child(_done_buttons)
	_done_buttons.add_child(_button("Pour another", _start_glass))
	_done_buttons.add_child(_button("Done", finish))

	_start_glass()


func _start_glass() -> void:
	tea = 0.0
	water = 0.0
	_step = 1
	_pour_button.text = "Hold to pour tea"
	_pour_button.visible = true
	_done_buttons.visible = false
	_hint.text = "Hold the button to pour the strong tea. A third of the glass is a classic."


func _process(delta: float) -> void:
	if _pouring == "tea":
		tea = minf(tea + POUR_SPEED * delta, 0.7)
	elif _pouring == "water":
		water = minf(water + POUR_SPEED * delta, 1.0 - tea)
		if tea + water >= 1.0:
			_stop_pouring()   # full to the brim: stop for them
	_glass.queue_redraw()


func _stop_pouring() -> void:
	if _pouring == "":
		return
	var was := _pouring
	_pouring = ""
	if was == "tea" and tea > 0.02:
		_step = 2
		_pour_button.text = "Hold to add hot water"
		_hint.text = "Now top it up with hot water. Leave a little room at the top."
	elif was == "water" and water > 0.02:
		_step = 3
		_pour_button.visible = false
		_done_buttons.visible = true
		_hint.text = _verdict()


# A friendly word about the glass, from how strong it is.
func _verdict() -> String:
	var strength := tea / maxf(tea + water, 0.01)
	var text := ""
	if strength < 0.22:
		text = "Açık: light and gentle. "
	elif strength < 0.45:
		text = "Tavşan kanı! That deep red is the classic colour. "
	else:
		text = "Koyu: strong, for real tea lovers. "
	if tea + water > 0.97:
		text += "Full to the brim: careful, it's hot!"
	else:
		text += "Afiyet olsun!"
	return text


# The colour of the tea in the glass: pale amber when light, deep red in
# the middle (the same ranges as _verdict()), almost brown-black when strong.
func tea_color() -> Color:
	var strength := tea / maxf(tea + water, 0.01)
	if strength < 0.33:
		return LIGHT_TEA.lerp(RED_TEA, clampf(strength / 0.33, 0.0, 1.0))
	return RED_TEA.lerp(STRONG_TEA, clampf((strength - 0.33) / 0.4, 0.0, 1.0))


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
# The tulip-shaped tea glass on its red saucer (placeholder drawing).
# ---------------------------------------------------------------------------
class GlassView extends Control:
	var activity

	# Half-width of the glass at height t (0 = bottom, 1 = rim), as a
	# fraction of the glass height: wide, pinched in the middle, wide again.
	func _half_width(t: float) -> float:
		var points := [[0.0, 0.2], [0.12, 0.24], [0.45, 0.15], [0.8, 0.23], [1.0, 0.26]]
		for i in points.size() - 1:
			var a: Array = points[i]
			var b: Array = points[i + 1]
			if t <= b[0]:
				return lerpf(a[1], b[1], (t - a[0]) / (b[0] - a[0]))
		return 0.26

	# The glass's outline from height t0 to t1, as a closed polygon.
	func _shape(bottom: Vector2, h: float, t0: float, t1: float) -> PackedVector2Array:
		var right := PackedVector2Array()
		var left := PackedVector2Array()
		for i in 21:
			var t := lerpf(t0, t1, i / 20.0)
			var w := _half_width(t) * h
			right.append(bottom + Vector2(w, -t * h))
			left.append(bottom + Vector2(-w, -t * h))
		left.reverse()
		right.append_array(left)
		return right

	func _draw() -> void:
		var h := size.y * 0.72
		var bottom := Vector2(size.x / 2.0, size.y * 0.86)
		# The saucer.
		draw_colored_polygon(Iso.ellipse(bottom + Vector2(0, 8), h * 0.42, h * 0.09), activity.SAUCER_RIM)
		draw_colored_polygon(Iso.ellipse(bottom + Vector2(0, 4), h * 0.37, h * 0.075), activity.SAUCER)
		# The tea inside, up to how full it is.
		var level: float = activity.tea + activity.water
		if level > 0.0:
			draw_colored_polygon(_shape(bottom, h, 0.03, level * 0.96), activity.tea_color())
		# The glass itself: a faint fill and an outline.
		var glass := _shape(bottom, h, 0.0, 1.0)
		draw_colored_polygon(glass, Color(1, 1, 1, 0.18))
		glass.append(glass[0])
		draw_polyline(glass, Color(0.55, 0.6, 0.7), 4.0, true)
		# A soft guide line at a third of the glass, while pouring tea.
		if activity._step == 1:
			var t := 0.33
			var w := _half_width(t) * h
			draw_dashed_line(bottom + Vector2(-w - 30, -t * h), bottom + Vector2(w + 30, -t * h),
				Color(0.55, 0.3, 0.2, 0.6), 3.0, 10.0)
