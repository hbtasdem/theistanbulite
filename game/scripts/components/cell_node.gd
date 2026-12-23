# cell_node.gd
# ---------------------------------------------------------------------------
# Something that stands on the tiles of a district: a building, a tower, a
# person, a sign. It's the shared base of the district components (Landmark,
# NPC, TipSpot, Collectible, Secret, ExitPoint, ActivitySpot), and can also
# be used on its own for plain props like houses.
#
# In the Inspector:
#   cell       the tile it stands on (its top corner, for big things)
#   footprint  how many tiles it covers (2 x 2 for a small tower)
#   solid      can't walk through it (the district marks its tiles)
#   fades      turns see-through when the player walks behind it
#
# The node moves itself onto its tiles, so to move something, change `cell`.
# Its position is the FRONT of its footprint (lowest point on screen): the
# world is y-sorted, so things further down the screen are drawn in front.
#
# Tappable things set `hint_text` (and `tappable = true`). When tapped, the
# district walks the player next to it (unless walk_to_use is false), then
# calls interact(). Each component overrides interact() to do its thing.
#
# Visuals live in separate child nodes (named *_placeholder for now), so
# real art can replace them without changing any code.
# ---------------------------------------------------------------------------
class_name CellNode
extends Node2D

## The tile it stands on (for footprints bigger than 1x1: the top corner).
@export var cell := Vector2i.ZERO
## How many tiles it covers, along x and y.
@export var footprint := Vector2i.ONE
## Blocks walking on its tiles.
@export var solid := true
## Fades to see-through when the player is behind it (buildings, towers).
@export var fades := false
## How tall it is on screen, in pixels (used by the fade check).
@export var screen_height := 80.0

@export_group("Tapping")
## Can it be tapped?
@export var tappable := false
## Short label shown above it when hinted, e.g. "Gizem, tower guide".
@export var hint_text := ""
## Where the tap ring sits, relative to the node (negative y = higher up).
@export var tap_offset := Vector2(0, -40)
## Walk next to it before using it? (No for things on rooftops.)
@export var walk_to_use := true

var interactable: Interactable


func _ready() -> void:
	position = anchor_point()
	if fades:
		var fade := OccluderFade.new()
		# The footprint's left corner is footprint.x tiles left of the front
		# corner, its right corner footprint.y tiles right.
		fade.left = footprint.x * Iso.HALF_W
		fade.right = footprint.y * Iso.HALF_W
		fade.height = screen_height
		add_child(fade)
	if tappable:
		interactable = Interactable.new()
		interactable.hint_text = hint_text
		interactable.position = tap_offset
		add_child(interactable)


# Where this node sits in the world: the middle of a single tile, or the
# front corner of a bigger footprint.
func anchor_point() -> Vector2:
	if footprint == Vector2i.ONE:
		return Iso.cell_center(cell)
	return Iso.point(cell.x + footprint.x, cell.y + footprint.y)


# Every tile it covers.
func cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for x in footprint.x:
		for y in footprint.y:
			result.append(cell + Vector2i(x, y))
	return result


# What happens when the player uses it. Components override this (it may
# use `await`). `district` is the District it belongs to.
func interact(_district: District) -> void:
	pass
