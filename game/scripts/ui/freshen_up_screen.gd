# freshen_up_screen.gd
# ---------------------------------------------------------------------------
# A placeholder "Freshen up" screen: the player picks colours for their
# hair, top and bag. The choice is saved in GameState["avatar"].
#
#     var screen := FreshenUpScreen.new()
#     some_canvas_layer.add_child(screen)
#     await screen.closed            # after the player taps "Done"
#
# Reusable later (hotel mirror, shop...). Everything is built in code so it's
# all in one readable place.
# ---------------------------------------------------------------------------
class_name FreshenUpScreen
extends Control

signal closed

const BACKDROP := Color(0.1, 0.08, 0.16, 0.94)
const TEXT_COLOR := Color(0.98, 0.95, 0.9)
const SWATCH_SIZE := 96.0   # tap target size, in game units

var _avatar: Dictionary
var _preview: Person
var _rows := {}   # "hair"/"top"/"bag" -> HBoxContainer of swatch buttons


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # nothing behind can be tapped

	# Work on a copy, written back to GameState when "Done" is tapped.
	_avatar = GameState.data["avatar"].duplicate()

	var backdrop := ColorRect.new()
	backdrop.color = BACKDROP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var safe := SafeAreaContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(safe)

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 16)
	safe.add_child(column)

	column.add_child(_label("Freshen up", 52))
	var subtitle := _label("Your bag was in the overhead bin. A quick tidy-up before Istanbul?", 28)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.modulate.a = 0.8
	column.add_child(subtitle)

	# A big preview of the avatar. A Person is a Node2D, so it sits inside
	# a plain Control that reserves the space for it.
	var preview_box := Control.new()
	preview_box.custom_minimum_size = Vector2(0, 290)
	column.add_child(preview_box)
	_preview = Person.new()
	_preview.scale = Vector2(2.5, 2.5)
	preview_box.add_child(_preview)
	preview_box.resized.connect(func():
		_preview.position = Vector2(preview_box.size.x / 2.0, preview_box.size.y - 16))

	_add_row(column, "Hair", "hair", Person.HAIR_COLORS)
	_add_row(column, "Top", "top", Person.TOP_COLORS)
	_add_row(column, "Bag", "bag", Person.BAG_COLORS)

	var done := Button.new()
	done.text = "Done"
	done.custom_minimum_size = Vector2(320, 100)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	done.add_theme_font_size_override("font_size", 34)
	done.pressed.connect(_on_done)
	column.add_child(done)

	_refresh()


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	return label


# One row: a title, then a round button for each colour.
func _add_row(column: VBoxContainer, title: String, key: String, palette: Array[Color]) -> void:
	column.add_child(_label(title, 28))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	column.add_child(row)
	for i in palette.size():
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(SWATCH_SIZE, SWATCH_SIZE)
		swatch.pressed.connect(_on_swatch.bind(key, i))
		row.add_child(swatch)
	_rows[key] = row


func _on_swatch(key: String, index: int) -> void:
	AudioManager.play_sfx("ui_tap")
	_avatar[key] = index
	_refresh()


# Update the preview and show which colour is picked (a thick light ring).
func _refresh() -> void:
	_preview.look = Person.look_from_avatar(_avatar)
	var palettes := { "hair": Person.HAIR_COLORS, "top": Person.TOP_COLORS, "bag": Person.BAG_COLORS }
	for key in _rows:
		var palette: Array[Color] = palettes[key]
		var buttons: Array[Node] = _rows[key].get_children()
		for i in buttons.size():
			var picked := int(_avatar.get(key, 0)) == i
			var style := StyleBoxFlat.new()
			style.bg_color = palette[i]
			style.set_corner_radius_all(int(SWATCH_SIZE / 2.0))
			style.set_border_width_all(8 if picked else 0)
			style.border_color = TEXT_COLOR
			for state in ["normal", "hover", "pressed", "focus"]:
				buttons[i].add_theme_stylebox_override(state, style)


func _on_done() -> void:
	AudioManager.play_sfx("ui_tap")
	GameState.data["avatar"] = _avatar
	GameState.save_game()
	closed.emit()
	queue_free()
