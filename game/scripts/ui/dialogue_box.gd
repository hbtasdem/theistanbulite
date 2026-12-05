# dialogue_box.gd
# ---------------------------------------------------------------------------
# The panel at the bottom of the screen that shows who is speaking, their
# words (typed out letter by letter) and, sometimes, answers to pick.
#
# It only DISPLAYS things. The Dialogue autoload decides what to show next.
#
#   show_line(speaker, text)  -> emits `advanced` when the player taps
#   show_choices(texts)       -> emits `choice_picked(index)`
#
# The box covers the whole screen with an invisible layer, so taps during a
# conversation go to the dialogue and never walk the player around.
# ---------------------------------------------------------------------------
class_name DialogueBox
extends Control

signal advanced
signal choice_picked(index: int)

const SECONDS_PER_LETTER := 0.022
const PANEL_COLOR := Color(0.14, 0.11, 0.21, 0.96)
const NAME_COLOR := Color(1.0, 0.8, 0.45)
const TEXT_COLOR := Color(0.98, 0.95, 0.9)

var _speaker: Label
var _text: Label
var _tap_hint: Label
var _choices: VBoxContainer
var _typing: Tween
var _waiting_for_tap := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # catch every tap while open

	var safe := SafeAreaContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(safe)

	# Push the panel to the bottom of the screen.
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_END
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(column)

	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.set_corner_radius_all(28)
	style.set_content_margin_all(32)
	panel.add_theme_stylebox_override("panel", style)
	column.add_child(panel)

	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 14)
	inside.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(inside)

	_speaker = _make_label(28, NAME_COLOR)
	inside.add_child(_speaker)

	_text = _make_label(32, TEXT_COLOR)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.y = 120   # room for about 3 lines
	inside.add_child(_text)

	_tap_hint = _make_label(24, Color(TEXT_COLOR, 0.6))
	_tap_hint.text = "Tap to continue  ▸"
	_tap_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	inside.add_child(_tap_hint)

	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 16)
	inside.add_child(_choices)


func _make_label(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


# Show one line and type it out. Tapping finishes the typing first, then
# the next tap emits `advanced`.
func show_line(speaker: String, text: String) -> void:
	_clear_choices()
	_speaker.text = speaker
	_speaker.visible = speaker != ""
	_text.text = text
	_text.visible_ratio = 0.0
	_tap_hint.modulate.a = 0.0
	_tap_hint.visible = true
	_waiting_for_tap = true

	if _typing:
		_typing.kill()
	_typing = create_tween()
	_typing.tween_property(_text, "visible_ratio", 1.0, text.length() * SECONDS_PER_LETTER)
	_typing.tween_property(_tap_hint, "modulate:a", 1.0, 0.2)


# Show answer buttons under the current line. Emits `choice_picked`.
func show_choices(texts: Array) -> void:
	_waiting_for_tap = false
	_tap_hint.visible = false   # answers replace "Tap to continue"
	_clear_choices()
	for i in texts.size():
		var button := Button.new()
		button.text = str(texts[i])
		button.custom_minimum_size.y = 96   # big, comfortable tap target
		button.add_theme_font_size_override("font_size", 30)
		button.pressed.connect(_on_choice_pressed.bind(i))
		_choices.add_child(button)


func _on_choice_pressed(index: int) -> void:
	AudioManager.play_sfx("ui_tap")
	_clear_choices()
	choice_picked.emit(index)


func _clear_choices() -> void:
	for child in _choices.get_children():
		child.queue_free()


func _finish_typing() -> void:
	if _typing and _typing.is_running():
		_typing.kill()
	_text.visible_ratio = 1.0
	if _waiting_for_tap:
		_tap_hint.modulate.a = 1.0


# Taps anywhere on the screen (outside the answer buttons) land here.
func _gui_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap == null or not tap.pressed or tap.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if _text.visible_ratio < 1.0:
		_finish_typing()   # first tap: show the whole line at once
	elif _waiting_for_tap:
		_waiting_for_tap = false
		AudioManager.play_sfx("ui_tap")
		advanced.emit()
