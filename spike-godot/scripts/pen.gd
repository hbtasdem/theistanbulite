# pen.gd
# ---------------------------------------------------------------------------
# A "pen" that collects shapes (polygons, ellipses, lines...) as coloured
# triangles, then draws them all with ONE draw call.
#
# Why: Godot's own draw_colored_polygon() sends every polygon to the GPU
# separately. The ground alone has a few thousand shapes, which would be slow
# on phones. Collecting them into one triangle list is the Godot version of
# "baking" the drawing into a texture in the Phaser spike.
#
# Shapes are drawn in the order they are added, so later shapes cover
# earlier ones, just like painting.
#
# Usage, inside a node's _draw():
#     var pen := Pen.new()
#     pen.circle(Color.RED, 0, 0, 10)
#     pen.draw_on(self)
# ---------------------------------------------------------------------------
class_name Pen
extends RefCounted

var points := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()


# Any polygon (a list of Vector2 corners).
func poly(col: Color, corners) -> void:
	var p := PackedVector2Array(corners)
	if p.size() < 3:
		return

	# Cut the polygon into triangles. If that fails (a very thin shape),
	# fall back to a "fan" of triangles from the first corner.
	var tris := Geometry2D.triangulate_polygon(p)
	if tris.is_empty():
		for i in range(1, p.size() - 1):
			tris.append_array([0, i, i + 1])

	var start := points.size()
	points.append_array(p)
	for i in p.size():
		colors.append(col)
	for t in tris:
		indices.append(start + t)


func triangle(col: Color, a: Vector2, b: Vector2, c: Vector2) -> void:
	poly(col, [a, b, c])


func rect(col: Color, x: float, y: float, w: float, h: float) -> void:
	poly(col, [Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])


# An ellipse centred on (x, y), w wide and h tall (like Phaser's fillEllipse).
func ellipse(col: Color, x: float, y: float, w: float, h: float) -> void:
	poly(col, ellipse_points(Vector2(x, y), w / 2.0, h / 2.0))


func circle(col: Color, x: float, y: float, r: float) -> void:
	ellipse(col, x, y, r * 2.0, r * 2.0)


# A rectangle with rounded corners of radius r.
func rounded_rect(col: Color, x: float, y: float, w: float, h: float, r: float) -> void:
	r = minf(r, minf(w, h) / 2.0)
	var corners := [
		[Vector2(x + w - r, y + r), -PI / 2.0],   # top-right
		[Vector2(x + w - r, y + h - r), 0.0],     # bottom-right
		[Vector2(x + r, y + h - r), PI / 2.0],    # bottom-left
		[Vector2(x + r, y + r), PI],              # top-left
	]
	var p := []
	for corner in corners:
		for i in 4:
			var angle: float = corner[1] + (PI / 2.0) * i / 3.0
			p.append(corner[0] + Vector2(cos(angle), sin(angle)) * r)
	poly(col, p)


# A straight line `width` px thick.
func line(col: Color, a: Vector2, b: Vector2, width: float = 1.0) -> void:
	polyline(col, [a, b], width)


# A line through several points. Each piece is a thin rectangle; inside
# corners are stretched a little so there are no gaps at the joins.
func polyline(col: Color, pts, width: float = 1.0, closed: bool = false) -> void:
	var p := PackedVector2Array(pts)
	if closed and p.size() > 2:
		p.append(p[0])

	var last := p.size() - 2
	for i in range(0, last + 1):
		var a := p[i]
		var b := p[i + 1]
		var dir := (b - a).normalized()
		if dir == Vector2.ZERO:
			continue
		if i > 0 or closed:
			a -= dir * width / 2.0
		if i < last or closed:
			b += dir * width / 2.0
		var side := Vector2(-dir.y, dir.x) * width / 2.0
		poly(col, [a + side, b + side, b - side, a - side])


# Points around an ellipse (also used to build shadows).
static func ellipse_points(center: Vector2, rx: float, ry: float, count: int = 0) -> PackedVector2Array:
	if count <= 0:
		count = clampi(int(maxf(rx, ry) * 1.2), 12, 48)
	var p := PackedVector2Array()
	for i in count:
		var angle := TAU * i / count
		p.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	return p


# Send everything to the GPU in one go. Call this at the end of _draw().
func draw_on(item: CanvasItem) -> void:
	if indices.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), indices, points, colors)
