# postcard_album.gd
# ---------------------------------------------------------------------------
# The postcard album: one frame per district on the city map. A postcard
# you've collected (GameState["postcards"]) shows its picture, title and
# caption; one you haven't shows an empty frame saying where to find it.
#
# Open it with `await` (it returns once closed):
#
#     await PostcardAlbum.open(some_node)
#
# AlbumButton (below) is the small "Postcards 1/4" button for HUDs and the
# map. When you collect a postcard, fly_in() sends a little card flying
# into it, so you can see where your postcards go.
#
# The postcard pictures are placeholders: coloured cards with a stamp. Real
# postcard art replaces _PostcardPicture later.
# ---------------------------------------------------------------------------
class_name PostcardAlbum
extends Control

signal closed

const PAPER := Color("f3ecdd")
const INK := Color("2b2238")
const MUTED := Color("8a8294")
## Placeholder postcard colours, one per district in districts.json order.
const COLORS: Array[Color] = [Color("e07a5f"), Color("3d7ea6"), Color("81b29a"), Color("f2b705"), Color("b56576")]


# Open the album on top of everything. Use with `await`.
static func open(parent: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40   # above the HUD, the phone and cards
	parent.add_child(layer)
	var album := PostcardAlbum.new()
	layer.add_child(album)
	await album.closed
	layer.queue_free()


# How many postcards you have, and how many there are to find.
static func count() -> Vector2i:
	var all := CityData.districts()
	var have := 0
	for id in all:
		if id in GameState.data["postcards"]:
			have += 1
	return Vector2i(have, all.size())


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
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	safe.add_child(column)

	var numbers := count()
	column.add_child(_label("Postcards", 44, INK))
	column.add_child(_label("%d of %d collected" % [numbers.x, numbers.y], 24, MUTED))

	# The frames, two per row, scrolling if there are many.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var frames := GridContainer.new()
	frames.columns = 2
	frames.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frames.add_theme_constant_override("h_separation", 16)
	frames.add_theme_constant_override("v_separation", 16)
	scroll.add_child(frames)
	var index := 0
	for id in CityData.districts():
		frames.add_child(_frame(id, COLORS[index % COLORS.size()]))
		index += 1

	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(0, 96)
	close.pressed.connect(func():
		AudioManager.play_sfx("ui_tap")
		closed.emit())
	column.add_child(close)


# One district's frame: its postcard, or an empty frame if not found yet.
func _frame(id: String, color: Color) -> Control:
	var district := CityData.district(id)
	var place: String = district.get("name", id)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)

	if id in GameState.data["postcards"]:
		var postcard: Dictionary = CityData.collectible(id).get("postcard", {})
		var picture := _PostcardPicture.new()
		picture.color = color
		picture.place = place
		box.add_child(picture)
		box.add_child(_label(postcard.get("title", place), 22, INK))
		var caption := _label(postcard.get("caption", ""), 18, MUTED)
		box.add_child(caption)
	else:
		var empty := _PostcardPicture.new()
		empty.empty = true
		box.add_child(empty)
		box.add_child(_label("Find it in " + place, 20, MUTED))
	return box


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 100   # lets long captions wrap in a column
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# ---------------------------------------------------------------------------
# A placeholder postcard picture: a coloured card with the place's name, a
# stamp in the corner and a sun over hills. Or, if `empty`, a dashed frame.
# ---------------------------------------------------------------------------
class _PostcardPicture extends Control:
	var color := Color.WHITE
	var place := ""
	var empty := false

	func _ready() -> void:
		custom_minimum_size = Vector2(0, 190)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if empty:
			# A dashed outline with a "?" in the middle.
			var dash := Color(0.17, 0.13, 0.22, 0.3)
			var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
			for i in 4:
				draw_dashed_line(corners[i], corners[(i + 1) % 4], dash, 3.0, 12.0)
			draw_string(ThemeDB.fallback_font, Vector2(0, size.y / 2.0 + 16), "?",
				HORIZONTAL_ALIGNMENT_CENTER, size.x, 48, dash)
			return
		draw_rect(r, Color.WHITE)                                  # the white border
		var inside := r.grow(-8)
		draw_rect(inside, color.lightened(0.35))                   # the sky
		draw_circle(inside.position + Vector2(inside.size.x * 0.3, inside.size.y * 0.4), 18, Color("ffe2a0"))
		var hills := PackedVector2Array([Vector2(inside.position.x, inside.end.y)])
		for i in 9:
			var x := inside.position.x + inside.size.x * i / 8.0
			hills.append(Vector2(x, inside.end.y - inside.size.y * (0.3 + 0.08 * sin(i * 1.3))))
		hills.append(inside.end)
		draw_colored_polygon(hills, color)
		# A stamp in the top-right corner.
		var stamp := Rect2(inside.end.x - 44, inside.position.y + 8, 36, 44)
		draw_rect(stamp, Color.WHITE)
		draw_rect(stamp.grow(-4), color.darkened(0.2))
		draw_string(ThemeDB.fallback_font, Vector2(inside.position.x + 12, inside.end.y - 12), place,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)


# ---------------------------------------------------------------------------
# The "Postcards 1/4" button. Tap it to open the album (the scene decides
# what that does, through `pressed`). fly_in() animates a new postcard
# flying into it.
# ---------------------------------------------------------------------------
class AlbumButton extends Button:
	func _ready() -> void:
		custom_minimum_size = Vector2(0, 64)
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var style := StyleBoxFlat.new()
		style.bg_color = ChapterHud.PANEL
		style.set_corner_radius_all(28)
		style.content_margin_left = 22
		style.content_margin_right = 22
		for state in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(state, style)
		add_theme_color_override("font_color", ChapterHud.TEXT)
		add_theme_font_size_override("font_size", 24)
		refresh()

	func refresh() -> void:
		var numbers := PostcardAlbum.count()
		text = "Postcards %d/%d" % [numbers.x, numbers.y]

	# A small postcard flies from the middle of the screen into this
	# button, then the button bounces and its count goes up.
	func fly_in(layer: CanvasLayer) -> void:
		var card := ColorRect.new()
		card.color = PostcardAlbum.COLORS[0]
		card.size = Vector2(150, 100)
		card.pivot_offset = card.size / 2.0
		card.position = get_viewport_rect().size / 2.0 - card.size / 2.0
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(card)
		var target := get_global_rect().get_center() - card.size / 2.0
		var tween := card.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tween.tween_property(card, "rotation", deg_to_rad(-12.0), 0.2)
		tween.parallel().tween_property(card, "position", target, 0.6)
		tween.parallel().tween_property(card, "scale", Vector2(0.2, 0.2), 0.6)
		await tween.finished
		card.queue_free()
		refresh()
		pivot_offset = size / 2.0
		var bounce := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		bounce.tween_property(self, "scale", Vector2(1.2, 1.2), 0.12)
		bounce.tween_property(self, "scale", Vector2.ONE, 0.25)
