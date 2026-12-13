# iso.gd
# ---------------------------------------------------------------------------
# Isometric maths and drawing helpers, shared by every isometric scene.
#
# The world is a grid of tiles. A tile is addressed by (gx, gy):
#   gx grows towards the bottom-RIGHT of the screen
#   gy grows towards the bottom-LEFT of the screen
# Tile (0, 0) is the top corner of the grid.
#
# Each tile is drawn as a 2:1 diamond (twice as wide as it is tall), 64x32
# pixels: the size in docs/city-guide.md, and the size of the TileMapLayer
# tiles in the city. Heights ("z") are in world pixels, pointing up.
#
# Godot's isometric TileMapLayer puts tile (0, 0) 32 pixels to the right of
# where these helpers do, so district scenes shift their tile layers 32
# pixels left (see district_base.tscn) and everything lines up.
# ---------------------------------------------------------------------------
class_name Iso
extends RefCounted

const TILE_W := 64.0
const TILE_H := 32.0
const HALF_W := TILE_W / 2.0
const HALF_H := TILE_H / 2.0


# Grid position (may be a fraction) -> world pixels, on the floor.
static func to_world(grid: Vector2) -> Vector2:
	return Vector2((grid.x - grid.y) * HALF_W, (grid.x + grid.y) * HALF_H)


# The world position of the CENTRE of a tile.
static func cell_center(cell: Vector2i) -> Vector2:
	return to_world(Vector2(cell) + Vector2(0.5, 0.5))


# World pixels -> grid position (the opposite of to_world).
static func to_grid(world: Vector2) -> Vector2:
	var a := world.x / HALF_W
	var b := world.y / HALF_H
	return Vector2((a + b) / 2.0, (b - a) / 2.0)


# World pixels -> the tile that contains that point on the floor.
static func to_cell(world: Vector2) -> Vector2i:
	var g := to_grid(world)
	return Vector2i(floori(g.x), floori(g.y))


# A point in grid space at height z, as world pixels.
static func point(gx: float, gy: float, z: float = 0.0) -> Vector2:
	return to_world(Vector2(gx, gy)) - Vector2(0.0, z)


# Draw a solid box that covers grid x from a0 to a1, grid y from b0 to b1,
# and height z0 to z1. Only the three faces we can see are drawn:
#   top, the face towards +gy (lower-left) and the face towards +gx (lower-right).
# `origin` shifts the whole box (useful inside a node: pass -own position).
static func draw_box(ci: CanvasItem, a0: float, b0: float, a1: float, b1: float,
		z0: float, z1: float, top: Color, left: Color, right: Color,
		origin := Vector2.ZERO) -> void:
	ci.draw_colored_polygon(PackedVector2Array([
		origin + point(a0, b1, z0), origin + point(a1, b1, z0),
		origin + point(a1, b1, z1), origin + point(a0, b1, z1)]), left)
	ci.draw_colored_polygon(PackedVector2Array([
		origin + point(a1, b0, z0), origin + point(a1, b1, z0),
		origin + point(a1, b1, z1), origin + point(a1, b0, z1)]), right)
	ci.draw_colored_polygon(PackedVector2Array([
		origin + point(a0, b0, z1), origin + point(a1, b0, z1),
		origin + point(a1, b1, z1), origin + point(a0, b1, z1)]), top)


# Draw only the edges of a box (a "wireframe"), e.g. for overhead bins.
static func draw_box_outline(ci: CanvasItem, a0: float, b0: float, a1: float, b1: float,
		z0: float, z1: float, color: Color, width := 2.0, origin := Vector2.ZERO) -> void:
	var bottom := PackedVector2Array([
		origin + point(a0, b0, z0), origin + point(a1, b0, z0),
		origin + point(a1, b1, z0), origin + point(a0, b1, z0), origin + point(a0, b0, z0)])
	var top := PackedVector2Array([
		origin + point(a0, b0, z1), origin + point(a1, b0, z1),
		origin + point(a1, b1, z1), origin + point(a0, b1, z1), origin + point(a0, b0, z1)])
	ci.draw_polyline(bottom, color, width, true)
	ci.draw_polyline(top, color, width, true)
	for i in 4:
		ci.draw_line(bottom[i], top[i], color, width, true)


# A flat diamond outline around one tile (used for tap markers, highlights).
static func diamond(cell: Vector2i, shrink := 0.0) -> PackedVector2Array:
	var s := shrink
	return PackedVector2Array([
		point(cell.x + s, cell.y + s), point(cell.x + 1 - s, cell.y + s),
		point(cell.x + 1 - s, cell.y + 1 - s), point(cell.x + s, cell.y + 1 - s)])


# An ellipse as a polygon (Godot has no draw_ellipse).
static func ellipse(center: Vector2, rx: float, ry: float, steps := 24) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps:
		var t := TAU * i / steps
		pts.append(center + Vector2(cos(t) * rx, sin(t) * ry))
	return pts
