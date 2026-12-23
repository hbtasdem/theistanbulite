# deniz_list_app.gd
# ---------------------------------------------------------------------------
# A phone app: "for Deniz", the list she sent you (data/quests/deniz_list.json).
# The phone adds it by itself once her list has arrived.
#
# Each item is written in her words, with the real tip inside it. Items get
# ticked by doing them in the city (see Deniz.tick()); you can't tick them
# by hand. An item that no longer fits your time is greyed out with a kind
# line from Deniz, never a red lock. The postcard is always last, and it's
# done at your gate. Not finishing is fine (pillar 3: cozy, not grindy).
# ---------------------------------------------------------------------------
class_name DenizListApp
extends Control

const PAPER := Color("fff4c9")
const INK := Color("2b2238")
const SOFT_INK := Color("6d6478")
const GREY := Color("aaa39a")
const TICK := Color("3fae6a")
const NOW := Color("c8343c")

var _scroll: ScrollContainer
var _column: VBoxContainer
var _refresh_timer := 0.0
var _shown := ""   # what the list showed last time (to rebuild only on change)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_scroll)
	_column = VBoxContainer.new()
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 14)
	_column.mouse_filter = Control.MOUSE_FILTER_PASS
	_scroll.add_child(_column)
	resized.connect(_layout)
	Deniz.changed.connect(_rebuild)
	_layout()
	_rebuild()


func _layout() -> void:
	_scroll.position = Vector2(28, 0)
	_scroll.size = Vector2(size.x - 56, maxf(0.0, size.y - 10))
	queue_redraw()


# A sheet of yellow note paper behind the list.
func _draw() -> void:
	var sheet := Rect2(Vector2(14, -4), Vector2(size.x - 28, size.y - 4))
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.set_corner_radius_all(24)
	draw_style_box(style, sheet)


# Items that stop fitting the time grey out by themselves: check now and then.
func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_refresh_timer += delta
	if _refresh_timer > 2.0:
		_refresh_timer = 0.0
		if _snapshot() != _shown:
			_rebuild()


# Which items are done and which still fit, as one string.
func _snapshot() -> String:
	var parts: Array[String] = []
	for item in Deniz.items():
		parts.append("%s:%s:%s" % [item["id"], Deniz.is_done(item["id"]), Deniz.item_fits(item)])
	return ",".join(parts) + str(Deniz.head_back_sent())


func _rebuild() -> void:
	_shown = _snapshot()
	for child in _column.get_children():
		child.queue_free()
	_column.add_child(_label("For Deniz", 40, INK))
	var numbers := Deniz.progress()
	_column.add_child(_label("%d of %d done. Do them in any order. You don't have to do them all." % [numbers.x, numbers.y],
		20, SOFT_INK, true))
	for item in Deniz.items():
		_column.add_child(_item_row(item))


func _item_row(item: Dictionary) -> Control:
	var done := Deniz.is_done(item["id"])
	var fits := Deniz.item_fits(item)
	var postcard: bool = item.get("done_when", "") == "postcard"
	var now := postcard and not done and Deniz.head_back_sent()

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := _Checkbox.new()
	box.done = done
	box.color = TICK if done else (INK if fits else GREY)
	row.add_child(box)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 2)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(column)
	var ink := INK if fits and not done else GREY
	column.add_child(_label(item.get("text", ""), 24, ink, true))
	var where: String = item.get("where", "")
	if now:
		column.add_child(_label("Now, at your gate", 20, NOW))
	elif where != "":
		column.add_child(_label(where, 19, SOFT_INK))
	if not fits and not done and item.get("skip_line", "") != "":
		column.add_child(_label("Deniz: " + item["skip_line"], 20, SOFT_INK, true))
	return row


func _label(text: String, font_size: int, color: Color, wrap := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


# A hand-drawn-looking round checkbox, with a tick when done.
class _Checkbox extends Control:
	var done := false
	var color := Color.BLACK

	func _ready() -> void:
		custom_minimum_size = Vector2(40, 40)
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(20, 22)
		if done:
			draw_circle(c, 17, color)
			draw_polyline(PackedVector2Array([c + Vector2(-8, 0), c + Vector2(-2, 7), c + Vector2(9, -7)]),
				Color.WHITE, 4.0, true)
		else:
			draw_arc(c, 16, 0, TAU, 32, color, 3.0, true)
