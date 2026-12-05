# cabin_floor.gd
# ---------------------------------------------------------------------------
# Draws everything that is BEHIND the people and seats: the floor slab,
# the aisle carpets, the two far walls with their windows, and the jet bridge.
# Also shows a small marker where the player tapped to walk.
#
# Greybox: flat colours and simple shapes only. Real art comes later.
# ---------------------------------------------------------------------------
class_name CabinFloor
extends Node2D

const L := CabinLayout.LENGTH
const W := CabinLayout.WIDTH
const H := CabinLayout.WALL_HEIGHT

const FLOOR := Color("cfc6b8")
const GALLEY_FLOOR := Color("e3ddd2")
const CARPET := Color("8c7fa0")
const SLAB_LEFT := Color("6e6478")
const SLAB_RIGHT := Color("5a5164")
const GRID_LINE := Color(0, 0, 0, 0.06)
const WALL := Color("ede7dd")
const WALL_TOP := Color("b9afa3")
const WINDOW := Color("f4c27a")
const WINDOW_FRAME := Color("b9afa3")
const BRIDGE_FLOOR := Color("a9a3b3")
const MARKER := Color(1.0, 0.93, 0.7)

var _marker_cell := Vector2i.ZERO
var _marker_time := 0.0    # counts down from 1 while the marker is visible


# Flash a diamond on the tile the player is walking to.
func show_tap_marker(cell: Vector2i) -> void:
	_marker_cell = cell
	_marker_time = 1.0


func _process(delta: float) -> void:
	if _marker_time > 0.0:
		_marker_time = maxf(0.0, _marker_time - delta * 1.5)
		queue_redraw()


func _draw() -> void:
	# The floor slab: a thick box, so the cut-away looks like a dollhouse.
	Iso.draw_box(self, 0, 0, L, W, -26, 0, FLOOR, SLAB_LEFT, SLAB_RIGHT)
	_draw_bridge()

	# Front and rear galleys get a lighter floor, the aisles get carpet.
	_floor_strip(0, 0, 2, W, GALLEY_FLOOR)
	_floor_strip(L - 2, 0, L, W, GALLEY_FLOOR)
	for gy in CabinLayout.AISLES:
		_floor_strip(CabinLayout.FIRST_ROW, gy + 0.1, L - 2, gy + 0.9, CARPET)

	# Faint tile lines: handy while building the greybox.
	for gx in L + 1:
		draw_line(Iso.point(gx, 0), Iso.point(gx, W), GRID_LINE, 1.0)
	for gy in W + 1:
		draw_line(Iso.point(0, gy), Iso.point(L, gy), GRID_LINE, 1.0)

	_draw_far_walls()

	if _marker_time > 0.0:
		var color := MARKER
		color.a = _marker_time
		var shape := Iso.diamond(_marker_cell, 0.15)
		shape.append(shape[0])
		draw_polyline(shape, color, 4.0, true)


func _floor_strip(a0: float, b0: float, a1: float, b1: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Iso.point(a0, b0), Iso.point(a1, b0), Iso.point(a1, b1), Iso.point(a0, b1)]), color)


# The front wall (gx = 0) and the window wall (gy = 0). We look at their
# inside faces, because the roof and the near walls are cut away.
func _draw_far_walls() -> void:
	# Window wall, along the plane.
	draw_colored_polygon(PackedVector2Array([
		Iso.point(0, 0), Iso.point(L, 0), Iso.point(L, 0, H), Iso.point(0, 0, H)]), WALL)
	# Front wall, across the plane (a little darker: it faces another way).
	draw_colored_polygon(PackedVector2Array([
		Iso.point(0, 0), Iso.point(0, W), Iso.point(0, W, H), Iso.point(0, 0, H)]), WALL.darkened(0.08))

	# A thin cap on top of the walls, so they read as cut-through walls.
	draw_colored_polygon(PackedVector2Array([
		Iso.point(0, 0, H), Iso.point(L, 0, H), Iso.point(L, -0.2, H), Iso.point(-0.2, -0.2, H)]), WALL_TOP)
	draw_colored_polygon(PackedVector2Array([
		Iso.point(0, 0, H), Iso.point(-0.2, -0.2, H), Iso.point(-0.2, W, H), Iso.point(0, W, H)]), WALL_TOP)

	# One window per seat row, glowing with golden-hour light.
	for gx in range(CabinLayout.FIRST_ROW, CabinLayout.FIRST_ROW + CabinLayout.ROW_COUNT):
		var window := PackedVector2Array([
			Iso.point(gx + 0.3, 0, 74), Iso.point(gx + 0.7, 0, 74),
			Iso.point(gx + 0.7, 0, 118), Iso.point(gx + 0.3, 0, 118)])
		draw_colored_polygon(window, WINDOW)
		window.append(window[0])
		draw_polyline(window, WINDOW_FRAME, 4.0, true)


# The world point at the centre of the player's window (for its tap area).
static func player_window_point() -> Vector2:
	return Iso.point(CabinLayout.PLAYER_SEAT.x + 0.5, 0, 96)


# The jet bridge: a corridor from the door towards the camera, with low
# glass sides. It's nearer to the camera than the cabin floor, so it's
# drawn right after the floor slab.
func _draw_bridge() -> void:
	var a := float(CabinLayout.DOOR.x)
	var b0 := float(W)
	var b1 := float(CabinLayout.BRIDGE_END.y + 1)
	Iso.draw_box(self, a - 0.15, b0, a + 1.15, b1, -26, 0, BRIDGE_FLOOR, SLAB_LEFT, SLAB_RIGHT)
	# The far glass side (on the -gx side).
	draw_colored_polygon(PackedVector2Array([
		Iso.point(a - 0.15, b0), Iso.point(a - 0.15, b1),
		Iso.point(a - 0.15, b1, 90), Iso.point(a - 0.15, b0, 90)]), Color(0.75, 0.82, 0.9, 0.35))
	# A warm glow at the end: the terminal.
	draw_colored_polygon(PackedVector2Array([
		Iso.point(a - 0.15, b1), Iso.point(a + 1.15, b1),
		Iso.point(a + 1.15, b1, 120), Iso.point(a - 0.15, b1, 120)]), Color(1.0, 0.86, 0.6, 0.55))
