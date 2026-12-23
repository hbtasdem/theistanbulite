# postcard_writer.gd
# ---------------------------------------------------------------------------
# Writing Deniz's postcard, at your gate: your surprise for her (it's not
# on her list) and the end of her story (docs/story-thread.md).
#
#   1. Pick a picture for the front. Istanbul from the sky is always there;
#      the others come from what you did (see "fronts" in deniz.json).
#   2. Write it: the back of the card shows your message, her New York
#      address and a stamp. Tap lines to add or take them out. The lines
#      come from what you did in the city, so every postcard is a little
#      different. No typing, so it takes seconds, not minutes.
#   3. Post it: the card drops into the yellow PTT postbox.
#
# Open it with `await` (it returns when it's posted or put away):
#
#     var posted := await PostcardWriter.open(some_node)   # true if posted
#
# Posting tells Deniz (Deniz.post_postcard), who replies a moment later.
# ---------------------------------------------------------------------------
class_name PostcardWriter
extends Control

signal done(posted: bool)

const PAPER := Color("f3ecdd")
const CARD := Color("fffaf0")
const INK := Color("2b2238")
const MUTED := Color("8a8294")
const PEN := Color("2a4d8f")         # blue ballpoint for your writing
const STAMP := Color("c8343c")
const MAX_LINES := 5                 # how many lines fit on the card

var _front := "from_the_plane"
var _picked: Array[String] = []      # line ids, in the order they appear
var _lines: Array = []               # the lines you can choose from
var _front_buttons := {}             # front id -> its PostcardFront
var _chips := {}                     # line id -> its Button
var _back: _PostcardBack
var _column: VBoxContainer
var _note: Label
var _posting := false


# Open the writer on top of everything. Use with `await`: returns true if
# the postcard was posted.
static func open(parent: Node) -> bool:
	var layer := CanvasLayer.new()
	layer.layer = 40   # above the HUD and the phone
	parent.add_child(layer)
	var writer := PostcardWriter.new()
	layer.add_child(writer)
	var posted: bool = await writer.done
	layer.queue_free()
	return posted


# Does the player have what `needs` asks for? ("" = always; otherwise
# "item:<id>", "activity:<id>", "npc:<id>", "postcard:<id>" or "quest:<id>")
static func has(needs: String) -> bool:
	if needs == "":
		return true
	var parts := needs.split(":")
	if parts.size() != 2:
		return false
	match parts[0]:
		"item":
			return Deniz.is_done(parts[1])
		"activity":
			return parts[1] in GameState.data["activities_done"]
		"npc":
			return GameState.data["npc_visits"].has(parts[1])
		"postcard":
			return parts[1] in GameState.data["postcards"]
		"quest":
			return parts[1] in GameState.data["completed_quests"]
	return false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # nothing behind can be tapped

	var paper := ColorRect.new()
	paper.color = PAPER
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(paper)
	var safe := SafeAreaContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(safe)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	safe.add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	_column = VBoxContainer.new()
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 14)
	scroll.add_child(_column)

	var words := Deniz.postcard_words()
	_column.add_child(_label("A postcard for Deniz", 40, INK))

	# 1. The front.
	_column.add_child(_label("1. Pick a picture", 24, MUTED))
	var fronts := HBoxContainer.new()
	fronts.add_theme_constant_override("separation", 14)
	_column.add_child(fronts)
	for front in words.get("fronts", []):
		if not PostcardWriter.has(front.get("needs", "")):
			continue
		fronts.add_child(_front_button(front.get("id", "")))
	# Start with the most recent place you earned a picture for.
	if not _front_buttons.is_empty():
		_front = _front_buttons.keys()[-1]

	# 2. The back.
	_column.add_child(_label("2. Write it: tap lines to add or take them out", 24, MUTED))
	_back = _PostcardBack.new()
	_back.address = words.get("to", [])
	_back.signature = "love, from gate %s" % Layover.trip().get("gate", "")
	_column.add_child(_back)

	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 10)
	chips.add_theme_constant_override("v_separation", 10)
	_column.add_child(chips)
	for line in words.get("lines", []):
		if not PostcardWriter.has(line.get("needs", "")):
			continue
		_lines.append(line)
		if line.get("picked", false) and _picked.size() < MAX_LINES:
			_picked.append(line["id"])
		chips.add_child(_chip(line))
	_note = _label("", 20, MUTED)
	_column.add_child(_note)

	# 3. Post it (always on screen, under the scrolling part).
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	outer.add_child(buttons)
	var later := Button.new()
	later.text = "Not now"
	later.flat = true
	later.custom_minimum_size = Vector2(180, 100)
	later.add_theme_font_size_override("font_size", 24)
	later.pressed.connect(func():
		AudioManager.play_sfx("ui_tap")
		await _fade_out()
		done.emit(false))
	buttons.add_child(later)
	var post := Button.new()
	post.text = "Post it"
	post.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	post.custom_minimum_size = Vector2(0, 100)
	post.pressed.connect(_on_post)
	buttons.add_child(post)

	_refresh()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)


func _front_button(id: String) -> Control:
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(200, 132)
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var picture := PostcardFront.new()
	picture.front_id = id
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	button.add_child(picture)
	button.pressed.connect(func():
		AudioManager.play_sfx("ui_tap")
		_front = id
		_refresh())
	_front_buttons[id] = picture
	return button


func _chip(line: Dictionary) -> Button:
	var chip := Button.new()
	chip.text = line.get("text", "")
	chip.focus_mode = Control.FOCUS_NONE
	chip.add_theme_font_size_override("font_size", 22)
	chip.custom_minimum_size = Vector2(0, 64)
	chip.pressed.connect(_toggle.bind(line["id"]))
	_chips[line["id"]] = chip
	return chip


func _toggle(id: String) -> void:
	AudioManager.play_sfx("ui_tap")
	if id in _picked:
		_picked.erase(id)
	elif _picked.size() >= MAX_LINES:
		_note.text = "The card is full. Take a line out first."
		return
	else:
		# Keep the lines in the order of the list (hello first, goodbye last).
		_picked.append(id)
		var order: Array[String] = []
		for line in _lines:
			if line["id"] in _picked:
				order.append(line["id"])
		_picked = order
	_note.text = ""
	_refresh()


func _refresh() -> void:
	for id in _front_buttons:
		_front_buttons[id].selected = id == _front
	var texts: Array[String] = []
	for line in _lines:
		if line["id"] in _picked:
			texts.append(line.get("text", ""))
	_back.lines = texts
	_back.queue_redraw()
	for id in _chips:
		var chip: Button = _chips[id]
		var on: bool = id in _picked
		var style := StyleBoxFlat.new()
		style.bg_color = PEN if on else Color.WHITE
		style.set_corner_radius_all(32)
		style.border_color = PEN
		style.set_border_width_all(2)
		style.content_margin_left = 20
		style.content_margin_right = 20
		for state in ["normal", "hover", "pressed", "focus"]:
			chip.add_theme_stylebox_override(state, style)
		var ink := Color.WHITE if on else PEN
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			chip.add_theme_color_override(state, ink)


func _on_post() -> void:
	if _posting:
		return
	_posting = true
	AudioManager.play_sfx("postbox")
	mouse_filter = Control.MOUSE_FILTER_STOP
	# The card tips over and drops out of view, into the postbox.
	_back.pivot_offset = _back.size / 2.0
	var drop := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	drop.tween_property(_back, "rotation", deg_to_rad(-8.0), 0.25)
	drop.tween_property(_back, "scale", Vector2(0.3, 0.3), 0.7)
	drop.tween_property(_back, "position:y", _back.position.y + get_viewport_rect().size.y, 0.7)
	await drop.finished
	var texts: Array = []
	for line in _lines:
		if line["id"] in _picked:
			texts.append(line.get("text", ""))
	Deniz.post_postcard(_front, texts)
	await _fade_out()
	done.emit(true)


func _fade_out() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	await tween.finished


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


# ---------------------------------------------------------------------------
# The back of the postcard: your message on the left, a stamp and Deniz's
# address on the right, like a real one.
# ---------------------------------------------------------------------------
class _PostcardBack extends Control:
	var lines: Array[String] = []
	var address: Array = []
	var signature := ""

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 390)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var card := StyleBoxFlat.new()
		card.bg_color = PostcardWriter.CARD
		card.set_corner_radius_all(10)
		card.shadow_color = Color(0, 0, 0, 0.15)
		card.shadow_size = 10
		draw_style_box(card, r)
		var font := get_theme_default_font()
		var split := size.x * 0.54
		draw_line(Vector2(split, 24), Vector2(split, size.y - 24), Color(0.17, 0.13, 0.22, 0.2), 2.0)

		# Your message, wrapped to the left half.
		var y := 44.0
		var width := split - 40.0
		var font_size := 22
		for line in lines:
			var paragraph := TextParagraph.new()
			paragraph.add_string(line, font, font_size)
			paragraph.width = width
			paragraph.draw(get_canvas_item(), Vector2(22, y - font.get_ascent(font_size)), PostcardWriter.PEN)
			y += paragraph.get_size().y + 6.0
		draw_string(font, Vector2(22, minf(y + 14.0, size.y - 20.0)), signature,
			HORIZONTAL_ALIGNMENT_LEFT, width, font_size, PostcardWriter.PEN)

		# The stamp: a red tulip on a white stamp with a zigzag edge.
		var stamp := Rect2(size.x - 110, 22, 88, 106)
		draw_rect(stamp, Color.WHITE)
		draw_rect(stamp.grow(-6), Color("fbe9e4"))
		var c := stamp.get_center() + Vector2(0, -6)
		draw_line(c + Vector2(0, 8), c + Vector2(0, 38), Color("5f8f4e"), 4.0)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-16, -12), c + Vector2(-8, 10), c + Vector2(8, 10),
			c + Vector2(16, -12), c + Vector2(6, -2), c + Vector2(0, -18), c + Vector2(-6, -2)]), PostcardWriter.STAMP)
		draw_string(font, Vector2(stamp.position.x, stamp.end.y - 12), "TÜRKİYE",
			HORIZONTAL_ALIGNMENT_CENTER, stamp.size.x, 14, PostcardWriter.STAMP)
		# A round postmark over the stamp's corner.
		draw_arc(Vector2(stamp.position.x - 6, stamp.position.y + 70), 34, 0, TAU, 40, Color(0.17, 0.13, 0.22, 0.35), 2.0)
		draw_string(font, Vector2(stamp.position.x - 40, stamp.position.y + 76), "IST",
			HORIZONTAL_ALIGNMENT_CENTER, 68, 16, Color(0.17, 0.13, 0.22, 0.4))

		# The address, on ruled lines.
		var ay := 170.0
		for i in address.size():
			draw_string(font, Vector2(split + 20, ay), str(address[i]),
				HORIZONTAL_ALIGNMENT_LEFT, size.x - split - 36, 21 if i > 0 else 26, PostcardWriter.INK)
			draw_line(Vector2(split + 18, ay + 8), Vector2(size.x - 18, ay + 8), Color(0.17, 0.13, 0.22, 0.15), 1.5)
			ay += 44.0
