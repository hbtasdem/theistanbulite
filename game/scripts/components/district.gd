# district.gd
# ---------------------------------------------------------------------------
# The base of every district scene (district_base.tscn). A district is a
# small hand-made isometric neighbourhood, like Galata. See
# docs/city-guide.md, section 2 ("the district recipe").
#
# The scene tree of every district:
#   District        this script; set `district_id` (an id in districts.json)
#   ├── Ground      TileMapLayer: the floor. Tiles have a "walkable" flag
#   ├── Decor       TileMapLayer: flowers, patterns (just looks)
#   ├── Collision   TileMapLayer: paint extra "can't walk here" tiles (hidden in game)
#   └── World       everything that stands on the tiles, y-sorted: the
#                   landmark, people, props, exits. Add a district's things here.
#
# This script then adds the player, the camera, the HUD (goal + layover
# clock), the phone, and a layer for cards and mini-activities.
#
# TAPPING: tap the floor to walk there. Tap something tappable (a CellNode
# with tappable = true) and you walk next to it, then it does its thing
# (its interact()). While that's going on, the layover clock pauses.
#
# DENIZ'S LIST (docs/story-thread.md): doing something on her list ticks it
# (tick_deniz). Getting back: the "To the airport" button picks a way back
# and the city map plays the trip home, to your gate. The layover clock
# waits once it's time to head back (Layover.hold_minutes_left), so the
# way back always fits, and Deniz texts to say it's time to go.
#
# THE RECIPE CHECK: in debug builds, the district checks at startup that it
# has every ingredient from the guide (landmark, NPC, mini-activity, tip,
# collectible, ambient life, secret, preferred time, exits) and prints a
# warning in the Output panel for anything missing.
# ---------------------------------------------------------------------------
class_name District
extends Node2D

const TAP_MAX_MOVE := 24.0           # a finger that moves further isn't a tap
## The sky behind every district (Surroundings fade into it).
const SKY := Color("b8e2f8")
const ZOOM_DEFAULT := 1.3            # about 8.5 tiles across a portrait phone
const ZOOM_MIN := 0.9
const ZOOM_MAX := 2.0
## People are drawn at this size in the city, so a house's floor is about
## as tall as a person (the airport keeps people full size).
const PEOPLE_SCALE := 0.68
## The phone is hidden in the city: swipe left from this close to the right
## edge of the screen (in pixels) to bring it out.
const EDGE_SWIPE_ZONE := 60.0
const EDGE_SWIPE_DISTANCE := 80.0
# The time of day decides the light. Each entry: [starts at (minutes after
# midnight), name]. The names match "preferred_time" in districts.json.
const TIMES_OF_DAY := [[0, "night"], [6 * 60, "morning"], [11 * 60, "afternoon"],
	[16 * 60 + 30, "golden_hour"], [19 * 60 + 30, "evening"], [21 * 60, "night"]]
const TINTS := {
	"morning": Color(1.0, 0.99, 0.96), "afternoon": Color(1, 1, 1),
	"golden_hour": Color(1.0, 0.9, 0.78), "evening": Color(0.88, 0.82, 0.96),
	"night": Color(0.55, 0.6, 0.82),
}
const MOMENTS := {
	"morning": "Morning in %s: fresh and quiet.",
	"afternoon": "Afternoon in %s: everyone's out.",
	"golden_hour": "Golden hour in %s: the best light of the day.",
	"evening": "Evening in %s: the lights come on.",
	"night": "Night in %s: calm streets and city lights.",
}

## This district's id in data/city/districts.json.
@export var district_id := ""

@onready var ground: TileMapLayer = $Ground
@onready var decor: TileMapLayer = $Decor
@onready var collision: TileMapLayer = $Collision
@onready var world: Node2D = $World

var data: Dictionary = {}            # this district's entry in districts.json
var grid := AStarGrid2D.new()        # where you can walk
var player: Person
var walker: GridWalker
var camera: FollowCamera
var hud: ChapterHud
var phone: Phone
var ui_layer: CanvasLayer            # cards and mini-activities go here
var album_button: PostcardAlbum.AlbumButton
var airport_button: Button
var _phone_tab: PhoneTab
var busy := false                    # using something: ignore taps

var _pending: CellNode               # walking over to use this
var _tint: CanvasModulate
var _touches := {}                   # finger index -> position (for pinch zoom)
var _pinched := false                # two fingers were down: not a tap
var _touch_start := Vector2.ZERO
var _told_head_back := false         # Deniz (or a toast) said it's time to go


func _ready() -> void:
	data = CityData.district(district_id)
	collision.visible = false   # it only marks tiles; nobody should see it
	_build_grid()
	_add_player()

	camera = FollowCamera.new()
	camera.target = player
	camera.zoom = Vector2.ONE * ZOOM_DEFAULT
	var area := ground.get_used_rect()
	var left := Iso.point(area.position.x, area.end.y).x
	var right := Iso.point(area.end.x, area.position.y).x
	var top := Iso.point(area.position.x, area.position.y).y
	var bottom := Iso.point(area.end.x, area.end.y).y
	# Extra room at the top for the sky and skyline.
	camera.bounds = Rect2(left - 64, top - 360, right - left + 128, bottom - top + 440)
	# With Surroundings filling the screen, the camera may show all of them.
	var around := surroundings()
	if around:
		camera.bounds = around.view_bounds()
	add_child(camera)
	camera.make_current()
	# Arriving: the camera starts on the district's landmark (Galata Tower
	# in the middle of the screen), then glides over to follow the player
	# the first time they walk.
	var landmarks := things_of(Landmark)
	if not landmarks.is_empty():
		camera.target = landmarks[0]
		camera.target_offset = Vector2(0, -150)
		camera.snap_to_target()

	for spawner in things_of(AmbientSpawner):
		spawner.spawn(self)
	for person in things_of(Person):   # the player, locals, passers-by
		person.scale = Vector2.ONE * PEOPLE_SCALE

	_tint = CanvasModulate.new()
	_tint.color = TINTS[time_of_day()]
	add_child(_tint)
	_build_background()
	_build_ui()

	if OS.is_debug_build():
		check_recipe()

	Layover.running = true
	# The clock waits once it's time to head back, so the way home fits.
	Layover.hold_minutes_left = Deniz.head_back_minutes(district_id)
	Layover.time_short.connect(_on_time_short)
	_arrival_moment()
	if Deniz.head_back_sent():
		_told_head_back = true
		_show_head_back_goal()


func _exit_tree() -> void:
	Layover.running = false
	Layover.hold_minutes_left = 0.0


# --- The walking grid ----------------------------------------------------------

# Every tile with ground on it is walkable, unless:
#   - its ground tile says walkable = false (water), or
#   - it's painted on the Collision layer, or
#   - something solid stands on it (a house, the tower, a person).
func _build_grid() -> void:
	grid.region = ground.get_used_rect()
	grid.cell_size = Vector2(1, 1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	var area := grid.region
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			var tile := ground.get_cell_tile_data(Vector2i(x, y))
			if tile == null or not tile.get_custom_data("walkable"):
				grid.set_point_solid(Vector2i(x, y))
	for cell in collision.get_used_cells():
		if grid.is_in_boundsv(cell):
			grid.set_point_solid(cell)
	for thing in cell_nodes():
		if thing.solid:
			for cell in thing.cells():
				if grid.is_in_boundsv(cell):
					grid.set_point_solid(cell)


# The district's Surroundings node (rooftops and water around it), or null.
func surroundings() -> Surroundings:
	for child in get_children():
		if child is Surroundings:
			return child
	return null


# Every CellNode in the World (the landmark, NPCs, props, exits...).
func cell_nodes() -> Array[CellNode]:
	var result: Array[CellNode] = []
	result.assign(things_of(CellNode))
	return result


# Every node in the World made from a given script class, e.g.
# things_of(ExitPoint). (Godot's find_children only knows built-in types.)
func things_of(script_class) -> Array[Node]:
	var result: Array[Node] = []
	for node in world.find_children("*", "", true, false):
		if is_instance_of(node, script_class):
			result.append(node)
	return result


func walkable_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var area := grid.region
	for x in range(area.position.x, area.end.x):
		for y in range(area.position.y, area.end.y):
			if not grid.is_point_solid(Vector2i(x, y)):
				result.append(Vector2i(x, y))
	return result


# --- The player --------------------------------------------------------------------

func _add_player() -> void:
	player = Person.new()
	player.name = "Player"
	player.look = Person.look_from_avatar(GameState.data["avatar"])
	player.add_to_group("player")
	world.add_child(player)
	walker = GridWalker.new()
	player.add_child(walker)
	walker.setup(grid, _spawn_cell())
	walker.arrived.connect(_on_arrived)


# Where you appear: at the ExitPoint you arrived by (saved in
# GameState["city"]["spawn"]), or this district's "airport_arrival" exit.
func _spawn_cell() -> Vector2i:
	var city: Dictionary = GameState.data["city"]
	var spawn: String = city.get("spawn", "")
	if city.get("district", "") != district_id or spawn == "":
		spawn = data.get("airport_arrival", "")
	var first_free := Vector2i.ZERO
	for exit in things_of(ExitPoint):
		if exit.exit_id == spawn:
			return exit.cell
		first_free = exit.cell
	return first_free


# The entry for one of this district's exits in districts.json.
func exit_data(exit_id: String) -> Dictionary:
	for exit in data.get("exits", []):
		if exit.get("id", "") == exit_id:
			return exit
	return {}


# --- Using things -----------------------------------------------------------------

# Point the camera back at the player (after the arrival view).
func follow_player() -> void:
	camera.target = player
	camera.target_offset = Vector2(0, -60)


# Walk next to `thing`, then use it.
func use(thing: CellNode) -> void:
	follow_player()
	if not thing.walk_to_use:
		_interact(thing)
		return
	var target := _approach_cell(thing)
	if target == walker.cell and not walker.is_walking():
		_interact(thing)
	elif walker.walk_to(target):
		_pending = thing
	else:
		show_toast("Can't get there from here.")


# The walkable tile next to `thing` that's quickest to reach.
func _approach_cell(thing: CellNode) -> Vector2i:
	var best := walker.cell
	var best_length := INF
	for cell in thing.cells():
		for step in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if next in thing.cells() and thing.solid:
				continue
			var path := walker.path_to(next)
			if not path.is_empty() and path.size() < best_length:
				best = next
				best_length = path.size()
	# Things you can stand on (exits) are used from their own tile.
	if not thing.solid and walker.path_to(thing.cell).size() > 0:
		return thing.cell
	return best


func _on_arrived(_cell: Vector2i) -> void:
	if _pending:
		var thing := _pending
		_pending = null
		_interact(thing)


func _interact(thing: CellNode) -> void:
	busy = true
	Layover.running = false   # reading and chatting don't use up the layover
	await thing.interact(self)
	Layover.running = true
	busy = false


# Open the postcard album. The clock pauses and the world ignores taps
# while it's open.
func open_album() -> void:
	if busy:
		return
	AudioManager.play_sfx("ui_tap")
	busy = true
	Layover.running = false
	await PostcardAlbum.open(self)
	Layover.running = true
	busy = false


# Change the goal at the top of the screen for a little story in this
# district (e.g. "Find Susam..."). Empty text = back to "Explore <district>".
# Once it's time to head back to the airport, that goal stays instead.
func set_goal(text: String) -> void:
	if _told_head_back:
		return
	hud.set_goal(text if text != "" else "Explore " + data.get("name", "the city"))


func show_toast(text: String, seconds := 3.0) -> void:
	hud.show_toast(text, seconds)


# The player did something (e.g. "landmark:galata_tower"). If it was on
# Deniz's list, tick it and say so. Use with `await`.
func tick_deniz(what: String) -> void:
	var item := Deniz.tick(what)
	if item.is_empty():
		return
	await get_tree().create_timer(1.6).timeout   # let the moment's own line show first
	AudioManager.play_sfx("list_tick")
	show_toast("Ticked off Deniz's list: %s" % item.get("short", ""), 3.5)


# --- Heading back to the airport ---------------------------------------------------

# Time to go: Deniz texts (or, without her list, a toast says it), the
# goal changes and the airport button glows.
func _on_head_back() -> void:
	_told_head_back = true
	if not Deniz.send_head_back() and not Deniz.head_back_sent():
		show_toast("Time to head back to the airport. Plenty of time if you go now!", 4.0)
	_show_head_back_goal()


func _show_head_back_goal() -> void:
	hud.set_goal("Time to head back to the airport")
	airport_button.text = "To the airport  ✈"
	var pulse := airport_button.create_tween().set_loops(3).set_trans(Tween.TRANS_SINE)
	airport_button.pivot_offset = airport_button.size / 2.0
	pulse.tween_property(airport_button, "scale", Vector2(1.12, 1.12), 0.3)
	pulse.tween_property(airport_button, "scale", Vector2.ONE, 0.3)


# A card with the ways back to the airport. Picking one goes to the city
# map, which plays the trip home and takes you to your gate.
func _on_airport_pressed() -> void:
	if busy:
		return
	AudioManager.play_sfx("ui_tap")
	busy = true
	Layover.running = false
	var routes := CityData.routes_from("airport", district_id)
	var lines := ["The way back to the airport:"]
	var choice := await _ReturnCard.ask(ui_layer, routes, "\n".join(lines))
	if choice.is_empty():
		Layover.running = true
		busy = false
		return
	CityMap.start_return(district_id, choice)
	SceneRouter.change_scene(CityMap.SCENE)


# --- Time of day -------------------------------------------------------------------

# "morning", "afternoon", "golden_hour", "evening" or "night", from the clock.
static func time_of_day(minutes: float = -1.0) -> String:
	if minutes < 0.0:
		minutes = Layover.now()
	var m := posmod(int(minutes), 24 * 60)
	var result := "night"
	for entry in TIMES_OF_DAY:
		if m >= entry[0]:
			result = entry[1]
	return result


# A short line about the light when you arrive, and an extra nice one when
# you arrive at this district's favourite time ("preferred_time").
func _arrival_moment() -> void:
	var now := time_of_day()
	var place: String = data.get("name", "")
	if now == data.get("preferred_time", ""):
		show_toast("✨ " + MOMENTS[now] % place, 4.0)
	else:
		show_toast("Tap the street to walk. Tap people and places to say hello.", 4.0)


func _process(delta: float) -> void:
	# The light follows the clock, changing gently.
	_tint.color = _tint.color.lerp(TINTS[time_of_day()], 1.0 - exp(-0.5 * delta))
	if not _told_head_back and Layover.is_held():
		_on_head_back()


# (With the hold above, this only happens if the clock was already short
# when you arrived.)
func _on_time_short() -> void:
	if not _told_head_back:
		_on_head_back()


# --- Background and screen UI ---------------------------------------------------

func _build_background() -> void:
	var back := CanvasLayer.new()
	back.layer = -1
	add_child(back)
	var sky := ColorRect.new()
	sky.color = SKY
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(sky)
	# A far-away skyline behind the district (first child: drawn first).
	var skyline := Skyline.new()
	skyline.name = "skyline_placeholder"
	skyline.add_to_group(PlaceholderArt.GROUP)
	var area := ground.get_used_rect()
	skyline.position = Iso.point(area.position.x, area.position.y) + Vector2(0, -40)
	if surroundings():
		# The rooftops and their mosques fill the view instead.
		skyline.visible = false
	add_child(skyline)
	move_child(skyline, 0)


func _build_ui() -> void:
	hud = ChapterHud.new()
	add_child(hud)
	hud.set_goal("Explore " + data.get("name", "the city"))
	album_button = PostcardAlbum.AlbumButton.new()
	album_button.pressed.connect(open_album)
	hud.add_top_button(album_button)
	airport_button = _hud_button("To the airport")
	airport_button.pressed.connect(_on_airport_pressed)
	hud.add_top_button(airport_button)
	if OS.is_debug_build():
		# A testing shortcut (debug builds only).
		var replay := Button.new()
		replay.text = "Replay from the plane"
		replay.custom_minimum_size = Vector2(0, 72)
		replay.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		replay.pressed.connect(func():
			GameState.restart_story()
			SceneRouter.change_scene("res://scenes/chapter_00_plane/plane_cabin.tscn"))
		hud.column.add_child(replay)

	var phone_layer := CanvasLayer.new()
	phone_layer.layer = 20
	add_child(phone_layer)
	phone = preload("res://ui/phone/phone.tscn").instantiate()
	phone_layer.add_child(phone)
	phone.set_app(TicketScannerApp.new())   # shows your boarding pass
	# In the city the phone stays out of the way until you swipe it in from
	# the right edge. A little tab at the edge shows where it is.
	phone.hidden_when_tucked = true
	_phone_tab = PhoneTab.new()
	_phone_tab.pressed.connect(phone.open)
	phone_layer.add_child(_phone_tab)
	phone_layer.move_child(_phone_tab, 0)   # under the phone

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 30   # above the phone
	add_child(ui_layer)


# A small dark button for the HUD's top row (like the album button).
func _hud_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 64)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = ChapterHud.PANEL
	style.set_corner_radius_all(28)
	style.content_margin_left = 22
	style.content_margin_right = 22
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, style)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(state, ChapterHud.TEXT)
	button.add_theme_font_size_override("font_size", 24)
	return button


# --- Input: tap to walk or use, pinch or scroll to zoom --------------------------

func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	var drag := event as InputEventScreenDrag
	if touch:
		if touch.pressed:
			_touches[touch.index] = touch.position
			if _touches.size() == 1:
				_touch_start = touch.position
				_pinched = false
			else:
				_pinched = true
		else:
			_touches.erase(touch.index)
			if _touches.is_empty() and not _pinched:
				_on_tap(touch.position)
	elif drag and _touches.size() == 1 and _is_edge_swipe(drag.position):
		_touches.clear()   # the finger now belongs to the phone, not a tap
		phone.open()
	elif drag and _touches.has(drag.index):
		var before := _pinch_distance()
		_touches[drag.index] = drag.position
		var after := _pinch_distance()
		if before > 0.0 and after > 0.0:
			_zoom_by(after / before)
	elif event is InputEventMagnifyGesture:
		_zoom_by(event.factor)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_by(1.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_by(1.0 / 1.1)


# A finger that went down at the right edge of the screen and has moved
# left far enough: the player is pulling the phone out.
func _is_edge_swipe(now: Vector2) -> bool:
	var width := get_viewport_rect().size.x
	return not phone.visible and _touch_start.x > width - EDGE_SWIPE_ZONE \
		and _touch_start.x - now.x > EDGE_SWIPE_DISTANCE


# Distance between two fingers, or 0 with fewer than two.
func _pinch_distance() -> float:
	if _touches.size() < 2:
		return 0.0
	var points: Array = _touches.values()
	return (points[0] as Vector2).distance_to(points[1])


func _zoom_by(factor: float) -> void:
	var z := clampf(camera.zoom.x * factor, ZOOM_MIN, ZOOM_MAX)
	camera.zoom = Vector2(z, z)


func _on_tap(screen_point: Vector2) -> void:
	if busy or Dialogue.is_playing() or SceneRouter.is_changing():
		return
	if screen_point.distance_to(_touch_start) > TAP_MAX_MOVE or phone.covers(screen_point):
		return
	# Taps on screen buttons (the album, the phone's tab) aren't for the world.
	if album_button.get_global_rect().has_point(screen_point) or _phone_tab.covers(screen_point) \
			or airport_button.get_global_rect().has_point(screen_point) or Deniz.banner_covers(screen_point):
		return
	var world_point := get_canvas_transform().affine_inverse() * screen_point
	var spot := Interactable.find_at(get_tree(), world_point)
	if spot and spot.get_parent() is CellNode:
		use(spot.get_parent())
		return
	_pending = null
	follow_player()
	walker.walk_to(Iso.to_cell(world_point))


# --- The recipe check (debug builds) ----------------------------------------------

# Prints a warning for every ingredient of the district recipe that's
# missing (docs/city-guide.md, section 2). Returns true if nothing is.
func check_recipe() -> bool:
	var missing: Array[String] = []
	var needed := {
		"a hero landmark (Landmark)": Landmark,
		"a local character (NPC)": NPC,
		"a cozy mini-activity (ActivitySpot)": ActivitySpot,
		"a real tip card (TipSpot)": TipSpot,
		"a collectible (Collectible)": Collectible,
		"ambient life (AmbientSpawner)": AmbientSpawner,
		"a secret (Secret)": Secret,
	}
	for what in needed:
		if things_of(needed[what]).is_empty():
			missing.append(what)
	if data.is_empty():
		missing.append("an entry in data/city/districts.json for '%s'" % district_id)
	if not TINTS.has(data.get("preferred_time", "")):
		missing.append("a preferred_time in districts.json (one of %s)" % ", ".join(TINTS.keys()))
	# Every exit in the data needs an ExitPoint, and the other way round.
	var points := {}
	for exit in things_of(ExitPoint):
		points[exit.exit_id] = true
	if points.is_empty():
		missing.append("exits (ExitPoint)")
	for exit in data.get("exits", []):
		if not points.has(exit.get("id", "")):
			missing.append("an ExitPoint for the exit '%s'" % exit.get("id", ""))
	for id in points:
		if exit_data(id).is_empty():
			missing.append("an entry in districts.json for the ExitPoint '%s'" % id)

	for what in missing:
		push_warning("District '%s' is missing %s" % [district_id, what])
	if missing.is_empty():
		print("District '%s': recipe check passed." % district_id)
	return missing.is_empty()


# ---------------------------------------------------------------------------
# A placeholder skyline far behind the district: soft hills with domes and
# minarets on the horizon, in hazy blue-grey. Real art replaces it.
# ---------------------------------------------------------------------------
class Skyline extends Node2D:
	const HAZE := Color("b4c6d3")
	const FAR := Color("c3d3de")

	func _draw() -> void:
		# Two layers of gentle hills.
		for layer in [[FAR, -70.0, 0.0], [HAZE, -40.0, 1.3]]:
			var points := PackedVector2Array([Vector2(-700, 60)])
			for i in 29:
				var x := -700.0 + i * 50.0
				points.append(Vector2(x, layer[1] + sin(x * 0.012 + layer[2]) * 18.0))
			points.append(Vector2(700, 60))
			draw_colored_polygon(points, layer[0])
		# A few domes, each with slender minarets, along the near hills.
		for dome in [[-430.0, 34.0], [-160.0, 26.0], [250.0, 38.0], [480.0, 24.0]]:
			var x: float = dome[0]
			var r: float = dome[1]
			var base_y := -40.0 + sin(x * 0.012 + 1.3) * 18.0 + 4.0
			draw_rect(Rect2(x - r, base_y - r * 0.5, r * 2.0, r * 0.5), HAZE.darkened(0.06))
			draw_circle(Vector2(x, base_y - r * 0.5), r, HAZE.darkened(0.06))
			for side in [-1.0, 1.0]:
				var mx: float = x + side * (r + 14.0)
				draw_rect(Rect2(mx - 3, base_y - r * 2.4, 6, r * 2.4), HAZE.darkened(0.1))
				draw_colored_polygon(PackedVector2Array([
					Vector2(mx - 4, base_y - r * 2.4), Vector2(mx, base_y - r * 2.4 - 14), Vector2(mx + 4, base_y - r * 2.4)]),
					HAZE.darkened(0.1))


# ---------------------------------------------------------------------------
# A small tab peeking out at the right edge of the screen: the corner of the
# hidden phone, with an arrow saying "swipe me in". Tapping it opens the
# phone too. It hides while the phone is out.
# ---------------------------------------------------------------------------
class PhoneTab extends Control:
	signal pressed

	const TAB_SIZE := Vector2(26, 120)

	var _phone: Phone

	func _ready() -> void:
		size = TAB_SIZE
		mouse_filter = Control.MOUSE_FILTER_STOP
		get_viewport().size_changed.connect(_place)
		_place()

	func _place() -> void:
		var screen := get_viewport_rect().size
		position = Vector2(screen.x - TAB_SIZE.x, screen.y * 0.6 - TAB_SIZE.y / 2.0)

	func _process(_delta: float) -> void:
		if _phone == null:
			_phone = get_parent().get_node_or_null("Phone") as Phone
		visible = _phone == null or not _phone.visible

	func covers(point: Vector2) -> bool:
		return visible and get_global_rect().has_point(point)

	func _gui_input(event: InputEvent) -> void:
		var button := event as InputEventMouseButton
		if button and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
			pressed.emit()
			accept_event()

	func _draw() -> void:
		var body := StyleBoxFlat.new()
		body.bg_color = Phone.BODY_COLOR
		body.corner_radius_top_left = 14
		body.corner_radius_bottom_left = 14
		draw_style_box(body, Rect2(Vector2.ZERO, TAB_SIZE))
		# A "‹" arrow: this way to pull it out.
		var mid := TAB_SIZE / 2.0
		draw_polyline(PackedVector2Array([mid + Vector2(4, -10), mid + Vector2(-4, 0), mid + Vector2(4, 10)]),
			Color(1, 1, 1, 0.85), 3.0)


# ---------------------------------------------------------------------------
# "Back to the airport": a card with the ways back (quickest first) and
# "Not yet". A way that would make you late is greyed out, but the
# quickest one is always offered, so you can never get stuck in the city.
#
#     var route := await _ReturnCard.ask(layer, routes, text)   # {} = not yet
# ---------------------------------------------------------------------------
class _ReturnCard extends Control:
	signal chosen(route: Dictionary)

	var routes: Array[Dictionary] = []
	var text := ""

	static func ask(layer: CanvasLayer, ways: Array[Dictionary], message: String) -> Dictionary:
		var card := _ReturnCard.new()
		card.routes = ways
		card.text = message
		layer.add_child(card)
		var route: Dictionary = await card.chosen
		card.queue_free()
		return route

	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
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
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(580, 0)
		var style := StyleBoxFlat.new()
		style.bg_color = TipCard.CARD
		style.set_corner_radius_all(36)
		style.border_color = TipCard.ACCENT
		style.border_width_top = 14
		style.content_margin_left = 34
		style.content_margin_right = 34
		style.content_margin_top = 28
		style.content_margin_bottom = 28
		panel.add_theme_stylebox_override("panel", style)
		center.add_child(panel)
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 14)
		panel.add_child(column)
		column.add_child(_label("Back to the airport", 38))
		column.add_child(_label(text, 25))
		for i in routes.size():
			var route: Dictionary = routes[i]
			var minutes: float = route.get("real_minutes", 0)
			var button := Button.new()
			button.text = "%s · about %s" % [route.get("name", ""), Layover.format_duration(minutes)]
			button.custom_minimum_size = Vector2(0, 84)
			if i > 0 and not Layover.can_fit(minutes):
				button.disabled = true
				button.text += "  (too slow now)"
			button.pressed.connect(func():
				AudioManager.play_sfx("ui_tap")
				chosen.emit(route))
			column.add_child(button)
		var later := Button.new()
		later.text = "Not yet"
		later.flat = true
		later.custom_minimum_size = Vector2(0, 72)
		later.pressed.connect(func():
			AudioManager.play_sfx("ui_tap")
			chosen.emit({}))
		column.add_child(later)

	func _label(value: String, font_size: int) -> Label:
		var label := Label.new()
		label.text = value
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 500
		label.add_theme_font_size_override("font_size", font_size)
		label.add_theme_color_override("font_color", TipCard.INK)
		return label
