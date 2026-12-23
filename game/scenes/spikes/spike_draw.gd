# spike_draw.gd
# ---------------------------------------------------------------------------
# SPIKE (a throwaway try-out, see scenes/spikes/README.md): simple drawings
# of Eminönü seen from the FRONT (not from above, like the districts), for
# the two style try-outs: the postcard scenes and the first-person views.
#
# Every function draws onto any CanvasItem `ci`. `s` is the size: 1 = the
# normal size, 2 = twice as big (nearer to you).
# ---------------------------------------------------------------------------
class_name SpikeDraw

const STONE := Color("ddd5c6")
const LEAD := Color("8c96a3")
const DARK := Color("4d5866")
const GOLD := Color("d9b45a")
const SKY_TOP := Color("9fd3f0")
const SKY_BOTTOM := Color("e6f4fb")
const HAZE := Color("c9d6df")
const WATER := Color("4aa9d6")


# A soft sky, lighter towards the horizon.
static func sky(ci: CanvasItem, rect: Rect2) -> void:
	var steps := 24
	for i in steps:
		var y := rect.position.y + rect.size.y * i / steps
		ci.draw_rect(Rect2(rect.position.x, y, rect.size.x, rect.size.y / steps + 1),
			SKY_TOP.lerp(SKY_BOTTOM, float(i) / steps))


# The far-away city: flat, pale blocks with a few domes and minarets, so it
# never competes with what's near you.
static func city(ci: CanvasItem, x0: float, x1: float, base: float, color: Color, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var x := x0
	while x < x1:
		var w := rng.randf_range(30, 70)
		var h := rng.randf_range(30, 90)
		ci.draw_rect(Rect2(x, base - h, w + 1, h), color)
		if rng.randf() < 0.08:   # now and then a mosque on the skyline
			var r := rng.randf_range(18, 30)
			half_disc(ci, Vector2(x + w / 2.0, base - h), r, color.darkened(0.05))
			ci.draw_rect(Rect2(x + w / 2.0 + r + 6, base - h - r * 2.6, 5, r * 2.6), color.darkened(0.05))
		x += w


# A half circle sitting on `base` (the shape of a dome seen from the side).
static func half_disc(ci: CanvasItem, base: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array()
	for i in 21:
		var a := PI + PI * i / 20.0
		points.append(base + Vector2(cos(a) * r, sin(a) * r))
	ci.draw_colored_polygon(points, color)


# A lead dome with a little highlight and a finial.
static func dome(ci: CanvasItem, base: Vector2, r: float) -> void:
	half_disc(ci, base, r, LEAD)
	ci.draw_circle(base + Vector2(-r * 0.4, -r * 0.55), r * 0.14, LEAD.lightened(0.25))
	ci.draw_line(base + Vector2(0, -r), base + Vector2(0, -r - maxf(6, r * 0.2)), GOLD, maxf(2, r * 0.04))


# An arched window or doorway (a dark rectangle with a round top).
static func arch(ci: CanvasItem, bottom: Vector2, w: float, h: float, color := DARK) -> void:
	ci.draw_rect(Rect2(bottom.x - w / 2.0, bottom.y - h + w / 2.0, w, h - w / 2.0), color)
	ci.draw_circle(Vector2(bottom.x, bottom.y - h + w / 2.0), w / 2.0, color)


# A minaret: a slim tower with three balconies and a pointed lead cap.
static func minaret(ci: CanvasItem, base: Vector2, tall: float, s: float) -> void:
	var w := 16.0 * s
	ci.draw_rect(Rect2(base.x - w / 2.0, base.y - tall, w, tall), STONE.lightened(0.05))
	ci.draw_rect(Rect2(base.x, base.y - tall, w / 2.0, tall), STONE.darkened(0.08))
	for f in [0.55, 0.72, 0.86]:
		ci.draw_rect(Rect2(base.x - w, base.y - tall * f - 5 * s, w * 2.0, 7 * s), STONE.darkened(0.2))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(base.x - w * 0.6, base.y - tall),
		Vector2(base.x + w * 0.6, base.y - tall), Vector2(base.x, base.y - tall - 60 * s)]), LEAD)


# Yeni Mosque from the front: a wide stone hall with two rows of windows,
# a cascade of half domes and small domes, the big dome on its drum, and
# two minarets. About 600 * s wide; `base` is the middle of its foot.
static func mosque(ci: CanvasItem, base: Vector2, s: float) -> void:
	var hw := 300.0 * s
	var wall := 170.0 * s
	minaret(ci, base + Vector2(-hw - 30 * s, 0), 560.0 * s, s)
	minaret(ci, base + Vector2(hw + 30 * s, 0), 560.0 * s, s)
	# The big dome and its drum (behind the rest).
	var drum_top := base.y - wall - 70 * s
	ci.draw_rect(Rect2(base.x - 135 * s, drum_top, 270 * s, 72 * s), STONE)
	for i in 9:
		arch(ci, Vector2(base.x - 110 * s + i * 27.5 * s, drum_top + 60 * s), 9 * s, 34 * s)
	dome(ci, Vector2(base.x, drum_top), 135 * s)
	# Half domes and small domes on the shoulders.
	for side in [-1.0, 1.0]:
		dome(ci, Vector2(base.x + side * 150 * s, base.y - wall), 75 * s)
		dome(ci, Vector2(base.x + side * 250 * s, base.y - wall), 40 * s)
		ci.draw_rect(Rect2(base.x + side * 285 * s - 9 * s, base.y - wall - 50 * s, 18 * s, 50 * s), STONE)
		dome(ci, Vector2(base.x + side * 285 * s, base.y - wall - 50 * s), 12 * s)
	# The walls, with two rows of arched windows.
	ci.draw_rect(Rect2(base.x - hw, base.y - wall, hw * 2.0, wall), STONE)
	ci.draw_rect(Rect2(base.x - hw, base.y - wall, hw * 2.0, 8 * s), STONE.darkened(0.1))
	for row in [0.2, 0.62]:
		for i in 11:
			arch(ci, Vector2(base.x - hw + (i + 0.5) * hw * 2.0 / 11.0, base.y - wall * row), 16 * s, 44 * s)


# A row of arcades (a revak): arches under a row of small domes.
static func arcade(ci: CanvasItem, x0: float, x1: float, base: float, h: float, bays: int) -> void:
	var bay := (x1 - x0) / bays
	for i in bays:
		dome(ci, Vector2(x0 + (i + 0.5) * bay, base - h), bay * 0.42)
	ci.draw_rect(Rect2(x0, base - h, x1 - x0, h), STONE)
	ci.draw_rect(Rect2(x0, base - h, x1 - x0, h * 0.08), STONE.darkened(0.1))
	for i in bays:
		arch(ci, Vector2(x0 + (i + 0.5) * bay, base), bay * 0.62, h * 0.78, Color("6b7380"))


# The Spice Bazaar's gate: a long, low stone hall with a tall arch.
static func bazaar(ci: CanvasItem, x0: float, x1: float, base: float, h: float) -> void:
	var bays := int((x1 - x0) / (h * 0.7))
	for i in bays:
		dome(ci, Vector2(x0 + (i + 0.5) * (x1 - x0) / bays, base - h), h * 0.18)
	ci.draw_rect(Rect2(x0, base - h, x1 - x0, h), Color("d9b48a"))
	var mid := (x0 + x1) / 2.0
	ci.draw_rect(Rect2(mid - h * 0.35, base - h * 1.15, h * 0.7, h * 1.15), Color("cfa478"))
	arch(ci, Vector2(mid, base), h * 0.42, h * 0.85, Color("3b2f2a"))
	for i in 5:
		ci.draw_circle(Vector2(mid - h * 0.9 + i * h * 0.12, base - h * 0.06), h * 0.06,
			[Color("d9822b"), Color("c8343c"), Color("e3b23c"), Color("7a9a3a"), Color("b5542f")][i])


# A şadırvan (the courtyard fountain): basin, columns, a wide roof, a dome.
static func fountain(ci: CanvasItem, base: Vector2, s: float) -> void:
	ci.draw_rect(Rect2(base.x - 70 * s, base.y - 40 * s, 140 * s, 40 * s), STONE.darkened(0.08))
	for i in 7:
		ci.draw_circle(Vector2(base.x - 54 * s + i * 18 * s, base.y - 22 * s), 3 * s, GOLD)   # taps
	for i in 5:
		ci.draw_rect(Rect2(base.x - 72 * s + i * 34 * s, base.y - 120 * s, 6 * s, 80 * s), STONE.lightened(0.08))
	ci.draw_colored_polygon(PackedVector2Array([Vector2(base.x - 110 * s, base.y - 116 * s),
		Vector2(base.x + 110 * s, base.y - 116 * s), Vector2(base.x + 60 * s, base.y - 150 * s),
		Vector2(base.x - 60 * s, base.y - 150 * s)]), LEAD)
	dome(ci, Vector2(base.x, base.y - 150 * s), 36 * s)


# Hasan amca's red simit cart, with its glass case full of simit.
static func cart(ci: CanvasItem, base: Vector2, s: float) -> void:
	ci.draw_circle(base + Vector2(-50 * s, -14 * s), 14 * s, Color("3a3550"))   # wheels
	ci.draw_circle(base + Vector2(50 * s, -14 * s), 14 * s, Color("3a3550"))
	ci.draw_rect(Rect2(base.x - 80 * s, base.y - 80 * s, 160 * s, 60 * s), Color("c8343c"))
	ci.draw_rect(Rect2(base.x - 80 * s, base.y - 80 * s, 160 * s, 8 * s), Color("e8c26a"))
	ci.draw_rect(Rect2(base.x - 70 * s, base.y - 140 * s, 140 * s, 60 * s), Color(1, 1, 1, 0.45))
	for i in 3:
		for j in 2:
			ci.draw_arc(Vector2(base.x - 44 * s + i * 44 * s, base.y - 98 * s - j * 22 * s), 13 * s, 0, TAU,
				18, Color("c47a2c"), 7 * s)
	ci.draw_rect(Rect2(base.x - 84 * s, base.y - 146 * s, 168 * s, 8 * s), Color("c8343c"))


# A cat sitting (Susam is ginger), with a tail that swishes over time `t`.
static func cat(ci: CanvasItem, base: Vector2, s: float, fur: Color, t: float) -> void:
	ci.draw_colored_polygon(Iso.ellipse(base, 26 * s, 6 * s), Color(0, 0, 0, 0.15))
	var swish := sin(t * 2.0) * 8 * s
	ci.draw_line(base + Vector2(16 * s, -6 * s), base + Vector2(34 * s, -20 * s + swish), fur.darkened(0.1), 6 * s)
	ci.draw_colored_polygon(Iso.ellipse(base + Vector2(0, -18 * s), 18 * s, 18 * s), fur)
	ci.draw_circle(base + Vector2(-6 * s, -42 * s), 13 * s, fur)
	for side in [-1.0, 1.0]:
		var ear := base + Vector2(-6 * s + side * 8 * s, -52 * s)
		ci.draw_colored_polygon(PackedVector2Array([ear + Vector2(-5 * s, 2 * s), ear + Vector2(0, -10 * s),
			ear + Vector2(5 * s, 2 * s)]), fur)
	ci.draw_circle(base + Vector2(-11 * s, -44 * s), 2 * s, Color("2b2238"))
	ci.draw_circle(base + Vector2(-1 * s, -44 * s), 2 * s, Color("2b2238"))
	ci.draw_colored_polygon(Iso.ellipse(base + Vector2(-2 * s, -14 * s), 8 * s, 10 * s), Color.WHITE)   # white chest


# A few pigeons pecking.
static func pigeons(ci: CanvasItem, base: Vector2, s: float, t: float) -> void:
	for i in 6:
		var at := base + Vector2((i - 2.5) * 22 * s, (i % 2) * 8 * s)
		var peck := 3.0 * s if fmod(t * 1.3 + i * 0.7, 2.0) < 0.3 else 0.0
		ci.draw_colored_polygon(Iso.ellipse(at + Vector2(0, -6 * s), 9 * s, 6 * s), Color("8f97a3"))
		ci.draw_circle(at + Vector2(-8 * s, -11 * s + peck), 4.5 * s, Color("6d7583"))
		ci.draw_line(at + Vector2(-11 * s, -11 * s + peck), at + Vector2(-15 * s, -10 * s + peck), Color("d9a35b"), 2 * s)


# A seagull standing on something.
static func gull(ci: CanvasItem, base: Vector2, s: float, t: float) -> void:
	var look := 1.0 if fmod(t, 5.0) < 2.5 else -1.0
	ci.draw_colored_polygon(Iso.ellipse(base + Vector2(0, -16 * s), 14 * s, 9 * s), Color.WHITE)
	ci.draw_colored_polygon(Iso.ellipse(base + Vector2(4 * s, -19 * s), 10 * s, 5 * s), Color("aab3bf"))
	ci.draw_circle(base + Vector2(-11 * s * look, -27 * s), 7 * s, Color.WHITE)
	ci.draw_line(base + Vector2(-17 * s * look, -27 * s), base + Vector2(-24 * s * look, -26 * s), Color("e8b13c"), 3 * s)


# A white city ferry with a blue band and a red funnel.
static func ferry(ci: CanvasItem, base: Vector2, s: float) -> void:
	ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-150 * s, -40 * s), base + Vector2(150 * s, -40 * s),
		base + Vector2(130 * s, 0), base + Vector2(-140 * s, 0)]), Color("f4f1ea"))
	ci.draw_rect(Rect2(base.x - 146 * s, base.y - 26 * s, 290 * s, 8 * s), Color("2f6db5"))
	ci.draw_rect(Rect2(base.x - 100 * s, base.y - 72 * s, 190 * s, 32 * s), Color("f8f6f0"))
	for i in 7:
		ci.draw_rect(Rect2(base.x - 90 * s + i * 26 * s, base.y - 64 * s, 16 * s, 14 * s), Color("6f8fae"))
	ci.draw_rect(Rect2(base.x + 10 * s, base.y - 100 * s, 20 * s, 28 * s), Color("c8343c"))


# Galata Tower far away on its hill.
static func galata_tower(ci: CanvasItem, base: Vector2, s: float, color: Color) -> void:
	ci.draw_rect(Rect2(base.x - 14 * s, base.y - 110 * s, 28 * s, 110 * s), color)
	ci.draw_rect(Rect2(base.x - 17 * s, base.y - 118 * s, 34 * s, 8 * s), color.darkened(0.1))
	ci.draw_colored_polygon(PackedVector2Array([base + Vector2(-17 * s, -118 * s), base + Vector2(17 * s, -118 * s),
		base + Vector2(0, -158 * s)]), color.darkened(0.15))


# A tiny twinkling star over something you can tap: a quieter cue than a
# ring, only noticeable when you look for it.
static func sparkle(ci: CanvasItem, at: Vector2, t: float, phase: float) -> void:
	var k := 0.5 + 0.5 * sin(t * 2.4 + phase)
	var r := 5.0 + 5.0 * k
	var c := Color(1, 0.97, 0.85, 0.35 + 0.55 * k)
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r * 1.6), at + Vector2(r * 0.35, -r * 0.35),
		at + Vector2(r * 1.6, 0), at + Vector2(r * 0.35, r * 0.35), at + Vector2(0, r * 1.6),
		at + Vector2(-r * 0.35, r * 0.35), at + Vector2(-r * 1.6, 0), at + Vector2(-r * 0.35, -r * 0.35)]), c)
