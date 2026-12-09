# layover_clock.gd
# ---------------------------------------------------------------------------
# The small layover clock in the corner of the screen:
#
#     TK 1907 · 16:40          (your flight and when it leaves)
#     8h 52m left              (big)
#
# It stays hidden until the boarding pass is scanned (Layover.started),
# then updates itself every frame from the Layover autoload. When time
# gets short it turns warm amber and says which gate to head to.
#
#     var clock := LayoverClock.new()
#     some_container.add_child(clock)     # that's all
# ---------------------------------------------------------------------------
class_name LayoverClock
extends PanelContainer

const CALM := Color(0.14, 0.11, 0.21, 0.88)
const SHORT := Color(0.85, 0.5, 0.16, 0.95)   # warm amber, never alarming red
const TEXT := Color(0.98, 0.95, 0.9)

var _flight: Label
var _left: Label
var _style: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_style = StyleBoxFlat.new()
	_style.bg_color = CALM
	_style.set_corner_radius_all(28)
	_style.content_margin_left = 22
	_style.content_margin_right = 22
	_style.content_margin_top = 10
	_style.content_margin_bottom = 12
	add_theme_stylebox_override("panel", _style)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	_flight = _label(22)
	_flight.modulate.a = 0.85
	column.add_child(_flight)
	_left = _label(34)
	column.add_child(_left)

	visible = Layover.is_active()
	Layover.started.connect(_on_started)


func _label(font_size: int) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# Pop in when the boarding pass has just been scanned.
func _on_started() -> void:
	visible = true
	pivot_offset = size / 2.0
	scale = Vector2(0.6, 0.6)
	create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT) \
		.tween_property(self, "scale", Vector2.ONE, 0.4)


func _process(_delta: float) -> void:
	if not visible:
		return
	var trip := Layover.trip()
	var short := Layover.is_time_short()
	_flight.text = "%s · %s" % [trip.get("flight", ""), Layover.format_time(trip.get("departs_at", 0))]
	if short:
		_left.text = "Head to gate %s" % trip.get("gate", "")
	else:
		_left.text = "%s left" % Layover.format_duration(Layover.minutes_left())
	_style.bg_color = SHORT if short else CALM
