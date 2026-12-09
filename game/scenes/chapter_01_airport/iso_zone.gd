# iso_zone.gd
# ---------------------------------------------------------------------------
# A small isometric placeholder zone, used by two scenes:
#   stay_in_airport.tscn  (kind = "airport")  the cozy airside story mode
#   into_the_city.tscn    (kind = "city")     later: Touristanbul, Galata Tower
#
# From here on, exploring is isometric: you see your character from above
# and tap the floor to walk there (GridWalker finds the way around things).
# The layover clock keeps running, and the phone sits at the edge.
#
# Each zone is a small grid of tiles with a few simple blocks on it (see
# _layout_airport() and _layout_city()). Blocks and people are sorted by
# their height on screen, so things in front are drawn in front.
# ---------------------------------------------------------------------------
extends Node2D

const HALL_SCENE := "res://scenes/chapter_01_airport/ist_hall.tscn"
const CHAPTER_0 := "res://scenes/chapter_00_plane/plane_cabin.tscn"
const GRID_SIZE := Vector2i(12, 12)
const TAP_MAX_MOVE := 24.0

## Which zone this is: "airport" or "city".
@export var kind := "airport"

var hud: ChapterHud
var phone: Phone
var avatar: Person
var walker: GridWalker
var grid := AStarGrid2D.new()

var _things: Node2D             # blocks and people, sorted by y
var _floor_a: Color             # the two floor tile colours (a checkerboard)
var _floor_b: Color
var _marker_cell := Vector2i(-1, -1)   # where the last tap was (a fading diamond)
var _marker_time := 0.0
var _touch_start := Vector2.ZERO


func _ready() -> void:
	# A soft daylight background behind everything (layer -1 = at the back).
	var sky := CanvasLayer.new()
	sky.layer = -1
	add_child(sky)
	var background := ColorRect.new()
	background.color = Color("d6e6f0") if kind == "city" else Color("ece7df")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.add_child(background)

	grid.region = Rect2i(Vector2i.ZERO, GRID_SIZE)
	grid.cell_size = Vector2(1, 1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()

	_things = Node2D.new()
	_things.y_sort_enabled = true   # lower on screen = drawn later (in front)
	add_child(_things)

	if kind == "city":
		_layout_city()
	else:
		_layout_airport()

	# You.
	avatar = Person.new()
	avatar.look = Person.look_from_avatar(GameState.data["avatar"])
	_things.add_child(avatar)
	walker = GridWalker.new()
	avatar.add_child(walker)
	walker.setup(grid, Vector2i(6, 7))   # start near the middle

	var camera := FollowCamera.new()
	camera.target = avatar
	camera.zoom = Vector2(1.275, 1.275)   # tiles are 64x32: this shows about as much as before
	# Let the camera show the whole floor plus some space around it.
	var left := Iso.point(0, GRID_SIZE.y).x
	var right := Iso.point(GRID_SIZE.x, 0).x
	var top := Iso.point(0, 0).y
	var bottom := Iso.point(GRID_SIZE.x, GRID_SIZE.y).y
	camera.bounds = Rect2(left - 100, top - 270, right - left + 200, bottom - top + 400)
	add_child(camera)
	camera.make_current()

	_build_ui()
	Layover.running = true
	Layover.time_short.connect(func(): hud.show_toast("Time to head to your gate. Plenty of time if you go now!", 4.0))


func _exit_tree() -> void:
	Layover.running = false


# --- The two zones ----------------------------------------------------------------

# Airside: a calm gate area with seats, a café and a big yellow sign.
func _layout_airport() -> void:
	_floor_a = Color("e9e4dc")
	_floor_b = Color("e1dbd1")
	# Rows of gate seats.
	for row in [3, 5]:
		_block(Rect2i(5, row, 5, 1), 10.0, Color("5e6e8c"))
	# A café counter and a shop.
	_block(Rect2i(0, 0, 3, 1), 27.0, Color("b9876a"))
	_block(Rect2i(9, 8, 3, 3), 47.0, Color("2f4b7c"))
	# The yellow gate sign on a post.
	_block(Rect2i(10, 1, 1, 1), 73.0, Color("ffc20e"))
	# A few plants.
	_block(Rect2i(0, 6, 1, 1), 20.0, Color("6f9f5a"))
	_block(Rect2i(4, 11, 1, 1), 20.0, Color("6f9f5a"))
	_traveler(Vector2i(7, 2))
	_traveler(Vector2i(3, 4))


# The city: a cobbled street with pastel houses, and a round stone tower
# in the distance (Galata Tower comes later).
func _layout_city() -> void:
	_floor_a = Color("d9cfc0")
	_floor_b = Color("cfc4b3")
	_block(Rect2i(0, 0, 3, 3), 60.0, Color("e6b99c"))
	_block(Rect2i(4, 0, 3, 2), 73.0, Color("f2dcc8"))
	_block(Rect2i(8, 0, 4, 2), 53.0, Color("e8d9a8"))
	_block(Rect2i(0, 5, 2, 3), 47.0, Color("dfe3e6"))
	_block(Rect2i(9, 5, 3, 3), 107.0, Color("b8a48c"))   # the stone tower
	_block(Rect2i(6, 9, 1, 1), 20.0, Color("6f9f5a"))    # a street tree
	_traveler(Vector2i(5, 4))
	_traveler(Vector2i(8, 9))


# A solid box on the grid that you can't walk through.
func _block(cells: Rect2i, height: float, color: Color) -> void:
	for x in range(cells.position.x, cells.end.x):
		for y in range(cells.position.y, cells.end.y):
			grid.set_point_solid(Vector2i(x, y))
	var box := IsoBlock.new()
	box.cells = cells
	box.height = height
	box.color = color
	_things.add_child(box)


# A calm greybox person standing somewhere (also an obstacle).
func _traveler(cell: Vector2i) -> void:
	grid.set_point_solid(cell)
	var person := Person.new()
	person.look = {
		"skin": Person.SKIN_TONES[(cell.x * 3 + cell.y) % Person.SKIN_TONES.size()],
		"hair": Person.HAIR_COLORS[(cell.x + cell.y) % 4],
		"top": Color.from_hsv(float(cell.x * 7 % 10) / 10.0, 0.3, 0.7),
	}
	person.position = Iso.cell_center(cell)
	_things.add_child(person)


# --- Screen UI: HUD, buttons, phone --------------------------------------------------

func _build_ui() -> void:
	hud = ChapterHud.new()
	add_child(hud)
	if kind == "city":
		hud.set_goal("Into the city: coming soon. Touristanbul and Galata Tower are next!")
	else:
		hud.set_goal("Stay in the airport: coming soon. A cozy airside story is next!")
	hud.show_toast("Tap the floor to walk around.")

	# Testing buttons at the bottom.
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	hud.column.add_child(buttons)
	buttons.add_child(_button("Back to the hall", _on_back_to_hall))
	buttons.add_child(_button("Replay from the plane", _on_replay))

	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	phone = preload("res://ui/phone/phone.tscn").instantiate()
	layer.add_child(phone)
	phone.set_app(TicketScannerApp.new())   # shows your boarding pass
	phone.peek()


func _button(text: String, on_press: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0, 96)
	button.add_theme_font_size_override("font_size", 26)
	button.pressed.connect(on_press)
	return button


# Back to the yellow signs, to choose again (the clock keeps its time).
func _on_back_to_hall() -> void:
	GameState.data["chapter_01_step"] = "signs"
	GameState.save_game()
	SceneRouter.change_scene(HALL_SCENE)


# Start over from the plane: resets Chapter 0 and 1 (your look is kept).
func _on_replay() -> void:
	GameState.data["chapter_00_step"] = "landing"
	GameState.data["chapter_00_freshened"] = false
	GameState.data["chapter_01_step"] = "bridge"
	GameState.data["current_chapter"] = 0
	GameState.data["seen_tips"] = []
	Layover.reset()
	GameState.save_game()
	SceneRouter.change_scene(CHAPTER_0)


# --- Floor and taps ----------------------------------------------------------------

func _process(delta: float) -> void:
	_marker_time = maxf(0.0, _marker_time - delta)
	queue_redraw()


func _draw() -> void:
	# The floor: a checkerboard of diamonds.
	for x in GRID_SIZE.x:
		for y in GRID_SIZE.y:
			draw_colored_polygon(Iso.diamond(Vector2i(x, y)), _floor_a if (x + y) % 2 == 0 else _floor_b)
	# The two front edges of the floor, so it reads as a raised platform.
	var w := float(GRID_SIZE.x)
	var h := float(GRID_SIZE.y)
	var edge := Vector2(0, 16)
	draw_colored_polygon(PackedVector2Array([Iso.point(0, h), Iso.point(w, h),
		Iso.point(w, h) + edge, Iso.point(0, h) + edge]), _floor_a.darkened(0.2))
	draw_colored_polygon(PackedVector2Array([Iso.point(w, 0), Iso.point(w, h),
		Iso.point(w, h) + edge, Iso.point(w, 0) + edge]), _floor_a.darkened(0.3))
	# Where you tapped: a soft diamond that fades.
	if _marker_time > 0.0:
		var outline := Iso.diamond(_marker_cell, 0.1)
		outline.append(outline[0])
		draw_polyline(outline, Color(1.0, 0.82, 0.4, _marker_time), 4.0, true)


func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if touch.pressed:
		_touch_start = touch.position
		return
	if touch.position.distance_to(_touch_start) > TAP_MAX_MOVE or phone.covers(touch.position):
		return
	# Screen point -> world point -> tile.
	var world := get_canvas_transform().affine_inverse() * touch.position
	var cell := Iso.to_cell(world)
	if walker.walk_to(cell):
		_marker_cell = cell
		_marker_time = 1.0


# ---------------------------------------------------------------------------
# A solid block on the grid, drawn with Iso.draw_box. Its position is its
# front corner on the floor, so y-sorting puts it behind things in front.
# ---------------------------------------------------------------------------
class IsoBlock extends Node2D:
	var cells: Rect2i
	var height := 40.0
	var color := Color.WHITE

	func _ready() -> void:
		position = Iso.point(cells.end.x, cells.end.y)   # the front corner

	func _draw() -> void:
		Iso.draw_box(self, cells.position.x, cells.position.y, cells.end.x, cells.end.y,
			0.0, height, color.lightened(0.15), color.darkened(0.1), color.darkened(0.25), -position)
