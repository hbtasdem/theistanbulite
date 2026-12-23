# occluder_fade.gd
# ---------------------------------------------------------------------------
# Makes its parent (a building, a tower) fade to see-through while the
# player is BEHIND it, so you never lose sight of yourself.
#
# "Behind" means: higher up the screen than the parent's front point (so
# it's drawn in front of the player), between its left and right edges
# (with a little extra for the player's body), and below its top.
# For a CellNode (a building on the grid), the player must also really be
# behind it on the grid: standing beside a big building, like Yeni
# Mosque, doesn't count, even if you're higher up the screen.
# CellNode adds one automatically when its `fades` is on.
# ---------------------------------------------------------------------------
class_name OccluderFade
extends Node

## How see-through it gets: 1 = solid, 0 = invisible.
@export var faded_alpha := 0.35
## How far the parent reaches left and right of its front point, in pixels.
## (A long house reaches further on one side than the other.)
@export var left := 64.0
@export var right := 64.0
## The parent's height on screen, in pixels (from its front point up).
@export var height := 120.0
## How fast it fades (bigger = quicker).
@export var speed := 6.0

## Half the width of a person: if any of the player is hidden, it fades.
const BODY_HALF_WIDTH := 16.0

var _parent: CanvasItem


func _ready() -> void:
	_parent = get_parent() as CanvasItem


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if _parent == null or player == null:
		return
	var here: Vector2 = _parent.global_position
	# The player's body reaches about 90 pixels above their feet.
	var feet := player.global_position
	var behind := feet.y < here.y and feet.y > here.y - height - 90.0 \
		and feet.x > here.x - left - BODY_HALF_WIDTH and feet.x < here.x + right + BODY_HALF_WIDTH
	var building := _parent as CellNode
	if behind and building:
		# Behind on the grid: not past its front edges (x and y).
		var at := Iso.to_grid(feet - building.get_parent().global_position)
		behind = at.x < building.cell.x + building.footprint.x and at.y < building.cell.y + building.footprint.y
	var goal := faded_alpha if behind else 1.0
	_parent.modulate.a = lerpf(_parent.modulate.a, goal, 1.0 - exp(-speed * delta))
