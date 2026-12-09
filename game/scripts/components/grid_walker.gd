# grid_walker.gd
# ---------------------------------------------------------------------------
# Makes its PARENT node walk across an isometric tile grid, one tile at a
# time, finding a way around obstacles (pathfinding).
#
# How to use:
#     var walker := GridWalker.new()
#     person.add_child(walker)
#     walker.setup(grid, Vector2i(9, 0))      # grid is an AStarGrid2D
#     walker.walk_to(Vector2i(1, 10))         # returns false if no way there
#
# Pathfinding: AStarGrid2D is Godot's built-in "find the shortest route on a
# grid" tool. Cells marked "solid" are obstacles (seats, people, walls).
# ---------------------------------------------------------------------------
class_name GridWalker
extends Node

signal stepped(cell: Vector2i)   # entered a new tile
signal arrived(cell: Vector2i)   # reached the end of the walk

## Walking speed in world pixels per second.
@export var speed := 140.0

var grid: AStarGrid2D
var cell := Vector2i.ZERO        # the tile we're on (or leaving)

var _body: Node2D                # the node we move (our parent)
var _path: Array[Vector2i] = []  # tiles still to visit after _next
var _next := Vector2i.ZERO       # the tile we're stepping into...
var _moving := false             # ...while this is true
var _progress := 0.0             # 0..1 along the current step


func setup(walk_grid: AStarGrid2D, start: Vector2i) -> void:
	grid = walk_grid
	_body = get_parent() as Node2D
	place_at(start)


# Jump straight to a tile (no walking).
func place_at(target: Vector2i) -> void:
	stop()
	_moving = false
	cell = target
	_body.position = Iso.cell_center(cell)


func is_walking() -> bool:
	return _moving


# Start walking to `target`. Returns false if there's no way to get there.
func walk_to(target: Vector2i) -> bool:
	# If we're mid-step, plan from the tile we're stepping into, so the
	# current step finishes smoothly instead of snapping back.
	var from := _next if _moving else cell
	var route := path_to(target, from)
	if route.is_empty():
		return false

	_path = route.slice(1)   # route[0] is the start tile itself
	if not _moving:
		if _path.is_empty():
			arrived.emit(cell)   # already standing there
		else:
			_start_next_step()
	return true


# The list of tiles from `from` (default: where we stand) to `target`,
# or an empty list if it can't be reached. Handy to compare distances.
func path_to(target: Vector2i, from := cell) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if not grid.is_in_boundsv(target) or grid.is_point_solid(target):
		return result
	result.assign(grid.get_id_path(from, target))
	return result


# Stop after the current step.
func stop() -> void:
	_path.clear()


func _start_next_step() -> void:
	_next = _path.pop_front()
	_moving = true
	_progress = 0.0


func _process(delta: float) -> void:
	if not _moving:
		return

	var from := Iso.cell_center(cell)
	var to := Iso.cell_center(_next)
	_progress += speed * delta / from.distance_to(to)

	if _progress >= 1.0:
		cell = _next
		_moving = false
		_body.position = to
		stepped.emit(cell)
		# A `stepped` listener may have started a new walk: only carry on
		# (or finish) if it didn't.
		if not _moving:
			if _path.is_empty():
				arrived.emit(cell)
			else:
				_start_next_step()
		return

	_body.position = from.lerp(to, _progress)
