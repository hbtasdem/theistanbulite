# deniz_messages_app.gd
# ---------------------------------------------------------------------------
# A phone app: your messages with Deniz. The phone adds it by itself once
# she has sent her list (see phone.gd and scripts/autoloads/deniz.gd).
#
# It only shows what really happened, oldest first: her list (with a card
# that opens it), her "time to head back" text, the photo of your postcard,
# and her thank-you. There's no keyboard: Deniz isn't a chat partner.
# Everything is laid out in the phone's design units (see phone.gd).
# It looks like a real messaging app: the phone's own system font
# (PhoneFont), grey bubbles for her, blue for you, on white.
# ---------------------------------------------------------------------------
class_name DenizMessagesApp
extends Control

const INK := Color("1c1c1e")         # near-black, like a phone's text
const SOFT_INK := Color("8e8e93")    # the grey of a phone's small print
const BACKGROUND := Color.WHITE
const THEIRS := Color("e9e9eb")      # her bubbles: light grey
const MINE := Color("1a8cff")        # yours: blue
const BUBBLE_MAX := 360.0
const FONT_SIZE := 24

var _scroll: ScrollContainer
var _column: VBoxContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	theme = PhoneFont.theme()   # every label in here uses the phone's font

	var header := HBoxContainer.new()
	header.position = Vector2(32, 6)
	header.add_theme_constant_override("separation", 16)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(header)
	var avatar := Deniz.DenizAvatar.new()
	avatar.diameter = 60.0
	header.add_child(avatar)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(names)
	names.add_child(_label("Deniz", 28, INK))
	names.add_child(_label("In New York, missing Istanbul", 19, SOFT_INK))

	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_scroll)
	_column = VBoxContainer.new()
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 10)
	_column.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_column)

	resized.connect(_layout)
	Deniz.changed.connect(_rebuild)
	_layout()
	_rebuild()


# A white screen behind the messages, like a real messaging app.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACKGROUND)
	draw_line(Vector2(0, 84), Vector2(size.x, 84), Color("e5e5ea"), 1.5)   # under the header


func _layout() -> void:
	queue_redraw()
	_scroll.position = Vector2(20, 90)
	_scroll.size = Vector2(size.x - 40, maxf(0.0, size.y - 100))


func _rebuild() -> void:
	for child in _column.get_children():
		child.queue_free()
	for message in Deniz.messages():
		var mine: bool = message["from"] == "you"
		for line in message["lines"]:
			_column.add_child(_bubble(line, mine))
		match message.get("attach", ""):
			"list":
				_column.add_child(_list_card())
			"postcard":
				_column.add_child(_postcard_photo())
		var gap := Control.new()
		gap.custom_minimum_size.y = 8
		_column.add_child(gap)
	# Show the newest message.
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


# One speech bubble, on the left (hers) or the right (yours).
func _bubble(text: String, mine: bool) -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_END if mine else BoxContainer.ALIGNMENT_BEGIN
	var bubble := PanelContainer.new()
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = MINE if mine else THEIRS
	style.set_corner_radius_all(24)
	if mine:
		style.corner_radius_bottom_right = 6
	else:
		style.corner_radius_bottom_left = 6
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 10
	style.content_margin_bottom = 11
	bubble.add_theme_stylebox_override("panel", style)
	var label := _label(text, FONT_SIZE, Color.WHITE if mine else INK)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# As wide as the text, up to BUBBLE_MAX (then it wraps).
	var font := PhoneFont.font()
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 4.0
	label.custom_minimum_size.x = minf(width, BUBBLE_MAX)
	bubble.add_child(label)
	row.add_child(bubble)
	return row


# The list Deniz sent: a little note you can tap to open it.
func _list_card() -> Control:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var card := Button.new()
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.custom_minimum_size = Vector2(BUBBLE_MAX, 110)
	card.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var numbers := Deniz.progress()
	card.text = "For Deniz\n%d things, %d done. Tap to open." % [numbers.y, numbers.x]
	card.add_theme_font_size_override("font_size", 23)
	var style := StyleBoxFlat.new()
	style.bg_color = DenizListApp.PAPER
	style.set_corner_radius_all(20)
	style.border_color = DenizListApp.PAPER.darkened(0.15)
	style.set_border_width_all(2)
	style.content_margin_left = 22
	for state in ["normal", "hover", "pressed", "focus"]:
		card.add_theme_stylebox_override(state, style)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		card.add_theme_color_override(state, INK)
	card.pressed.connect(func():
		AudioManager.play_sfx("ui_tap")
		var phone := _phone()
		if phone:
			phone.show_app("list"))
	row.add_child(card)
	return row


# The photo of your postcard that you sent her.
func _postcard_photo() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var front: String = Deniz.state()["postcard"].get("front", "")
	var picture := PostcardFront.new()
	picture.front_id = front
	picture.custom_minimum_size = Vector2(300, 196)
	picture.size_flags_horizontal = Control.SIZE_SHRINK_END
	row.add_child(picture)
	return row


func _phone() -> Phone:
	var node := get_parent()
	while node and not node is Phone:
		node = node.get_parent()
	return node as Phone


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
