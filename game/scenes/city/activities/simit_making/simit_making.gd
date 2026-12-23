# simit_making.gd
# ---------------------------------------------------------------------------
# Make a simit with Hasan amca, the way it's really made:
#
#   1. Roll the dough into a long rope. (Swipe left and right on it.)
#   2. Fold it in half and twist the two strands together. (Tap it.)
#      The ends are pinched together into a ring.
#   3. Dip it in pekmez (grape molasses) and water, then in sesame seeds.
#      The molasses gives simit its dark, shiny crust. (Hold the button.)
#   4. Bake it in the oven. (Hold, and let go when it looks golden.)
#
# Hasan amca talks you through each step. Every simit is a good simit:
# nothing to fail, just a friendly word at the end. Then make another,
# or finish.
# ---------------------------------------------------------------------------
extends MiniActivity

const CARD := Color("fff8e8")
const INK := Color("2b2238")
const SOFT_INK := Color("6b5f78")
const DOUGH := Color("f3dcb5")
const DIPPED := Color("d79a5c")       # after the pekmez: a warm brown sheen
const GOLDEN := Color("c47a2c")
const DARK := Color("6e3412")
const SESAME := Color("fff2cf")

const ROLL_DISTANCE := 2600.0         # pixels of swiping for a full rope
const TWISTS := 5                     # taps to twist the strands together
const DIP_SPEED := 0.45               # sesame coverage per second of holding
const BAKE_SPEED := 0.22              # baking per second of holding

# Hasan amca's words for each step.
const SAYS := {
	"roll": "First, roll the dough into a long rope. Back and forth, back and forth. Gently!",
	"twist": "Now fold it in half and twist the two strands together, like a rope on a ferry.",
	"dip": "Pinch the ends together: a ring! Now dip it in pekmez, then roll it in sesame. That's what makes it dark and shiny.",
	"bake": "Into the oven it goes. Watch it closely, and take it out when it's golden.",
}
const HINTS := {
	"roll": "Swipe left and right on the dough.",
	"twist": "Tap the rope to twist it.",
	"dip": "",
	"bake": "",
}

var step := "roll"     # roll, twist, dip, bake, done
var rolled := 0.0      # 0..1: from a ball of dough to a long rope
var twists := 0        # how many times you've twisted it
var coated := 0.0      # 0..1: how much sesame is on it
var baked := 0.0       # 0..1: raw, golden, then too dark
var _holding := false

var _says: Label
var _hint: Label
var _view: SimitView
var _hold_button: Button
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
	column.add_child(_label("Make a simit with Hasan amca", 38, INK))
	_says = _label("", 25, INK)
	_says.custom_minimum_size = Vector2(0, 110)
	column.add_child(_says)

	_view = SimitView.new()
	_view.activity = self
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_view.custom_minimum_size = Vector2(0, 420)
	column.add_child(_view)

	_hint = _label("", 25, SOFT_INK)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_hint)

	_hold_button = Button.new()
	_hold_button.custom_minimum_size = Vector2(0, 110)
	_hold_button.button_down.connect(func(): _holding = true)
	_hold_button.button_up.connect(_let_go)
	column.add_child(_hold_button)

	_done_buttons = HBoxContainer.new()
	_done_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_done_buttons.add_theme_constant_override("separation", 16)
	column.add_child(_done_buttons)
	_done_buttons.add_child(_button("Make another", _start))
	_done_buttons.add_child(_button("Done", finish))

	_start()


func _start() -> void:
	rolled = 0.0
	twists = 0
	coated = 0.0
	baked = 0.0
	_go_to("roll")


func _go_to(next: String) -> void:
	step = next
	_holding = false
	_says.text = SAYS.get(step, "")
	_hint.text = HINTS.get(step, "")
	_hold_button.visible = step in ["dip", "bake"]
	_hold_button.text = "Hold to dip and roll in sesame" if step == "dip" else "Hold to bake"
	_done_buttons.visible = step == "done"
	_view.queue_redraw()


# --- The steps ----------------------------------------------------------------------

# Step 1: called by the view while you swipe on the dough.
func roll(distance: float) -> void:
	if step != "roll":
		return
	rolled = minf(rolled + distance / ROLL_DISTANCE, 1.0)
	_view.queue_redraw()
	if rolled >= 1.0:
		_go_to("twist")


# Step 2: called by the view when you tap the rope.
func twist() -> void:
	if step != "twist":
		return
	twists += 1
	AudioManager.play_sfx("ui_tap")
	_view.queue_redraw()
	if twists >= TWISTS:
		_go_to("dip")


func _process(delta: float) -> void:
	if not _holding:
		return
	if step == "dip":
		coated = minf(coated + DIP_SPEED * delta, 1.0)
		if coated >= 1.0:
			_go_to("bake")   # fully coated: on to the oven
	elif step == "bake":
		baked = minf(baked + BAKE_SPEED * delta, 1.0)
		if baked >= 1.0:
			_let_go()        # left in too long: take it out for them
	_view.queue_redraw()


func _let_go() -> void:
	if not _holding:
		return
	_holding = false
	if step == "dip" and coated > 0.35:
		_go_to("bake")       # enough sesame to go on with
	elif step == "bake" and baked > 0.05:
		_go_to("done")
		_says.text = _verdict()


# A friendly word from Hasan amca about how it baked.
func _verdict() -> String:
	if baked < 0.4:
		return "A bit pale, but soft inside. Some people like them like that! Afiyet olsun."
	if baked < 0.75:
		return "Look at that colour! Golden and crisp. Maşallah, you're a real simitçi now."
	return "Hmm, a little dark... We'll call it \"well done\". Even my first ones looked like that!"


# The simit's colour right now: dough, then the pekmez sheen, then baked.
func crust_color() -> Color:
	var color := DOUGH.lerp(DIPPED, coated)
	if baked < 0.55:
		return color.lerp(GOLDEN, baked / 0.55)
	return GOLDEN.lerp(DARK, (baked - 0.55) / 0.45)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(240, 96)
	button.pressed.connect(on_press)
	return button


# ---------------------------------------------------------------------------
# The worktable and the simit on it (placeholder drawing). It also turns
# swipes and taps on it into rolling and twisting.
# ---------------------------------------------------------------------------
class SimitView extends Control:
	const TAP_MAX_MOVE := 20.0
	var activity
	var _pressed_at := Vector2.ZERO
	var _moved := 0.0

	func _gui_input(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button and button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_pressed_at = button.position
				_moved = 0.0
			elif _moved < TAP_MAX_MOVE:
				activity.twist()
			accept_event()
		var motion := event as InputEventMouseMotion
		if motion and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_moved += motion.relative.length()
			activity.roll(absf(motion.relative.x))
			accept_event()

	func _draw() -> void:
		var middle := size / 2.0
		# The floured wooden board.
		var board := Rect2(middle.x - size.x * 0.46, middle.y - 150, size.x * 0.92, 300)
		draw_rect(board, Color("c8955f"))
		draw_rect(board.grow(-10), Color("d6a670"))
		draw_colored_polygon(Iso.ellipse(middle, size.x * 0.3, 90), Color(1, 0.98, 0.92, 0.55))   # flour
		var crust: Color = activity.crust_color()
		match activity.step:
			"roll":
				_draw_rope(middle, activity.rolled, crust)
			"twist":
				_draw_twisted(middle, crust)
			_:
				_draw_ring(middle, crust)

	# Step 1: a ball of dough that stretches into a long, thin rope.
	func _draw_rope(middle: Vector2, t: float, crust: Color) -> void:
		var length := lerpf(0.0, size.x * 0.7, t)
		var thick := lerpf(110.0, 34.0, t)
		var a := middle - Vector2(length / 2.0, 0)
		var b := middle + Vector2(length / 2.0, 0)
		draw_line(a, b, crust, thick)
		draw_circle(a, thick / 2.0, crust)
		draw_circle(b, thick / 2.0, crust)
		draw_line(a + Vector2(0, -thick * 0.2), b + Vector2(0, -thick * 0.2), crust.lightened(0.25), thick * 0.15)

	# Step 2: the rope folded in half, with a stripe for every twist.
	func _draw_twisted(middle: Vector2, crust: Color) -> void:
		var half := size.x * 0.33
		var a := middle - Vector2(half, 0)
		var b := middle + Vector2(half, 0)
		draw_line(a, b, crust, 46.0)
		draw_circle(a, 23, crust)
		draw_circle(b, 23, crust)
		var stripes: int = 2 + activity.twists * 3
		for i in stripes:
			var x := lerpf(a.x + 10, b.x - 10, (i + 0.5) / stripes)
			draw_line(Vector2(x - 10, middle.y + 20), Vector2(x + 10, middle.y - 20), crust.darkened(0.18), 5.0)

	# Steps 3 and 4: a twisted ring, getting sesame and then a baked crust.
	func _draw_ring(middle: Vector2, crust: Color) -> void:
		var radius := minf(size.x * 0.26, 140.0)
		draw_arc(middle, radius, 0, TAU, 64, crust, 46.0, true)
		draw_arc(middle, radius - 12, PI * 1.1, PI * 1.6, 16, crust.lightened(0.2), 6.0, true)   # shine
		for i in 22:
			var angle := TAU * i / 22.0
			var dir := Vector2(cos(angle), sin(angle))
			var side := dir.orthogonal() * 9.0
			draw_line(middle + dir * (radius - 20) - side, middle + dir * (radius + 20) + side, crust.darkened(0.16), 4.0)
		# Sesame seeds: the same spots every time, more of them as it's coated.
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in int(170 * activity.coated):
			var angle := rng.randf() * TAU
			var r := radius + rng.randf_range(-20.0, 20.0)
			var at := middle + Vector2(cos(angle), sin(angle)) * r
			draw_colored_polygon(Iso.ellipse(at, 3.0, 1.6), SESAME.lerp(crust, activity.baked * 0.35))
