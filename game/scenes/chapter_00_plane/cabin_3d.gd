# cabin_3d.gd
# ---------------------------------------------------------------------------
# Builds the plane cabin in 3D out of plain shapes (greybox): floor, walls
# with oval windows glowing with soft morning light, seats, open overhead
# bins, the door, the jet bridge outside it, a few calm passengers and
# Elif, the flight attendant.
#
# The look: a modern, calm cabin. Cool light greys and soft whites, charcoal
# and slate seats, cool white light along the ceiling and under the bins,
# and small warm touches of copper and red. At the front, the wall you walk
# towards is dark slate with thin flowing copper waves and a simple tulip.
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

# Colours: cool light greys and soft whites, charcoal and slate seats,
# a dark grey carpet, and small warm accents in copper and red.
const FLOOR := Color("b4b8be")
const CARPET := Color("4a4e56")        # dark grey aisle carpet
const WALL := Color("eef0f2")
const CEILING_COLOR := Color("f6f7f8")
const WINDOW_GLOW := Color("d6eaf8")   # soft daylight, to match the window view
const WINDOW_FRAME := Color("dfe3e7")  # the rounded bezel around each window
const SHADE := Color("e6e9ec")         # window shades, close to the wall colour
const SEAT := Color("3b3f47")          # charcoal cushion
const SEAT_BACK := Color("656b75")     # slate grey, a little lighter
const HEADREST := Color("b9bdc3")      # light grey headrest covers
const BIN := Color("f1f2f4")           # overhead bin shells
const BIN_INSIDE := Color("8f97a2")    # the inside of the open bins, in shadow
const BIN_EDGE := Color("dde0e4")
const COPPER := Color("c48a6a")        # rose-gold / copper accents
const ACCENT_RED := Color("c8343c")    # a touch of red (Elif's hat and scarf)
const FRONT_WALL := Color("2f343c")    # dark slate front wall
const COOL_LIGHT := Color("eef6ff")    # cool white light strips and reading lights
const BIN_GLOW := Color("ffd27a")   # your bin's door while it's hinted
const DOOR := Color("dde1e5")
const BRIDGE := Color("c4c7cb")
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
	_box(Vector3(WIDTH, CEILING, 0.1), Vector3(WIDTH / 2.0, CEILING / 2.0, FRONT_Z - 0.05), FRONT_WALL)
	_box(Vector3(WIDTH, CEILING, 0.1), Vector3(WIDTH / 2.0, CEILING / 2.0, BACK_Z + 0.05), WALL.darkened(0.05))

	# Windows: one per row on both walls, rounded ovals glowing with soft
	# daylight. Each has a rounded bezel and a shade; some shades are half
	# down, like on a real plane. (Yours, near the back, stay up so you can
	# look out.)
	for row in ROW_COUNT:
		var z := row_z(row) - 0.1
		for wall_x in [0.0, WIDTH]:
			var inward := 1.0 if wall_x == 0.0 else -1.0
			_oval(Vector3(wall_x + inward * 0.006, 1.15, z), 0.5, 0.36, 0.015, WINDOW_FRAME)
			_oval(Vector3(wall_x + inward * 0.01, 1.15, z), 0.38, 0.26, 0.02, WINDOW_GLOW, true)
			# The shade slides down from the top of the window: how far down
			# it is goes from 0 (up) to 1 (closed).
			var down := 0.0
			if row in [1, 4]:
				down = 0.5
			elif wall_x > 0.0 and row in [2, 6]:
				down = 0.8
			var shade := 0.04 + 0.32 * down
			_box(Vector3(0.025, shade, 0.22), Vector3(wall_x + inward * 0.014, 1.32 - shade / 2.0, z), SHADE)

	# Cool white indirect light: strips along the top of both walls and
	# along the ceiling over each aisle.
	var light_length := BACK_Z - FRONT_Z - 0.4
	for x in [0.06, WIDTH - 0.06]:
		_box(Vector3(0.04, 0.05, light_length), Vector3(x, 2.1, mid_z), COOL_LIGHT, true)
	for x in [AISLE_X, 3.95]:
		_box(Vector3(0.06, 0.02, light_length), Vector3(x, CEILING - 0.01, mid_z), Color("dfe8f2"), true)

	# A few gentle, cool ceiling lights over the aisles (soft, no harsh shadows).
	for z in [2.5, 5.5, 8.5]:
		for x in [AISLE_X, 3.95]:
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(x, 1.9, z)
			lamp.light_color = Color(0.9, 0.95, 1.0)
			lamp.light_energy = 0.08
			lamp.omni_range = 3.2
			add_child(lamp)

	# Galley counters at the front, to the right of the doorway area.
	_box(Vector3(2.6, 1.0, 0.5), Vector3(3.3, 0.5, FRONT_Z + 0.25), BIN_EDGE)
	_box(Vector3(2.62, 0.03, 0.52), Vector3(3.3, 1.015, FRONT_Z + 0.25), COPPER)   # copper edge

	_build_front_wall_art()
	_build_curtain()


# The dark slate front wall: thin copper wave lines flowing across it and a
# simple tulip in a copper ring (a made-up symbol, not a real logo). It's
# what you see ahead of you as you walk down the aisle.
func _build_front_wall_art() -> void:
	var face_z := FRONT_Z + 0.006   # just in front of the wall
	# Each wave: [height, how tall the wave is, where it starts in its swing].
	# They sit low enough to be seen under the overhead bins from the aisle.
	var tulip_x := 3.3
	for wave in [[1.12, 0.05, 0.0], [1.22, 0.06, 0.9], [1.33, 0.05, 1.7], [1.46, 0.06, 2.6]]:
		var points: Array[Vector2] = []
		for i in 31:
			var x := 0.1 + i * (WIDTH - 0.2) / 30.0
			points.append(Vector2(x, wave[0] + sin(x * 2.2 + wave[2]) * wave[1]))
		# Join the points with thin copper bars, each turned to follow the curve.
		for i in points.size() - 1:
			var a := points[i]
			var b := points[i + 1]
			if absf((a.x + b.x) / 2.0 - tulip_x) < 0.3:
				continue   # leave a gap around the tulip
			var bar := _box(Vector3(a.distance_to(b) + 0.004, 0.012, 0.004),
				Vector3((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, face_z), COPPER, true)
			bar.rotation.z = (b - a).angle()

	# The tulip in a ring, above the galley counter.
	var centre := Vector3(tulip_x, 1.32, face_z + 0.01)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.2
	torus.outer_radius = 0.225
	torus.surface_set_material(0, _material(COPPER, true))
	ring.mesh = torus
	ring.position = centre
	ring.rotation_degrees.x = 90.0   # stand the ring up to face the cabin
	add_child(ring)
	# Three petals (flattened spheres) and a stem.
	for petal in [[0.0, 0.0], [-0.055, 25.0], [0.055, -25.0]]:
		var bud := _sphere(0.05, centre + Vector3(petal[0], 0.04, 0), COPPER, true)
		bud.scale = Vector3(0.8, 1.7, 0.15)
		bud.rotation_degrees.z = petal[1]
	_box(Vector3(0.014, 0.17, 0.004), centre + Vector3(0, -0.1, 0), COPPER, true)
	var leaf := _sphere(0.035, centre + Vector3(0.04, -0.11, 0), COPPER, true)
	leaf.scale = Vector3(0.5, 1.4, 0.15)
	leaf.rotation_degrees.z = -40.0


# A soft curtain drawn back to the right side at the front of the cabin,
# held with a copper tie-back.
func _build_curtain() -> void:
	var z := FRONT_Z + 0.35
	_box(Vector3(0.9, 0.03, 0.03), Vector3(4.85, CEILING - 0.05, z), BIN_EDGE)   # the rail
	# Folds: thin vertical panels, every other one a touch darker and nearer.
	for i in 6:
		var color := Color("9aa2ad") if i % 2 == 0 else Color("8a929d")
		_box(Vector3(0.12, CEILING - 0.1, 0.05), Vector3(4.55 + i * 0.12, (CEILING - 0.1) / 2.0, z + (i % 2) * 0.03), color)
	_box(Vector3(0.74, 0.04, 0.12), Vector3(4.85, 1.0, z + 0.02), COPPER)   # tie-back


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

		# Open-front overhead bins: left (over A-C, open to your aisle), the
		# middle ones (over D-G, open to both aisles) and right (over H-K).
		# Each is [inner x, outer x]: open at the inner side, closed at the outer.
		for cubby in [[1.05, 0.0], [1.65, 2.65], [3.65, 2.65], [4.25, WIDTH]]:
			_open_bin(cubby[0], cubby[1], z, row)

		# Under the bins: a panel with two cool reading lights.
		for span in [Vector2(0.0, 1.05), Vector2(1.65, 3.65), Vector2(4.25, WIDTH)]:
			var middle: float = (span.x + span.y) / 2.0
			_box(Vector3(span.y - span.x - 0.06, 0.02, 0.3), Vector3(middle, 1.6, z + 0.1), BIN_EDGE)
			for dx in [-0.18, 0.18]:
				_box(Vector3(0.06, 0.015, 0.06), Vector3(middle + dx, 1.59, z + 0.1), COOL_LIGHT, true)

	# YOUR bin's door hangs from a hinge at its top edge, so it can swing up.
	bin_lid_pivot = Node3D.new()
	bin_lid_pivot.position = Vector3(1.065, 2.0, row_z(PLAYER_ROW))
	add_child(bin_lid_pivot)
	_bin_lid = _box(Vector3(0.03, 0.38, ROW_PITCH - 0.06), Vector3(0, -0.19, 0), BIN_EDGE, false, bin_lid_pivot)
	_box(Vector3(0.04, 0.05, 0.12), Vector3(0.01, -0.28, 0), COPPER, false, bin_lid_pivot)   # handle


# One open overhead bin for one row: a shell (top, bottom, back and two
# ends) with a slightly darker inside, a copper lip along its open edge and
# a strip of cool light under it. Some hold a bag or a rolled-up pillow.
# `open_x` is the open side (facing an aisle), `back_x` the closed side.
func _open_bin(open_x: float, back_x: float, z: float, row: int) -> void:
	var width := absf(open_x - back_x)
	var mid_x := (open_x + back_x) / 2.0
	var depth := ROW_PITCH - 0.04
	var inward := signf(back_x - open_x)   # from the open side towards the back
	_box(Vector3(width, 0.02, depth), Vector3(mid_x, 1.99, z), BIN)                # top
	_box(Vector3(width, 0.04, depth), Vector3(mid_x, 1.64, z), BIN)                # bottom
	_box(Vector3(0.02, 0.36, depth), Vector3(back_x - inward * 0.01, 1.81, z), BIN_INSIDE)   # back
	for end in [-1.0, 1.0]:
		_box(Vector3(width, 0.36, 0.02), Vector3(mid_x, 1.81, z + end * depth / 2.0), BIN_INSIDE)
	_box(Vector3(0.02, 0.035, depth), Vector3(open_x + inward * 0.01, 1.675, z), COPPER)     # lip
	_box(Vector3(0.03, 0.012, depth), Vector3(open_x + inward * 0.03, 1.615, z), COOL_LIGHT, true)

	# Something inside, picked by row and side so it's always the same.
	var pick := (row * 3 + int(open_x * 2.0)) % 4
	if pick == 0:     # a small suitcase on its side
		_box(Vector3(width * 0.6, 0.2, 0.4), Vector3(mid_x + inward * 0.05, 1.76, z), Color("7d8796"))
	elif pick == 1:   # a soft bag
		_box(Vector3(width * 0.5, 0.16, 0.3), Vector3(mid_x, 1.74, z - 0.1), Color("a3866f"))
	elif pick == 2:   # a rolled-up pillow
		var pillow := _sphere(0.08, Vector3(mid_x, 1.74, z), Color("e3e6ea"))
		pillow.scale = Vector3(2.0, 1.0, 1.0)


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
		_box(Vector3(0.9, 0.02, 0.5), Vector3(-1.4 - i * 2.2, 2.17, door_mid), COOL_LIGHT, true)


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
	attendant.look = { "skin": Color("d9a07a"), "hair": Color("2a1d18"), "top": Color("4a505b"),
		"legs": Color("2d3139"), "scarf": ACCENT_RED, "hat": ACCENT_RED }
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


# A sphere of `radius` (scale it afterwards to squash it into a petal, a
# pillow...).
func _sphere(radius: float, at: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.surface_set_material(0, _material(color, glow))
	var ball := MeshInstance3D.new()
	ball.mesh = mesh
	ball.position = at
	add_child(ball)
	return ball


# A flat oval on a side wall (windows and their bezels): a short cylinder
# turned on its side, `height` tall and `width` wide, `depth` thick (along x).
func _oval(at: Vector3, height: float, width: float, depth: float, color: Color, glow := false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 0.5
	mesh.height = depth
	mesh.surface_set_material(0, _material(color, glow))
	var oval := MeshInstance3D.new()
	oval.mesh = mesh
	oval.position = at
	oval.rotation_degrees.z = 90.0              # its round faces now point along x
	oval.scale = Vector3(height, 1.0, width)    # stretch the circle into an oval
	add_child(oval)
	return oval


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
