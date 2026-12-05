# cabin_overhead.gd
# ---------------------------------------------------------------------------
# Draws what is IN FRONT of the people and seats: the low cut-away near
# walls, the door, and the overhead bins (as see-through outlines, so they
# never hide anyone).
# ---------------------------------------------------------------------------
class_name CabinOverhead
extends Node2D

const L := CabinLayout.LENGTH
const W := CabinLayout.WIDTH

const WALL_TOP := Color("b9afa3")
const WALL_SIDE := Color("8e8496")
const DOOR := Color("c25b4a")
const BIN_LINE := Color(1, 1, 1, 0.32)
const BIN_FILL := Color(1, 1, 1, 0.05)
const BIN_HIGHLIGHT := Color(1.0, 0.82, 0.4, 0.9)

# The bins hang over these groups of columns (port, middle, starboard).
const BIN_GROUPS: Array[Vector2] = [Vector2(0, 2), Vector2(3, 7), Vector2(8, 10)]

var door_open := false:
	set(value):
		door_open = value
		queue_redraw()

var bin_highlighted := false:
	set(value):
		bin_highlighted = value
		queue_redraw()


func _draw() -> void:
	var low := CabinLayout.LOW_WALL
	var door_a := float(CabinLayout.DOOR.x)

	# Near side wall (gy = W), with a gap for the door.
	_low_wall_along_gx(0, door_a, low)
	_low_wall_along_gx(door_a + 1, L, low)
	# Near back wall (gx = L).
	Iso.draw_box(self, L, 0, L + 0.2, W + 0.2, 0, low, WALL_TOP, WALL_SIDE, WALL_SIDE.darkened(0.1))

	# The door: closed = a red panel across the gap, open = just a frame.
	if not door_open:
		Iso.draw_box(self, door_a, W, door_a + 1, W + 0.2, 0, low + 30, DOOR, DOOR.darkened(0.15), DOOR.darkened(0.25))
	var frame := Color(WALL_SIDE, 0.8)
	draw_line(Iso.point(door_a, W + 0.1), Iso.point(door_a, W + 0.1, 150), frame, 4.0)
	draw_line(Iso.point(door_a + 1, W + 0.1), Iso.point(door_a + 1, W + 0.1, 150), frame, 4.0)
	draw_line(Iso.point(door_a, W + 0.1, 150), Iso.point(door_a + 1, W + 0.1, 150), frame, 4.0)

	# Overhead bins over every seat row.
	for row in CabinLayout.ROW_COUNT:
		var gx := float(CabinLayout.FIRST_ROW + row)
		for group in BIN_GROUPS:
			_bin(gx, group.x, gx + 1, group.y, BIN_LINE)

	# The player's bin, glowing when it's hinted.
	if bin_highlighted:
		var a := float(CabinLayout.PLAYER_SEAT.x)
		_bin(a, BIN_GROUPS[0].x, a + 1, BIN_GROUPS[0].y, BIN_HIGHLIGHT, 4.0)


func _low_wall_along_gx(a0: float, a1: float, height: float) -> void:
	Iso.draw_box(self, a0, W, a1, W + 0.2, 0, height, WALL_TOP, WALL_SIDE, WALL_SIDE.darkened(0.1))


func _bin(a0: float, b0: float, a1: float, b1: float, color: Color, width := 2.0) -> void:
	var z0 := CabinLayout.BIN_BOTTOM
	var z1 := CabinLayout.BIN_TOP
	draw_colored_polygon(PackedVector2Array([
		Iso.point(a0, b1, z0), Iso.point(a1, b1, z0), Iso.point(a1, b1, z1), Iso.point(a0, b1, z1)]), BIN_FILL)
	Iso.draw_box_outline(self, a0 + 0.04, b0 + 0.04, a1 - 0.04, b1 - 0.04, z0, z1, color, width)


# The world point at the front of the player's bin (for its tap area).
static func player_bin_point() -> Vector2:
	var a := CabinLayout.PLAYER_SEAT.x + 0.5
	return Iso.point(a, BIN_GROUPS[0].y, (CabinLayout.BIN_BOTTOM + CabinLayout.BIN_TOP) / 2.0)
