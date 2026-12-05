# ticket_scanner_app.gd
# ---------------------------------------------------------------------------
# A phone app: scan your boarding pass. Put it on the phone with
#     phone.set_app(TicketScannerApp.new())
#
# What happens when the player taps "Scan boarding pass":
#   1. the ticket slides up under the camera view
#   2. a scan line sweeps over it, twice
#   3. a green check mark pops in
#   4. the trip is filled in (Layover.start_from_ticket) and the flight
#      details appear under the camera view
# Then it emits `scanned`. If the pass was already scanned (e.g. after
# reopening the app), it shows the finished state straight away.
#
# The boarding pass comes from a JSON file in data/tickets/.
# Everything is laid out in the phone's design units (see phone.gd).
# ---------------------------------------------------------------------------
class_name TicketScannerApp
extends Control

signal scanned

const TICKET_FILE := "res://data/tickets/chapter_01.json"
const INK := Color("2b2238")
const SOFT_INK := Color("6d6478")
const YELLOW := Color("f2b705")
const GREEN := Color("3fae6a")
const VIEW_SIZE := Vector2(424, 380)
const TICKET_SIZE := Vector2(340, 196)

var ticket: Dictionary = {}

var _view: Control         # the camera viewfinder
var _ticket: Panel         # the boarding pass inside it
var _info: Label           # flight details, after the scan
var _button: Button
var _overlay: Control      # draws the scan line and check mark on top
var _scan_line := -1.0     # y of the scan line in the viewfinder (-1 = none)
var _check := 0.0          # 0 = no check mark, 1 = full size


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	ticket = _load_ticket()

	add_child(_label("Boarding pass", 40, INK, Vector2(40, 16)))
	var hint := _label("Hold your pass under the camera to start your layover clock.", 24, SOFT_INK, Vector2(40, 72))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 424   # wrap the text at this width
	add_child(hint)

	# The viewfinder: a dark camera view with white corner marks.
	_view = Control.new()
	_view.position = Vector2(40, 160)
	_view.size = VIEW_SIZE
	_view.clip_contents = true   # the ticket is hidden until it slides in
	_view.mouse_filter = Control.MOUSE_FILTER_PASS
	_view.draw.connect(_draw_view)
	add_child(_view)
	_ticket = _make_ticket()
	_view.add_child(_ticket)

	_info = _label("", 26, INK, Vector2(40, 566))
	add_child(_info)

	_button = Button.new()
	_button.text = "Scan boarding pass"
	_button.position = Vector2(40, 770)
	_button.size = Vector2(424, 100)
	_button.pressed.connect(_on_scan_pressed)
	add_child(_button)

	_overlay = Control.new()
	_overlay.size = Vector2(540, 900)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)

	if Layover.is_active():
		_show_finished()
	else:
		_ticket.position = Vector2((VIEW_SIZE.x - TICKET_SIZE.x) / 2.0, VIEW_SIZE.y + 20)


func _load_ticket() -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(TICKET_FILE))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("TicketScannerApp: could not read " + TICKET_FILE)
		return {}
	return parsed


func _label(text: String, font_size: int, color: Color, at: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# The boarding pass: a white card with a yellow band, the flight, the route
# and a barcode.
func _make_ticket() -> Panel:
	var card := Panel.new()
	card.size = TICKET_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.set_corner_radius_all(18)
	style.border_color = YELLOW
	style.border_width_top = 12
	card.add_theme_stylebox_override("panel", style)

	card.add_child(_label("BOARDING PASS", 16, SOFT_INK, Vector2(22, 20)))
	card.add_child(_label(ticket.get("flight", ""), 34, INK, Vector2(22, 40)))
	card.add_child(_label("%s  to  %s" % [ticket.get("from", ""), ticket.get("to", "")], 24, INK, Vector2(22, 86)))
	card.add_child(_label("Seat " + ticket.get("seat", ""), 20, SOFT_INK, Vector2(240, 20)))

	var barcode := Control.new()
	barcode.position = Vector2(22, 128)
	barcode.size = Vector2(296, 48)
	barcode.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barcode.draw.connect(func():
		# Bars of varying width: looks like a barcode, means nothing.
		var x := 0.0
		var i := 0
		while x < barcode.size.x:
			var w := 2.0 + float((i * 7) % 4)
			if i % 2 == 0:
				barcode.draw_rect(Rect2(x, 0, w, barcode.size.y), INK)
			x += w + 1.0
			i += 1)
	card.add_child(barcode)
	return card


func _draw_view() -> void:
	var r := Rect2(Vector2.ZERO, VIEW_SIZE)
	_view.draw_rect(r, Color("2f2a3a"))
	# White corner marks, like a camera app.
	var m := 22.0
	var l := 46.0
	for corner in [Vector2(m, m), Vector2(VIEW_SIZE.x - m, m), Vector2(m, VIEW_SIZE.y - m), Vector2(VIEW_SIZE.x - m, VIEW_SIZE.y - m)]:
		var dx := l if corner.x < VIEW_SIZE.x / 2.0 else -l
		var dy := l if corner.y < VIEW_SIZE.y / 2.0 else -l
		_view.draw_line(corner, corner + Vector2(dx, 0), Color.WHITE, 6.0)
		_view.draw_line(corner, corner + Vector2(0, dy), Color.WHITE, 6.0)


# --- Scanning -------------------------------------------------------------

func _on_scan_pressed() -> void:
	_button.disabled = true
	AudioManager.play_sfx("ui_tap")

	# 1. The ticket slides up into the camera view.
	var slide := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slide.tween_property(_ticket, "position:y", (VIEW_SIZE.y - TICKET_SIZE.y) / 2.0, 0.7)
	await slide.finished

	# 2. The scan line sweeps down and up again.
	var sweep := create_tween().set_trans(Tween.TRANS_SINE)
	sweep.tween_method(_set_scan_line, 20.0, VIEW_SIZE.y - 20.0, 0.6)
	sweep.tween_method(_set_scan_line, VIEW_SIZE.y - 20.0, 20.0, 0.6)
	await sweep.finished
	_set_scan_line(-1.0)

	# 3. Check mark!
	AudioManager.play_sfx("scan_ok")
	var pop := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_method(_set_check, 0.0, 1.0, 0.35)
	await pop.finished

	# 4. Start the layover clock and show the details.
	Layover.start_from_ticket(ticket)
	_show_finished()
	scanned.emit()


func _set_scan_line(y: float) -> void:
	_scan_line = y
	_overlay.queue_redraw()


func _set_check(amount: float) -> void:
	_check = amount
	_overlay.queue_redraw()


# The scanned state: ticket in view, check mark, flight details.
func _show_finished() -> void:
	_ticket.position = (VIEW_SIZE - TICKET_SIZE) / 2.0
	_set_check(1.0)
	_button.visible = false
	var trip := Layover.trip()
	_info.text = "To %s, gate %s\nDeparts %s\nLayover %s" % [
		trip.get("to_city", ""), trip.get("gate", ""),
		Layover.format_time(trip.get("departs_at", 0)),
		Layover.format_duration(trip.get("layover_minutes", 0))]


# Draws the scan line and the check mark ON TOP of the ticket (a child
# would be drawn over its parent, so this is the last child of the app).
func _draw_overlay() -> void:
	var origin := _view.position
	if _scan_line >= 0.0:
		var y := origin.y + _scan_line
		_overlay.draw_rect(Rect2(origin.x + 10, y - 12, VIEW_SIZE.x - 20, 24), Color(GREEN, 0.25))
		_overlay.draw_line(Vector2(origin.x + 10, y), Vector2(origin.x + VIEW_SIZE.x - 10, y), GREEN, 4.0)
	if _check > 0.0:
		var c := origin + Vector2(VIEW_SIZE.x - 66, 66)
		_overlay.draw_circle(c, 40.0 * _check, GREEN)
		_overlay.draw_polyline(PackedVector2Array([
			c + Vector2(-18, 0) * _check, c + Vector2(-5, 14) * _check, c + Vector2(20, -14) * _check]),
			Color.WHITE, 8.0 * _check, true)
