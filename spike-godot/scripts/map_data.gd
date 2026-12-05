# map_data.gd
# ---------------------------------------------------------------------------
# The layout of the Galata Tower square: which tile is plaza, water or street,
# where the buildings and props stand, and which tiles can be walked on.
# No drawing happens here, only data (same layout as map.js in Phaser).
#
# Pathfinding uses Godot's built-in AStarGrid2D: we tell it which tiles are
# "solid" (water, buildings, props) and it finds the shortest route.
# ---------------------------------------------------------------------------
class_name MapData
extends RefCounted

enum Tile { PLAZA, WATER, STREET }

const SIZE := Iso.MAP_SIZE

# ---- Things that stand on the map -------------------------------------------
# A footprint is a Rect2i of tiles: position = its top tile (gx, gy),
# size = how many tiles along gx and along gy.

var tower := Rect2i(6, 6, 2, 2)

var houses := [
	{ "rect": Rect2i(3, 0, 2, 2), "wall": 0xf1e3c6, "tea_house": false },   # cream
	{ "rect": Rect2i(6, 0, 2, 2), "wall": 0xeab3ae, "tea_house": false },   # soft pink
	{ "rect": Rect2i(10, 0, 2, 2), "wall": 0xa9c7dc, "tea_house": false },  # pale blue
	{ "rect": Rect2i(12, 3, 2, 2), "wall": 0xe0a54f, "tea_house": false },  # ochre
	{ "rect": Rect2i(12, 8, 2, 2), "wall": 0xf3dca6, "tea_house": true },   # tea house
]

var simit_cart := Vector2i(4, 9)
var tea_tables: Array[Vector2i] = [Vector2i(11, 11), Vector2i(13, 11)]
var avatar_start := Vector2i(9, 12)

# tiles[gy][gx] = { "type": Tile, "h": how many px the tile is raised }
var tiles := []

var astar := AStarGrid2D.new()


func _init() -> void:
	# ---- Tiles ----
	for gy in SIZE:
		var row := []
		for gx in SIZE:
			var type := Tile.PLAZA
			var h := 0.0

			if gx <= 1:
				# The Golden Horn runs along the top-left edge (first two columns).
				type = Tile.WATER
			elif (gx == 8 or gx == 9) and gy <= 3:
				# A narrow street climbs away from the square at the back.
				# Each tile is a little higher than the one in front of it.
				type = Tile.STREET
				h = (4 - gy) * 4.0

			row.append({ "type": type, "h": h })
		tiles.append(row)

	# ---- Pathfinding grid ----
	astar.region = Rect2i(0, 0, SIZE, SIZE)
	# 8 directions, but a diagonal step is only allowed if both tiles beside it
	# are free, so walkers never squeeze between two corners.
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	# "Octile" distance: a diagonal step costs about 1.41, a straight one 1.
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()

	# ---- Blocked tiles: water, buildings and props ----
	for gy in SIZE:
		for gx in SIZE:
			if tiles[gy][gx].type == Tile.WATER:
				astar.set_point_solid(Vector2i(gx, gy))

	_block_area(tower)
	for house in houses:
		_block_area(house.rect)
	_block_area(Rect2i(simit_cart, Vector2i.ONE))
	for table in tea_tables:
		_block_area(Rect2i(table, Vector2i.ONE))


func _block_area(area: Rect2i) -> void:
	astar.fill_solid_region(area, true)


# ---- Small helpers the rest of the game uses ----------------------------------

func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < SIZE and cell.y < SIZE


func is_walkable(cell: Vector2i) -> bool:
	return in_bounds(cell) and not astar.is_point_solid(cell)


func height_at(cell: Vector2i) -> float:
	return tiles[cell.y][cell.x].h if in_bounds(cell) else 0.0


func type_at(cell: Vector2i) -> Tile:
	return tiles[cell.y][cell.x].type


# True if `cell` touches the area (including diagonally) but is not inside it.
func is_next_to(cell: Vector2i, area: Rect2i) -> bool:
	return area.grow(1).has_point(cell) and not area.has_point(cell)


# The tiles from `from` to `to` (both included), or an empty array if the
# goal cannot be reached.
func find_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	if not is_walkable(to):
		return []
	return astar.get_id_path(from, to)
