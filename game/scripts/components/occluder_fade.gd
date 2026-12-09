# occluder_fade.gd
# ---------------------------------------------------------------------------
# Makes its parent (a building, a tower) fade to see-through while the
# player is BEHIND it, so you never lose sight of yourself.
#
# "Behind" means: higher up the screen than the parent's front point (so
# it's drawn in front of the player), within its width, and below its top.
# CellNode adds one automatically when its `fades` is on.
# ---------------------------------------------------------------------------
class_name OccluderFade
extends Node

## How see-through it gets: 1 = solid, 0 = invisible.
@export var faded_alpha := 0.35
## Half the parent's width on screen, in pixels.
@export var half_width := 64.0
## The parent's height on screen, in pixels (from its front point up).
@export var height := 120.0
## How fast it fades (bigger = quicker).
@export var speed := 6.0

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
		and absf(feet.x - here.x) < half_width
	var goal := faded_alpha if behind else 1.0
	_parent.modulate.a = lerpf(_parent.modulate.a, goal, 1.0 - exp(-speed * delta))
