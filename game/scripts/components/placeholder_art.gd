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

enum Kind { HOUSE, TOWER, CART, TEA_TABLE, TIP_SIGN, POSTCARD_RACK, SIGNPOST, CAT, TREE, LAMP }

const GROUP := "placeholder"
const INK := Color("2b2238")
## One floor of a house, in pixels. Houses get a row of windows per floor.
const STOREY := 40.0
## Small things people use (carts, tables, signs, cats) are drawn at this
## size, so they match the people (District.PEOPLE_SCALE) next to them.
const PROP_SCALE := 0.7
const SMALL_KINDS := [Kind.CART, Kind.TEA_TABLE, Kind.TIP_SIGN, Kind.POSTCARD_RACK, Kind.CAT]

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
			draw_colored_polygon(_wall_window(Vector2(gx, fp[3]), z, true, o), Color("5d6f86"))
		for i in range(1, (fp[3] - fp[1]) * 2, 2):
			var gy: float = fp[1] + i * 0.5
			draw_colored_polygon(_wall_window(Vector2(fp[2], gy), z, false, o), Color("4a5a70"))


# A small window on a wall, centred on grid point `at`, at height z.
func _wall_window(at: Vector2, z: float, on_left_face: bool, o: Vector2) -> PackedVector2Array:
	var along := Vector2(0.15, 0) if on_left_face else Vector2(0, 0.15)
	var a := at - along
	var b := at + along
	return PackedVector2Array([
		o + Iso.point(a.x, a.y, z - 6), o + Iso.point(b.x, b.y, z - 6),
		o + Iso.point(b.x, b.y, z + 6), o + Iso.point(a.x, a.y, z + 6)])


# A round stone tower: a stout body as wide as its footprint, a row of
# arched windows under a wide viewing gallery, and a cone-shaped cap.
# (Galata Tower is chunky, not slim like a minaret: keep it wide.)
func _draw_tower() -> void:
	var fp := _footprint()
	var o: Vector2 = fp[4]
	var base := o + Iso.point((fp[0] + fp[2]) / 2.0, (fp[1] + fp[3]) / 2.0)
	var rx: float = (fp[2] - fp[0] + fp[3] - fp[1]) * Iso.HALF_W / 2.0 * 0.9   # nearly the footprint's width
	var ry := rx / 2.0
	var top := base - Vector2(0, height)
	var stone_dark := color.darkened(0.18)
	draw_colored_polygon(Iso.ellipse(base + Vector2(0, 6), rx + 14, ry + 7), Color(0, 0, 0, 0.15))
	# The body: lighter on the left half, darker on the right (sun from the left).
	draw_rect(Rect2(base.x - rx, top.y, rx, height), color)
	draw_rect(Rect2(base.x, top.y, rx, height), stone_dark)
	draw_colored_polygon(Iso.ellipse(base, rx, ry), stone_dark)
	# Stone bands, and narrow windows climbing the front.
	for z in [0.3, 0.6]:
		draw_rect(Rect2(base.x - rx, base.y - height * z - 2, rx * 2.0, 4), color.darkened(0.3))
	for z in [0.15, 0.45, 0.72]:
		draw_rect(Rect2(base.x - rx * 0.35, base.y - height * z - 14, 7, 18), Color("5d4b3f"))
		draw_rect(Rect2(base.x + rx * 0.3, base.y - height * z - 14, 7, 18), Color("4a3d35"))
	# A row of arched windows just under the gallery.
	for i in 6:
		var wx := base.x - rx + rx * 2.0 * (i + 0.5) / 6.0 - 4.0
		draw_rect(Rect2(wx, top.y + 16, 8, 18), Color("3f342e"))
		draw_circle(Vector2(wx + 4, top.y + 16), 4, Color("3f342e"))
	# The viewing gallery: a ring that sticks out, with railing posts.
	var ring := top + Vector2(0, 6)
	draw_colored_polygon(Iso.ellipse(ring + Vector2(0, 6), rx + 10, ry + 5), color.darkened(0.4))
	draw_colored_polygon(Iso.ellipse(ring, rx + 10, ry + 5), color.lightened(0.12))
	for i in 9:
		var px := ring.x - rx - 6 + (rx * 2.0 + 12) * i / 8.0
		draw_line(Vector2(px, ring.y - 10), Vector2(px, ring.y + 2), color.darkened(0.35), 2.0)
	# The cap: a short top drum, then the cone.
	var drum := 22.0
	draw_rect(Rect2(base.x - rx * 0.85, top.y - drum, rx * 0.85, drum), color)
	draw_rect(Rect2(base.x, top.y - drum, rx * 0.85, drum), stone_dark)
	var cone_base := top - Vector2(0, drum)
	var cone_top := cone_base - Vector2(0, rx * 1.5)
	draw_colored_polygon(PackedVector2Array([
		cone_base + Vector2(-rx * 0.95, 0), cone_top, cone_base + Vector2(rx * 0.95, 0)]), roof_color)
	draw_colored_polygon(PackedVector2Array([
		cone_top, cone_base + Vector2(rx * 0.95, 0), cone_base + Vector2(0, 6)]), roof_color.darkened(0.2))
	draw_line(cone_top, cone_top - Vector2(0, 10), INK, 2.0)   # the finial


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


func _draw_lamp() -> void:
	draw_rect(Rect2(-2, -64, 4, 64), INK)
	draw_circle(Vector2(0, -66), 6, Color("ffe2a0"))
