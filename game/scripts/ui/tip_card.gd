# tip_card.gd
# ---------------------------------------------------------------------------
# A friendly tip card: a real travel tip on a soft card, with a "Got it"
# button. Tips live in JSON files, so adding one needs no code. Two formats:
#
#   data/tips/*.json (the airport):
#     { "tips": [ { "id": "touristanbul", "title": "Long layover?",
#                   "text": "...", "source": "Turkish Airlines" } ] }
#
#   data/city/tips.json (the city guide's format, keyed by id):
#     { "galata_tower_view": { "title": "Galata Tower", "fact": "...",
#                              "tip": "...", "verified": false } }
#
# Show one (it remembers which tips were seen, in GameState["seen_tips"]):
#
#     await TipCard.show_tip(some_canvas_layer, "res://data/tips/airport.json", "touristanbul")
#
# show_tip() returns right away if the tip can't be found, or if it was
# already seen (unless once = false: tip signs in the city can be re-read).
#
# The same card shows other short messages too (a postcard, "coming soon"):
#
#     await TipCard.show_card(layer, { "kind": "POSTCARD", "title": "...", "text": "..." })
#
# Tips marked "verified": false get a small "not verified yet" note, in
# debug builds only, as a reminder to check them before release.
# ---------------------------------------------------------------------------
class_name TipCard
extends Control

signal closed

const CARD := Color("fff8e8")
const INK := Color("2b2238")
const ACCENT := Color("f2b705")   # the same warm yellow as the IST signs

var tip: Dictionary = {}


# Show a tip (by default only the first time). Use with `await`.
static func show_tip(parent: Node, file: String, id: String, once := true) -> void:
	var seen: Array = GameState.data["seen_tips"]
	if once and id in seen:
		return
	var found := load_tip(file, id)
	if found.is_empty():
		return
	await show_card(parent, found)
	if not id in seen:
		seen.append(id)
		GameState.save_game()


# Show any card: { "kind": small heading (default "TIP"), "title", "text",
# "source" (optional) }. Use with `await`; returns when it's closed.
static func show_card(parent: Node, content: Dictionary) -> void:
	var card := TipCard.new()
	card.tip = content
	parent.add_child(card)
	await card.closed   # the card frees itself once closed


# Find one tip in a tips file. Returns {} if the file or tip is missing.
static func load_tip(file: String, id: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		push_error("TipCard: no tips file at " + file)
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(file))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("TipCard: could not read " + file)
		return {}
	# The city format: tips keyed by id, with a "fact" and a "tip".
	if parsed.get(id) is Dictionary:
		var entry: Dictionary = parsed[id]
		return {
			"title": entry.get("title", ""),
			"text": (entry.get("fact", "") + "\n\n" + entry.get("tip", "")).strip_edges(),
			"verified": entry.get("verified", true),
		}
	# The airport format: a list of tips with ids.
	for entry in parsed.get("tips", []):
		if entry is Dictionary and entry.get("id", "") == id:
			return entry
	push_error("TipCard: no tip '%s' in %s" % [id, file])
	return {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # nothing behind can be tapped

	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.08, 0.16, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var safe := SafeAreaContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(safe)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = CARD
	style.set_corner_radius_all(36)
	style.border_color = ACCENT
	style.border_width_top = 14   # a yellow band along the top
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 30
	style.content_margin_bottom = 30
	card.add_theme_stylebox_override("panel", style)
	center.add_child(card)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	card.add_child(column)
	column.add_child(_label(tip.get("kind", "TIP"), 22, ACCENT.darkened(0.25)))
	column.add_child(_label(tip.get("title", ""), 38, INK))
	var body := _label(tip.get("text", ""), 27, INK)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 480
	column.add_child(body)
	if tip.get("source", "") != "":
		var source := _label("Source: " + tip["source"], 20, INK)
		source.modulate.a = 0.6
		column.add_child(source)
	if OS.is_debug_build() and not tip.get("verified", true):
		var note := _label("Not verified yet: check before release", 20, Color("b5452f"))
		column.add_child(note)

	var button := Button.new()
	button.text = "Got it"
	button.custom_minimum_size = Vector2(0, 96)
	button.pressed.connect(_on_got_it)
	column.add_child(button)

	# Fade in softly.
	card.modulate.a = 0.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(card, "modulate:a", 1.0, 0.3)
	dim.modulate.a = 0.0
	tween.tween_property(dim, "modulate:a", 1.0, 0.3)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _on_got_it() -> void:
	AudioManager.play_sfx("ui_tap")
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	await tween.finished
	closed.emit()
	queue_free()
