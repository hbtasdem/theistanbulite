# cabin_3d.gd
# ---------------------------------------------------------------------------
# Builds the plane cabin in 3D out of plain boxes (greybox): floor, walls
# with windows glowing with soft morning light, seats, overhead bins, the door, the jet
# bridge outside it, a few calm passengers and Elif, the flight attendant.
#
# Units are METRES. Directions, looking from the back of the plane:
#   x: 0 = left wall (your window side) ... 5.3 = right wall
#   y: 0 = floor, up is positive
#   z: front of the plane is at small z, the back at large z
#      (so walking towards the front means z gets SMALLER)
#
# Seen from above (2-4-2 seating, two aisles):
#
#   front wall (z = -0.6)  [galley counters]
#   DOOR (left wall, z 0.2..1.1)         Elif (in front of row 1)
#   row 1  A C | D E F G | H K          (z = 2.0)
#   ...
#   row 8  A C | D E F G | H K          (z = 7.95)  ← you sit in 8A
#   rear wall (z = 9.6)
#         ^your aisle (x = 1.35)
#
# The chapter script uses the named points below (eye positions, anchors)
# and a few nodes this script creates (bin lid, door panel).
# ---------------------------------------------------------------------------
class_name Cabin3D
extends Node3D

const WIDTH := 5.3
const FRONT_Z := -0.6
const BACK_Z := 9.6
const CEILING := 2.25

const ROW_COUNT := 8
const FIRST_ROW_Z := 2.0
const ROW_PITCH := 0.85
const SEAT_X: Array[float] = [0.35, 0.85, 1.9, 2.4, 2.9, 3.4, 4.45, 4.95]
const AISLE_X := 1.35                 # the middle of YOUR aisle
const PLAYER_ROW := 7                 # 0 = first row, so 7 = the last row
const DOOR_Z0 := 0.2                  # the doorway in the left wall
const DOOR_Z1 := 1.1
const DOOR_HEIGHT := 1.95
const BRIDGE_LENGTH := 9.0

# Only a few other passengers: [row, seat index into SEAT_X]. Calm and cozy.
const PASSENGERS: Array[Vector2i] = [
	Vector2i(1, 4), Vector2i(2, 7), Vector2i(3, 0), Vector2i(5, 2), Vector2i(6, 6),
]
# Elif stands at the front end of YOUR aisle, where no bins hang overhead,
# so you can see her face the whole way down.
const ELIF_POSITION := Vector3(1.4, 0, 1.15)

# Colours (flat greybox palette).
const FLOOR := Color("cfc6b8")
const CARPET := Color("8c7fa0")
const WALL := Color("ede7dd")
const CEILING_COLOR := Color("f4f0e8")
const WINDOW_GLOW := Color("cfe6f7")   # morning sky blue, to match the window view
const SEAT := Color("5e6e8c")
const HEADREST := Color("8796b3")
const BIN := Color("e6e0d6")
const BIN_EDGE := Color("c9c2b6")
const BIN_GLOW := Color("ffd27a")   # your bin's door while it's hinted
const DOOR := Color("c9c2b6")
const BRIDGE := Color("a9a3b3")
const PASSENGER_SKIN: Array[Color] = [Color("f1c7a5"), Color("d9a07a"), Color("a86b4c"), Color("6e4430")]

# Filled in by _ready(), used by the chapter script:
var bin_lid_pivot: Node3D      # rotate this to open your bin
var _bin_lid: MeshInstance3D
var door_panel: Node3D         # slide this to open the door
var window_anchor: Marker3D    # where the "Your window" hint sits
var bin_anchor: Marker3D
var elif_anchor: Marker3D
var door_anchor: Marker3D

var _materials := {}           # Color -> material, so each colour is made once


func row_z(row: int) -> float:
	return FIRST_ROW_Z + row * ROW_PITCH


func _ready() -> void:
	_build_shell()
	_build_seats_and_bins()
	_build_door_and_bridge()
	_build_people()

	var player_z := row_z(PLAYER_ROW)
	# The window just ahead of your seat: the one you can see while seated.
	window_anchor = _marker(Vector3(0.02, 1.15, player_z - ROW_PITCH - 0.1))
	bin_anchor = _marker(Vector3(1.05, 1.81, player_z))
	elif_anchor = _marker(ELIF_POSITION + Vector3(0, 1.25, 0))
	door_anchor = _marker(Vector3(0.0, 1.05, (DOOR_Z0 + DOOR_Z1) / 2.0))


# --- Floor, ceiling and walls ----------------------------------------------

func _build_shell() -> void:
	var length := BACK_Z - FRONT_Z
	var mid_z := (BACK_Z + FRONT_Z) / 2.0
	_box(Vector3(WIDTH, 0.05, length), Vector3(WIDTH / 2.0, -0.025, mid_z), FLOOR)
	_box(Vector3(WIDTH, 0.05, length), Vector3(WIDTH / 2.0, CEILING + 0.025, mid_z), CEILING_COLOR)
	# Aisle carpets.
	for x in [AISLE_X, 3.95]:
		_box(Vector3(0.5, 0.01, row_z(ROW_COUNT - 1) - FIRST_ROW_Z + 1.2),
			Vector3(x, 0.005, (FIRST_ROW_Z + row_z(ROW_COUNT - 1)) / 2.0), CARPET)

	# Left wall, in three pieces around the doorway.
	_box(Vector3(0.1, CEILING, DOOR_Z0 - FRONT_Z), Vector3(-0.05, CEILING / 2.0, (FRONT_Z + DOOR_Z0) / 2.0), WALL)
	_box(Vector3(0.1, CEILING, BACK_Z - DOOR_Z1), Vector3(-0.05, CEILING / 2.0, (DOOR_Z1 + BACK_Z) / 2.0), WALL)
	_box(Vector3(0.1, CEILING - DOOR_HEIGHT, DOOR_Z1 - DOOR_Z0),
		Vector3(-0.05, (CEILING + DOOR_HEIGHT) / 2.0, (DOOR_Z0 + DOOR_Z1) / 2.0), WALL)
	# Right, front and back walls.
	_box(Vector3(0.1, CEILING, length), Vector3(WIDTH + 0.05, CEILING / 2.0, mid_z), WALL)
	_box(Vector3(WIDTH, CEILING, 0.1), Vector3(WIDTH / 2.0, CEILING / 2.0, FRONT_Z - 0.05), WALL.darkened(0.05))
	_box(Vector3(WIDTH, CEILING, 0.1), Vector3(WIDTH / 2.0, CEILING / 2.0, BACK_Z + 0.05), WALL.darkened(0.05))

	# Windows: one per row on both walls, glowing with morning light.
	for row in ROW_COUNT:
		var z := row_z(row) - 0.1
		_box(Vector3(0.02, 0.36, 0.26), Vector3(0.01, 1.15, z), WINDOW_GLOW, true)
		_box(Vector3(0.02, 0.36, 0.26), Vector3(WIDTH - 0.01, 1.15, z), WINDOW_GLOW, true)

	# Galley counters at the front, to the right of the doorway area.
	_box(Vector3(2.6, 1.0, 0.5), Vector3(3.3, 0.5, FRONT_Z + 0.25), BIN_EDGE)


# --- Seats and overhead bins ------------------------------------------------

func _build_seats_and_bins() -> void:
	for row in ROW_COUNT:
		var z := row_z(row)
		for x in SEAT_X:
			# Seats face the front (smaller z), so their backs are on the +z side:
			# walking down the aisle, you see the backs of the seats ahead.
			_box(Vector3(0.46, 0.14, 0.48), Vector3(x, 0.42, z), SEAT)            # cushion
			_box(Vector3(0.46, 0.6, 0.1), Vector3(x, 0.75, z + 0.24), SEAT)       # back
			_box(Vector3(0.4, 0.14, 0.11), Vector3(x, 1.1, z + 0.24), HEADREST)  # headrest

		# Overhead bins: left (over A-C), middle (over D-G), right (over H-K).
		for span in [Vector2(0.0, 1.05), Vector2(1.65, 3.65), Vector2(4.25, WIDTH)]:
			var width: float = span.y - span.x
			_box(Vector3(width, 0.38, ROW_PITCH - 0.04), Vector3(span.x + width / 2.0, 1.81, z), BIN)

		# Bin doors (the faces you see from the aisles), slightly darker.
		if row != PLAYER_ROW:
			_box(Vector3(0.03, 0.36, ROW_PITCH - 0.06), Vector3(1.065, 1.81, z), BIN_EDGE)
		_box(Vector3(0.03, 0.36, ROW_PITCH - 0.06), Vector3(1.635, 1.81, z), BIN_EDGE)
		_box(Vector3(0.03, 0.36, ROW_PITCH - 0.06), Vector3(3.665, 1.81, z), BIN_EDGE)
		_box(Vector3(0.03, 0.36, ROW_PITCH - 0.06), Vector3(4.235, 1.81, z), BIN_EDGE)

	# YOUR bin's door hangs from a hinge at its top edge, so it can swing up.
	bin_lid_pivot = Node3D.new()
	bin_lid_pivot.position = Vector3(1.065, 2.0, row_z(PLAYER_ROW))
	add_child(bin_lid_pivot)
	_bin_lid = _box(Vector3(0.03, 0.38, ROW_PITCH - 0.06), Vector3(0, -0.19, 0), BIN_EDGE, false, bin_lid_pivot)


# --- Door and jet bridge -----------------------------------------------------

func _build_door_and_bridge() -> void:
	var door_mid := (DOOR_Z0 + DOOR_Z1) / 2.0
	var door_width := DOOR_Z1 - DOOR_Z0

	# The door panel fills the doorway until it slides open.
	door_panel = Node3D.new()
	door_panel.position = Vector3(-0.02, 0, door_mid)
	add_child(door_panel)
	_box(Vector3(0.08, DOOR_HEIGHT, door_width), Vector3(0, DOOR_HEIGHT / 2.0, 0), DOOR, false, door_panel)
	_box(Vector3(0.1, 0.06, 0.3), Vector3(0.03, 1.0, 0.25), Color("8e8496"), false, door_panel)   # handle

	# The jet bridge: a corridor going out to the left (towards -x), with a
	# warm, bright terminal at the far end.
	var bridge_mid := -BRIDGE_LENGTH / 2.0
	var bridge_width := door_width + 0.5
	_box(Vector3(BRIDGE_LENGTH, 0.05, bridge_width), Vector3(bridge_mid, -0.025, door_mid), BRIDGE)
	_box(Vector3(BRIDGE_LENGTH, 0.05, bridge_width), Vector3(bridge_mid, 2.2, door_mid), BRIDGE.lightened(0.3))
	_box(Vector3(BRIDGE_LENGTH, 2.2, 0.05), Vector3(bridge_mid, 1.1, door_mid - bridge_width / 2.0), BRIDGE.lightened(0.15))
	_box(Vector3(BRIDGE_LENGTH, 2.2, 0.05), Vector3(bridge_mid, 1.1, door_mid + bridge_width / 2.0), BRIDGE.lightened(0.15))
	_box(Vector3(0.05, 2.2, bridge_width), Vector3(-BRIDGE_LENGTH, 1.1, door_mid), Color("ffe2a8"), true)


# --- People -----------------------------------------------------------------

func _build_people() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for seat in PASSENGERS:
		var person := Person3D.new()
		person.seated = true
		person.look = {
			"skin": PASSENGER_SKIN[rng.randi() % PASSENGER_SKIN.size()],
			"hair": Person.HAIR_COLORS[rng.randi() % 3],
			"top": Color.from_hsv(rng.randf(), 0.25, 0.65),
		}
		person.position = Vector3(SEAT_X[seat.y], 0, row_z(seat.x) + 0.02)
		person.rotation.y = PI   # facing the front of the plane, like the seats
		add_child(person)

	var attendant := Person3D.new()
	attendant.look = { "skin": Color("d9a07a"), "hair": Color("2a1d18"), "top": Color("2f4b7c"),
		"legs": Color("26365a"), "scarf": Color("c8553d") }
	attendant.position = ELIF_POSITION
	# Facing +z: towards you as you come down the aisle.
	add_child(attendant)


# Make your bin's door glow (true) or look like the others (false).
func set_bin_glow(on: bool) -> void:
	_bin_lid.mesh.surface_set_material(0, _material(BIN_GLOW if on else BIN_EDGE, on))


# --- Small helpers ------------------------------------------------------------

func _marker(at: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.position = at
	add_child(marker)
	return marker


# Add a box of `size` centred at `at`. `glow` boxes ignore lighting, so they
# look lit from outside (windows, the terminal at the end of the bridge).
func _box(size: Vector3, at: Vector3, color: Color, glow := false, parent: Node3D = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.surface_set_material(0, _material(color, glow))
	var box := MeshInstance3D.new()
	box.mesh = mesh
	box.position = at
	parent.add_child(box)
	return box


func _material(color: Color, glow: bool) -> StandardMaterial3D:
	var key := [color, glow]
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 1.0
		if glow:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials[key] = material
	return _materials[key]
