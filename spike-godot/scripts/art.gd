# art.gd
# ---------------------------------------------------------------------------
# All the artwork, drawn with code (no image files). It is a port of draw.js
# from the Phaser spike, with the same shapes, sizes and colours.
#
# Each draw_... function draws into a Pen (see pen.gd) around (0, 0), which is
# the point where the thing touches the ground (its "anchor"). A Drawing node
# (drawing.gd) shows the result at the node's position.
#
# Light: it is golden hour and the sun is low on the LEFT, so faces turned to
# the left are bright, faces turned to the right are in shade, and shadows
# fall to the bottom-right.
# ---------------------------------------------------------------------------
class_name Art
extends RefCounted

const QUAY_DEPTH := 18.0          # how thick the edges of the square look

const TOWER_WALL_TOP := 192.0     # height of the tower's walls (px)
const TOWER_TIP := 262.0          # height of the tip of its roof

const HOUSE_WALL_HEIGHT := 56.0
const HOUSE_ROOF_HEIGHT := 30.0

# Cat colours: body, dark details, light details.
const CAT_COLOURS := [
	{ "body": 0xe08a3c, "dark": 0xb5651f, "light": 0xf5d0a0 },   # ginger
	{ "body": 0x9b958c, "dark": 0x6e6a63, "light": 0xd8d3ca },   # grey tabby
	{ "body": 0x2c2a2e, "dark": 0x1c1b1e, "light": 0xf2efe8 },   # black and white
]

# Gradients: [position 0..1, colour]
const SKY_STOPS := [
	[0.0, 0x5d6aa6],    # dusky blue at the top
	[0.3, 0xb886a8],    # lavender pink
	[0.55, 0xf2a27a],   # peach
	[0.8, 0xffcb7d],    # gold
	[1.0, 0xffe2a6],    # pale gold at the horizon
]

const SEA_STOPS := [
	[0.0, 0xe4bc90],    # golden haze at the horizon
	[0.12, 0xa3b1b6],
	[0.45, 0x5a88a9],
	[1.0, 0x3d6f95],
]


# ---- Colour helpers ------------------------------------------------------------

# A colour from a hex number like 0xd2693f (the same numbers as in Phaser).
static func rgb(hex: int, alpha: float = 1.0) -> Color:
	return Color(((hex >> 16) & 255) / 255.0, ((hex >> 8) & 255) / 255.0, (hex & 255) / 255.0, alpha)


# Make a colour brighter (f > 1) or darker (f < 1).
static func shade(col: Color, f: float) -> Color:
	return Color(minf(col.r * f, 1.0), minf(col.g * f, 1.0), minf(col.b * f, 1.0), col.a)


# Blend colour a towards colour b (t = 0 gives a, t = 1 gives b).
static func mix(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, t)


# A vertical gradient texture (4 x 256 px, stretched where it is used).
static func gradient_texture(stops: Array) -> GradientTexture2D:
	var offsets := PackedFloat32Array()
	var colours := PackedColorArray()
	for stop in stops:
		offsets.append(stop[0])
		colours.append(rgb(stop[1]))

	var gradient := Gradient.new()
	gradient.offsets = offsets
	gradient.colors = colours

	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 4
	texture.height = 256
	texture.fill_from = Vector2(0, 0)   # top...
	texture.fill_to = Vector2(0, 1)     # ...to bottom
	return texture


# ---- Small shape helpers ----------------------------------------------------------

# Shortcut for Iso.project: a point a tiles along gx, b along gy, z px up.
static func P(a: float, b: float, z: float = 0.0) -> Vector2:
	return Iso.project(a, b, z)


# The smallest convex shape around a set of points ("rubber band").
# Used so each shadow is ONE shape and never darkens twice where parts overlap.
static func convex_hull(pts) -> PackedVector2Array:
	var hull := Geometry2D.convex_hull(PackedVector2Array(pts))
	if hull.size() > 1 and hull[0] == hull[hull.size() - 1]:
		hull.remove_at(hull.size() - 1)   # Godot repeats the first point at the end
	return hull


# Where the shadow of a point `z` px above the ground lands (offset in px).
static func shadow_offset(z: float) -> Vector2:
	return Vector2(z * 0.8, z * 0.26)


# Half-height of an ellipse of radii (rx, ry) at horizontal offset x.
static func _ellipse_y(x: float, rx: float, ry: float) -> float:
	return ry * sqrt(maxf(0.0, 1.0 - pow(x / rx, 2)))


# An upright isometric cylinder centred at (cx, cy), from height z0 to z1.
# Drawn as thin vertical strips so it can be shaded from light (left)
# to dark (right), which makes it look round.
static func cylinder(pen: Pen, cx: float, cy: float, rx: float, ry: float, z0: float, z1: float, col: Color, strips: int = 24) -> void:
	for i in strips:
		var x0 := -rx + 2.0 * rx * i / strips
		var x1 := -rx + 2.0 * rx * (i + 1) / strips
		var e0 := _ellipse_y(x0, rx, ry)
		var e1 := _ellipse_y(x1, rx, ry)
		var t := (i + 0.5) / strips   # 0 = left edge, 1 = right edge

		pen.poly(shade(col, 1.12 - 0.42 * t), [
			Vector2(cx + x0, cy - z1 + e0),
			Vector2(cx + x1 + 0.6, cy - z1 + e1),   # +0.6 hides hairline gaps
			Vector2(cx + x1 + 0.6, cy - z0 + e1),
			Vector2(cx + x0, cy - z0 + e0),
		])

	# Flat top.
	pen.ellipse(shade(col, 1.06), cx, cy - z1, rx * 2.0, ry * 2.0)


# A cone sitting on an ellipse at height z0, with its tip at height z1.
static func cone(pen: Pen, rx: float, ry: float, z0: float, z1: float, col: Color, strips: int = 24) -> void:
	for i in strips:
		var x0 := -rx + 2.0 * rx * i / strips
		var x1 := -rx + 2.0 * rx * (i + 1) / strips
		var t := (i + 0.5) / strips

		pen.triangle(shade(col, 1.3 - 0.55 * t),
			Vector2(x0, -z0 + _ellipse_y(x0, rx, ry)),
			Vector2(x1 + 0.6, -z0 + _ellipse_y(x1, rx, ry)),
			Vector2(0, -z1))


# A box standing on the ground: a0..a1 along gx, b0..b1 along gy (in tiles),
# from height z0 to z1. Only the three visible faces are drawn.
static func box(pen: Pen, a0: float, a1: float, b0: float, b1: float, z0: float, z1: float, col: Color) -> void:
	# Left face (faces bottom-left, in the sun)
	pen.poly(col, [P(a0, b1, z0), P(a1, b1, z0), P(a1, b1, z1), P(a0, b1, z1)])
	# Right face (faces bottom-right, in shade)
	pen.poly(shade(col, 0.75), [P(a1, b1, z0), P(a1, b0, z0), P(a1, b0, z1), P(a1, b1, z1)])
	# Top
	pen.poly(shade(col, 1.1), [P(a0, b0, z1), P(a1, b0, z1), P(a1, b1, z1), P(a0, b1, z1)])


# ---- Ground ----------------------------------------------------------------------

# Draws every tile of the map, the quay edge and the long evening shadows.
static func draw_ground(pen: Pen, map: MapData) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1348   # same seed = the same cobblestones every time
	var n := MapData.SIZE

	# Draw from the back of the map to the front, so nearer tiles
	# (and the sides of raised tiles) cover the ones behind them.
	for sum in range(0, (n - 1) * 2 + 1):
		for gx in n:
			var gy := sum - gx
			if gy >= 0 and gy < n:
				_draw_tile(pen, map, gx, gy, rng)

	_draw_static_shadows(pen, map)


static func _draw_tile(pen: Pen, map: MapData, gx: int, gy: int, rng: RandomNumberGenerator) -> void:
	var n := MapData.SIZE
	var cell := Vector2i(gx, gy)
	var type := map.type_at(cell)
	var h := map.height_at(cell)
	var c := Iso.tile_center(cell)
	var cy := c.y - h

	var top := Vector2(c.x, cy - Iso.HALF_H)
	var right := Vector2(c.x + Iso.HALF_W, cy)
	var bottom := Vector2(c.x, cy + Iso.HALF_H)
	var left := Vector2(c.x - Iso.HALF_W, cy)
	var diamond := [top, right, bottom, left]

	# Tiles nearer the sun (left side of the map) are a touch brighter.
	var sunlight := 1.0 + 0.05 * (gy - gx) / float(n)

	# --- Side faces: raised street tiles and the front edges of the square ---
	var on_front_edge := gx == n - 1 or gy == n - 1
	var drop := h + (QUAY_DEPTH if on_front_edge else 0.0)

	if drop > 0:
		var face := rgb(0xa89379)                     # quay stone
		if type == MapData.Tile.WATER:
			face = rgb(0x2f6489)
		if type == MapData.Tile.STREET:
			face = rgb(0x7f7266)

		var down := Vector2(0, drop)
		pen.poly(face, [left, bottom, bottom + down, left + down])
		pen.poly(shade(face, 0.75), [bottom, right, right + down, bottom + down])

		# A mortar line across the quay walls.
		if on_front_edge and type == MapData.Tile.PLAZA:
			var half := Vector2(0, drop * 0.5)
			pen.polyline(rgb(0x6e5e4c, 0.35), [left + half, bottom + half, right + half], 1.0)

	# --- Top of the tile ---
	if type == MapData.Tile.WATER:
		var base := mix(rgb(0x3d76a0), rgb(0x4b88b0), rng.randf() * 0.7)
		pen.poly(base, diamond)
		pen.polyline(rgb(0x9cc4da, 0.12), [left, top, right], 1.0)

	elif type == MapData.Tile.STREET:
		# Dark grout, then a 3 x 3 grid of square setts.
		pen.poly(shade(rgb(0x857767), sunlight), diamond)

		for i in 3:
			for j in 3:
				var u0 := i / 3.0 + 0.05
				var u1 := (i + 1) / 3.0 - 0.05
				var v0 := j / 3.0 + 0.05
				var v1 := (j + 1) / 3.0 - 0.05
				var col := shade(mix(rgb(0xa39482), rgb(0xbfae98), rng.randf()), sunlight)
				pen.poly(col, [
					_in_tile(top, right, left, u0, v0), _in_tile(top, right, left, u1, v0),
					_in_tile(top, right, left, u1, v1), _in_tile(top, right, left, u0, v1),
				])

	else:
		# Cobblestone plaza: warm grey-beige base with a few rounder stones.
		var base := shade(mix(rgb(0xc9b69b), rgb(0xd8c3a2), rng.randf()), sunlight)
		pen.poly(base, diamond)

		for i in 6:
			var p := _in_tile(top, right, left, 0.2 + rng.randf() * 0.6, 0.2 + rng.randf() * 0.6)
			var stone := shade(base, 0.9 + rng.randf() * 0.18)
			pen.ellipse(stone, p.x, p.y, 8 + rng.randf() * 5, 4 + rng.randf() * 2.5)

		# Faint joints between the tiles.
		pen.polyline(Color(shade(base, 0.72), 0.35), [left, top, right], 1.0)

		# Pale curb stones along the edge of the water.
		if gx > 0 and map.type_at(Vector2i(gx - 1, gy)) == MapData.Tile.WATER:
			var inward := (right - top) * 0.2
			pen.poly(rgb(0xeadcc0), [top, left, left + inward, top + inward])


# A point inside a tile: u goes top->right, v goes top->left (0..1).
static func _in_tile(top: Vector2, right: Vector2, left: Vector2, u: float, v: float) -> Vector2:
	return top + (right - top) * u + (left - top) * v


# Long golden-hour shadows of the tower, the houses and the small props,
# painted straight onto the ground.
static func _draw_static_shadows(pen: Pen, map: MapData) -> void:
	var col := rgb(0x4a2a1a, 0.2)

	# Tower: base circle + where the top of the walls lands + the tip of the roof.
	var t := map.tower
	var tc := Iso.grid_to_world(t.position.x + t.size.x / 2.0, t.position.y + t.size.y / 2.0)
	var wall_top := shadow_offset(TOWER_WALL_TOP)
	var tip := shadow_offset(TOWER_TIP)

	var pts := Array(Pen.ellipse_points(tc, 46, 23, 24))
	pts.append_array(Array(Pen.ellipse_points(tc + wall_top, 44, 22, 24)))
	pts.append(tc + tip)
	pen.poly(col, convex_hull(pts))

	# Houses: the footprint, the footprint moved by the wall height, and the roof tip.
	for house in map.houses:
		var r: Rect2i = house.rect
		var corners := [
			Iso.grid_to_world(r.position.x, r.position.y),
			Iso.grid_to_world(r.end.x, r.position.y),
			Iso.grid_to_world(r.end.x, r.end.y),
			Iso.grid_to_world(r.position.x, r.end.y),
		]
		var wall := shadow_offset(HOUSE_WALL_HEIGHT)
		var roof := shadow_offset(HOUSE_WALL_HEIGHT + HOUSE_ROOF_HEIGHT)
		var centre := Iso.grid_to_world(r.position.x + r.size.x / 2.0, r.position.y + r.size.y / 2.0)

		var house_pts := corners.duplicate()
		for corner in corners:
			house_pts.append(corner + wall)
		house_pts.append(centre + roof)
		pen.poly(col, convex_hull(house_pts))

	# Small soft shadows for the cart and the tables.
	var props: Array[Vector2i] = [map.simit_cart]
	props.append_array(map.tea_tables)
	for prop in props:
		var c := Iso.tile_center(prop)
		pen.ellipse(col, c.x + 12, c.y + 4, 44, 18)


# ---- Galata Tower ------------------------------------------------------------------

static func draw_tower(pen: Pen) -> void:
	var stone := rgb(0xc9b394)

	# Plinth and the tall stone body.
	cylinder(pen, 0, 0, 47, 23.5, 0, 12, rgb(0xa8937a))
	cylinder(pen, 0, 0, 42, 21, 12, 150, stone, 28)

	# Faint rings of stone courses on the front.
	for z in [40, 70, 100, 130]:
		var ring := []
		for i in 17:
			var x := -42.0 + 84.0 * i / 16.0
			ring.append(Vector2(x, -z + _ellipse_y(x, 42, 21)))
		pen.polyline(rgb(0x7d6a55, 0.28), ring, 1.0)

	# Wooden door at the bottom.
	pen.rect(rgb(0x4a3226), -6, -14, 12, 22)
	pen.ellipse(rgb(0x4a3226), 0, -14, 12, 10)

	# Narrow window slits, placed around the front of the cylinder.
	var rows := [45, 80, 115]
	for row in rows.size():
		for base in [-0.8, 0.05, 0.85]:
			var angle: float = base + row * 0.3 - 0.3   # 0 = facing us
			var x := 42 * sin(angle)
			var y: float = -rows[row] + 21 * cos(angle)
			var w := 3.4 * cos(angle)
			if w > 0.8:
				pen.rect(rgb(0x3b2f2a), x - w / 2, y - 12, w, 12)

	# Balcony floor that rings the tower near the top.
	cylinder(pen, 0, 0, 50, 25, 150, 155, rgb(0x9c8770))

	# Railing posts on the far side of the balcony (behind the upper walls).
	_railing(pen, -1)

	# Upper room with arched windows.
	cylinder(pen, 0, 0, 37, 18.5, 155, 186, rgb(0xd2bd9e))

	for angle in [-1.1, -0.55, 0.0, 0.55, 1.1]:
		var x := 37 * sin(angle)
		var y := -161 + 18.5 * cos(angle)
		var w := 7 * cos(angle)
		pen.rect(rgb(0x2e2420), x - w / 2, y - 12, w, 12)
		pen.ellipse(rgb(0x2e2420), x, y - 12, w, w * 0.9)

	# Railing on the near side (in front of the upper walls).
	_railing(pen, 1)

	# Cornice and the pointed conical roof.
	cylinder(pen, 0, 0, 41, 20.5, 186, TOWER_WALL_TOP, rgb(0xb39e82))
	cone(pen, 44, 22, TOWER_WALL_TOP, TOWER_TIP, rgb(0x46505e))

	# Little golden finial on top.
	pen.line(rgb(0xd8b25a), Vector2(0, -TOWER_TIP), Vector2(0, -TOWER_TIP - 10), 2)
	pen.circle(rgb(0xe8c46a), 0, -TOWER_TIP - 11, 2.2)


# side = 1 draws the front half of the balcony railing, -1 the back half.
static func _railing(pen: Pen, side: int) -> void:
	var rx := 50.0
	var ry := 25.0
	var floor_z := 155.0
	var height := 8.0
	var col := rgb(0x6d5a48) if side > 0 else rgb(0x5a4a3c)
	var tops := []

	for i in 21:
		var x := -rx + 2.0 * rx * i / 20.0
		var y := -floor_z + side * _ellipse_y(x, rx, ry)
		pen.line(col, Vector2(x, y), Vector2(x, y - height), 1.4)
		tops.append(Vector2(x, y - height))

	pen.polyline(col, tops, 1.4)


# ---- Houses -------------------------------------------------------------------------

# house: one entry of MapData.houses. Anchor = centre of the footprint.
static func draw_house(pen: Pen, house: Dictionary, seed_number: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_number

	var r: Rect2i = house.rect
	var w := float(r.size.x)
	var d := float(r.size.y)
	var half_w := w / 2.0
	var half_d := d / 2.0
	var H := HOUSE_WALL_HEIGHT

	var wall := rgb(house.wall)
	var wall_lit := mix(wall, rgb(0xffc27a), 0.12)   # warm sunlight
	var wall_shade := shade(wall, 0.74)

	# Points on the two visible walls. u goes 0..1 along the wall.
	var left_wall := func(u: float, z: float) -> Vector2: return P(-half_w + u * w, half_d, z)
	var right_wall := func(u: float, z: float) -> Vector2: return P(half_w, half_d - u * d, z)

	# Walls.
	pen.poly(wall_lit, _wall_quad(left_wall, 0, 1, 0, H))
	pen.poly(wall_shade, _wall_quad(right_wall, 0, 1, 0, H))

	# Darker stone base along the bottom.
	pen.poly(shade(wall_lit, 0.82), _wall_quad(left_wall, 0, 1, 0, 5))
	pen.poly(shade(wall_shade, 0.82), _wall_quad(right_wall, 0, 1, 0, 5))

	# Ground floor: a door in the middle of the sunny wall, windows either side.
	pen.poly(rgb(0xf0e6d4), _wall_quad(left_wall, 0.41, 0.59, 0, 26))
	pen.poly(rgb(0x7a4a2e), _wall_quad(left_wall, 0.43, 0.57, 0, 24))
	_window(pen, rng, left_wall, 0.12, 0.3, 10, 26, true)
	_window(pen, rng, left_wall, 0.7, 0.88, 10, 26, true)

	# Upper floor.
	_window(pen, rng, left_wall, 0.1, 0.28, 33, 49, true)
	_window(pen, rng, left_wall, 0.41, 0.59, 33, 49, true)
	_window(pen, rng, left_wall, 0.72, 0.9, 33, 49, true)

	_window(pen, rng, right_wall, 0.18, 0.38, 10, 26, false)
	_window(pen, rng, right_wall, 0.62, 0.82, 10, 26, false)
	_window(pen, rng, right_wall, 0.18, 0.38, 33, 49, false)
	_window(pen, rng, right_wall, 0.62, 0.82, 33, 49, false)

	# Corner edge and a pale cornice under the roof.
	pen.line(Color(shade(wall, 0.55), 0.5), left_wall.call(1, 0), left_wall.call(1, H), 1)
	pen.polyline(shade(wall_lit, 1.12), [left_wall.call(0, H - 1), left_wall.call(1, H - 1), right_wall.call(1, H - 1)], 2)

	# Tea house: a striped awning over the door.
	if house.tea_house:
		for i in 8:
			var u0 := 0.1 + i * 0.1
			var u1 := u0 + 0.1
			var out := 0.32   # how far the awning sticks out (in tiles)
			var stripe := rgb(0x3f7d5a) if i % 2 == 0 else rgb(0xf6ecd6)
			pen.poly(stripe, [
				P(-half_w + u0 * w, half_d, 31), P(-half_w + u1 * w, half_d, 31),
				P(-half_w + u1 * w, half_d + out, 22), P(-half_w + u0 * w, half_d + out, 22),
			])

	# Terracotta hip roof with a little overhang.
	var o := 0.16
	var back := P(-half_w - o, -half_d - o, H)
	var right := P(half_w + o, -half_d - o, H)
	var front := P(half_w + o, half_d + o, H)
	var left := P(-half_w - o, half_d + o, H)
	var apex := P(0, 0, H + HOUSE_ROOF_HEIGHT)

	pen.triangle(rgb(0x8c3f27), back, right, apex)
	pen.triangle(rgb(0x9c4529), left, back, apex)
	pen.triangle(rgb(0xa34a2c), right, front, apex)   # shaded side
	pen.triangle(rgb(0xd2693f), front, left, apex)    # sunny side

	# Rows of roof tiles.
	for k in range(1, 5):
		pen.line(rgb(0x7a3420, 0.35), front.lerp(left, k / 5.0), apex, 1)
		pen.line(rgb(0x7a3420, 0.35), right.lerp(front, k / 5.0), apex, 1)

	pen.polyline(rgb(0x7a3420, 0.8), [right, front, left], 1.5)


# The 4 corners of a rectangle on a wall: u0..u1 along it, z0..z1 up it.
static func _wall_quad(wall: Callable, u0: float, u1: float, z0: float, z1: float) -> Array:
	return [wall.call(u0, z0), wall.call(u1, z0), wall.call(u1, z1), wall.call(u0, z1)]


# A window: white frame, then glass. Some windows glow warmly.
static func _window(pen: Pen, rng: RandomNumberGenerator, wall: Callable, u0: float, u1: float, z0: float, z1: float, lit: bool) -> void:
	var inset := 0.025
	pen.poly(rgb(0xf8f0e2) if lit else rgb(0xd9d0c2), _wall_quad(wall, u0, u1, z0, z1))

	var glass := rgb(0xffcf73) if rng.randf() < 0.35 else rgb(0x3c4b5e)
	pen.poly(glass if lit else shade(glass, 0.8), _wall_quad(wall, u0 + inset, u1 - inset, z0 + 2, z1 - 2))


# ---- Simit cart -----------------------------------------------------------------------

static func draw_simit_cart(pen: Pen) -> void:
	# Red cart body with a gold trim.
	box(pen, -0.32, 0.32, -0.18, 0.18, 8, 26, rgb(0xc8352e))
	pen.polyline(rgb(0xf0c04a), [P(-0.32, 0.18, 24), P(0.32, 0.18, 24), P(0.32, -0.18, 24)], 1.5)

	# Wheels on the near side.
	for a in [-0.16, 0.18]:
		var wheel := P(a, 0.2, 7)
		pen.circle(rgb(0x3a2a22), wheel.x, wheel.y, 7)
		pen.circle(rgb(0x8a6a4a), wheel.x, wheel.y, 2)

	# Handles.
	pen.line(rgb(0x5a3a2a), P(0.32, -0.1, 22), P(0.55, -0.1, 25), 2)
	pen.line(rgb(0x5a3a2a), P(0.32, 0.1, 22), P(0.55, 0.1, 25), 2)

	# Glass display case.
	box(pen, -0.26, 0.26, -0.14, 0.14, 26, 38, rgb(0xfff8ea, 0.4))
	pen.polyline(rgb(0xf2e6d0, 0.9), [P(-0.26, 0.14, 38), P(0.26, 0.14, 38), P(0.26, -0.14, 38), P(-0.26, -0.14, 38)], 1, true)

	# A pyramid of simits on top: 3, then 2, then 1.
	for row in [[3, 39], [2, 43], [1, 47]]:
		var count: int = row[0]
		for i in count:
			var p := P((i - (count - 1) / 2.0) * 0.17, 0, row[1])
			_simit(pen, p.x, p.y)


static func _simit(pen: Pen, x: float, y: float) -> void:
	pen.ellipse(rgb(0xa8652a), x, y, 13, 6.5)               # crust
	pen.ellipse(rgb(0xd4904c), x - 0.6, y - 0.8, 10.5, 4.6)  # shiny top
	pen.ellipse(rgb(0x6b3d1c), x, y, 4.2, 1.9)              # the hole
	for seed_pos in [[-4, -1], [3.5, -1.5], [-1, -2.2], [1.5, 1.4], [-3, 1.2]]:   # sesame seeds
		pen.rect(rgb(0xfbe8c0), x + seed_pos[0], y + seed_pos[1], 1, 1)


# ---- Tea table ----------------------------------------------------------------------

static func draw_tea_table(pen: Pen) -> void:
	# Two little wooden stools.
	for stool in [[-0.3, 0.12], [0.28, -0.14]]:
		var s := P(stool[0], stool[1], 0)
		cylinder(pen, s.x, s.y, 5.5, 2.75, 0, 9, rgb(0x9a6a3e), 8)

	# Table leg, foot and round top.
	pen.ellipse(rgb(0x3a2a22), 0, 0, 10, 4)
	pen.rect(rgb(0x3a2a22), -1.2, -14, 2.4, 14)
	pen.ellipse(rgb(0x6e4527), 0, -13, 26, 13)
	pen.ellipse(rgb(0x8b5a34), 0, -14.5, 25, 12)

	# Two tulip-shaped tea glasses on white saucers.
	for glass in [[-5.0, -15.0], [5.0, -13.0]]:
		var x: float = glass[0]
		var y: float = glass[1]
		pen.ellipse(rgb(0xf7f3ea), x, y, 8, 3.4)
		pen.poly(rgb(0xb0441c), [
			Vector2(x - 1.6, y), Vector2(x + 1.6, y), Vector2(x + 1, y - 3),
			Vector2(x + 2.1, y - 7), Vector2(x - 2.1, y - 7), Vector2(x - 1, y - 3),
		])
		pen.ellipse(rgb(0xe8a27c), x, y - 7, 4.2, 1.4)       # rim
		pen.rect(rgb(0xffffff, 0.8), x - 1.4, y - 6, 0.8, 3)  # glint


# ---- Characters ----------------------------------------------------------------------

# A soft oval shadow, placed under the avatar and the cats.
static func draw_shadow(pen: Pen) -> void:
	pen.ellipse(rgb(0x2a1a10, 0.3), 0, 0, 26, 11)


# Placeholder avatar: a simple figure facing right, feet at (0, 0).
static func draw_avatar(pen: Pen) -> void:
	# Legs and shoes.
	pen.rounded_rect(rgb(0x3b3550), -6, -15, 5, 14, 2)
	pen.rounded_rect(rgb(0x3b3550), 1, -15, 5, 14, 2)
	pen.rounded_rect(rgb(0x2a2220), -7, -3, 6, 3, 1)
	pen.rounded_rect(rgb(0x2a2220), 1, -3, 6, 3, 1)

	# Jacket.
	pen.rounded_rect(rgb(0x2f8f8a), -9, -34, 18, 22, 5)
	pen.rect(rgb(0x24736f), 3, -30, 4, 17)

	# Bag strap and a little bag (on one side, so you can see which way we face).
	pen.line(rgb(0x7a4a2a), Vector2(-7, -33), Vector2(6, -18), 2)
	pen.rounded_rect(rgb(0x9a5f34), 4, -21, 7, 7, 2)

	# Red scarf.
	pen.rounded_rect(rgb(0xd9443a), -7, -36, 14, 4, 2)

	# Head, hair and eyes.
	pen.circle(rgb(0xf1c7a0), 0, -43, 7.5)
	pen.ellipse(rgb(0x4a2e22), -0.5, -47.5, 16, 8.5)
	pen.rect(rgb(0x4a2e22), -8, -47, 3, 6)
	pen.circle(rgb(0x2a1d18), 2, -42.5, 1)
	pen.circle(rgb(0x2a1d18), 5.5, -42.5, 1)


# A standing cat facing right, paws at (0, 0). colours: one of CAT_COLOURS.
static func draw_cat_standing(pen: Pen, colours: Dictionary) -> void:
	var body := rgb(colours.body)
	var dark := rgb(colours.dark)
	var light := rgb(colours.light)

	# Tail curving up behind.
	pen.polyline(body, [Vector2(-8, -8), Vector2(-12, -12), Vector2(-12.5, -18), Vector2(-10, -21)], 2.6)

	# Legs.
	for x in [-7, -3.5, 3, 6]:
		pen.rect(dark, x, -5, 2.2, 5)

	# Body with a few stripes and a pale chest.
	pen.ellipse(body, 0, -8, 19, 9)
	for x in [-5, -1.5, 2]:
		pen.rect(Color(dark, 0.6), x, -12, 1.6, 4)
	pen.ellipse(light, 6.5, -7, 5, 5)

	# Head, ears and an eye.
	pen.circle(body, 9, -13, 4.6)
	pen.triangle(body, Vector2(5.6, -15.5), Vector2(7.4, -21), Vector2(9.8, -16.8))
	pen.triangle(body, Vector2(9.6, -16.8), Vector2(12.6, -20.6), Vector2(13.2, -14.6))
	pen.circle(rgb(0x6fbf4a), 11, -13.6, 0.9)


# A sitting cat facing right.
static func draw_cat_sitting(pen: Pen, colours: Dictionary) -> void:
	var body := rgb(colours.body)
	var light := rgb(colours.light)

	# Tail curled round the paws.
	pen.polyline(body, [Vector2(-6, -2), Vector2(-2, 0), Vector2(4, 0), Vector2(7, -1.5)], 2.6)

	# Body.
	pen.ellipse(body, -1, -8, 12, 15)
	pen.ellipse(light, 2.5, -8, 5, 8)

	# Front paws.
	pen.rect(light, 1, -3, 2, 3)
	pen.rect(light, 3.8, -3, 2, 3)

	# Head, ears and an eye.
	pen.circle(body, 1.5, -17, 4.6)
	pen.triangle(body, Vector2(-2, -19.5), Vector2(-0.6, -25), Vector2(1.8, -20.6))
	pen.triangle(body, Vector2(1.6, -20.6), Vector2(4.8, -24.8), Vector2(5.6, -18.6))
	pen.circle(rgb(0x6fbf4a), 3.6, -17.6, 0.9)


# ---- Seagull ------------------------------------------------------------------------

# A gull seen from below/side. wings_down picks the second flap frame.
static func draw_gull(pen: Pen, wings_down: bool) -> void:
	var tip_y := 5.0 if wings_down else -1.0
	var mid_y := 1.0 if wings_down else -4.5
	var wing := [Vector2(-13, tip_y), Vector2(-6, mid_y), Vector2(0, 0), Vector2(6, mid_y), Vector2(13, tip_y)]

	# Grey outline first so the white gull shows against a pale sky.
	pen.polyline(rgb(0x8a8a92), wing, 3.6)
	pen.polyline(rgb(0xfbfaf5), wing, 2.2)

	# Dark wing tips.
	var tip_end := tip_y + (mid_y - tip_y) * 0.43
	pen.line(rgb(0x3d3d44), Vector2(-13, tip_y), Vector2(-10, tip_end), 2.2)
	pen.line(rgb(0x3d3d44), Vector2(13, tip_y), Vector2(10, tip_end), 2.2)

	# Body.
	pen.ellipse(rgb(0xffffff), 0, 0.6, 7, 3.4)


# ---- Highlight under the pointer --------------------------------------------------------

# White, so the node's colour (self_modulate) can tint it green or red.
static func draw_highlight(pen: Pen) -> void:
	var diamond := [Vector2(0, -Iso.HALF_H), Vector2(Iso.HALF_W, 0), Vector2(0, Iso.HALF_H), Vector2(-Iso.HALF_W, 0)]
	pen.poly(Color(1, 1, 1, 0.3), diamond)
	pen.polyline(Color(1, 1, 1, 0.95), diamond, 2, true)


# ---- Sun, sun path and the far skyline ------------------------------------------------

static func draw_sun(pen: Pen) -> void:
	# Many see-through circles on top of each other make a soft glow.
	for r in range(118, 26, -4):
		pen.circle(rgb(0xffd98a, 0.035), 0, 0, r)
	pen.circle(rgb(0xfff3c8), 0, 0, 26)


# Golden glints on the water under the sun.
static func draw_sun_path(pen: Pen) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 14:
		var y := 3.0 + i * 6
		var w := 34.0 - i * 1.6 + rng.randf() * 10
		pen.rect(rgb(0xffe1a0, 0.75 - i * 0.045), -w / 2 + (rng.randf() - 0.5) * 8, y, w, 1.6)


# Silhouette of the old city across the water: domes, minarets and roofs.
# Drawn in one solid colour; it is made see-through by a CanvasGroup in main.gd.
# It is 1800 px wide (x from -900 to 900), with its base at y = 0.
static func draw_skyline(pen: Pen) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1453
	var col := rgb(0x8e6d86)

	# Low hills along the shore.
	var hill := [Vector2(-900, 5)]
	for x in range(-900, 901, 50):
		hill.append(Vector2(x, -12 - 9 * sin(x / 140.0) - 6 * sin(x / 47.0)))
	hill.append(Vector2(900, 5))
	pen.poly(col, hill)

	# Rows of little roofs.
	var roof_x := -900.0
	while roof_x < 900:
		var h := 10 + rng.randf() * 16
		pen.rect(col, roof_x, -16 - h, 12 + rng.randf() * 10, h + 8)
		roof_x += 14 + rng.randf() * 18

	# A big mosque (domes, half-domes and four minarets) and two smaller ones.
	_mosque(pen, col, -560, 1.0, [-84, -58, 58, 84])
	_mosque(pen, col, -250, 0.72, [-62, 62])
	_mosque(pen, col, 330, 0.55, [-48, 48])

	# A few cypress trees.
	for x in [-420, -380, -120, 180, 520]:
		pen.ellipse(col, x, -36, 9, 40)


static func _mosque(pen: Pen, col: Color, cx: float, s: float, minaret_offsets: Array) -> void:
	# Main block and domes.
	pen.rect(col, cx - 70 * s, -60 * s - 10, 140 * s, 60 * s + 10)
	pen.ellipse(col, cx, -60 * s - 10, 110 * s, 96 * s)
	pen.ellipse(col, cx - 55 * s, -55 * s - 10, 56 * s, 46 * s)
	pen.ellipse(col, cx + 55 * s, -55 * s - 10, 56 * s, 46 * s)
	pen.rect(col, cx - 1.5, -60 * s - 10 - 48 * s - 12, 3, 14)   # finial

	# Slim pencil minarets with a balcony and a pointed cap.
	for off in minaret_offsets:
		var x: float = cx + off * s
		var tall: float = (150.0 if absf(off) > 70 else 132.0) * s
		var top := -10 - tall
		pen.rect(col, x - 3.5, top, 7, tall + 10)
		pen.rect(col, x - 5.5, top + tall * 0.25, 11, 3)
		pen.rect(col, x - 5.5, top + tall * 0.45, 11, 3)
		pen.triangle(col, Vector2(x - 4, top), Vector2(x + 4, top), Vector2(x, top - 22 * s))
