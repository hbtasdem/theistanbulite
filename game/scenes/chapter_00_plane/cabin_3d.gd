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

# Only a few other passengers, calm and friendly. Each one:
#   row, seat (index into SEAT_X), turn (head turn in degrees: the ones
#   next to your aisle look over at you), wave (a little wave), kid (smaller).
const PASSENGERS := [
	{ "row": 1, "seat": 4, "turn": 0.0 },
	{ "row": 2, "seat": 2, "turn": 70.0, "wave": true },    # waves as you pass
	{ "row": 2, "seat": 7, "turn": 0.0 },
	{ "row": 3, "seat": 1, "turn": -70.0 },
	{ "row": 5, "seat": 2, "turn": 60.0 },
	{ "row": 5, "seat": 3, "turn": 30.0, "kid": true },     # travelling with a parent
	{ "row": 6, "seat": 6, "turn": 0.0 },
]
# Elif stands at the front end of YOUR aisle, where no bins hang overhead,
# so you can see her face the whole way down.
const ELIF_POSITION := Vector3(1.4, 0, 1.15)

# Colours: a warm, cozy cabin. Cream walls, terracotta seats with cream
# headrest covers, a plum carpet, honey-coloured trims.
const FLOOR := Color("d9cbb8")
const CARPET := Color("7d4e5b")
const WALL := Color("f4ece0")
const CEILING_COLOR := Color("f8f2e8")
const WINDOW_GLOW := Color("cfe6f7")   # morning sky blue, to match the window view
const WINDOW_FRAME := Color("e3d6c3")
const SHADE := Color("eadfcf")         # window shades, a little darker than the wall
const SEAT := Color("b8735c")
const SEAT_BACK := Color("a7654f")
const HEADREST := Color("f3e6d3")
const BIN := Color("efe6d8")
const BIN_EDGE := Color("d8cbb8")
const TRIM := Color("c9a46c")          # honey-coloured strips along the bins
const READING_LIGHT := Color("ffe9b8")
const BIN_GLOW := Color("ffd27a")   # your bin's door while it's hinted
const DOOR := Color("d8cbb8")
const BRIDGE := Color("c8bfb3")
const BRIDGE_WINDOW := Color("dcebf5")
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

	# Windows: one per row on both walls, glowing with morning light. Each
	# has a soft frame and a shade; some shades are half down, like on a
	# real plane. (Yours, near the back, stay up so you can look out.)
	for row in ROW_COUNT:
		var z := row_z(row) - 0.1
		for wall_x in [0.0, WIDTH]:
			var inward := 1.0 if wall_x == 0.0 else -1.0
			_box(Vector3(0.015, 0.46, 0.34), Vector3(wall_x + inward * 0.006, 1.15, z), WINDOW_FRAME)
			_box(Vector3(0.02, 0.36, 0.26), Vector3(wall_x + inward * 0.01, 1.15, z), WINDOW_GLOW, true)
			# The shade slides down from the top of the window: how far down
			# it is goes from 0 (up) to 1 (closed).
			var down := 0.0
			if row in [1, 4]:
				down = 0.5
			elif wall_x > 0.0 and row in [2, 6]:
				down = 0.8
			var shade := 0.04 + 0.32 * down
			_box(Vector3(0.025, shade, 0.27), Vector3(wall_x + inward * 0.014, 1.33 - shade / 2.0, z), SHADE)

	# Soft warm light strips along the top of both walls (cove lighting).
	for wall_x in [0.06, WIDTH - 0.06]:
		_box(Vector3(0.04, 0.05, BACK_Z - FRONT_Z - 0.4), Vector3(wall_x, 2.1, (BACK_Z + FRONT_Z) / 2.0), READING_LIGHT, true)

	# A few gentle, warm ceiling lights over the aisles (no harsh shadows).
	for z in [2.5, 5.5, 8.5]:
		for x in [AISLE_X, 3.95]:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(x, 2.05, z)
			lamp.light_color = Color(1.0, 0.86, 0.68)
			lamp.light_energy = 0.15
			lamp.omni_range = 3.2
			add_child(lamp)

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
			_box(Vector3(0.46, 0.6, 0.1), Vector3(x, 0.75, z + 0.24), SEAT_BACK)  # back
			_box(Vector3(0.4, 0.14, 0.11), Vector3(x, 1.1, z + 0.24), HEADREST)  # headrest cover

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

		# A honey trim along the bottom of each bin face, a small dark handle
		# on each door, and a panel underneath with two warm reading lights.
		for face_x in [1.08, 1.62, 3.68, 4.22]:
			_box(Vector3(0.035, 0.03, ROW_PITCH - 0.04), Vector3(face_x, 1.635, z), TRIM)
			if not (face_x == 1.08 and row == PLAYER_ROW):
				_box(Vector3(0.04, 0.05, 0.12), Vector3(face_x, 1.72, z), Color("8e7f72"))
		for span in [Vector2(0.0, 1.05), Vector2(1.65, 3.65), Vector2(4.25, WIDTH)]:
			var middle: float = (span.x + span.y) / 2.0
			_box(Vector3(span.y - span.x - 0.06, 0.02, 0.3), Vector3(middle, 1.61, z + 0.1), BIN_EDGE)
			for dx in [-0.18, 0.18]:
				_box(Vector3(0.06, 0.015, 0.06), Vector3(middle + dx, 1.6, z + 0.1), READING_LIGHT, true)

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

	# The jet bridge: a corridor going out to the left (towards -x). The IST
	# hall stands at its far end (see IstHall3D.placement()).
	var bridge_mid := -BRIDGE_LENGTH / 2.0
	var bridge_width := door_width + 0.5
	_box(Vector3(BRIDGE_LENGTH, 0.05, bridge_width), Vector3(bridge_mid, -0.025, door_mid), BRIDGE)
	_box(Vector3(BRIDGE_LENGTH, 0.05, bridge_width), Vector3(bridge_mid, 2.2, door_mid), BRIDGE.lightened(0.3))
	_box(Vector3(BRIDGE_LENGTH, 2.2, 0.05), Vector3(bridge_mid, 1.1, door_mid - bridge_width / 2.0), BRIDGE.lightened(0.15))
	_box(Vector3(BRIDGE_LENGTH, 2.2, 0.05), Vector3(bridge_mid, 1.1, door_mid + bridge_width / 2.0), BRIDGE.lightened(0.15))
	# Windows along both sides of the bridge (morning light) and warm light
	# panels on its ceiling, so the walk out feels bright.
	for side in [-1.0, 1.0]:
		_box(Vector3(BRIDGE_LENGTH - 1.0, 0.7, 0.06), Vector3(bridge_mid, 1.45, door_mid + side * (bridge_width / 2.0 - 0.01)), BRIDGE_WINDOW, true)
	for i in 4:
		_box(Vector3(0.9, 0.02, 0.5), Vector3(-1.4 - i * 2.2, 2.17, door_mid), READING_LIGHT, true)


# --- People -----------------------------------------------------------------

func _build_people() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for p in PASSENGERS:
		var person := Person3D.new()
		person.seated = true
		person.look = {
			"skin": PASSENGER_SKIN[rng.randi() % PASSENGER_SKIN.size()],
			"hair": Person.HAIR_COLORS[rng.randi() % 3],
			"top": Color.from_hsv(rng.randf(), 0.3, 0.72),
		}
		person.head_turn = p.get("turn", 0.0)
		person.waving = p.get("wave", false)
		person.position = Vector3(SEAT_X[p["seat"]], 0, row_z(p["row"]) + 0.02)
		person.rotation.y = PI   # facing the front of the plane, like the seats
		if p.get("kid", false):
			person.scale = Vector3(0.75, 0.75, 0.75)
			person.position.y = 0.12   # sitting up on the cushion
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
