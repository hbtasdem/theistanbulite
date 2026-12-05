# cabin_piece.gd
# ---------------------------------------------------------------------------
# One piece of cabin furniture standing on one tile: a seat (maybe with a
# seated passenger), a galley counter or a lavatory block. Greybox only:
# flat-coloured boxes.
#
# Each piece is its own node inside the Y-sorted "Actors" node, so people
# walking around are drawn in front of or behind it correctly.
# ---------------------------------------------------------------------------
class_name CabinPiece
extends Node2D

enum Kind { SEAT, GALLEY, LAVATORY }

const SEAT_TOP := Color("6a7a99")
const SEAT_LEFT := Color("53607c")
const SEAT_RIGHT := Color("465169")
const COUNTER_TOP := Color("e9e4da")
const COUNTER_LEFT := Color("c9c2b6")
const COUNTER_RIGHT := Color("b3ab9f")

var kind := Kind.SEAT
var cell := Vector2i.ZERO
var passenger: Dictionary = {}   # a Person look, or empty for an empty seat


func _init(piece_kind: Kind, piece_cell: Vector2i, seated_look: Dictionary = {}) -> void:
	kind = piece_kind
	cell = piece_cell
	passenger = seated_look
	position = Iso.cell_center(cell)


func _draw() -> void:
	# Boxes are given in tile units around our own tile, so pass -position
	# as the origin: that turns world points into points local to this node.
	var o := -position
	var a := float(cell.x)
	var b := float(cell.y)

	match kind:
		Kind.SEAT:
			# Seats face the front of the plane (towards smaller gx, upper-left),
			# so the seat back is on the +gx side, nearest to the camera.
			Iso.draw_box(self, a + 0.18, b + 0.12, a + 0.78, b + 0.88, 0, 24,
				SEAT_TOP, SEAT_LEFT, SEAT_RIGHT, o)
			if not passenger.is_empty():
				Person.draw_figure(self, passenger, true, Vector2.ZERO)
			Iso.draw_box(self, a + 0.74, b + 0.12, a + 0.92, b + 0.88, 0, 64,
				SEAT_TOP.lightened(0.08), SEAT_LEFT, SEAT_RIGHT, o)
		Kind.GALLEY:
			Iso.draw_box(self, a + 0.05, b + 0.02, a + 0.85, b + 0.98, 0, 70,
				COUNTER_TOP, COUNTER_LEFT, COUNTER_RIGHT, o)
		Kind.LAVATORY:
			Iso.draw_box(self, a + 0.05, b + 0.05, a + 0.95, b + 0.95, 0, 90,
				COUNTER_TOP, COUNTER_LEFT, COUNTER_RIGHT, o)
