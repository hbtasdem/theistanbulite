# gate.gd  (scene: gate.tscn)
# ---------------------------------------------------------------------------
# Your gate, back at Istanbul Airport after the city: the end of the
# layover, and of Deniz's story (docs/story-thread.md).
#
# The reminder that keeps you from missing your flight becomes the ending:
# Deniz's last item is "send me a postcard before you fly", and you write
# it here, calmly, at the gate.
#
#   1. Write Deniz's postcard (PostcardWriter) and post it in the yellow
#      postbox.
#   2. A moment later Deniz texts to say thank you (Deniz.post_postcard).
#   3. You're ready to board.
#
# Placeholder art: the window, the plane, the seats and the postbox are
# simple shapes drawn in code (GateView below). Real art replaces them.
# Progress: GameState["chapter_01_step"] is "gate" here; the postcard and
# Deniz's messages are saved by Deniz.
# ---------------------------------------------------------------------------
extends Control

const CHAPTER_0 := "res://scenes/chapter_00_plane/plane_cabin.tscn"
const CARD := Color("fff8e8")
const INK := Color("2b2238")
const MUTED := Color("8a8294")

var hud: ChapterHud
var phone: Phone
var view: GateView
var _card: PanelContainer
var _card_column: VBoxContainer
var _safe: SafeAreaContainer
var _writing := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = GateView.new()
	view.name = "gate_placeholder"
	view.add_to_group(PlaceholderArt.GROUP)
	view.gate = Layover.trip().get("gate", "")
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(view)

	hud = ChapterHud.new()
	add_child(hud)

	_card = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = CARD
	style.set_corner_radius_all(32)
	style.content_margin_left = 30
	style.content_margin_right = 30
	style.content_margin_top = 26
	style.content_margin_bottom = 26
	_card.add_theme_stylebox_override("panel", style)
	add_child(_card)
	_card_column = VBoxContainer.new()
	_card_column.add_theme_constant_override("separation", 12)
	_card.add_child(_card_column)
	_safe = SafeAreaContainer.new()
	add_child(_safe)

	var phone_layer := CanvasLayer.new()
	phone_layer.layer = 20
	add_child(phone_layer)
	phone = preload("res://ui/phone/phone.tscn").instantiate()
	phone_layer.add_child(phone)
	phone.set_app(TicketScannerApp.new())   # your boarding pass
	phone.peek()

	Layover.running = true   # the clock waits at boarding time by itself
	Deniz.changed.connect(_refresh)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_refresh()


func _exit_tree() -> void:
	Layover.running = false


# The card sits at the bottom, inside the safe area.
func _layout() -> void:
	var insets := _safe.get_safe_insets()
	var screen := get_viewport_rect().size
	var bottom: float = insets.get("bottom", 0.0) + 16.0
	# A fixed width first, so the wrapped text knows how tall it is.
	_card.custom_minimum_size.x = screen.x - 32.0
	_card.size = Vector2(screen.x - 32.0, 0)
	_card.reset_size()
	_card.position = Vector2(16, screen.y - bottom - _card.size.y)
	view.postbox_at = Vector2(screen.x * 0.5, _card.position.y - 20.0)


func _refresh() -> void:
	if _writing:
		return
	for child in _card_column.get_children():
		child.queue_free()
	var trip := Layover.trip()
	var gate: String = trip.get("gate", "")
	var boarding := Layover.format_time(float(trip.get("departs_at", 0)) - Layover.BOARDING_MINUTES)
	_card_column.add_child(_label("Gate %s · boarding %s" % [gate, boarding], 34, INK))

	if Deniz.has_list() and not Deniz.postcard_sent():
		hud.set_goal("Surprise Deniz with a postcard")
		_card_column.add_child(_label("Made it, with time to spare. There's a postbox right here, "
			+ "and Deniz has no idea what's coming: why not send her a postcard?", 24, INK))
		var write := Button.new()
		write.text = "Write Deniz a postcard"
		write.custom_minimum_size = Vector2(0, 100)
		write.pressed.connect(_on_write)
		_card_column.add_child(write)
	elif Deniz.postcard_sent() and not Deniz.thanked():
		hud.set_goal("Postcard posted")
		_card_column.add_child(_label("Posted! It's on its way to New York. You sent Deniz a photo of it.", 24, INK))
	else:
		hud.set_goal("Ready to board")
		var to_city: String = trip.get("to_city", "")
		var text := "You're all set. Sit back, have a last çay, and enjoy your flight"
		text += (" to %s." % to_city) if to_city != "" else "."
		_card_column.add_child(_label(text, 24, INK))
		if Deniz.has_list():
			var numbers := Deniz.progress()
			_card_column.add_child(_label("Deniz's list: %d of %d done" % [numbers.x, numbers.y], 21, MUTED))

	if OS.is_debug_build():
		var replay := Button.new()
		replay.text = "Replay from the plane"
		replay.custom_minimum_size = Vector2(0, 72)
		replay.add_theme_font_size_override("font_size", 24)
		replay.pressed.connect(func():
			GameState.restart_story()
			SceneRouter.change_scene(CHAPTER_0))
		_card_column.add_child(replay)
	_relayout()


# Place the card again once the old content is gone and the new one is in.
func _relayout() -> void:
	await get_tree().process_frame
	if is_inside_tree():
		_layout()


func _on_write() -> void:
	if _writing or SceneRouter.is_changing():
		return
	AudioManager.play_sfx("ui_tap")
	_writing = true
	if phone.is_open():
		phone.tuck()
	var posted: bool = await PostcardWriter.open(self)
	_writing = false
	_refresh()
	if posted:
		view.bounce_postbox()


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


# ---------------------------------------------------------------------------
# The gate, as placeholder art: a big window with the sky (by the time of
# day) and your plane waiting outside, a yellow gate sign, a row of seats,
# and the yellow postbox ("POSTA" is Turkish for post).
# ---------------------------------------------------------------------------
class GateView extends Control:
	const SKIES := {
		"morning": Color("cfe8f7"), "afternoon": Color("bfe0f5"), "golden_hour": Color("f6c99a"),
		"evening": Color("b9a8d8"), "night": Color("44507a"),
	}
	const WALL := Color("ece7df")
	const FLOOR := Color("d9d1c4")
	const SEAT := Color("5e6e8c")
	const YELLOW := Color("ffc20e")

	var gate := ""
	var postbox_at := Vector2(600, 800):
		set(value):
			postbox_at = value
			queue_redraw()
	var _postbox_scale := 1.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _process(_delta: float) -> void:
		queue_redraw()   # the sky follows the clock

	func bounce_postbox() -> void:
		var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_method(func(s: float): _postbox_scale = s, 1.0, 1.18, 0.12)
		tween.tween_method(func(s: float): _postbox_scale = s, 1.18, 1.0, 0.3)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_rect(Rect2(Vector2.ZERO, size), WALL)
		# The big window.
		var window := Rect2(24, h * 0.12, w - 48, h * 0.36)
		var sky: Color = SKIES.get(District.time_of_day(), SKIES["afternoon"])
		draw_rect(window, sky)
		draw_rect(Rect2(window.position.x, window.end.y - window.size.y * 0.18, window.size.x, window.size.y * 0.18),
			Color("9a9a9a"))   # the apron
		_draw_plane(window)
		for i in 5:   # window frames
			var x := window.position.x + window.size.x * i / 4.0
			draw_line(Vector2(x, window.position.y), Vector2(x, window.end.y), Color("f7f4ee"), 8.0)
		draw_rect(window, Color("f7f4ee"), false, 10.0)
		# The floor.
		draw_rect(Rect2(0, window.end.y + 24, w, h - window.end.y - 24), FLOOR)
		# A row of seats under the window.
		var seat_y := window.end.y + 70
		for i in 6:
			var x := 50.0 + i * 74.0
			draw_rect(Rect2(x, seat_y, 62, 26), SEAT)
			draw_rect(Rect2(x, seat_y - 40, 62, 40), SEAT.lightened(0.12))
			draw_rect(Rect2(x + 26, seat_y + 26, 10, 26), SEAT.darkened(0.3))
		# The yellow gate sign.
		var sign_rect := Rect2(w * 0.5 - 130, window.position.y - 72, 260, 64)
		draw_rect(sign_rect, Color("1d1d1d"))
		var font := get_theme_default_font()
		draw_string(font, Vector2(sign_rect.position.x, sign_rect.position.y + 46), "Gate  " + gate,
			HORIZONTAL_ALIGNMENT_CENTER, sign_rect.size.x, 38, YELLOW)
		_draw_postbox(font)

	func _draw_plane(window: Rect2) -> void:
		var base := window.end.y - window.size.y * 0.2
		var left := window.position.x + window.size.x * 0.08
		var right := window.end.x - window.size.x * 0.05
		var body_h := window.size.y * 0.2
		var white := Color("fbfbfb")
		# Fuselage with a rounded nose on the left.
		draw_rect(Rect2(left + body_h * 0.5, base - body_h, right - left - body_h * 1.4, body_h), white)
		draw_circle(Vector2(left + body_h * 0.5, base - body_h * 0.5), body_h * 0.5, white)
		# Tail fin (red) on the right.
		draw_colored_polygon(PackedVector2Array([Vector2(right - body_h * 1.6, base - body_h),
			Vector2(right - body_h * 0.2, base - body_h * 2.6), Vector2(right, base - body_h * 2.6),
			Vector2(right - body_h * 0.6, base - body_h * 0.6)]), Color("c8343c"))
		# A row of little windows and the cockpit.
		for i in 14:
			draw_circle(Vector2(left + body_h * 1.3 + i * body_h * 0.42, base - body_h * 0.6), body_h * 0.08, Color("5a6f8f"))
		draw_rect(Rect2(left + body_h * 0.1, base - body_h * 0.75, body_h * 0.35, body_h * 0.18), Color("5a6f8f"))
		# Wing and engine.
		draw_colored_polygon(PackedVector2Array([Vector2(left + body_h * 3.0, base - body_h * 0.3),
			Vector2(left + body_h * 5.5, base - body_h * 0.3), Vector2(left + body_h * 7.0, base + body_h * 0.25),
			Vector2(left + body_h * 5.4, base + body_h * 0.25)]), Color("dcdcdc"))
		draw_rect(Rect2(left + body_h * 4.0, base, body_h * 1.2, body_h * 0.45), Color("c9c9c9"))

	func _draw_postbox(font: Font) -> void:
		var s := _postbox_scale
		var size_box := Vector2(84, 130) * s
		var bottom := postbox_at
		var box := Rect2(bottom.x - size_box.x / 2.0, bottom.y - size_box.y, size_box.x, size_box.y)
		draw_rect(Rect2(bottom.x - 8 * s, bottom.y - 10, 16 * s, 10), Color("6b6375"))   # foot
		draw_rect(box, YELLOW)
		draw_rect(Rect2(box.position.x, box.position.y, box.size.x, 14 * s), YELLOW.darkened(0.15))   # lid
		draw_rect(Rect2(box.position.x + 14 * s, box.position.y + 30 * s, box.size.x - 28 * s, 8 * s), Color("2b2238"))   # slot
		draw_string(font, Vector2(box.position.x, box.position.y + 82 * s), "POSTA",
			HORIZONTAL_ALIGNMENT_CENTER, box.size.x, int(20 * s), Color("2b2238"))
