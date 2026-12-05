# person.gd
# ---------------------------------------------------------------------------
# A greybox person: simple shapes in flat colours (legs, body, head, hair,
# and an optional bag or scarf). Real art will replace this later.
#
# The node's position is where the person's feet touch the floor.
#
# A "look" is a Dictionary of colours:
#   { "skin": Color, "hair": Color, "top": Color, "legs": Color,
#     "bag": Color (optional), "scarf": Color (optional) }
#
# The player's look is saved in GameState as colour NUMBERS (indexes into
# the palettes below), e.g. { "hair": 2, "top": 0, "bag": 1 }.
# Person.look_from_avatar() turns those numbers into colours.
# ---------------------------------------------------------------------------
class_name Person
extends Node2D

# Choices on the "Freshen up" screen. Add colours at the END of a list, so
# saved numbers keep pointing at the same colours.
const HAIR_COLORS: Array[Color] = [
	Color("3b2a20"), Color("141218"), Color("a8642f"), Color("e0bd72"), Color("8e6bbf"),
]
const TOP_COLORS: Array[Color] = [
	Color("e07a5f"), Color("3d7ea6"), Color("81b29a"), Color("f2cc8f"), Color("b56576"),
]
const BAG_COLORS: Array[Color] = [
	Color("e9b44c"), Color("4a6fa5"), Color("2e2e38"), Color("c8553d"), Color("7fb7be"),
]
const AVATAR_SKIN := Color("c98e6b")
const AVATAR_LEGS := Color("3a3550")

## Sitting in a seat (draws a shorter figure without legs).
@export var seated := false:
	set(value):
		seated = value
		queue_redraw()

var look: Dictionary = {}:
	set(value):
		look = value
		queue_redraw()


func _draw() -> void:
	Person.draw_figure(self, look, seated, Vector2.ZERO)


# Turn the saved avatar numbers into a look. `with_bag` is false until the
# player has taken their bag out of the overhead bin.
static func look_from_avatar(avatar: Dictionary, with_bag := true) -> Dictionary:
	var result := {
		"skin": AVATAR_SKIN,
		"legs": AVATAR_LEGS,
		"hair": _pick(HAIR_COLORS, avatar.get("hair", 0)),
		"top": _pick(TOP_COLORS, avatar.get("top", 0)),
	}
	if with_bag:
		result["bag"] = _pick(BAG_COLORS, avatar.get("bag", 0))
	return result


# Safe palette lookup: a bad number from an old save gives colour 0.
static func _pick(palette: Array[Color], index) -> Color:
	var i := int(index)
	return palette[i] if i >= 0 and i < palette.size() else palette[0]


# Draw a figure onto any CanvasItem, with its feet at `at`. Static, so seats
# can draw their passengers too (between the cushion and the seat back).
static func draw_figure(ci: CanvasItem, look: Dictionary, seated: bool, at: Vector2) -> void:
	var skin: Color = look.get("skin", Color("d9a07a"))
	var hair: Color = look.get("hair", Color("3b2a20"))
	var top: Color = look.get("top", Color("8a8fa3"))
	var legs: Color = look.get("legs", Color("3a3550"))

	# Height of the bottom of the body: on the floor, or on a seat cushion.
	var base := at.y - (24.0 if seated else 0.0)

	if not seated:
		ci.draw_colored_polygon(Iso.ellipse(at, 22, 10), Color(0, 0, 0, 0.18))   # shadow
		ci.draw_rect(Rect2(at.x - 10, base - 32, 20, 32), legs)
		base -= 28.0

	# Body: a rectangle with a round top (shoulders).
	ci.draw_rect(Rect2(at.x - 16, base - 34, 32, 34), top)
	ci.draw_circle(Vector2(at.x, base - 34), 16, top)

	if look.has("scarf"):
		ci.draw_rect(Rect2(at.x - 12, base - 50, 24, 9), look["scarf"])

	# Head, with hair over the top and back (we mostly see people from behind).
	var head := Vector2(at.x, base - 62)
	ci.draw_circle(head, 13, skin)
	ci.draw_circle(head + Vector2(0, -3), 13, hair)
	ci.draw_circle(head + Vector2(-5, 3), 7, skin)   # a bit of face showing

	if look.has("bag") and not seated:
		var bag: Color = look["bag"]
		ci.draw_line(Vector2(at.x - 10, base - 44), Vector2(at.x + 16, base - 14), bag.darkened(0.3), 4)
		ci.draw_rect(Rect2(at.x + 10, base - 22, 18, 22), bag)
