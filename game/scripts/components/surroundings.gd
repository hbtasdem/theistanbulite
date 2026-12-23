# surroundings.gd
# ---------------------------------------------------------------------------
# Fills the screen around a district, so it doesn't look like a little
# island floating in the sky. Placeholder art (real art replaces it later).
#
# The district's walkable tiles stay exactly as they are. Around them this
# draws the rest of the neighbourhood, which you can see but not walk into:
#   - behind the district (up the screen): rooftops and streets, packed
#     together like an old Istanbul hill, fading into haze far away
#   - in front (down the screen), on the sides set below: water, with a
#     stone quay along the shore
#   - optionally a bridge and a pier carrying on out over the water, and
#     a few boats (separate nodes, so they can bob)
#   - a few mosques with domes and minarets among the far rooftops
#
# SPEED: thousands of little houses are far too slow to draw every frame
# on a phone. So when the district loads, everything is drawn ONCE into a
# picture (a texture, using a SubViewport), and from then on only that
# picture is drawn. That's "baking".
#
# How to use: add a Surroundings node to a district scene (as a child of
# the District itself, not of World) and set which sides are water. The
# District then keeps its camera inside the filled area (view_bounds()),
# so you never see past it.
#
# Grid sides, for a district whose tiles go from (0, 0) to (15, 15):
#   past x (x > 15): the bottom-right edge of the screen
#   past y (y > 15): the bottom-left edge of the screen
#   x < 0 and y < 0: up the screen, behind everything: always land
# ---------------------------------------------------------------------------
class_name Surroundings
extends Node2D

const STOREY := PlaceholderArt.STOREY
const SKY := District.SKY             # far away, houses fade into the sky
const WATER_HAZE := Color("bfe8f5")
const WALLS: Array[Color] = [Color("f6c86b"), Color("f2a38a"), Color("9fd8cf"), Color("f7e3b0"),
	Color("f4b6c2"), Color("fbd38d"), Color("b9d9f2"), Color("f9efe0"), Color("e98f6f"), Color("c7e3a5")]
const ROOFS: Array[Color] = [Color("d4572f"), Color("c9502f"), Color("e0703f"), Color("b8452e"), Color("a8452f")]
# The old city (Eminönü, Sultanahmet): old stone hans and low buildings,
# with lead-grey and tiled roofs. Calmer than Galata's colourful houses.
const OLD_WALLS: Array[Color] = [Color("e9dfcc"), Color("d9cbb2"), Color("efe6d6"), Color("cfc2a8"),
	Color("e4d3b4"), Color("d8c7ae")]
const OLD_ROOFS: Array[Color] = [Color("8c96a3"), Color("9aa3ae"), Color("b5543c"), Color("a0674f")]
const QUAY := Color("d8c7ae")
# Tiles in the district tileset (tiles_placeholder.png), by column.
const TILE_COBBLE := 0
const TILE_WATER := 3
const TILE_PIER := 4
const TILE_BRIDGE := 5

## Water past the bottom-right edge (x beyond the district).
@export var water_past_x := true
## Water past the bottom-left edge (y beyond the district).
@export var water_past_y := true
## A bridge carries on across the water from this column (x) of the
## bottom-left edge. -1 = no bridge.
@export var bridge_x := -1
## The same, for a bridge across the bottom-right edge: it carries on from
## this row (y). -1 = no bridge. (Eminönü: the Galata Bridge goes north.)
@export var bridge_y := -1
## A pier sticks out over the water from this row (y) of the bottom-right
## edge, with a ferry waiting at its end. -1 = no pier.
@export var pier_y := -1
## A street every this many tiles between the rooftops.
@export var street_every := 5
## Changes the random house heights and colours.
@export var random_seed := 7
## The old city look: low stone buildings (1 or 2 floors) and grey or
## tiled roofs, instead of Galata's tall, colourful houses.
@export var old_city := false
## Mosques among the rooftops: the back corner cell of each 3x3 mosque,
## counted from the district's top corner (cell 0, 0). Use cells behind the
## district (negative x or y).
@export var mosques: Array[Vector2i] = []

var _area := Rect2i()                 # the district's own tiles
var _ground: TileMapLayer
var _texture: Texture2D
var _cells: Array[Vector2i] = []      # every cell we draw, back to front
var _mosque_cells := {}               # cell -> true, for cells a mosque stands on
var _ci: CanvasItem                   # what we're drawing onto while baking
var _baked: Texture2D                 # the finished picture
var _baked_at := Vector2.ZERO         # where its top-left corner goes


func _ready() -> void:
	var district := get_parent() as District
	if district == null:
		push_warning("Surroundings must be a child of a District.")
		return
	# Draw under everything else in the district (the sky stays behind us).
	district.move_child.call_deferred(self, 0)
	add_to_group(PlaceholderArt.GROUP)
	_ground = district.get_node("Ground")   # (the District is not ready yet)
	_area = _ground.get_used_rect()
	var source := _ground.tile_set.get_source(0) as TileSetAtlasSource
	_texture = source.texture
	for corner in mosques:
		for x in 3:
			for y in 3:
				_mosque_cells[corner + Vector2i(x, y)] = true
	_collect_cells()
	_add_boats()
	_bake()


# The part of the world the camera may show: the district plus a margin
# of surroundings all round, and some sky at the top.
func view_bounds() -> Rect2:
	var left := Iso.point(_area.position.x, _area.end.y).x
	var right := Iso.point(_area.end.x, _area.position.y).x
	var top := Iso.point(_area.position.x, _area.position.y).y
	var bottom := Iso.point(_area.end.x, _area.end.y).y
	return Rect2(left - 48, top - 480, right - left + 96, bottom - top + 480 + 260)


# --- What goes where --------------------------------------------------------------

# How far a cell is outside the district, in tiles (0 = inside it).
func _distance(cell: Vector2i) -> int:
	return maxi(maxi(_area.position.x - cell.x, cell.x - (_area.end.x - 1)),
		maxi(maxi(_area.position.y - cell.y, cell.y - (_area.end.y - 1)), 0))


func _inside(cell: Vector2i) -> bool:
	return _area.has_point(cell)


func _is_water(cell: Vector2i) -> bool:
	if _inside(cell):
		var tile := _ground.get_cell_atlas_coords(cell)
		return tile.x == TILE_WATER
	return (water_past_x and cell.x >= _area.end.x) or (water_past_y and cell.y >= _area.end.y)


# A bridge or pier tile out over the water, or -1.
func _deck_tile(cell: Vector2i) -> int:
	if bridge_x >= 0 and cell.x == bridge_x and cell.y >= _area.end.y:
		return TILE_BRIDGE
	if bridge_y >= 0 and cell.y == bridge_y and cell.x >= _area.end.x:
		return TILE_BRIDGE
	if pier_y >= 0 and cell.y == pier_y and cell.x >= _area.end.x and cell.x < _area.end.x + 2:
		return TILE_PIER
	return -1


# Land that's a street (or the road along the shore) rather than a house.
func _is_street(cell: Vector2i) -> bool:
	if posmod(cell.x, street_every) == 2 or posmod(cell.y, street_every) == 2:
		return true
	# Land in front of the district (bottom-left): keep the first rows a
	# wide road, so no house stands in front of the district and hides it.
	if not water_past_y and cell.y >= _area.end.y and cell.y < _area.end.y + 4:
		return true
	for step in [Vector2i.RIGHT, Vector2i.DOWN]:   # next to the water: a quay road
		if _is_water(cell + step) and not _inside(cell + step):
			return true
	return false


# Every cell outside the district that could be on screen, back to front.
func _collect_cells() -> void:
	var bounds := view_bounds().grow(320)
	var reach := 40
	for x in range(_area.position.x - reach, _area.end.x + reach):
		for y in range(_area.position.y - reach, _area.end.y + reach):
			var cell := Vector2i(x, y)
			if _inside(cell):
				continue
			var at := Iso.cell_center(cell)
			# Houses stick up, so keep cells a bit below the top too.
			if at.x > bounds.position.x and at.x < bounds.end.x \
					and at.y > bounds.position.y - 300 and at.y < bounds.end.y + 200 \
					and _haze(cell, _is_water(cell)) < 0.98:
				_cells.append(cell)
	_cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.x + a.y < b.x + b.y or (a.x + a.y == b.x + b.y and a.x < b.x))


# How hazy a cell looks: 0 = clear, 1 = the same colour as the sky.
func _haze(cell: Vector2i, water: bool) -> float:
	var d := float(_distance(cell))
	if water:
		return clampf((d - 6.0) / 30.0, 0.0, 0.35)
	if old_city:
		return clampf((d - 2.0) / 12.0, 0.0, 1.0)   # the old city fades sooner, so its mosques stand out
	return clampf((d - 5.0) / 18.0, 0.0, 1.0)   # far away: the same as the sky


# --- Drawing -----------------------------------------------------------------------

func _draw() -> void:
	if _baked:
		draw_texture(_baked, _baked_at)


# Draw everything once into a texture (see SPEED at the top).
func _bake() -> void:
	var rect := _content_rect()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(rect.size.ceil())
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter := _Painter.new()
	painter.surroundings = self
	painter.position = -rect.position   # so the content starts at (0, 0)
	viewport.add_child(painter)
	add_child(viewport)
	await RenderingServer.frame_post_draw
	_baked = ImageTexture.create_from_image(viewport.get_texture().get_image())
	_baked_at = rect.position
	viewport.queue_free()
	queue_redraw()


# The world area our drawing covers: every cell, plus room for roofs.
func _content_rect() -> Rect2:
	var rect := Rect2(Iso.cell_center(_cells[0]), Vector2.ZERO)
	for cell in _cells:
		rect = rect.expand(Iso.point(cell.x, cell.y)).expand(Iso.point(cell.x + 1, cell.y + 1, 260.0))
		rect = rect.expand(Iso.point(cell.x + 1, cell.y)).expand(Iso.point(cell.x, cell.y + 1))
	return rect.grow(8)


# Called by the painter while baking: draws everything onto `ci`.
func paint(ci: CanvasItem) -> void:
	_ci = ci
	# The ground first (it's flat), then the houses, back to front.
	for cell in _cells:
		var water := _is_water(cell)
		var deck := _deck_tile(cell)
		var tile := deck if deck >= 0 else (TILE_WATER if water else TILE_COBBLE)
		_draw_tile(cell, tile, _haze(cell, water), WATER_HAZE if water else SKY)
		if water and deck < 0:
			_draw_quay(cell)
	for cell in _cells:
		if _mosque_cells.has(cell):
			if _mosque_cells.has(cell - Vector2i(2, 2)) and not _mosque_cells.has(cell + Vector2i.ONE):
				_draw_mosque(cell - Vector2i(2, 2))   # at its front cell
		elif not _is_water(cell) and not _is_street(cell):
			_draw_house(cell)


func _draw_tile(cell: Vector2i, tile: int, haze: float, haze_color: Color) -> void:
	var at := Iso.cell_center(cell) - Vector2(Iso.HALF_W, Iso.HALF_H)
	_ci.draw_texture_rect_region(_texture, Rect2(at, Vector2(Iso.TILE_W, Iso.TILE_H)),
		Rect2(tile * Iso.TILE_W, 0, Iso.TILE_W, Iso.TILE_H))
	if haze > 0.0:
		var faded := haze_color
		faded.a = haze
		_ci.draw_colored_polygon(Iso.diamond(cell), faded)


# A low stone wall where the water meets land behind it.
func _draw_quay(cell: Vector2i) -> void:
	var color := QUAY.lerp(WATER_HAZE, _haze(cell, true))
	if not _is_water(cell + Vector2i.LEFT):
		_wall_strip(Iso.point(cell.x, cell.y), Iso.point(cell.x, cell.y + 1), color)
	if not _is_water(cell + Vector2i.UP):
		_wall_strip(Iso.point(cell.x, cell.y), Iso.point(cell.x + 1, cell.y), color.darkened(0.1))


func _wall_strip(a: Vector2, b: Vector2, color: Color) -> void:
	_ci.draw_colored_polygon(PackedVector2Array([a, b, b + Vector2(0, 7), a + Vector2(0, 7)]), color)


# One narrow house on one tile: 2 to 5 floors, random colours (or, in the
# old city, 1 or 2 floors of stone).
func _draw_house(cell: Vector2i) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(cell) + random_seed
	var floors := rng.randi_range(1, 2) if old_city else rng.randi_range(2, 5)
	var height := floors * STOREY
	var haze := _haze(cell, false)
	var walls := OLD_WALLS if old_city else WALLS
	var roofs := OLD_ROOFS if old_city else ROOFS
	var wall := walls[rng.randi() % walls.size()].lerp(SKY, haze)
	var roof := roofs[rng.randi() % roofs.size()].lerp(SKY, haze)
	var x := float(cell.x)
	var y := float(cell.y)
	Iso.draw_box(_ci, x, y, x + 1, y + 1, 0, height, roof, wall.darkened(0.08), wall.darkened(0.25))
	if haze > 0.55:
		return   # too far away to see windows
	var glass := Color("3f6f9a").lerp(SKY, haze)
	for f in floors:
		var z := STOREY * (f + 0.55)
		_window(Vector2(x + 0.5, y + 1), z, true, glass)
		_window(Vector2(x + 1, y + 0.5), z, false, glass.darkened(0.15))


# A mosque on a 3x3 block: a square hall, a big dome with a little cap,
# and two slender minarets with pointed tops.
func _draw_mosque(corner: Vector2i) -> void:
	var haze := _haze(corner, false)
	var stone := Color("e4dccf").lerp(SKY, haze)
	var lead := Color("8c99a6").lerp(SKY, haze)
	var x := float(corner.x)
	var y := float(corner.y)
	Iso.draw_box(_ci, x, y, x + 3, y + 3, 0, 60, stone.lightened(0.05), stone.darkened(0.08), stone.darkened(0.22))
	var top := Iso.point(x + 1.5, y + 1.5, 60)
	_ci.draw_colored_polygon(Iso.ellipse(top, 56, 28), stone.darkened(0.12))   # the drum
	_ci.draw_circle(top + Vector2(0, -16), 48, lead)                           # the dome
	_ci.draw_rect(Rect2(top.x - 48, top.y - 16, 96, 16), lead)
	_ci.draw_line(top + Vector2(0, -64), top + Vector2(0, -80), lead.darkened(0.3), 3.0)
	for m in [Vector2(x + 0.3, y + 2.7), Vector2(x + 2.7, y + 0.3)]:
		Iso.draw_box(_ci, m.x - 0.12, m.y - 0.12, m.x + 0.12, m.y + 0.12, 0, 190,
			stone, stone.darkened(0.08), stone.darkened(0.22))
		var tip := Iso.point(m.x, m.y, 190)
		_ci.draw_colored_polygon(Iso.ellipse(Iso.point(m.x, m.y, 150), 11, 5), stone.darkened(0.15))   # balcony
		_ci.draw_colored_polygon(PackedVector2Array([
			tip + Vector2(-8, 0), tip + Vector2(0, -34), tip + Vector2(8, 0)]), lead)


func _window(at: Vector2, z: float, on_left_face: bool, color: Color) -> void:
	var along := Vector2(0.14, 0) if on_left_face else Vector2(0, 0.14)
	var a := at - along
	var b := at + along
	_ci.draw_colored_polygon(PackedVector2Array([
		Iso.point(a.x, a.y, z - 6), Iso.point(b.x, b.y, z - 6),
		Iso.point(b.x, b.y, z + 6), Iso.point(a.x, a.y, z + 6)]), color)


# --- Boats ------------------------------------------------------------------------------

func _add_boats() -> void:
	if pier_y >= 0:
		_add_boat(Vector2(_area.end.x + 3.2, pier_y + 0.5), true)
	if water_past_y:
		_add_boat(Vector2(_area.position.x + 4.0, _area.end.y + 4.0), false)
		_add_boat(Vector2(_area.end.x - 1.0, _area.end.y + 7.0), false)
	elif water_past_x:
		_add_boat(Vector2(_area.end.x + 2.5, _area.position.y + 4.5), false)
		_add_boat(Vector2(_area.end.x + 6.0, _area.position.y + 9.0), false)


func _add_boat(grid: Vector2, ferry: bool) -> void:
	var boat := Boat.new()
	boat.name = "ferry_placeholder" if ferry else "boat_placeholder"
	boat.ferry = ferry
	boat.position = Iso.to_world(grid)
	boat.phase = grid.x + grid.y
	add_child(boat)


# ---------------------------------------------------------------------------
# Only used while baking: a node inside the SubViewport that asks the
# Surroundings to draw onto it.
# ---------------------------------------------------------------------------
class _Painter extends Node2D:
	var surroundings: Surroundings

	func _draw() -> void:
		surroundings.paint(self)


# ---------------------------------------------------------------------------
# A boat on the water that bobs gently. A ferry is a long white boat with
# a cabin and a funnel; otherwise it's a little wooden fishing boat.
# ---------------------------------------------------------------------------
class Boat extends Node2D:
	var ferry := false
	var phase := 0.0
	var _time := 0.0
	var _home := Vector2.ZERO

	func _ready() -> void:
		_home = position

	func _process(delta: float) -> void:
		_time += delta
		position = _home + Vector2(0, sin(_time * 1.6 + phase) * 1.5)

	func _draw() -> void:
		draw_colored_polygon(Iso.ellipse(Vector2(0, 4), 70 if ferry else 26, 14 if ferry else 7), Color(1, 1, 1, 0.25))
		if ferry:
			# Long along x: from -1.3 to +1.3 tiles, half a tile wide.
			Iso.draw_box(self, -1.3, -0.3, 1.3, 0.3, 0, 12, Color("f4f1ea"), Color("e6e1d6"), Color("cfc8ba"))
			Iso.draw_box(self, -0.9, -0.2, 0.8, 0.2, 12, 26, Color("f8f6f0"), Color("2f6db5"), Color("285d9a"))
			Iso.draw_box(self, 0.1, -0.08, 0.3, 0.08, 26, 40, Color("c8343c"), Color("b02e35"), Color("962830"))
		else:
			Iso.draw_box(self, -0.4, -0.15, 0.4, 0.15, 0, 8, Color("a8744a"), Color("2f6db5"), Color("8a5a44"))
