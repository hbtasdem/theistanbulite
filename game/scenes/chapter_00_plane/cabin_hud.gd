# cabin_hud.gd
# ---------------------------------------------------------------------------
# The on-screen layer for Chapter 0, kept inside the phone's safe area:
#   top:     the seatbelt sign (a little light) and the current goal
#   bottom:  short messages ("toasts") and the big "Tap to stand up" button
#
# The chapter script tells it what to show:
#   hud.set_seatbelt(true)          hud.set_goal("Find your bag")
#   hud.show_toast("...")           hud.show_stand_button(true)
# ---------------------------------------------------------------------------
class_name CabinHud
extends CanvasLayer

signal stand_pressed

const PANEL := Color(0.14, 0.11, 0.21, 0.88)
const TEXT := Color(0.98, 0.95, 0.9)
const LIGHT_ON := Color("ffb347")
const LIGHT_OFF := Color("5c566b")

var _seatbelt_on := false
var _sign_panel: PanelContainer
var _light: Control
var _seatbelt_label: Label
var _goal_panel: PanelContainer
var _goal: Label
var _toast: Label
var _toast_tween: Tween
var _stand: Button
var _stand_tween: Tween


func _ready() -> void:
	layer = 5

	var safe := SafeAreaContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(safe)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 16)
	safe.add_child(column)

	# --- Seatbelt sign: a round light + a label, on a dark pill ---
	var sign_panel := _panel()
	sign_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(sign_panel)
	_sign_panel = sign_panel
	var sign_row := HBoxContainer.new()
	sign_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign_row.add_theme_constant_override("separation", 16)
	sign_panel.add_child(sign_row)
	_light = Control.new()
	_light.custom_minimum_size = Vector2(36, 36)
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_light.draw.connect(_draw_light)
	sign_row.add_child(_light)
	_seatbelt_label = _label("Seatbelt sign on", 26)
	sign_row.add_child(_seatbelt_label)

	# --- The current goal ---
	_goal_panel = _panel()
	_goal_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(_goal_panel)
	_goal = _label("", 28)
	_goal_panel.add_child(_goal)
	_goal_panel.visible = false

	# Push the rest to the bottom of the screen.
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)

	# --- Toast: a short message that fades away ---
	_toast = _label("", 28)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_color_override("font_outline_color", Color(0.12, 0.09, 0.18))
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.modulate.a = 0.0
	column.add_child(_toast)

	# --- The big stand-up button ---
	_stand = Button.new()
	_stand.text = "Tap to stand up"
	_stand.custom_minimum_size = Vector2(0, 120)
	_stand.add_theme_font_size_override("font_size", 36)
	_stand.pressed.connect(func(): stand_pressed.emit())
	_stand.visible = false
	column.add_child(_stand)


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(40)
	style.content_margin_left = 24
	style.content_margin_right = 28
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _draw_light() -> void:
	var center := _light.size / 2.0
	if _seatbelt_on:
		_light.draw_circle(center, 18, Color(LIGHT_ON, 0.3))   # glow
	_light.draw_circle(center, 12, LIGHT_ON if _seatbelt_on else LIGHT_OFF)


func set_seatbelt(on: bool) -> void:
	_seatbelt_on = on
	_seatbelt_label.text = "Seatbelt sign on" if on else "Seatbelt sign off"
	_light.queue_redraw()
	if not on:
		# A quick flash so the change is noticed.
		var tween := create_tween()
		tween.tween_property(_light, "scale", Vector2(1.5, 1.5), 0.12)
		tween.tween_property(_light, "scale", Vector2.ONE, 0.25)
		_light.pivot_offset = _light.size / 2.0


func show_seatbelt_sign(on: bool) -> void:
	_sign_panel.visible = on


# Show the current goal at the top. An empty text hides the panel.
func set_goal(text: String) -> void:
	_goal.text = text
	_goal_panel.visible = text != ""


func show_toast(text: String, seconds := 2.5) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.2)
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


func show_stand_button(on: bool) -> void:
	_stand.visible = on
	if _stand_tween:
		_stand_tween.kill()
	if on:
		# A gentle "breathing" pulse to invite a tap.
		_stand_tween = create_tween().set_loops()
		_stand_tween.tween_property(_stand, "modulate:a", 0.75, 0.8).set_trans(Tween.TRANS_SINE)
		_stand_tween.tween_property(_stand, "modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE)
	else:
		_stand.modulate.a = 1.0
