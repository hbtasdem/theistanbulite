# freshen_up_screen.gd
# ---------------------------------------------------------------------------
# The "Freshen up" screen: the player picks a skin tone, hair, top and bag
# colours, and an accessory. The choice is saved in GameState["avatar"].
#
#     var screen := FreshenUpScreen.new()
#     some_canvas_layer.add_child(screen)
#     await screen.closed            # after the player taps "Done"
#
# Reusable later (hotel mirror, shop...). Everything is built in code so it's
# all in one readable place.
#
# The options come from the lists in person.gd. To add a colour or an
# accessory, add it at the END of its list there: it shows up here by itself.
# (Planned: "fits", whole outfits to choose from, will replace the colour
# rows. See the README.)
# ---------------------------------------------------------------------------
class_name FreshenUpScreen
extends Control

signal closed

const BACKDROP := Color(0.1, 0.08, 0.16, 0.94)
const TEXT_COLOR := Color(0.98, 0.95, 0.9)
const SWATCH_SIZE := 72.0   # round colour buttons, in game units
const LABEL_WIDTH := 92.0

var _avatar: Dictionary
var _preview: Person
var _rows := {}   # avatar key ("hair", "accessory"...) -> container of its buttons

# Each colour row: [title, avatar key, colour list].
var _colour_rows := [
	["Skin", "skin", Person.SKIN_TONES],
	["Hair", "hair", Person.HAIR_COLORS],
	["Top", "top", Person.TOP_COLORS],
	["Bag", "bag", Person.BAG_COLORS],
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # nothing behind can be tapped

	# Work on a copy, written back to GameState when "Done" is tapped.
	# Older saves may miss newer keys, so fill those in.
	_avatar = GameState.data["avatar"].duplicate()
	_avatar.merge({ "skin": Person.DEFAULT_SKIN, "hair": 0, "top": 0, "bag": 0, "accessory": 0 })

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

	column.add_child(_label("Freshen up", 48))
	var subtitle := _label("Your bag was in the overhead bin. A quick tidy-up before Istanbul?", 26)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.modulate.a = 0.8
	column.add_child(subtitle)

	# A big preview of the avatar. A Person is a Node2D, so it sits inside
	# a plain Control that reserves the space for it.
	var preview_box := Control.new()
	preview_box.custom_minimum_size = Vector2(0, 250)
	column.add_child(preview_box)
	_preview = Person.new()
	_preview.scale = Vector2(2.2, 2.2)
	preview_box.add_child(_preview)
	preview_box.resized.connect(func():
		_preview.position = Vector2(preview_box.size.x / 2.0, preview_box.size.y - 14))

	for row in _colour_rows:
		_add_colour_row(column, row[0], row[1], row[2])
	_add_accessory_row(column)

	# "Surprise me" picks a random look; "Done" saves and closes.
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 20)
	column.add_child(buttons)
	buttons.add_child(_button("Surprise me", _on_surprise))
	buttons.add_child(_button("Done", _on_done))

	_refresh()


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", TEXT_COLOR)
	return label


func _button(text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(260, 96)
	button.add_theme_font_size_override("font_size", 30)
	button.pressed.connect(on_press)
	return button


# A row title on the left, its buttons on the right.
func _row(column: VBoxContainer, title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var label := _label(title, 26)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	label.custom_minimum_size.x = LABEL_WIDTH
	row.add_child(label)
	return row


# One round button per colour.
func _add_colour_row(column: VBoxContainer, title: String, key: String, palette: Array[Color]) -> void:
	var row := _row(column, title)
	var swatches := HBoxContainer.new()
	swatches.add_theme_constant_override("separation", 8)
	row.add_child(swatches)
	for i in palette.size():
		var swatch := Button.new()
		swatch.custom_minimum_size = Vector2(SWATCH_SIZE, SWATCH_SIZE)
		swatch.pressed.connect(_on_pick.bind(key, i))
		swatches.add_child(swatch)
	_rows[key] = swatches


# Accessories are text buttons; they wrap onto two lines if needed.
func _add_accessory_row(column: VBoxContainer) -> void:
	var row := _row(column, "Extra")
	var options := HFlowContainer.new()
	options.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options.add_theme_constant_override("h_separation", 8)
	options.add_theme_constant_override("v_separation", 8)
	row.add_child(options)
	for i in Person.ACCESSORY_NAMES.size():
		var option := Button.new()
		option.text = Person.ACCESSORY_NAMES[i]
		option.custom_minimum_size = Vector2(0, 64)
		option.add_theme_font_size_override("font_size", 24)
		option.pressed.connect(_on_pick.bind("accessory", i))
		options.add_child(option)
	_rows["accessory"] = options


func _on_pick(key: String, index: int) -> void:
	AudioManager.play_sfx("ui_tap")
	_avatar[key] = index
	_refresh()


func _on_surprise() -> void:
	AudioManager.play_sfx("ui_tap")
	for row in _colour_rows:
		_avatar[row[1]] = randi() % row[2].size()
	_avatar["accessory"] = randi() % Person.ACCESSORIES.size()
	_refresh()


# Update the preview and show what's picked: colours get a thick light
# ring, the picked accessory a light outline.
func _refresh() -> void:
	_preview.look = Person.look_from_avatar(_avatar)
	for row in _colour_rows:
		var key: String = row[1]
		var palette: Array[Color] = row[2]
		var buttons: Array[Node] = _rows[key].get_children()
		for i in buttons.size():
			var style := StyleBoxFlat.new()
			style.bg_color = palette[i]
			style.set_corner_radius_all(int(SWATCH_SIZE / 2.0))
			style.set_border_width_all(7 if int(_avatar[key]) == i else 0)
			style.border_color = TEXT_COLOR
			_set_styles(buttons[i], style)

	var options: Array[Node] = _rows["accessory"].get_children()
	for i in options.size():
		var picked := int(_avatar["accessory"]) == i
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.98, 0.84, 0.56) if picked else Color(1, 1, 1, 0.1)
		style.set_corner_radius_all(24)
		style.content_margin_left = 18
		style.content_margin_right = 18
		_set_styles(options[i], style)
		var text_color := Color(0.17, 0.12, 0.23) if picked else TEXT_COLOR
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			options[i].add_theme_color_override(state, text_color)


func _set_styles(button: Button, style: StyleBox) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(state, style)


func _on_done() -> void:
	AudioManager.play_sfx("ui_tap")
	GameState.data["avatar"] = _avatar
	GameState.save_game()
	closed.emit()
	queue_free()
