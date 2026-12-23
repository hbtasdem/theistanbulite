# postcard_front.gd
# ---------------------------------------------------------------------------
# The picture side of the postcard you write Deniz (placeholder art drawn
# with simple shapes; real postcard art replaces it later). The fronts are
# listed in data/dialogue/deniz.json, by id:
#
#   from_the_plane   the Bosphorus and its bridge from the sky (Chapter 0)
#   galata           Galata Tower over the rooftops at golden hour
#   galata_tower     the view from the top: the Golden Horn and the domes
#   eminonu          Yeni Mosque from the water, with a ferry
#
#     var front := PostcardFront.new()
#     front.front_id = "galata"
# ---------------------------------------------------------------------------
class_name PostcardFront
extends Control

const TITLES := {
	"from_the_plane": "Istanbul from the sky",
	"galata": "Galata at golden hour",
	"galata_tower": "From Galata Tower",
	"eminonu": "Yeni Mosque from the water",
}

var front_id := "from_the_plane":
	set(value):
		front_id = value
		queue_redraw()
## Draw a thick outline (the chosen one, when picking a front).
var selected := false:
	set(value):
		selected = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color.WHITE)   # the white border
	var inside := r.grow(-maxf(6.0, size.x * 0.025))
	match front_id:
		"galata":
			_draw_galata(inside)
		"galata_tower":
			_draw_tower_view(inside)
		"eminonu":
			_draw_eminonu(inside)
		_:
			_draw_from_the_plane(inside)
	# The title along the bottom, white with a soft outline.
	var font := get_theme_default_font()
	var font_size := int(clampf(size.x * 0.06, 14.0, 30.0))
	var at := Vector2(inside.position.x + 12, inside.end.y - 12)
	var title: String = TITLES.get(front_id, "")
	draw_string_outline(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, inside.size.x - 24, font_size, 6, Color(0.1, 0.08, 0.16, 0.5))
	draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, inside.size.x - 24, font_size, Color.WHITE)
	if selected:
		draw_rect(r.grow(-2), Color("f2b705"), false, 6.0)


func _p(inside: Rect2, x: float, y: float) -> Vector2:
	return inside.position + inside.size * Vector2(x, y)


func _poly(inside: Rect2, points: Array, color: Color) -> void:
	var result := PackedVector2Array()
	for p in points:
		result.append(_p(inside, p[0], p[1]))
	draw_colored_polygon(result, color)


# Morning sky, green hills on both sides, the Bosphorus and its bridge.
func _draw_from_the_plane(inside: Rect2) -> void:
	draw_rect(inside, Color("bfe3f5"))
	_poly(inside, [[0, 0.45], [1, 0.4], [1, 1], [0, 1]], Color("7fb7d6"))           # water
	_poly(inside, [[0, 0.42], [0.38, 0.5], [0.3, 1], [0, 1]], Color("8fbf7a"))      # Europe
	_poly(inside, [[1, 0.38], [0.66, 0.48], [0.76, 1], [1, 1]], Color("9cc786"))    # Asia
	# Little red roofs on the hills.
	for i in 7:
		var x := 0.04 + i * 0.04
		draw_rect(Rect2(_p(inside, x, 0.55 + (i % 3) * 0.08), inside.size * Vector2(0.025, 0.03)), Color("d9643f"))
		draw_rect(Rect2(_p(inside, 0.95 - x, 0.52 + (i % 3) * 0.09), inside.size * Vector2(0.025, 0.03)), Color("d9643f"))
	# The bridge: a deck, two towers and the cables.
	var deck_y := 0.6
	draw_line(_p(inside, 0.24, deck_y), _p(inside, 0.8, deck_y - 0.04), Color("f3efe6"), maxf(3.0, inside.size.y * 0.02))
	for x: float in [0.38, 0.66]:
		var y: float = deck_y - (x - 0.24) * 0.07
		draw_line(_p(inside, x, y + 0.02), _p(inside, x, y - 0.22), Color("f3efe6"), maxf(2.0, inside.size.x * 0.008))
	# The main cable: up to each tower top, sagging in between.
	var cable := PackedVector2Array([_p(inside, 0.24, deck_y)])
	for i in 13:
		var t := i / 12.0
		var x := lerpf(0.38, 0.66, t)
		var top := lerpf(deck_y - 0.21, deck_y - 0.23, t)
		cable.append(_p(inside, x, top + 0.14 * sin(t * PI)))
	cable.append(_p(inside, 0.8, deck_y - 0.04))
	draw_polyline(cable, Color("f3efe6"), 2.0, true)
	# A seagull or two.
	for g in [[0.2, 0.18], [0.27, 0.13]]:
		var c := _p(inside, g[0], g[1])
		var w := inside.size.x * 0.03
		draw_polyline(PackedVector2Array([c + Vector2(-w, -w * 0.4), c, c + Vector2(w, -w * 0.4)]), Color("4a4256"), 2.0, true)


# Golden-hour sky, rooftops, and the tower with its cone roof.
func _draw_galata(inside: Rect2) -> void:
	draw_rect(inside, Color("f6c28b"))
	draw_circle(_p(inside, 0.78, 0.3), inside.size.y * 0.12, Color("ffe2a0"))
	# Rooftops.
	for i in 9:
		var x := i * 0.12
		var h := 0.25 + 0.08 * sin(i * 1.7)
		draw_rect(Rect2(_p(inside, x, 1.0 - h), inside.size * Vector2(0.11, h)), Color("e9b27a").darkened(0.08 * (i % 3)))
		_poly(inside, [[x - 0.01, 1.0 - h], [x + 0.055, 1.0 - h - 0.06], [x + 0.12, 1.0 - h]], Color("c8553d"))
	# The tower.
	draw_rect(Rect2(_p(inside, 0.42, 0.3), inside.size * Vector2(0.14, 0.7)), Color("d8c7a8"))
	draw_rect(Rect2(_p(inside, 0.405, 0.36), inside.size * Vector2(0.17, 0.05)), Color("b9a684"))
	for i in 3:
		draw_rect(Rect2(_p(inside, 0.44 + i * 0.04, 0.45), inside.size * Vector2(0.02, 0.06)), Color("5a4a6a"))
	_poly(inside, [[0.4, 0.3], [0.49, 0.08], [0.58, 0.3]], Color("5a6f8f"))


# From the top: the Golden Horn on the left, the Bosphorus wide on the
# right, and the domes and minarets across the water.
func _draw_tower_view(inside: Rect2) -> void:
	draw_rect(inside, Color("cfe6f3"))
	_poly(inside, [[0, 0.5], [1, 0.45], [1, 1], [0, 1]], Color("6fa8cc"))
	_poly(inside, [[0, 0.32], [0.7, 0.36], [0.55, 0.52], [0, 0.56]], Color("d9cdb4"))   # the old city
	for dome in [[0.18, 0.33, 0.06], [0.38, 0.34, 0.05]]:
		draw_circle(_p(inside, dome[0], dome[1]), inside.size.x * dome[2], Color("c3b49a"))
		for side in [-1, 1]:
			var x: float = dome[0] + side * (dome[2] + 0.02)
			draw_line(_p(inside, x, dome[1] + 0.02), _p(inside, x, dome[1] - 0.2), Color("c3b49a"), maxf(2.0, inside.size.x * 0.01))
	# A ferry crossing.
	draw_rect(Rect2(_p(inside, 0.62, 0.7), inside.size * Vector2(0.16, 0.05)), Color.WHITE)
	draw_rect(Rect2(_p(inside, 0.66, 0.66), inside.size * Vector2(0.06, 0.04)), Color("f2f2f2"))
	# The tower's balcony railing in front.
	draw_rect(Rect2(_p(inside, 0, 0.88), inside.size * Vector2(1, 0.12)), Color("8a7a5f"))
	for i in 12:
		draw_rect(Rect2(_p(inside, i / 12.0 + 0.02, 0.8), inside.size * Vector2(0.015, 0.08)), Color("8a7a5f"))


# Yeni Mosque from the water: a soft morning sky, the grey domes and two
# minarets over the quay, the water in front with a white ferry.
func _draw_eminonu(inside: Rect2) -> void:
	draw_rect(inside, Color("cde8f6"))
	_poly(inside, [[0, 0.62], [1, 0.62], [1, 1], [0, 1]], Color("6fa8c9"))          # water
	_poly(inside, [[0, 0.5], [1, 0.5], [1, 0.62], [0, 0.62]], Color("d8c7ae"))      # the quay
	var stone := Color("d9d2c4")
	var dome := Color("8c96a3")
	_poly(inside, [[0.25, 0.36], [0.75, 0.36], [0.75, 0.55], [0.25, 0.55]], stone)  # the walls
	# Small domes, the half domes, then the big dome.
	for x in [0.3, 0.4, 0.6, 0.7]:
		var c := _p(inside, x, 0.37)
		draw_circle(c, inside.size.x * 0.035, dome)
	for x in [0.4, 0.6]:
		var c := _p(inside, x, 0.33)
		draw_circle(c, inside.size.x * 0.06, dome)
	draw_circle(_p(inside, 0.5, 0.3), inside.size.x * 0.1, dome)
	_poly(inside, [[0.25, 0.37], [0.75, 0.37], [0.75, 0.4], [0.25, 0.4]], stone)
	# Two minarets with pointed caps.
	for x in [0.2, 0.8]:
		_poly(inside, [[x - 0.012, 0.12], [x + 0.012, 0.12], [x + 0.012, 0.55], [x - 0.012, 0.55]], stone)
		_poly(inside, [[x - 0.016, 0.12], [x + 0.016, 0.12], [x, 0.04]], dome)
	# A ferry crossing, and a couple of seagulls.
	_poly(inside, [[0.1, 0.74], [0.45, 0.74], [0.42, 0.82], [0.13, 0.82]], Color.WHITE)
	_poly(inside, [[0.17, 0.68], [0.36, 0.68], [0.36, 0.74], [0.17, 0.74]], Color("f2f2f2"))
	draw_rect(Rect2(_p(inside, 0.27, 0.62), inside.size * Vector2(0.015, 0.06)), Color("c8343c"))
	for g in [[0.62, 0.16], [0.7, 0.21]]:
		var c := _p(inside, g[0], g[1])
		draw_line(c + Vector2(-8, 0), c, Color.WHITE, 2.0)
		draw_line(c, c + Vector2(8, -2), Color.WHITE, 2.0)

