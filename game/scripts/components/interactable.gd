# interactable.gd
# ---------------------------------------------------------------------------
# Makes something in the world tappable: an overhead bin, a person, a door.
#
# Add it as a child of the thing, placed over the part people will tap:
#
#     var it := Interactable.new()
#     it.hint_text = "Your bag"
#     it.position = Vector2(0, -50)          # over the person's body
#     it.approach_cells = [Vector2i(3, 2)]   # where the player must stand
#     attendant.add_child(it)
#     it.tapped.connect(_on_attendant_tapped)
#
# What it does:
#   - while `enabled`, it shows a soft pulsing ring so players can see that it
#     can be tapped
#   - set_hinted(true) adds a bouncing arrow and a short label above it, to
#     gently point the player at the next thing to do
#   - Interactable.find_at() tells the scene which one (if any) was tapped
#
# The scene decides what a tap means (walk over first? open a menu?), by
# listening to the `tapped` signal. This node only handles looks and hit tests.
#
# In a 3D scene: put the Interactable in a CanvasLayer (screen space) and
# set `anchor_3d` to a node in the 3D world. Each frame it moves to where
# that node appears on screen, and hides while it's behind the camera.
# ---------------------------------------------------------------------------
class_name Interactable
extends Node2D

signal tapped

const GROUP := "interactables"
const RING_COLOR := Color(1.0, 0.93, 0.7)
const HINT_COLOR := Color(1.0, 0.82, 0.4)

## Short text shown above it when hinted, e.g. "Your bag".
@export var hint_text := ""
## How close to the centre a tap must land, in world pixels. Keep this
## generous: fingers are big (about 90-110 at our usual zoom).
@export var tap_radius := 56.0
## Can it be tapped right now?
@export var enabled := true:
	set(value):
		enabled = value
		visible = value
## Tiles where the player should stand to use it. Empty = usable from anywhere.
var approach_cells: Array[Vector2i] = []
## 3D scenes only: the 3D node this spot sits on (see the top of this file).
var anchor_3d: Node3D

var hinted := false
var _in_view := true   # false while a 3D anchor is behind the camera
var _time := 0.0
var _label: Label


func _ready() -> void:
	add_to_group(GROUP)
	z_index = 50   # draw rings and hints above people and furniture

	_label = Label.new()
	_label.text = hint_text
	_label.add_theme_font_size_override("font_size", 26)
	_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
	_label.add_theme_color_override("font_outline_color", Color(0.12, 0.09, 0.18))
	_label.add_theme_constant_override("outline_size", 10)
	_label.visible = false
	add_child(_label)
	visible = enabled


# Show or hide the "do this next" arrow and label.
func set_hinted(on: bool) -> void:
	hinted = on
	if _label == null:
		return   # not in the scene yet
	_label.text = hint_text
	_label.visible = on and hint_text != ""
	_label.reset_size()   # shrink/grow to fit the text
	queue_redraw()


# Is this world point (in the same space as our parent's parent...) on it?
func contains(world_point: Vector2) -> bool:
	return enabled and _in_view and is_visible_in_tree() \
		and global_position.distance_to(world_point) <= tap_radius


# Find the enabled Interactable under a world point, or null if none.
# If several overlap, the one whose centre is nearest wins.
static func find_at(tree: SceneTree, world_point: Vector2) -> Interactable:
	var best: Interactable = null
	var best_distance := INF
	for node in tree.get_nodes_in_group(GROUP):
		var it := node as Interactable
		if it and it.contains(world_point):
			var d := it.global_position.distance_to(world_point)
			if d < best_distance:
				best = it
				best_distance = d
	return best


func _process(delta: float) -> void:
	_time += delta
	if anchor_3d:
		_follow_anchor()
	if hinted:
		var bob := sin(_time * 4.0) * 6.0
		_label.position = Vector2(-_label.size.x / 2.0, -tap_radius - 96.0 + bob)
	queue_redraw()


# Move to where the 3D anchor shows up on screen.
func _follow_anchor() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_instance_valid(anchor_3d):
		return
	var point := anchor_3d.global_position
	_in_view = not camera.is_position_behind(point)
	position = camera.unproject_position(point)
	_label.visible = hinted and _in_view and hint_text != ""


func _draw() -> void:
	if not _in_view:
		return
	# A gently pulsing ring: "you can tap me".
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	var ring := RING_COLOR
	ring.a = 0.35 + 0.35 * pulse if hinted else 0.18 + 0.12 * pulse
	draw_arc(Vector2.ZERO, tap_radius * (0.85 + 0.08 * pulse), 0, TAU, 40, ring, 4.0, true)

	if hinted:
		# A bouncing arrow pointing down at the object.
		var bob := sin(_time * 4.0) * 6.0
		var tip := Vector2(0, -tap_radius - 8.0 + bob)
		draw_colored_polygon(PackedVector2Array([
			tip, tip + Vector2(-16, -22), tip + Vector2(16, -22)]), HINT_COLOR)
		draw_rect(Rect2(tip + Vector2(-6, -40), Vector2(12, 20)), HINT_COLOR)
