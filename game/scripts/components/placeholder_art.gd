# placeholder_art.gd
# ---------------------------------------------------------------------------
# Stand-in art for the city, drawn with simple shapes. It's ONLY for layout
# and flow: real art from the artist replaces it later (docs/city-guide.md,
# section 7). Don't spend effort making these pretty.
#
# Each placeholder is its own node (named *_placeholder, in the
# "placeholder" group), separate from logic, collision and tapping. To swap
# in real art: delete this node and add a Sprite2D with the artist's image
# (assets/art/<area>/<object>_<state>.png) in its place.
#
# Pick what to draw with `kind`. Big things (HOUSE, TOWER) cover their
# parent CellNode's footprint; small things are drawn around the node.
# ---------------------------------------------------------------------------
class_name PlaceholderArt
extends Node2D

enum Kind { HOUSE, TOWER, CART, TEA_TABLE, TIP_SIGN, POSTCARD_RACK, SIGNPOST, CAT, TREE, LAMP, CAKE_STALL }

const GROUP := "placeholder"
const INK := Color("2b2238")
## One floor of a house, in pixels. Houses get a row of windows per floor.
const STOREY := 40.0
## Small things people use (carts, tables, signs, cats) are drawn at this
## size, so they match the people (District.PEOPLE_SCALE) next to them.
const PROP_SCALE := 0.7
const SMALL_KINDS := [Kind.CART, Kind.TEA_TABLE, Kind.TIP_SIGN, Kind.POSTCARD_RACK, Kind.CAT, Kind.CAKE_STALL]

@export var kind := Kind.HOUSE
## Height in pixels (houses, towers, signposts).
@export var height := 60.0
## The main colour (walls, cart, cat fur...).
@export var color := Color("e8d5b5")
## The roof colour (houses, the tower's cap).
@export var roof_color := Color("b5543c")
## Text for signposts.
@export var label := ""
## Raise the drawing, e.g. a cat sitting on a roof.
@export var lift := 0.0

var _time := 0.0


func _ready() -> void:
	add_to_group(GROUP)


func _process(delta: float) -> void:
	# Only cats move a little (a tail flick), so only they redraw.
	if kind == Kind.CAT:
		_time += delta
		queue_redraw()


func _draw() -> void:
	if kind in SMALL_KINDS:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * PROP_SCALE)
	match kind:
		Kind.HOUSE: _draw_house()
		Kind.TOWER: _draw_tower()
		Kind.CART: _draw_cart()
		Kind.TEA_TABLE: _draw_tea_table()
		Kind.TIP_SIGN: _draw_tip_sign()
		Kind.POSTCARD_RACK: _draw_postcard_rack()
		Kind.SIGNPOST: _draw_signpost()
		Kind.CAT: _draw_cat(Vector2(0, -lift / PROP_SCALE))   # lift stays in real pixels
		Kind.TREE: _draw_tree()
		Kind.LAMP: _draw_lamp()
		Kind.CAKE_STALL: _draw_cake_stall()


# The parent's footprint, as grid numbers: [x0, y0, x1, y1], and the shift
# that turns world positions into our own (the parent sits at its anchor).
func _footprint() -> Array:
	var owner_cell := get_parent() as CellNode
	if owner_cell == null:
		return [0, 0, 1, 1, Vector2.ZERO]
	var c := owner_cell.cell
	var f := owner_cell.footprint
	return [c.x, c.y, c.x + f.x, c.y + f.y, -owner_cell.anchor_point()]


# A house: a box with a flat roof rim and a row of windows on every floor.
# Set `height` in whole floors (STOREY): Galata's houses are 3 to 5 floors.
func _draw_house() -> void:
	var fp := _footprint()
	var o: Vector2 = fp[4]
	Iso.draw_box(self, fp[0], fp[1], fp[2], fp[3], 0, height,
		roof_color, color.darkened(0.08), color.darkened(0.25), o)
	# A low parapet around the roof.
	Iso.draw_box_outline(self, fp[0], fp[1], fp[2], fp[3], height, height + 4, roof_color.darkened(0.2), 2.0, o)
	# Windows on the two visible faces (left face: along x at y = y1).
	var floors := maxi(1, roundi(height / STOREY))
	var floor_height := height / floors
	for f in floors:
		var z := floor_height * (f + 0.55)   # the middle of this floor
		for i in range(1, (fp[2] - fp[0]) * 2, 2):
			var gx: float = fp[0] + i * 0.5
			draw_colored_polygon(_wall_window(Vector2(gx, fp[3]), z, true, o), Color("3f6f9a"))
		for i in range(1, (fp[3] - fp[1]) * 2, 2):
			var gy: float = fp[1] + i * 0.5
			draw_colored_polygon(_wall_window(Vector2(fp[2], gy), z, false, o), Color("335a80"))


# A small window on a wall, centred on grid point `at`, at height z.
func _wall_window(at: Vector2, z: float, on_left_face: bool, o: Vector2) -> PackedVector2Array:
	var along := Vector2(0.15, 0) if on_left_face else Vector2(0, 0.15)
	var a := at - along
	var b := at + along
	return PackedVector2Array([
		o + Iso.point(a.x, a.y, z - 6), o + Iso.point(b.x, b.y, z - 6),
		o + Iso.point(b.x, b.y, z + 6), o + Iso.point(a.x, a.y, z + 6)])


# Galata Tower, from bottom to top (like the real one):
#   - a tall, plain stone body, with only a few small arched windows near
#     its top (no windows lower down)
#   - a ledge, then the arcade: a ring of big arches, warmly lit inside
#   - the viewing balcony with its railing
#   - a short drum with small arched windows
#   - a tall, steep cone with a little dormer window and a golden finial
# `height` is the top of the drum; the cone sits above it.
#
# Seen from above, every level of the tower is an ellipse, so its front edge
# curves down towards the middle. Windows and arches follow that curve
# (_curve), so they look like they wrap around the tower.
func _draw_tower() -> void:
	var fp := _footprint()
	var o: Vector2 = fp[4]
	var base := o + Iso.point((fp[0] + fp[2]) / 2.0, (fp[1] + fp[3]) / 2.0)
	var rx: float = (fp[2] - fp[0] + fp[3] - fp[1]) * Iso.HALF_W / 2.0 * 0.85
	var ry := rx / 2.0
	var stone := color
	var stone_dark := color.darkened(0.18)
	var glow := Color("e9a95c")          # the lit arches, sunny side
	var glow_dark := Color("b9783e")     # ...and shady side
	# The height of each level's middle line, on screen.
	var body_top := base.y - height * 0.68
	var arcade_top := base.y - height * 0.86
	var top := base.y - height

	draw_colored_polygon(Iso.ellipse(base + Vector2(0, 6), rx + 14, ry + 7), Color(0, 0, 0, 0.15))
	# The body, with a round bottom edge.
	_tower_wall(base.x, base.y, body_top, rx, stone, stone_dark)
	draw_colored_polygon(Iso.ellipse(base, rx, ry), stone_dark)
	draw_colored_polygon(_half_ellipse(base, rx, ry), stone)
	# A few faint stone courses, curving round the front.
	for k in 4:
		_curved_line(base.x, base.y - height * (0.14 + k * 0.13), rx, ry, stone_dark.darkened(0.08))
	# The door: an arched wooden door at the front, in a lighter stone frame.
	var door := Vector2(base.x, base.y + ry)   # the bottom middle of the door
	draw_rect(Rect2(door.x - 11, door.y - 34, 22, 34), stone.lightened(0.15))
	draw_circle(Vector2(door.x, door.y - 34), 11, stone.lightened(0.15))
	draw_rect(Rect2(door.x - 8, door.y - 32, 16, 32), Color("6b4a2f"))
	draw_circle(Vector2(door.x, door.y - 32), 8, Color("6b4a2f"))
	draw_line(Vector2(door.x, door.y - 38), Vector2(door.x, door.y), Color("4e3522"), 1.5)
	# Small arched windows, only near the top of the body.
	for k in 4:
		var dx := rx * ((k + 0.5) / 4.0 * 2.0 - 1.0) * 0.8
		var y := body_top + 22.0 + _curve(dx, rx, ry)
		_arched_window(Vector2(base.x + dx, y), 3.5, 9.0, glow if dx < 0.0 else glow_dark)
	_tower_ledge(base.x, body_top, rx + 4, ry + 2, stone.lightened(0.1))

	# The arcade: big lit arches between stone pillars.
	_tower_wall(base.x, body_top, arcade_top, rx, stone, stone_dark)
	var arches := 5
	for k in arches:
		var dx := rx * ((k + 0.5) / arches * 2.0 - 1.0) * 0.86
		var c := _curve(dx, rx, ry)
		var half := rx / arches * 0.55 * (0.55 + 0.45 * c / ry)   # narrower towards the sides
		var arch_top := arcade_top + c + 10.0 + half
		var arch_bottom := body_top + c - 2.0
		var lit := glow if dx < 0.0 else glow_dark
		draw_rect(Rect2(base.x + dx - half, arch_top, half * 2.0, arch_bottom - arch_top), lit)
		draw_circle(Vector2(base.x + dx, arch_top), half, lit)

	# The balcony: a wider ledge with a railing round its front.
	_tower_ledge(base.x, arcade_top, rx + 9, ry + 4, stone.lightened(0.15))
	for k in 13:
		var dx := (rx + 7) * (k / 6.0 - 1.0)
		var y := arcade_top + _curve(dx, rx + 9, ry + 4)
		draw_line(Vector2(base.x + dx, y - 9), Vector2(base.x + dx, y + 1), INK, 1.5)
	_curved_line(base.x, arcade_top - 9, rx + 7, ry + 3, INK, 2.0)

	# The drum: a little narrower, with small arched windows.
	var drum_rx := rx * 0.9
	_tower_wall(base.x, arcade_top, top, drum_rx, stone, stone_dark)
	for k in 5:
		var dx := drum_rx * ((k + 0.5) / 5.0 * 2.0 - 1.0) * 0.8
		var y := top + 18.0 + _curve(dx, drum_rx, ry * 0.9)
		_arched_window(Vector2(base.x + dx, y), 3.0, 7.0, glow if dx < 0.0 else glow_dark)

	# The cone: tall and steep, its eaves a little wider than the drum.
	var eave := rx * 1.02
	var tip := Vector2(base.x, top - rx * 2.2)
	draw_colored_polygon(Iso.ellipse(Vector2(base.x, top + 2), eave, ry * 0.95), roof_color.darkened(0.3))
	draw_colored_polygon(PackedVector2Array([
		Vector2(base.x - eave, top), tip, Vector2(base.x, top + ry * 0.95)]), roof_color)
	draw_colored_polygon(PackedVector2Array([
		tip, Vector2(base.x + eave, top), Vector2(base.x, top + ry * 0.95)]), roof_color.darkened(0.2))
	# A small dormer window on the cone.
	var dormer := Vector2(base.x - rx * 0.22, top - rx * 0.55)
	draw_colored_polygon(PackedVector2Array([
		dormer + Vector2(-6, 10), dormer + Vector2(0, -5), dormer + Vector2(6, 10)]), stone)
	draw_rect(Rect2(dormer.x - 2, dormer.y + 3, 4, 6), glow)
	# The finial: a thin golden spike with a ball.
	var gold := Color("d9a441")
	draw_line(tip, tip - Vector2(0, 22), gold, 2.0)
	draw_circle(tip - Vector2(0, 10), 3.5, gold)


# How far below a level's middle line the tower's front edge is, `dx`
# pixels left or right of the middle (0 at the very edges, ry in the middle).
func _curve(dx: float, rx: float, ry: float) -> float:
	return ry * sqrt(maxf(0.0, 1.0 - (dx / rx) * (dx / rx)))


# A piece of round wall between two levels: light left, dark right.
func _tower_wall(cx: float, y_bottom: float, y_top: float, rx: float, light: Color, dark: Color) -> void:
	draw_rect(Rect2(cx - rx, y_top, rx, y_bottom - y_top), light)
	draw_rect(Rect2(cx, y_top, rx, y_bottom - y_top), dark)


# The left (sunny) half of an ellipse, to finish the light side's bottom.
func _half_ellipse(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var points := PackedVector2Array([center])
	for k in 13:
		var a := PI / 2.0 + PI / 2.0 * k / 12.0
		points.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return points


# A line round the front of the tower at a level.
func _curved_line(cx: float, y: float, rx: float, ry: float, c: Color, w := 1.0) -> void:
	var points := PackedVector2Array()
	for k in 17:
		var dx := rx * (k / 8.0 - 1.0)
		points.append(Vector2(cx + dx, y + _curve(dx, rx, ry)))
	draw_polyline(points, c, w)


# A ledge sticking out around the tower at a level.
func _tower_ledge(cx: float, y: float, rx: float, ry: float, c: Color) -> void:
	draw_colored_polygon(Iso.ellipse(Vector2(cx, y + 4), rx, ry), c.darkened(0.3))
	draw_colored_polygon(Iso.ellipse(Vector2(cx, y), rx, ry), c)


# A small window with a round top, centred at `at`.
func _arched_window(at: Vector2, half_width: float, tall: float, c: Color) -> void:
	draw_rect(Rect2(at.x - half_width, at.y - tall / 2.0, half_width * 2.0, tall), c)
	draw_circle(Vector2(at.x, at.y - tall / 2.0), half_width, c)


# A simit cart: a red box on wheels with a glass case full of simit rings.
func _draw_cart() -> void:
	var at := Vector2(26, -4)   # beside the seller
	draw_colored_polygon(Iso.ellipse(at + Vector2(0, 6), 26, 10), Color(0, 0, 0, 0.15))
	draw_rect(Rect2(at.x - 22, at.y - 34, 44, 26), color)                    # cart body
	draw_rect(Rect2(at.x - 20, at.y - 58, 40, 24), Color(0.85, 0.93, 1.0, 0.8))  # glass case
	for i in 3:
		for j in 2:
			draw_arc(at + Vector2(-12 + i * 12, -50 + j * 10), 5, 0, TAU, 12, Color("c98a3e"), 3.0)
	draw_circle(at + Vector2(-14, -4), 6, INK)
	draw_circle(at + Vector2(14, -4), 6, INK)


# A round café table with two stools and a tulip glass of tea.
func _draw_tea_table() -> void:
	draw_colored_polygon(Iso.ellipse(Vector2(0, 4), 26, 10), Color(0, 0, 0, 0.15))
	for side in [-1.0, 1.0]:
		draw_rect(Rect2(side * 22 - 6, -14, 12, 14), Color("8a5a44"))
		draw_colored_polygon(Iso.ellipse(Vector2(side * 22, -14), 8, 4), Color("a8744a"))
	draw_rect(Rect2(-2, -26, 4, 26), Color("6b5a50"))
	draw_colored_polygon(Iso.ellipse(Vector2(0, -26), 20, 9), color)
	# The tea glass: a little red-brown tulip on a saucer.
	draw_colored_polygon(Iso.ellipse(Vector2(0, -27), 7, 3), Color("c8343c"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-4, -40), Vector2(4, -40), Vector2(2, -34), Vector2(4, -28), Vector2(-4, -28), Vector2(-2, -34)]),
		Color("a4321f"))


# A small "i" sign on a post: a tip lives here.
func _draw_tip_sign() -> void:
	draw_rect(Rect2(-2, -44, 4, 44), Color("6b6670"))
	draw_circle(Vector2(0, -52), 14, Color("2f6db5"))
	draw_string(ThemeDB.fallback_font, Vector2(-4, -45), "i", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.WHITE)


# A spinning rack of colourful postcards.
func _draw_postcard_rack() -> void:
	draw_rect(Rect2(-2, -58, 4, 58), Color("6b6670"))
	var colors := [Color("e07a5f"), Color("3d7ea6"), Color("f2cc8f"), Color("81b29a")]
	for row in 2:
		for i in 2:
			draw_rect(Rect2(-18 + i * 19, -56 + row * 22, 16, 20), colors[row * 2 + i])


# A signpost with a label (exits: "Ferry to Kadıköy").
func _draw_signpost() -> void:
	draw_rect(Rect2(-2, -height, 4, height), Color("6b6670"))
	var font := ThemeDB.fallback_font
	var size := 16
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 16
	draw_rect(Rect2(-width / 2.0, -height - 24, width, 24), color)
	draw_string(font, Vector2(-width / 2.0 + 8, -height - 6), label, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE)


# A sitting cat (its tail flicks now and then).
func _draw_cat(at: Vector2) -> void:
	draw_colored_polygon(Iso.ellipse(at + Vector2(0, 2), 12, 5), Color(0, 0, 0, 0.15))
	draw_colored_polygon(Iso.ellipse(at + Vector2(0, -8), 9, 10), color)        # body
	draw_circle(at + Vector2(-3, -21), 7, color)                                 # head
	for ear in [-1.0, 1.0]:
		var e := at + Vector2(-3 + ear * 4, -26)
		draw_colored_polygon(PackedVector2Array([e + Vector2(-3, 2), e + Vector2(0, -6), e + Vector2(3, 2)]), color)
	var flick := sin(_time * 3.0) * 4.0 if fmod(_time, 4.0) < 1.0 else 0.0
	draw_line(at + Vector2(8, -4), at + Vector2(16, -14 + flick), color.darkened(0.15), 3.0)


func _draw_tree() -> void:
	draw_colored_polygon(Iso.ellipse(Vector2(0, 4), 18, 8), Color(0, 0, 0, 0.15))
	draw_rect(Rect2(-3, -30, 6, 30), Color("7a5a44"))
	draw_circle(Vector2(0, -44), 18, color)
	draw_circle(Vector2(-10, -36), 12, color.darkened(0.08))


# A café counter with a striped awning and a cheesecake on a stand.
func _draw_cake_stall() -> void:
	draw_colored_polygon(Iso.ellipse(Vector2(0, 6), 40, 14), Color(0, 0, 0, 0.15))
	draw_rect(Rect2(-34, -40, 68, 40), color)                       # the counter
	draw_rect(Rect2(-34, -44, 68, 6), color.lightened(0.3))         # its top
	for side in [-1.0, 1.0]:                                         # awning poles
		draw_rect(Rect2(side * 32 - 2, -96, 4, 56), Color("6b6670"))
	for i in 6:                                                      # striped awning
		var stripe := Color.WHITE if i % 2 == 0 else roof_color
		draw_colored_polygon(PackedVector2Array([
			Vector2(-40 + i * 13.3, -96), Vector2(-40 + (i + 1) * 13.3, -96),
			Vector2(-40 + (i + 1) * 13.3, -84), Vector2(-40 + i * 13.3, -84)]), stripe)
	# The cheesecake on a little stand: creamy sides, a dark burnt top.
	draw_rect(Rect2(-2, -54, 4, 10), Color("c9c2b8"))
	draw_colored_polygon(Iso.ellipse(Vector2(0, -54), 14, 4), Color("e9e4dc"))
	draw_rect(Rect2(-11, -66, 22, 11), Color("f3dcae"))
	draw_colored_polygon(Iso.ellipse(Vector2(0, -66), 11, 4), Color("6b3a1f"))
	draw_rect(Rect2(-6, -70, 5, 9), Color("4a2312"))                 # a chocolate drip


func _draw_lamp() -> void:
	draw_rect(Rect2(-2, -64, 4, 64), INK)
	draw_circle(Vector2(0, -66), 6, Color("ffe2a0"))
