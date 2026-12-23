# city_map.gd
# ---------------------------------------------------------------------------
# The city map (placeholder). After choosing "Arrivals / Exit" at the
# airport, you land here instead of waking up in a district: a simple map
# of Istanbul with a pin for the airport ("you are here") and a pin for
# each district (from data/city/districts.json).
#
#   1. Tap a district's pin: a card shows what it is and the ways to get
#      there from the airport, with real travel times (data/city/transit.json).
#   2. Pick one: a dotted route draws from the airport to the district, the
#      layover clock moves on by the trip's time, and you arrive in the
#      district at the right spot.
#
# Locked districts are grey ("coming soon"). A trip only shows as possible
# if there's time to get there AND back, plus time to reach your gate
# (Layover.can_fit), so the map never makes you miss your flight.
#
# THE WAY BACK: a district's "To the airport" button calls
# CityMap.start_return(district, route) and opens this scene. The map then
# plays the trip home (the route draws from the district to the airport and
# the clock moves on), and you arrive at your gate (gate.tscn).
#
# This grows into the full city map hub later (docs/city-guide.md section
# 5, GitHub issue #11). The real map art comes from issue #9.
# ---------------------------------------------------------------------------
class_name CityMap
extends Control

const SCENE := "res://scenes/city/city_map/city_map.tscn"
const GATE_SCENE := "res://scenes/chapter_01_airport/gate.tscn"
const PAPER := Color("f3ecdd")
const CARD := Color("fff8e8")
const INK := Color("2b2238")
const TRAVEL_SECONDS := 3.5   # how long the route animation takes
const CARD_MIN_HEIGHT := 560.0

var hud: ChapterHud
var map_view: MapView
var _card: PanelContainer
var _card_column: VBoxContainer
var _busy := false
var _safe: SafeAreaContainer    # only used to ask where the phone's safe area is

# The trip home, set by a district before it opens the map (see the top).
static var _return_from := ""
static var _return_route: Dictionary = {}


# Called by a district: the next time the map opens, it plays the trip
# from `district` back to the airport by `route` (from transit.json).
static func start_return(district: String, route: Dictionary) -> void:
	_return_from = district
	_return_route = route


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Layover.running = false   # no time passes while you look at the map

	var paper := ColorRect.new()
	paper.color = PAPER
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(paper)

	hud = ChapterHud.new()
	add_child(hud)
	hud.set_goal("Where to first? Tap a place on the map.")

	# The map fills the width of the screen, under the HUD.
	map_view = MapView.new()
	map_view.name = "map_placeholder"
	map_view.add_to_group(PlaceholderArt.GROUP)
	add_child(map_view)

	_card = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = CARD
	style.set_corner_radius_all(32)
	style.content_margin_left = 30
	style.content_margin_right = 30
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	_card.add_theme_stylebox_override("panel", style)
	add_child(_card)
	# The card scrolls if its content is taller than the space left.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_card.add_child(scroll)
	_card_column = VBoxContainer.new()
	_card_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_column.add_theme_constant_override("separation", 10)
	scroll.add_child(_card_column)

	_safe = SafeAreaContainer.new()
	add_child(_safe)
	_add_pins()
	_layout()
	get_viewport().size_changed.connect(_layout)
	if _return_from != "":
		var from := _return_from
		var route := _return_route
		_return_from = ""
		_return_route = {}
		_travel_home.call_deferred(from, route)
	else:
		_show_welcome()


# Place the map and the card for the current screen size (inside the
# phone's safe area: away from the notch and the home bar).
func _layout() -> void:
	var insets := _safe.get_safe_insets()
	var screen := get_viewport_rect().size
	var side := 16.0
	var top: float = insets.get("top", 0.0) + 140.0
	var bottom: float = insets.get("bottom", 0.0) + 16.0
	# The map is square: as wide as the screen, but leaving at least
	# CARD_MIN_HEIGHT for the card underneath.
	var width := minf(screen.x - side * 2.0, screen.y - top - bottom - CARD_MIN_HEIGHT)
	map_view.position = Vector2((screen.x - width) / 2.0, top)
	map_view.size = Vector2(width, width)
	_card.position = Vector2(side, top + width + 12.0)
	_card.size = Vector2(screen.x - side * 2.0, maxf(0.0, screen.y - _card.position.y - bottom))
	map_view.place_pins()


func _add_pins() -> void:
	var info := CityData.map_info()
	var airport: Dictionary = info.get("airport", {})
	map_view.add_pin("airport", "IST · you are here", airport.get("map_pin", [0, 0]), MapPin.Kind.HERE)
	var all := CityData.districts()
	for id in all:
		var district: Dictionary = all[id]
		var unlocked: bool = district.get("unlocked_by_default", false) and district.get("scene", "") != ""
		var pin := map_view.add_pin(id, district.get("name", id), district.get("map_pin", [0, 0]),
			MapPin.Kind.OPEN if unlocked else MapPin.Kind.LOCKED)
		pin.pressed.connect(_show_district.bind(id))


# --- The card at the bottom --------------------------------------------------

func _clear_card() -> void:
	for child in _card_column.get_children():
		child.queue_free()


func _show_welcome() -> void:
	_clear_card()
	_card_column.add_child(_label("Welcome to Istanbul!", 34))
	_card_column.add_child(_label("Tap a coloured pin to see how to get there. Grey places open up later.", 24))
	# The postcard album opens from the map too.
	var album := PostcardAlbum.AlbumButton.new()
	album.pressed.connect(func():
		AudioManager.play_sfx("ui_tap")
		PostcardAlbum.open(self))
	_card_column.add_child(album)


func _show_district(id: String) -> void:
	if _busy:
		return
	map_view.selected = id
	var district := CityData.district(id)
	_clear_card()
	_card_column.add_child(_label(district.get("name", id), 34))
	_card_column.add_child(_label(district.get("description", ""), 23))
	if map_view.pin(id).kind == MapPin.Kind.LOCKED:
		_card_column.add_child(_label("Coming soon.", 24, Color("8a8294")))
		return

	_card_column.add_child(_label("From the airport:", 22, Color("8a8294")))
	var any_unverified := false
	for route in CityData.routes_from("airport", id):
		var minutes: float = route.get("real_minutes", 0)
		var button := Button.new()
		button.text = "%s · about %s" % [route.get("name", ""), Layover.format_duration(minutes)]
		button.custom_minimum_size = Vector2(0, 76)
		# There and back again (the quickest way), with time to spare, and
		# still time to reach the gate. Matches when Deniz says to head back.
		if not Layover.can_fit(minutes + Deniz.fastest_route_minutes(id) + Deniz.HEAD_BACK_MARGIN):
			button.disabled = true
			button.text += "  (not enough time)"
		button.pressed.connect(_travel.bind(id, route))
		_card_column.add_child(button)
		_card_column.add_child(_label(route.get("detail", ""), 20, Color("6b6375")))
		any_unverified = any_unverified or not route.get("verified", true)
	if OS.is_debug_build() and any_unverified:
		_card_column.add_child(_label("Travel times not verified yet: check before release", 18, Color("b5452f")))


# --- Travelling ----------------------------------------------------------------

func _travel(id: String, route: Dictionary) -> void:
	if _busy:
		return
	_busy = true
	var minutes: float = route.get("real_minutes", 0)
	var district := CityData.district(id)
	_clear_card()
	_card_column.add_child(_label("%s to %s" % [route.get("name", ""), district.get("name", id)], 32))
	_card_column.add_child(_label("About %s. Sit back and watch the city go by." % Layover.format_duration(minutes), 23))
	hud.set_goal("On the way to %s" % district.get("name", id))

	# The route draws itself while the clock moves on by the trip's time.
	map_view.travel_from = "airport"
	map_view.travel_to = id
	var passed := [0.0]   # minutes added so far (in a list so the lambda can change it)
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(t: float):
		map_view.progress = t
		var due := minutes * t
		Layover.pass_time(due - passed[0])
		passed[0] = due, 0.0, 1.0, TRAVEL_SECONDS)
	await tween.finished
	await get_tree().create_timer(0.4).timeout

	GameState.data["city"] = { "district": id, "spawn": route.get("arrive_at", "") }
	GameState.save_game()
	SceneRouter.change_scene(district.get("scene", ""))


# The trip home: from a district back to the airport, then to your gate.
func _travel_home(from: String, route: Dictionary) -> void:
	_busy = true
	var minutes: float = route.get("real_minutes", 0)
	var district := CityData.district(from)
	_clear_card()
	_card_column.add_child(_label("%s back to the airport" % route.get("name", ""), 32))
	_card_column.add_child(_label("About %s. Goodbye, %s!" % [Layover.format_duration(minutes), district.get("name", from)], 23))
	hud.set_goal("On the way back to the airport")
	map_view.travel_from = from
	map_view.travel_to = "airport"
	var passed := [0.0]
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(func(t: float):
		map_view.progress = t
		var due := minutes * t
		Layover.pass_time(due - passed[0])
		passed[0] = due, 0.0, 1.0, TRAVEL_SECONDS)
	await tween.finished
	await get_tree().create_timer(0.4).timeout
	GameState.data["city"] = { "district": "", "spawn": "" }
	GameState.data["chapter_01_step"] = "gate"
	GameState.save_game()
	SceneRouter.change_scene(GATE_SCENE)


func _label(text: String, font_size: int, color := INK) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


# ---------------------------------------------------------------------------
# The placeholder map itself: land, the Black Sea, the Bosphorus, the Golden
# Horn and the Sea of Marmara as simple shapes, in map units (0..1000,
# north at the top), scaled to fit. Pins sit on top. Real art: issue #9.
# ---------------------------------------------------------------------------
class MapView extends Control:
	const LAND := Color("ece3cc")
	const WATER := Color("9cc7e0")
	const LABEL := Color(0.17, 0.13, 0.22, 0.55)
	const ROUTE := Color("c8343c")

	var pins := {}            # id -> MapPin
	var selected := ""        # the district whose card is showing
	var travel_from := ""     # while travelling: from and to (pin ids)...
	var travel_to := ""
	var progress := 0.0:      # ...and how far along (0..1)
		set(value):
			progress = value
			queue_redraw()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func add_pin(id: String, title: String, at: Array, kind: MapPin.Kind) -> MapPin:
		var pin := MapPin.new()
		pin.title = title
		pin.kind = kind
		pin.map_point = Vector2(at[0], at[1])
		add_child(pin)
		pins[id] = pin
		return pin

	func pin(id: String) -> MapPin:
		return pins[id]

	func place_pins() -> void:
		for id in pins:
			var p: MapPin = pins[id]
			p.position = to_screen(p.map_point) - p.size / 2.0
		queue_redraw()

	# Map units (0..1000) -> pixels inside this control.
	func to_screen(map_point: Vector2) -> Vector2:
		return map_point * size.x / 1000.0

	func _scaled(points: Array) -> PackedVector2Array:
		var result := PackedVector2Array()
		for p in points:
			result.append(to_screen(Vector2(p[0], p[1])))
		return result

	func _draw() -> void:
		var k := size.x / 1000.0
		draw_rect(Rect2(Vector2.ZERO, size), LAND)
		# The Black Sea (north) and the Sea of Marmara (south).
		draw_colored_polygon(_scaled([[0, 0], [1000, 0], [1000, 70], [800, 95], [700, 80], [500, 100], [300, 80], [0, 95]]), WATER)
		draw_colored_polygon(_scaled([[0, 820], [250, 780], [450, 745], [560, 712], [640, 712], [700, 740],
			[780, 760], [900, 780], [1000, 800], [1000, 1000], [0, 1000]]), WATER)
		# The Bosphorus, winding from sea to sea, and the Golden Horn.
		draw_polyline(_scaled([[760, 60], [735, 180], [760, 280], [720, 380], [700, 470], [660, 560], [640, 640], [645, 730]]),
			WATER, 46.0 * k, true)
		draw_polyline(_scaled([[645, 640], [585, 622], [520, 598], [460, 562], [400, 532], [350, 505]]), WATER, 24.0 * k, true)
		# Names.
		_text("Black Sea", Vector2(500, 50), 26, LABEL)
		_text("EUROPE", Vector2(330, 380), 34, LABEL)
		_text("ASIA", Vector2(880, 430), 34, LABEL)
		_text("Bosphorus", Vector2(790, 330), 20, LABEL)
		_text("Golden Horn", Vector2(430, 520), 18, LABEL)
		_text("Sea of Marmara", Vector2(500, 900), 26, LABEL)
		_draw_route()

	# A dotted line from the airport to the chosen district, curving gently.
	# While travelling, the part already covered is solid, with a dot moving.
	# Going home, it's the same curve, travelled the other way.
	func _draw_route() -> void:
		var home := travel_to == "airport"
		var to_id := travel_from if home else (travel_to if travel_to != "" else selected)
		if to_id == "" or not pins.has(to_id) or pins[to_id].kind == MapPin.Kind.LOCKED:
			return
		var a: Vector2 = to_screen(pins["airport"].map_point)
		var b: Vector2 = to_screen(pins[to_id].map_point)
		var bend := (a + b) / 2.0 + (b - a).orthogonal().normalized() * a.distance_to(b) * 0.18
		var along := 1.0 - progress if home else progress   # where you are on the curve
		var steps := 40
		for i in steps:
			var t := float(i) / steps
			var point := _curve(a, bend, b, t)
			var covered := t >= along if home else t <= along
			if travel_to != "" and covered:
				draw_circle(point, 4.0, ROUTE)
			elif i % 2 == 0:
				draw_circle(point, 3.0, ROUTE.lightened(0.3))
		if travel_to != "":
			var here := _curve(a, bend, b, along)
			draw_circle(here, 11.0, Color.WHITE)
			draw_circle(here, 8.0, ROUTE)

	func _curve(a: Vector2, bend: Vector2, b: Vector2, t: float) -> Vector2:
		return a.lerp(bend, t).lerp(bend.lerp(b, t), t)

	func _text(text: String, at: Vector2, font_size: int, color: Color) -> void:
		var font := get_theme_default_font()
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(font, to_screen(at) - Vector2(width / 2.0, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


# ---------------------------------------------------------------------------
# One pin on the map: a round marker with the place's name under it.
# HERE = where you are (the airport), OPEN = you can go there, LOCKED = later.
# ---------------------------------------------------------------------------
class MapPin extends Button:
	enum Kind { HERE, OPEN, LOCKED }
	const COLORS := { Kind.HERE: Color("2b2238"), Kind.OPEN: Color("c8343c"), Kind.LOCKED: Color("a7a4ad") }
	const TAP_RADIUS := 48.0   # how far from the marker a finger can tap

	var title := ""
	var kind := Kind.OPEN
	var map_point := Vector2.ZERO
	var _time := 0.0

	func _ready() -> void:
		flat = true
		focus_mode = Control.FOCUS_NONE
		size = Vector2(96, 96)   # a big, finger-friendly tap area around the marker
		custom_minimum_size = size
		disabled = kind == Kind.HERE
		for state in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())

	# Which taps belong to this pin. Pins sit close together (Galata,
	# İstiklal and Eminönü almost touch), so their square tap areas
	# overlap. A tap goes to the nearest pin, if it's close enough.
	func _has_point(point: Vector2) -> bool:
		var center := size / 2.0
		if point.distance_to(center) > TAP_RADIUS:
			return false
		var tap := position + point           # the tap, in the map's pixels
		var mine := tap.distance_to(position + center)
		for other in get_parent().get_children():
			if other is MapPin and other != self and not other.disabled \
					and tap.distance_to(other.position + other.size / 2.0) < mine:
				return false   # another pin is closer: the tap is for that one
		return true

	func _process(delta: float) -> void:
		_time += delta
		if kind == Kind.OPEN:
			queue_redraw()   # open pins pulse gently: "tap me"

	func _draw() -> void:
		var center := Vector2(size.x / 2.0, size.y / 2.0)
		var color: Color = COLORS[kind]
		if kind == Kind.OPEN:
			var pulse := 0.5 + 0.5 * sin(_time * 3.0)
			draw_circle(center, 18.0 + 8.0 * pulse, Color(color, 0.25 * (1.0 - pulse)))
		draw_circle(center, 14.0, Color.WHITE)
		draw_circle(center, 10.0, color)
		var font := get_theme_default_font()
		var font_size := 20
		var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var label_at := center + Vector2(20.0, 7.0)   # to the right of the marker
		draw_string_outline(font, label_at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, Color(1, 1, 1, 0.85))
		draw_string(font, label_at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color.darkened(0.2))
