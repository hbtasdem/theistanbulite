# walker.gd
# ---------------------------------------------------------------------------
# Something that walks the tile grid one tile at a time, at a steady speed:
# the avatar and the cats both use it.
#
# The Walker node's own position is always on FLAT ground. That matters for
# depth sorting: the "Objects" node sorts its children by their y position
# (Y-sort), so whoever stands lower on screen is drawn in front.
# On the raised street the artwork is lifted up by a child node called
# `lift`, so the drawing goes up but the sorting position doesn't change.
#
#   Walker (flat ground position, used for Y-sort)
#   └── lift (moved up by the tile's height)
#       └── shadow, body... (added by main.gd)
# ---------------------------------------------------------------------------
class_name Walker
extends Node2D

signal stepped(cell: Vector2i)   # entered a new tile
signal arrived(cell: Vector2i)   # the walk is over

var map: MapData
var speed := 100.0              # pixels per second

var cell := Vector2i.ZERO       # the tile we are standing on (or leaving)
var next_cell := Vector2i.ZERO  # the tile we are stepping into...
var is_moving := false          # ...when this is true
var progress := 0.0             # 0..1 along the current step
var step_length := 1.0          # length of the current step in pixels
var path: Array[Vector2i] = []  # the tiles still to visit after next_cell
var facing_left := false

var lift := Node2D.new()


func _init(map_data: MapData, start: Vector2i, walk_speed: float) -> void:
	map = map_data
	cell = start
	speed = walk_speed
	add_child(lift)
	update_position()


# Start walking to `target`. Returns false if there is no way there.
func walk_to(target: Vector2i) -> bool:
	# If we are mid-step, plan from the tile we are stepping into,
	# so the current step finishes smoothly.
	var from := next_cell if is_moving else cell
	var route := map.find_path(from, target)
	if route.is_empty():
		return false

	path.assign(route.slice(1))   # route[0] is the start tile itself

	if not is_moving:
		if path.is_empty():
			arrived.emit(cell)   # already standing there
		else:
			_start_next_step()
	return true


func stop() -> void:
	path.clear()


func _start_next_step() -> bool:
	if path.is_empty():
		is_moving = false
		return false

	next_cell = path.pop_front()
	is_moving = true
	progress = 0.0

	var from := Iso.tile_center(cell)
	var to := Iso.tile_center(next_cell)
	step_length = from.distance_to(to)

	if to.x != from.x:
		facing_left = to.x < from.x
	return true


func _process(delta: float) -> void:
	if not is_moving:
		return

	progress += speed * delta / step_length

	if progress >= 1.0:
		# Arrived on the next tile.
		cell = next_cell
		is_moving = false
		progress = 0.0

		stepped.emit(cell)

		# Whoever listens to `stepped` may have started a new walk,
		# so only carry on (or finish) if not.
		if not is_moving and not _start_next_step():
			arrived.emit(cell)

	update_position()


# Place the walker between the current and next tile.
func update_position() -> void:
	var a := Iso.tile_center(cell)
	var h := map.height_at(cell)

	if is_moving:
		var b := Iso.tile_center(next_cell)
		a = a.lerp(b, progress)
		h = lerpf(h, map.height_at(next_cell), progress)

	position = a          # flat ground: used for depth sorting
	lift.position.y = -h  # raised tiles lift the artwork


# Where the walker appears on screen (in world pixels), including the lift.
func lifted_position() -> Vector2:
	return global_position + lift.position
