# chapter_hud.gd
# ---------------------------------------------------------------------------
# The on-screen layer shared by the chapters from Chapter 1 on, kept
# inside the phone's safe area:
#   top left:   the current goal ("Follow the yellow signs")
#   top right:  the layover clock (appears after the boarding pass scan)
#   under them: small buttons a scene adds with add_top_button()
#               (the city's "Postcards" album button)
#   bottom:     short messages ("toasts") that fade away
#
#     var hud := ChapterHud.new()
#     add_child(hud)
#     hud.set_goal("Scan your boarding pass")
#     hud.show_toast("Ding!")
# ---------------------------------------------------------------------------
class_name ChapterHud
extends CanvasLayer

const PANEL := Color(0.14, 0.11, 0.21, 0.88)
const TEXT := Color(0.98, 0.95, 0.9)

var clock: LayoverClock
var _goal_panel: PanelContainer
var _goal: Label
var _toast: Label
var _toast_tween: Tween
var _top_buttons: HBoxContainer
## The column inside the safe area: scenes may add their own buttons to it
## (they appear at the bottom, under the toast).
var column: VBoxContainer


func _ready() -> void:
	layer = 5

	var safe := SafeAreaContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(safe)

	column = VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 16)
	safe.add_child(column)

	# --- Top row: goal on the left, clock on the right ---
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 12)
	column.add_child(top)

	_goal_panel = PanelContainer.new()
	_goal_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_goal_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(28)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	_goal_panel.add_theme_stylebox_override("panel", style)
	top.add_child(_goal_panel)
	_goal = Label.new()
	_goal.add_theme_font_size_override("font_size", 26)
	_goal.add_theme_color_override("font_color", TEXT)
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_goal_panel.add_child(_goal)
	_goal_panel.visible = false

	# A row for small buttons under the goal (empty until a scene adds one).
	_top_buttons = HBoxContainer.new()
	_top_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_buttons.add_theme_constant_override("separation", 12)
	_top_buttons.visible = false

	clock = LayoverClock.new()
	clock.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	# Always in the top-right corner, even when there's no goal.
	clock.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	top.add_child(clock)
	column.add_child(_top_buttons)

	# Push the toast to the bottom of the screen.
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)

	_toast = Label.new()
	_toast.add_theme_font_size_override("font_size", 28)
	_toast.add_theme_color_override("font_color", TEXT)
	_toast.add_theme_color_override("font_outline_color", Color(0.12, 0.09, 0.18))
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	column.add_child(_toast)


# Show the goal at the top ("" hides it).
func set_goal(text: String) -> void:
	_goal.text = text
	_goal_panel.visible = text != ""


# Add a small button in the row under the goal.
func add_top_button(button: Control) -> void:
	_top_buttons.add_child(button)
	_top_buttons.visible = true


# A short message at the bottom that fades away after `seconds`.
func show_toast(text: String, seconds := 3.0) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.25)
	_toast_tween.tween_interval(seconds)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)
