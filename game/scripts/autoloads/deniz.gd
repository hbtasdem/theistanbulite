# deniz.gd  (autoload name: Deniz)
# ---------------------------------------------------------------------------
# Deniz's story thread (docs/story-thread.md). Deniz is the player's friend
# who grew up in Istanbul. She's never seen, only heard through the phone,
# and she is NOT a chat partner. She texts exactly three times:
#
#   1. "list"       right after the boarding pass scan, and only if there's
#                   time to leave the airport: her list of things to do.
#   2. "head_back"  when it's time to go back to the airport (the district
#                   asks for it with send_head_back()).
#   3. "thanks"     a few seconds after you post her postcard at your gate.
#
# The player doesn't text back, apart from the photo of the postcard.
#
# The list and her words live in JSON, so the copy can change without code:
#   data/quests/deniz_list.json   the items, and what ticks each one
#   data/dialogue/deniz.json      her messages, and the postcard
#
# Ticking items: the city tells Deniz what the player did, e.g.
#
#     var item := Deniz.tick("landmark:galata_tower")   # {} if nothing ticked
#
# Everything is saved in GameState.data["deniz"].
#
# When a message arrives, a banner slides down from the top of the screen
# (on its own layer, so it works in every scene). Tapping it opens the
# phone on Messages, in scenes that have a phone.
# ---------------------------------------------------------------------------
extends Node

signal changed                     # the list, the messages or "unread" changed
signal message_received(id: String)

const LIST_FILE := "res://data/quests/deniz_list.json"
const WORDS_FILE := "res://data/dialogue/deniz.json"
## How long after the scan her list arrives (in seconds): long enough to
## see the scan finish, short enough to still be in the hall.
const LIST_DELAY := 2.5
## How long after posting the postcard her thank-you arrives.
const THANKS_DELAY := 3.0
## She texts "time to head back" this many minutes before the player
## really has to leave the city, so there's never a rush.
const HEAD_BACK_MARGIN := 30.0

var _list: Array = []              # every item in deniz_list.json
var _words: Dictionary = {}        # deniz.json
var _banner: MessageBanner
var _list_coming := false         # scanned: her list arrives in a moment


func _ready() -> void:
	_list = _read(LIST_FILE).get("items", [])
	_words = _read(WORDS_FILE)
	var layer := CanvasLayer.new()
	layer.layer = 50   # above the HUD, the phone and cards
	add_child(layer)
	_banner = MessageBanner.new()
	_banner.tapped.connect(_on_banner_tapped)
	layer.add_child(_banner)
	Layover.started.connect(_on_boarding_pass_scanned)


func _read(path: String) -> Dictionary:
	var parsed = null
	if FileAccess.file_exists(path):
		parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("Deniz: could not read %s (missing, or not valid JSON)" % path)
	return {}


# The saved state (always has every key: see GameState._default_data()).
func state() -> Dictionary:
	return GameState.data["deniz"]


# --- The list ----------------------------------------------------------------

# Has Deniz sent her list?
func has_list() -> bool:
	return "list" in state()["sent"]


# The items on the list: only the ones whose level is built ("live").
# (The postcard isn't on her list: it's your surprise for her.)
func items() -> Array:
	var result: Array = []
	for item in _list:
		if item is Dictionary and item.get("live", false):
			result.append(item)
	return result


func is_done(item_id: String) -> bool:
	return item_id in state()["done"]


# Could the player still do this item, and get back to the airport calmly?
# Everything is greyed out once it's time to head back.
func item_fits(item: Dictionary) -> bool:
	if head_back_sent():
		return false
	if not Layover.is_active():
		return true
	var district: String = item.get("district", "")
	var way := fastest_route_minutes(district)
	var here: String = GameState.data["city"].get("district", "")
	var needed: float = item.get("minutes", 0) + way   # ...and back to the airport
	if here != district:
		needed += way   # first, getting there
	return Layover.can_fit(needed)


# The player did something (e.g. "landmark:galata_tower" or
# "activity:galata_tea"). Ticks the matching item, moves the clock on by
# the time it takes, and returns it (or {} if nothing was ticked).
func tick(what: String) -> Dictionary:
	if not has_list():
		return {}
	for item in items():
		if item.get("done_when", "") == what and not is_done(item["id"]):
			state()["done"].append(item["id"])
			Layover.pass_time(float(item.get("minutes", 0)))
			GameState.save_game()
			changed.emit()
			return item
	return {}


# How many items are done, and how many there are (postcard included).
func progress() -> Vector2i:
	var done := 0
	for item in items():
		if is_done(item["id"]):
			done += 1
	return Vector2i(done, items().size())


# --- Getting back to the airport ---------------------------------------------

# The quickest way between the airport and a district, in minutes (the
# same both ways). 0 for "" (the airport itself).
func fastest_route_minutes(district: String) -> float:
	if district == "":
		return 0.0
	var routes := CityData.routes_from("airport", district)
	return float(routes[0].get("real_minutes", 0)) if not routes.is_empty() else 0.0


# In a district: once only this many minutes are left before the flight,
# it's time to head back (the way back, the calm time at the gate, and a
# little margin so nobody has to rush).
func head_back_minutes(district: String) -> float:
	return fastest_route_minutes(district) + Layover.HEAD_TO_GATE_MINUTES + HEAD_BACK_MARGIN


# --- Messages -----------------------------------------------------------------

# Her "time to head back" text. Returns false if she has no list (so the
# scene can show its own reminder instead) or already sent it.
func send_head_back() -> bool:
	if not has_list() or "head_back" in state()["sent"]:
		return false
	_send("head_back")
	return true


func head_back_sent() -> bool:
	return "head_back" in state()["sent"]


# The postcard was posted: remember it, and a moment later Deniz, who
# didn't see it coming, says thank you.
func post_postcard(front: String, lines: Array) -> void:
	state()["postcard"] = { "front": front, "lines": lines }
	GameState.save_game()
	changed.emit()
	await get_tree().create_timer(THANKS_DELAY).timeout
	if not "thanks" in state()["sent"]:
		_send("thanks")


func postcard_sent() -> bool:
	return not state()["postcard"].is_empty()


func thanked() -> bool:
	return "thanks" in state()["sent"]


# The conversation so far, oldest first. Each entry:
#   { "from": "deniz" or "you", "lines": [...], "attach": "list"/"postcard"/"" }
func messages() -> Array:
	var result: Array = []
	var sent: Array = state()["sent"]
	if "list" in sent:
		result.append({ "from": "deniz", "lines": message_lines("list"), "attach": "list" })
	if "head_back" in sent:
		result.append({ "from": "deniz", "lines": message_lines("head_back"), "attach": "" })
	if postcard_sent():
		result.append({ "from": "you", "lines": [_words.get("your_postcard_message", "")], "attach": "postcard" })
	if "thanks" in sent:
		result.append({ "from": "deniz", "lines": message_lines("thanks"), "attach": "" })
	return result


func message_lines(id: String) -> Array:
	return _words.get("messages", {}).get(id, [])


# The postcard's address, fronts and lines (see deniz.json).
func postcard_words() -> Dictionary:
	return _words.get("postcard", {})


func unread() -> int:
	return int(state()["unread"])


func mark_read() -> void:
	if unread() == 0:
		return
	state()["unread"] = 0
	_banner.hide_now()   # read on the phone: no need for the banner
	GameState.save_game()
	changed.emit()


# Is a message banner on screen right now?
func banner_showing() -> bool:
	return _banner.is_showing()


# Does the banner cover this screen point? Scenes use this to ignore
# world taps that were meant for it.
func banner_covers(point: Vector2) -> bool:
	return _banner.covers(point)


# Forget everything (used when replaying the story).
# GameState.restart_story() resets the saved part; this hides the banner.
func reset() -> void:
	_banner.hide_now()
	changed.emit()


func _send(id: String) -> void:
	state()["sent"].append(id)
	state()["unread"] = unread() + 1
	GameState.save_game()
	AudioManager.play_sfx("message_in")
	var lines := message_lines(id)
	_banner.show_message("Deniz", lines[0] if not lines.is_empty() else "")
	var phone := _phone()
	if phone and not phone.is_open():
		phone.wiggle()
	changed.emit()
	message_received.emit(id)


func _on_boarding_pass_scanned() -> void:
	if has_list() or not Layover.can_fit(Layover.CITY_TRIP_MINUTES):
		return   # no time to leave the airport: no list (docs/story-thread.md)
	_list_coming = true
	await get_tree().create_timer(LIST_DELAY).timeout
	_list_coming = false
	if not has_list() and Layover.is_active():
		_send("list")


# Is her list on its way (scanned, but not arrived yet)? The airport waits
# for it, so her text comes before the Touristanbul tip, not on top of it.
func list_coming() -> bool:
	return _list_coming


func _phone() -> Phone:
	return get_tree().get_first_node_in_group("phone") as Phone


func _on_banner_tapped() -> void:
	var phone := _phone()
	if phone:
		phone.open()
		phone.show_app("messages")


# ---------------------------------------------------------------------------
# The "new message" banner: slides down from the top of the screen, stays a
# few seconds, then slides away. Tap it to read the message.
# ---------------------------------------------------------------------------
class MessageBanner extends Control:
	signal tapped

	const SHOW_SECONDS := 5.0
	const HEIGHT := 128.0
	const MARGIN := 18.0

	var _card: PanelContainer
	var _name: Label
	var _text: Label
	var _tween: Tween
	var _safe: SafeAreaContainer

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		theme = PhoneFont.theme()   # like a real phone notification
		_safe = SafeAreaContainer.new()   # only used to ask where the notch is
		_safe.visible = false
		add_child(_safe)

		_card = PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color(1, 1, 1, 0.97)
		style.set_corner_radius_all(30)
		style.shadow_color = Color(0, 0, 0, 0.22)
		style.shadow_size = 14
		style.content_margin_left = 20
		style.content_margin_right = 24
		style.content_margin_top = 16
		style.content_margin_bottom = 16
		_card.add_theme_stylebox_override("panel", style)
		_card.mouse_filter = Control.MOUSE_FILTER_STOP
		_card.gui_input.connect(_on_card_input)
		add_child(_card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card.add_child(row)
		row.add_child(DenizAvatar.new())
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_theme_constant_override("separation", 2)
		row.add_child(column)
		_name = _label(26, Color("2b2238"))
		column.add_child(_name)
		_text = _label(24, Color("4a4256"))
		_text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_text.clip_text = true
		column.add_child(_text)
		_card.visible = false

	func _label(font_size: int, color: Color) -> Label:
		var label := Label.new()
		label.add_theme_font_size_override("font_size", font_size)
		label.add_theme_color_override("font_color", color)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return label

	func _place(t: float) -> void:
		var screen := get_viewport_rect().size
		var top: float = _safe.get_safe_insets().get("top", 0.0) + MARGIN
		_card.size = Vector2(screen.x - MARGIN * 2.0, HEIGHT)
		_card.position = Vector2(MARGIN, lerpf(-HEIGHT - 40.0, top, t))

	func show_message(from: String, preview: String) -> void:
		_name.text = from
		_text.text = preview
		_card.visible = true
		if _tween:
			_tween.kill()
		_tween = create_tween()
		_tween.tween_method(_place, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_interval(SHOW_SECONDS)
		_tween.tween_method(_place, 1.0, 0.0, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		_tween.tween_callback(func(): _card.visible = false)

	func hide_now() -> void:
		if _tween:
			_tween.kill()
		_card.visible = false

	func is_showing() -> bool:
		return _card.visible

	func covers(point: Vector2) -> bool:
		return _card.visible and _card.get_global_rect().has_point(point)

	func _on_card_input(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
			accept_event()
			hide_now()
			AudioManager.play_sfx("ui_tap")
			tapped.emit()


# ---------------------------------------------------------------------------
# Deniz's little round picture: a placeholder circle with a "D" until there's
# real art (she's never seen in the game, so this is all there is of her).
# ---------------------------------------------------------------------------
class DenizAvatar extends Control:
	const COLOR := Color("e07a5f")
	var diameter := 72.0

	func _ready() -> void:
		custom_minimum_size = Vector2(diameter, diameter)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := diameter / 2.0
		draw_circle(Vector2(r, r), r, COLOR)
		var font := get_theme_default_font()
		var font_size := int(diameter * 0.5)
		var y := r + font.get_ascent(font_size) / 2.0 - font.get_descent(font_size) / 2.0
		draw_string(font, Vector2(0, y), "D", HORIZONTAL_ALIGNMENT_CENTER, diameter, font_size, Color.WHITE)
