# cabin_layout.gd
# ---------------------------------------------------------------------------
# WHERE everything is in the plane cabin, as tile coordinates, plus the
# walking grid used for pathfinding. No drawing happens here.
#
# The cabin seen from above (gx = along the plane, gy = across it):
#
#            gy: 0  1  2  3  4  5  6  7  8  9      (10 = near wall)
#   gx 0  front  .  .  .  G  G  G  G  .  P  .      G = galley counters
#   gx 1  galley .  .  .  .  .  .  .  .  .  .   D  D = door → jet bridge
#   gx 2  row    s  s  A  s  s  s  s  |  s  s      A = attendant (Elif)
#   gx 3  row    s  s  |  s  s  s  s  |  s  s      s = seat,  | = aisle
#   gx 4  row    s  s  P  s  s  s  s  |  s  s      P = standing passenger
#   ...   (8 seat rows, gx 2..9)
#   gx 7  row    s  s  P  s  s  s  s  |  s  s
#   gx 9  row    ME _  |  s  s  s  s  |  s  s      ME = player's window seat
#   gx 10 rear   .  .  .  .  .  P  .  .  .  .         _ = empty seat beside it
#   gx 11 rear   L  L  .  .  .  .  .  .  L  L      L = lavatories
#
# On screen, gx runs to the lower-right and gy to the lower-left, so the
# front of the plane is at the top-left and the windows (gy = 0) are on the
# far wall at the top-right. The door is on the near wall, so the walk out
# over the jet bridge comes towards the camera.
# ---------------------------------------------------------------------------
class_name CabinLayout
extends RefCounted

const LENGTH := 12               # tiles along the plane (gx 0..11)
const WIDTH := 10                # tiles across the plane (gy 0..9)
const FIRST_ROW := 2             # gx of the first seat row
const ROW_COUNT := 8             # seat rows gx 2..9
const AISLES: Array[int] = [2, 7]
const SEAT_COLUMNS: Array[int] = [0, 1, 3, 4, 5, 6, 8, 9]   # 2-4-2 seating

const PLAYER_SEAT := Vector2i(9, 0)    # window seat near the back
const BESIDE_SEAT := Vector2i(9, 1)    # the empty seat next to it
const ATTENDANT := Vector2i(2, 2)      # front of the left aisle
const STANDING: Array[Vector2i] = [Vector2i(7, 2), Vector2i(4, 2), Vector2i(10, 5), Vector2i(0, 8)]
const GALLEY: Array[Vector2i] = [Vector2i(0, 3), Vector2i(0, 4), Vector2i(0, 5), Vector2i(0, 6)]
const LAVATORIES: Array[Vector2i] = [Vector2i(11, 0), Vector2i(11, 1), Vector2i(11, 8), Vector2i(11, 9)]

const DOOR := Vector2i(1, WIDTH)                 # the doorway in the near wall
const BRIDGE_LENGTH := 6
const BRIDGE_END := Vector2i(1, WIDTH + BRIDGE_LENGTH)

# Wall heights in world pixels.
const WALL_HEIGHT := 175.0       # the far walls (full height)
const LOW_WALL := 18.0           # the cut-away near walls
const BIN_BOTTOM := 120.0        # overhead bins hang between these heights
const BIN_TOP := 165.0

var grid := AStarGrid2D.new()


func _init() -> void:
	# The grid covers the cabin plus the jet bridge.
	grid.region = Rect2i(0, 0, LENGTH, BRIDGE_END.y + 1)
	grid.cell_size = Vector2(1, 1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER   # aisles: no corner cutting
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()

	# Start with everything blocked, then open up the floor.
	grid.fill_solid_region(grid.region, true)
	for gx in LENGTH:
		for gy in WIDTH:
			grid.set_point_solid(Vector2i(gx, gy), false)

	# Furniture and people are obstacles.
	for cell in seat_cells():
		grid.set_point_solid(cell, true)
	for cell in GALLEY + LAVATORIES + STANDING + [ATTENDANT]:
		grid.set_point_solid(cell, true)

	# The player's own seat and the empty one beside it can be walked on,
	# so the player can get out into the aisle.
	grid.set_point_solid(PLAYER_SEAT, false)
	grid.set_point_solid(BESIDE_SEAT, false)


# Every seat in the cabin.
func seat_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for row in ROW_COUNT:
		for column in SEAT_COLUMNS:
			cells.append(Vector2i(FIRST_ROW + row, column))
	return cells


# Open (or close) the door and the jet bridge for walking.
func set_door_open(open: bool) -> void:
	for gy in range(DOOR.y, BRIDGE_END.y + 1):
		grid.set_point_solid(Vector2i(DOOR.x, gy), not open)


func is_walkable(cell: Vector2i) -> bool:
	return grid.is_in_boundsv(cell) and not grid.is_point_solid(cell)


# The walkable tiles right next to `cell` (up, down, left, right).
func walkable_neighbours(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for step in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if is_walkable(cell + step):
			result.append(cell + step)
	return result


# The walkable tile closest to `cell` (itself if it's walkable), searching up
# to 2 tiles away. Used when the player taps a seat or a wall: we walk to the
# nearest spot instead of ignoring the tap. Returns `fallback` if none found.
func nearest_walkable(cell: Vector2i, fallback: Vector2i) -> Vector2i:
	var best := fallback
	var best_distance := INF
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			var candidate := cell + Vector2i(dx, dy)
			var distance := Vector2(dx, dy).length()
			if is_walkable(candidate) and distance < best_distance:
				best = candidate
				best_distance = distance
	return best


# The world area worth showing (used to keep the camera in bounds).
func world_bounds() -> Rect2:
	var rect := Rect2(Iso.point(0, 0, WALL_HEIGHT), Vector2.ZERO)
	for corner in [Iso.point(LENGTH, 0), Iso.point(0, WIDTH), Iso.point(LENGTH, WIDTH),
			Iso.point(DOOR.x + 1, BRIDGE_END.y + 1), Iso.point(DOOR.x, BRIDGE_END.y + 1)]:
		rect = rect.expand(corner)
	return rect.grow(140)
