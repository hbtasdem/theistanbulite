# ui.gd
# ---------------------------------------------------------------------------
# The UI: a CanvasLayer above the world. A CanvasLayer ignores the camera,
# so everything here stays pinned to the screen:
#   - the debug overlay (FPS and time to first frame), bottom-left
#   - the toast message, top-centre
#   - the fact card that slides up from the bottom
#
# Everything is placed inside the phone's safe area (away from the notch and
# the home bar) and laid out again whenever the screen size changes.
# Sizes are in units, and 1 unit = 1 CSS pixel (see screen_helper.gd), so
# they match the Phaser spike.
# ---------------------------------------------------------------------------
extends CanvasLayer

const MARGIN := 12.0            # gap between UI and the edge of the safe area
const CARD_MAX_WIDTH := 520.0

# Fonts: the first one installed is used. (On the web Godot can't use the
# browser's fonts, so it falls back to Godot's built-in font.)
const UI_FONTS := ["Trebuchet MS", "Segoe UI", "Helvetica Neue", "Arial"]
const MONO_FONTS := ["Menlo", "Consolas", "DejaVu Sans Mono", "monospace"]

var safe := { "top": 0.0, "right": 0.0, "bottom": 0.0, "left": 0.0 }
var first_frame_ms := -1

var debug_label: Label

var card_holder: Control        # full-screen and see-through; slides the card up and down
var card: PanelContainer
var card_style: StyleBoxFlat
var card_title: Label
var card_fact: Label
var card_gap: Control
var card_tip_label: Label
var card_tip: Label
var close_button: Button
var close_circle: Panel
var card_open := false
var card_tween: Tween

var toast: PanelContainer
var toast_label: Label
var toast_ring: Control
var toast_tween: Tween
var toast_center := Vector2.ZERO

var font_regular: SystemFont
var font_bold: SystemFont


func _ready() -> void:
	font_regular = _system_font(UI_FONTS, 400)
	font_bold = _system_font(UI_FONTS, 700)

	_build_debug_overlay()
	_build_fact_card()
	_build_toast()

	get_viewport().size_changed.connect(layout)
	layout()


# Font sizes follow the screen's short side, so a phone gets the same
# comfortable sizes in portrait and landscape.
func sizes() -> Dictionary:
	var screen := get_viewport().get_visible_rect().size
	var body := clampi(roundi(minf(screen.x, screen.y) / 23.0), 15, 19)
	return {
		"body": body,
		"title": roundi(body * 1.45),
		"label": roundi(body * 0.75),
		"pad": roundi(body * 1.2),
	}


# Called at start-up and on every resize / rotation.
func layout() -> void:
	var screen := get_viewport().get_visible_rect().size
	safe = ScreenHelper.safe_area(get_viewport())

	# Debug overlay: bottom-left corner of the safe area (clear of the home bar).
	# Its anchors are at the bottom-left, and it grows upwards from there.
	debug_label.offset_left = safe.left + 8
	debug_label.offset_bottom = -(safe.bottom + 8)
	debug_label.offset_top = debug_label.offset_bottom

	# Toast: centred horizontally in the safe area, a little below the top.
	toast_center = Vector2(safe.left + (screen.x - safe.left - safe.right) / 2.0, safe.top + 64)
	_place_toast()

	# Fact card: new width and font sizes, and straight into place.
	_layout_fact_card()
	if card_tween:
		card_tween.kill()
	card_holder.position.y = 0.0 if card_open else screen.y


# ---- Debug overlay -----------------------------------------------------------------

func _build_debug_overlay() -> void:
	debug_label = Label.new()
	debug_label.add_theme_font_override("font", _system_font(MONO_FONTS, 400))
	debug_label.add_theme_font_size_override("font_size", 12)
	debug_label.add_theme_color_override("font_color", Color.WHITE)
	debug_label.add_theme_stylebox_override("normal", _box(Color(30 / 255.0, 18 / 255.0, 10 / 255.0, 0.55), 0, Vector4(5, 3, 5, 3)))
	debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Anchored to the bottom-left corner of the screen, growing upwards.
	debug_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	debug_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(debug_label)

	_refresh_debug()
	var timer := Timer.new()
	timer.wait_time = 0.25
	timer.autostart = true
	timer.timeout.connect(_refresh_debug)
	add_child(timer)


func _refresh_debug() -> void:
	var first := "..." if first_frame_ms < 0 else "%d ms" % first_frame_ms
	debug_label.text = "FPS %d\nFirst frame %s" % [Engine.get_frames_per_second(), first]


func set_first_frame_ms(ms: int) -> void:
	first_frame_ms = ms
	_refresh_debug()


# ---- Fact card ---------------------------------------------------------------------

func _build_fact_card() -> void:
	# A see-through layer the size of the screen. Sliding it down hides the card.
	card_holder = Control.new()
	card_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	card_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card_holder)

	# The card: cream, rounded, with a warm border and a soft shadow.
	# Anchored to the bottom-centre of the screen; it grows upwards to fit its text.
	card = PanelContainer.new()
	card_style = _box(Art.rgb(0xfff4e0), 18, Vector4.ZERO)
	card_style.border_color = Art.rgb(0xd8a465)
	card_style.set_border_width_all(2)
	card_style.shadow_color = Art.rgb(0x3a2416, 0.25)
	card_style.shadow_offset = Vector2(3, 6)
	card_style.shadow_size = 2
	card.add_theme_stylebox_override("panel", card_style)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card_holder.add_child(card)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)

	# Title row: the title, and the close button on the right.
	var title_row := HBoxContainer.new()
	column.add_child(title_row)

	card_title = _label(font_bold, Art.rgb(0x7a3b1e))
	card_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(card_title)

	# Close button: the touch area is 48 x 48 (easy to hit with a thumb),
	# with a smaller circle drawn behind the "×".
	close_button = Button.new()
	close_button.text = "×"
	close_button.flat = true
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(48, 48)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_button.add_theme_font_override("font", font_regular)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		close_button.add_theme_color_override(state, Art.rgb(0x7a3b1e))
	close_button.pressed.connect(hide_fact_card)
	title_row.add_child(close_button)

	close_circle = Panel.new()
	close_circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close_circle.show_behind_parent = true
	close_circle.add_theme_stylebox_override("panel", _box(Art.rgb(0xf0d2a6), 999, Vector4.ZERO))
	close_circle.set_anchors_preset(Control.PRESET_CENTER)
	close_button.add_child(close_circle)

	card_fact = _label(font_regular, Art.rgb(0x4a3a2c))
	column.add_child(card_fact)

	card_gap = Control.new()   # extra space above the tip box
	card_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(card_gap)

	# Visitor tip, in a tinted box.
	var tip_box := PanelContainer.new()
	tip_box.add_theme_stylebox_override("panel", _box(Art.rgb(0xfbe3c2), 10, Vector4(8, 8, 8, 8)))
	tip_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(tip_box)

	var tip_column := VBoxContainer.new()
	tip_column.add_theme_constant_override("separation", 4)
	tip_box.add_child(tip_column)

	card_tip_label = _label(font_bold, Art.rgb(0xb5541c))
	card_tip_label.text = "VISITOR TIP"
	card_tip_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	tip_column.add_child(card_tip_label)

	card_tip = _label(font_regular, Art.rgb(0x4a3a2c))
	tip_column.add_child(card_tip)


# Width, font sizes and padding for the current screen.
func _layout_fact_card() -> void:
	var s := sizes()
	var screen := get_viewport().get_visible_rect().size
	var available: float = screen.x - safe.left - safe.right - MARGIN * 2
	var w := minf(available, CARD_MAX_WIDTH)
	var centre_x: float = safe.left + (screen.x - safe.left - safe.right) / 2.0

	# The anchors are at the middle of the bottom edge; offsets are measured from there.
	card.offset_left = centre_x - screen.x / 2.0 - w / 2.0
	card.offset_right = card.offset_left + w
	card.offset_bottom = -(safe.bottom + MARGIN)
	card.offset_top = card.offset_bottom   # zero height: it grows upwards to fit

	card_style.set_content_margin_all(s.pad)
	card_style.content_margin_top = s.pad - 8      # the close button adds its own space
	card_style.content_margin_right = s.pad - 12

	card_title.add_theme_font_size_override("font_size", s.title)
	card_fact.add_theme_font_size_override("font_size", s.body)
	card_tip.add_theme_font_size_override("font_size", s.body)
	card_tip_label.add_theme_font_size_override("font_size", s.label)
	card_gap.custom_minimum_size.y = maxi(0, s.pad - 16)

	var r := roundi(s.body * 1.1)   # close button circle radius
	close_button.add_theme_font_size_override("font_size", roundi(r * 1.5))
	close_circle.offset_left = -r
	close_circle.offset_top = -r
	close_circle.offset_right = r
	close_circle.offset_bottom = r


# How far down the holder must move so the card is just off the screen.
func _card_hidden_offset() -> float:
	return card.size.y + safe.bottom + MARGIN + 30


# card = { "title": ..., "fact": ..., "tip": ... }. Fills the card, then slides it up.
func show_fact_card(data: Dictionary) -> void:
	card_title.text = data.title
	card_fact.text = data.fact
	card_tip.text = data.tip
	_layout_fact_card()

	card_open = true
	if card_tween:
		card_tween.kill()

	# Wait one frame so Godot can size the card for its new text.
	await get_tree().process_frame
	if not card_open:
		return

	card_holder.position.y = _card_hidden_offset()
	card_tween = create_tween()
	card_tween.tween_property(card_holder, "position:y", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func hide_fact_card() -> void:
	if not card_open:
		return
	card_open = false

	if card_tween:
		card_tween.kill()
	card_tween = create_tween()
	card_tween.tween_property(card_holder, "position:y", _card_hidden_offset(), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	# Then park it a whole screen down, so it stays hidden whatever happens.
	card_tween.tween_callback(func(): card_holder.position.y = get_viewport().get_visible_rect().size.y)


# main.gd asks this before moving the avatar, so a tap on the card
# (for example on the close button) doesn't also walk the avatar.
func is_point_on_ui(screen_point: Vector2) -> bool:
	return card.get_global_rect().has_point(screen_point)


# ---- Toast -------------------------------------------------------------------------

func _build_toast() -> void:
	# A pill-shaped box with a little simit ring as an icon, then the text.
	toast = PanelContainer.new()
	var style := _box(Art.rgb(0xfff1d6), 999, Vector4(14, 8, 22, 8))
	style.border_color = Art.rgb(0xe0a24a)
	style.set_border_width_all(2)
	toast.add_theme_stylebox_override("panel", style)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.visible = false
	add_child(toast)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_child(row)

	toast_ring = Control.new()
	toast_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	toast_ring.draw.connect(_draw_toast_ring)
	row.add_child(toast_ring)

	toast_label = _label(font_bold, Art.rgb(0x5a2e12))
	toast_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(toast_label)


func _draw_toast_ring() -> void:
	var r := toast_ring.size.x / 2.0 - 2
	toast_ring.draw_arc(toast_ring.size / 2.0, r, 0, TAU, 32, Art.rgb(0xb8742f), 4, true)


# Put the toast's centre at toast_center (its size depends on the text).
func _place_toast(y_offset: float = 0.0) -> void:
	toast.size = toast.get_combined_minimum_size()
	toast.position = toast_center - toast.size / 2.0 + Vector2(0, y_offset)


func show_toast(message: String) -> void:
	var s := sizes()
	toast_label.add_theme_font_size_override("font_size", s.body + 1)
	toast_label.text = message

	var ring := roundi(s.body * 0.4)
	toast_ring.custom_minimum_size = Vector2(ring * 2 + 4, ring * 2 + 4)
	toast_ring.queue_redraw()

	# Fade in and drop down; wait; then fade out and float up a little.
	if toast_tween:
		toast_tween.kill()
	_place_toast(-24)
	var y := toast_center.y - toast.size.y / 2.0
	toast.modulate.a = 0.0
	toast.visible = true

	toast_tween = create_tween()
	toast_tween.tween_property(toast, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	toast_tween.parallel().tween_property(toast, "position:y", y, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	toast_tween.tween_interval(2.2)
	toast_tween.tween_property(toast, "modulate:a", 0.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	toast_tween.parallel().tween_property(toast, "position:y", y - 12, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	toast_tween.tween_callback(toast.hide)


# ---- Small helpers -------------------------------------------------------------------

func _system_font(names: Array, weight: int) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray(names)
	f.font_weight = weight
	return f


# A wrapping label with the given font and colour.
func _label(font: Font, colour: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_color_override("font_color", colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# A flat, rounded box style. margins = (left, top, right, bottom).
func _box(colour: Color, radius: int, margins: Vector4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = colour
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = margins.x
	sb.content_margin_top = margins.y
	sb.content_margin_right = margins.z
	sb.content_margin_bottom = margins.w
	return sb
