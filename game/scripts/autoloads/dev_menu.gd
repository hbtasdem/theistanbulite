# dev_menu.gd  (autoload name: DevMenu)
# ---------------------------------------------------------------------------
# A testing shortcut, in DEBUG BUILDS ONLY (players never see it): a small
# "DEV" button on the left edge of every screen. Tap it to jump straight to
# a chapter or a moment, instead of replaying from the plane every time.
#
# Each jump starts a fresh story (like "Replay from the plane"), then sets
# up what that moment needs: the boarding pass scanned, Deniz's list, the
# clock, and so on. Add a jump by adding a line to JUMPS and a case to
# _set_up().
# ---------------------------------------------------------------------------
extends CanvasLayer

const PLANE := "res://scenes/chapter_00_plane/plane_cabin.tscn"
const IST_HALL := "res://scenes/chapter_01_airport/ist_hall.tscn"
const CITY_MAP := "res://scenes/city/city_map/city_map.tscn"
const GATE := "res://scenes/chapter_01_airport/gate.tscn"
const TICKET_FILE := "res://data/tickets/chapter_01.json"

# The jumps, in story order: [id, button text].
const JUMPS := [
	["plane", "Chapter 0: the plane"],
	["hall", "Chapter 1: in the hall (scan your pass)"],
	["signs", "Chapter 1: at the signs (pass scanned)"],
	["map", "City map (Deniz's list arrived)"],
	["galata", "Galata"],
	["galata_head_back", "Galata: time to head back"],
	["eminonu", "Eminönü"],
	["gate", "The gate: Deniz's postcard"],
	["spike_postcards", "SPIKE: Eminönü as postcard scenes"],
	["spike_first_person", "SPIKE: Eminönü in first person"],
]
# Style try-outs (see scenes/spikes/README.md).
const SPIKES := {
	"spike_postcards": "res://scenes/spikes/postcard_scenes/postcard_scenes.tscn",
	"spike_first_person": "res://scenes/spikes/first_person/first_person.tscn",
}

var _button: Button
var _menu: Control


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = 90   # above the game and its cards, below Deniz's banner
	_button = Button.new()
	_button.text = "DEV"
	_button.focus_mode = Control.FOCUS_NONE
	_button.add_theme_font_size_override("font_size", 18)
	_button.modulate.a = 0.55   # out of the way, but easy to find
	_button.custom_minimum_size = Vector2(64, 52)
	_button.anchor_top = 0.62
	_button.anchor_bottom = 0.62
	_button.position.x = 0
	_button.pressed.connect(_open)
	add_child(_button)


func _open() -> void:
	if _menu or SceneRouter.is_changing():
		return
	_menu = Control.new()
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing behind gets taps
	add_child(_menu)
	var dim := ColorRect.new()
	dim.color = Color(0.1, 0.08, 0.16, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(560, 0)
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)

	var title := Label.new()
	title.text = "Jump to… (starts a fresh story)"
	title.add_theme_font_size_override("font_size", 28)
	column.add_child(title)
	for jump in JUMPS:
		var button := Button.new()
		button.text = jump[1]
		button.custom_minimum_size = Vector2(0, 76)
		button.add_theme_font_size_override("font_size", 24)
		button.pressed.connect(_jump.bind(jump[0]))
		column.add_child(button)
	var close := Button.new()
	close.text = "Close"
	close.flat = true
	close.custom_minimum_size = Vector2(0, 64)
	close.pressed.connect(_close)
	column.add_child(close)


func _close() -> void:
	if _menu:
		_menu.queue_free()
		_menu = null


func _jump(id: String) -> void:
	_close()
	GameState.restart_story()
	var scene := _set_up(id)
	GameState.save_game()
	SceneRouter.change_scene(scene)


# Set up the story for a jump, and return the scene to open.
func _set_up(id: String) -> String:
	if id == "plane":
		return PLANE
	GameState.data["chapter_00_step"] = "done"
	if id == "hall":
		GameState.data["chapter_01_step"] = "hall"
		return IST_HALL
	if id == "signs":
		# Scanned just now: Deniz's list arrives the normal way, a moment later.
		GameState.data["chapter_01_step"] = "signs"
		_scan_boarding_pass()
		return IST_HALL

	# Everything after the signs: in the city, with Deniz's list already here.
	_give_deniz_list()
	_scan_boarding_pass()
	GameState.data["chapter_01_step"] = "city"
	match id:
		"map":
			return CITY_MAP
		"spike_postcards", "spike_first_person":
			GameState.data["city"] = { "district": "eminonu", "spawn": "" }
			return SPIKES[id]
		"eminonu":
			GameState.data["city"] = { "district": "eminonu", "spawn": "" }
			return CityData.district("eminonu").get("scene", CITY_MAP)
		"galata", "galata_head_back":
			GameState.data["city"] = { "district": "galata", "spawn": "" }
			if id == "galata_head_back":
				# One minute before Deniz says it's time to go.
				var departs := float(GameState.data["trip"]["departs_at"])
				GameState.data["clock_minutes"] = departs - Deniz.head_back_minutes("galata") - 1.0
			return CityData.district("galata").get("scene", CITY_MAP)
		"gate":
			# Back from Galata, having climbed the tower and had tea.
			GameState.data["chapter_01_step"] = "gate"
			GameState.data["deniz"]["done"] = ["galata_tower", "galata_tea"]
			GameState.data["deniz"]["sent"].append("head_back")
			var departs := float(GameState.data["trip"]["departs_at"])
			GameState.data["clock_minutes"] = departs - Layover.HEAD_TO_GATE_MINUTES
			return GATE
	push_error("DevMenu: no jump called '%s'" % id)
	return PLANE


# The boarding pass from Chapter 1, as if it had just been scanned.
func _scan_boarding_pass() -> void:
	var ticket = JSON.parse_string(FileAccess.get_file_as_string(TICKET_FILE))
	Layover.start_from_ticket(ticket if ticket is Dictionary else {})


# Deniz's list, as if she'd sent it (read already, so no banner).
func _give_deniz_list() -> void:
	GameState.data["deniz"]["sent"].append("list")
