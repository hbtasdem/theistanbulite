# iso.gd
# ---------------------------------------------------------------------------
# Isometric maths in one place (same as iso.js in the Phaser version).
#
# The map is a grid of tiles. A tile is addressed by (gx, gy), stored in a
# Vector2i as (x = gx, y = gy):
#   gx grows towards the bottom-RIGHT of the screen
#   gy grows towards the bottom-LEFT of the screen
# Tile (0, 0) is the top corner of the diamond-shaped map.
#
# Each tile is drawn as a 2:1 diamond, 64 px wide and 32 px tall.
# ---------------------------------------------------------------------------
class_name Iso
extends RefCounted

const TILE_W := 64.0
const TILE_H := 32.0
const HALF_W := TILE_W / 2.0   # 32
const HALF_H := TILE_H / 2.0   # 16

const MAP_SIZE := 14           # the map is 14 x 14 tiles


# Convert a point in grid space to world pixels.
# Grid coordinates can be fractions: (gx + 0.5, gy + 0.5) is a tile's centre.
static func grid_to_world(gx: float, gy: float) -> Vector2:
	return Vector2((gx - gy) * HALF_W, (gx + gy) * HALF_H)


# World pixel position of the CENTRE of a tile, on flat ground.
static func tile_center(cell: Vector2i) -> Vector2:
	return grid_to_world(cell.x + 0.5, cell.y + 0.5)


# Used when drawing a prop around its own anchor point.
# a = offset along gx, b = offset along gy (both in tiles), z = height in px.
# Returns the pixel offset from the anchor.
static func project(a: float, b: float, z: float = 0.0) -> Vector2:
	return Vector2((a - b) * HALF_W, (a + b) * HALF_H - z)


# Is a world point inside the diamond of a tile whose centre is `center`?
static func point_in_diamond(p: Vector2, center: Vector2) -> bool:
	return absf(p.x - center.x) / HALF_W + absf(p.y - center.y) / HALF_H <= 1.0
