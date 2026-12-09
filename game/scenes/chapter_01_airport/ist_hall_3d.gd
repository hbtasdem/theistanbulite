# ist_hall_3d.gd
# ---------------------------------------------------------------------------
# Builds the main hall of Istanbul Airport (IST) in 3D out of plain shapes
# (greybox): one big, bright hall with a high
# ceiling of warm wood slats and skylights, white columns, shops and a café
# along the sides (with signs you can read as you walk), wooden benches,
# calm travelers strolling about, and the big yellow-and-black overhead
# signs where the way splits.
#
# Units are METRES. Looking from the jet bridge into the hall:
#   x: left (-) ... right (+), the hall is 28 m wide (x = -14 .. 14)
#   y: 0 = floor, up is positive; the ceiling is 13 m high
#   z: the jet bridge is behind you as you enter (positive z),
#      the hall goes AWAY from you, towards negative z (0 .. -36)
#
# Seen from above:
#
#            z = -36  back wall
#     [ left way ]  [departures board]  [ right way ]
#            z = -22  ── signs: TRANSFER ← | → ARRIVALS / EXIT ──
#     café, shops        you walk here         shops
#     (left wall)        down the middle       (right wall)
#            z = 0    front wall with the jet bridge doorway
#                    | jet bridge |  (the plane's own, from cabin_3d.gd)
#
# ONE CONTINUOUS WORLD: the plane (Cabin3D) and this hall are built in
# BOTH Chapter 0's scene and Chapter 1's scene, joined by the plane's jet
# bridge. PLACEMENT says where the hall sits, seen from the cabin. So you
# can walk off the plane and into the hall without any cut: halfway down
# the bridge Chapter 0 hands over to Chapter 1, and both scenes show the
# same picture at that moment (see handoff_eyes below).
#
# The chapter script uses the anchors (where the sign hotspots sit), the
# "cutaway" nodes (lifted away when the camera rises to the isometric view)
# and set_city_locked().
# ---------------------------------------------------------------------------
class_name IstHall3D
extends Node3D

const HALF_WIDTH := 14.0
const BACK_Z := -36.0
const CEILING := 13.0
# The doorway in the front wall fits the plane's jet bridge exactly.
const BRIDGE_HALF_WIDTH := (Cabin3D.DOOR_Z1 - Cabin3D.DOOR_Z0 + 0.5) / 2.0
const BRIDGE_HEIGHT := 2.2
const SIGN_Z := -22.0            # where the overhead signs hang
const SIGN_Y := 5.4              # height of the middle of the signs
const SIGN_SIZE := Vector2(5.2, 1.4)
const SIGN_X := 2.8              # the signs hang at x = -2.8 and x = +2.8

# Colours (flat greybox palette): bright and airy, white with warm wood.
const FLOOR := Color("d3cfc8")         # pale stone
const FLOOR_LINE := Color("bcb5aa")
const WALL := Color("fbfaf7")
const CEILING_COLOR := Color("fbf8f2")
const SKYLIGHT := Color("fffbea")
const COLUMN := Color("ffffff")
const WOOD := Color("c8955f")          # warm wood: ceiling slats, benches, café
const WOOD_DARK := Color("a8744a")
const SIGN_YELLOW := Color("ffc20e")   # IST's yellow signs
const SIGN_DIM := Color("cdbf8f")      # a sign you can't choose right now
const SIGN_BLACK := Color("1b1b1f")
const GLASS := Color("dbe9f1")
const PLANT := Color("6f9f5a")

# Shops along the walls: [name, colour, z of its middle, side (-1 left, 1 right)].
const SHOPS := [
	["Café", Color("8a5a44"), -6.5, -1],
	["Books", Color("3d7ea6"), -13.5, -1],
	["Lokum", Color("c1666b"), -5.5, 1],
	["Duty Free", Color("2f4b7c"), -12.5, 1],
	["Simit", Color("d08c3a"), -19.0, 1],
]
const SKIN: Array[Color] = [Color("f1c7a5"), Color("d9a07a"), Color("a86b4c"), Color("6e4430")]

# Daylight in the hall. Both chapters use these, so the light matches when
# Chapter 0 hands over to Chapter 1 on the jet bridge. The sun shines
# straight down (through the skylights), so it looks the same whichever
# way the hall is turned.
# Lots of soft all-round light (ambient) and a gentle sun keep the walls
# white and the floor from glaring.
const AMBIENT_COLOR := Color(0.98, 0.97, 0.95)
const AMBIENT_ENERGY := 1.0
const SUN_COLOR := Color(1, 0.96, 0.88)
const SUN_ENERGY := 0.35
const SUN_ROTATION := Vector3(-PI / 2.0, 0, 0)   # pointing straight down
const BACKGROUND := Color(0.86, 0.92, 0.96)      # seen only from high up
## Walking speed on the jet bridge, in metres per second (both chapters).
const BRIDGE_SPEED := 1.6

# Where the hall stands, in the cabin's coordinates: turned a quarter turn
# (so the hall's +z points back along the bridge to the plane) with its
# doorway at the far end of the plane's jet bridge.
static func placement() -> Transform3D:
	var door_z := (Cabin3D.DOOR_Z0 + Cabin3D.DOOR_Z1) / 2.0
	return Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(-Cabin3D.BRIDGE_LENGTH, 0, door_z))

# The handover from Chapter 0 to Chapter 1: where your eyes were (relative
# to the hall) and how far into a step of the head bob you were. Chapter 0
# fills these in just before switching scenes; Chapter 1 reads them once.
static var handoff_eyes := Transform3D()
static var handoff_bob_time := 0.0
static var has_handoff := false

# Filled in by _ready(), used by the chapter script:
var transfer_anchor: Marker3D   # the middle of the "International Transfer" sign
var city_anchor: Marker3D       # the middle of the "Arrivals / Exit" sign
var cutaway: Array[Node3D] = [] # ceiling and near walls, lifted for the isometric view

var _city_board: MeshInstance3D
var _city_note: Label3D
var _materials := {}            # Color -> material, so each colour is made once
var _strollers: Array[Dictionary] = []   # travelers walking back and forth (see _process)


func _ready() -> void:
	_build_shell()
	_build_columns_and_plants()
	_build_shops_and_cafe()
	_build_benches()
	_build_split_and_board()
	_build_signs()
	_build_people()


# --- Floor, walls, ceiling --------------------------------------------------------------

func _build_shell() -> void:
	var length := -BACK_Z
	var mid_z := BACK_Z / 2.0
	_box(Vector3(HALF_WIDTH * 2.0, 0.05, length), Vector3(0, -0.025, mid_z), FLOOR)
	# Soft lines in the stone floor, every 4 m.
	for i in range(1, 9):
		_box(Vector3(HALF_WIDTH * 2.0, 0.01, 0.06), Vector3(0, 0.005, -i * 4.0), FLOOR_LINE)
	for x in [-12.0, -8.0, -4.0, 4.0, 8.0, 12.0]:
		_box(Vector3(0.06, 0.01, length), Vector3(x, 0.005, mid_z), FLOOR_LINE)

	# Ceiling with long skylights (they glow: daylight from above).
	var ceiling := _box(Vector3(HALF_WIDTH * 2.0, 0.1, length), Vector3(0, CEILING + 0.05, mid_z), CEILING_COLOR)
	cutaway.append(ceiling)
	for i in 8:
		var light := _box(Vector3(HALF_WIDTH * 2.0 - 2.0, 0.05, 1.4), Vector3(0, CEILING - 0.03, -2.5 - i * 4.4), SKYLIGHT, true)
		cutaway.append(light)

	# Warm wood slats hang just under the ceiling, running down the hall,
	# with gaps so the skylights shine through. They're grouped in one node
	# so the whole wooden ceiling lifts away together for the isometric view.
	var slats := Node3D.new()
	slats.position.y = CEILING - 0.4
	add_child(slats)
	cutaway.append(slats)
	var x := -HALF_WIDTH + 0.6
	while x < HALF_WIDTH:
		_box(Vector3(0.22, 0.35, length), Vector3(x, 0, mid_z), WOOD, false, slats)
		x += 0.9

	# Walls. The front wall has a doorway for the jet bridge.
	var front_side := (HALF_WIDTH - BRIDGE_HALF_WIDTH) / 2.0
	for side in [-1.0, 1.0]:
		cutaway.append(_box(Vector3(HALF_WIDTH - BRIDGE_HALF_WIDTH, CEILING, 0.2),
			Vector3(side * (BRIDGE_HALF_WIDTH + front_side), CEILING / 2.0, 0.1), WALL))
	cutaway.append(_box(Vector3(BRIDGE_HALF_WIDTH * 2.0, CEILING - BRIDGE_HEIGHT, 0.2),
		Vector3(0, (CEILING + BRIDGE_HEIGHT) / 2.0, 0.1), WALL))
	_box(Vector3(0.2, CEILING, length), Vector3(-HALF_WIDTH - 0.1, CEILING / 2.0, mid_z), WALL)
	cutaway.append(_box(Vector3(0.2, CEILING, length), Vector3(HALF_WIDTH + 0.1, CEILING / 2.0, mid_z), WALL))
	_box(Vector3(HALF_WIDTH * 2.0, CEILING, 0.2), Vector3(0, CEILING / 2.0, BACK_Z - 0.1), WALL.darkened(0.04))
	# Tall windows high up on the side walls.
	for side in [-1.0, 1.0]:
		for i in 4:
			var window := _box(Vector3(0.05, 4.0, 5.0), Vector3(side * (HALF_WIDTH - 0.02), 9.0, -5.0 - i * 8.0), GLASS, true)
			if side > 0.0:
				cutaway.append(window)


# --- Columns and plants ---------------------------------------------------------------

func _build_columns_and_plants() -> void:
	for x in [-8.5, 8.5]:
		for z in [-6.0, -16.0]:
			# A slim white column that opens up like a tree at the top.
			_cylinder(0.45, 0.45, CEILING - 2.0, Vector3(x, (CEILING - 2.0) / 2.0, z), COLUMN)
			_cylinder(2.2, 0.45, 2.0, Vector3(x, CEILING - 1.0, z), COLUMN)
			_cylinder(2.3, 2.3, 0.12, Vector3(x, CEILING - 0.06, z), WOOD_DARK)
			# A round planter at its foot.
			_cylinder(1.0, 0.9, 0.6, Vector3(x, 0.3, z), Color("d6cfc3"))
			_sphere(0.75, Vector3(x - 0.3, 0.95, z + 0.2), PLANT)
			_sphere(0.6, Vector3(x + 0.4, 0.9, z - 0.2), PLANT.darkened(0.1))


# --- Shops and the café ----------------------------------------------------------

func _build_shops_and_cafe() -> void:
	for shop in SHOPS:
		var side: float = shop[3]
		var z: float = shop[2]
		var color: Color = shop[1]
		var x := side * (HALF_WIDTH - 0.3)
		# A shop front: a coloured frame with a big glowing window.
		_box(Vector3(0.4, 4.0, 6.0), Vector3(x, 2.0, z), color)
		_box(Vector3(0.42, 2.6, 4.6), Vector3(x - side * 0.01, 1.6, z), GLASS, true)
		# A light sign band with the shop's name, facing into the hall.
		_box(Vector3(0.44, 0.7, 6.0), Vector3(x - side * 0.02, 3.55, z), Color("fbf7ef"))
		var label := _label(shop[0], 90, color.darkened(0.2))
		label.position = Vector3(x - side * 0.26, 3.55, z)
		label.rotation_degrees.y = -90.0 * side   # turn to face the middle of the hall
		add_child(label)
		_blade_sign(shop[0], color, side, z + 3.2)

	# The café: a counter and a few round tables with stools.
	_box(Vector3(1.0, 1.05, 3.4), Vector3(-11.6, 0.525, -6.5), WOOD)
	_box(Vector3(1.1, 0.06, 3.5), Vector3(-11.6, 1.08, -6.5), Color("f4ebe0"))
	# A row of white cups on the counter.
	for i in 4:
		_cylinder(0.06, 0.05, 0.12, Vector3(-11.6, 1.17, -7.6 + i * 0.6), Color.WHITE)
	for table in [Vector3(-9.6, 0, -4.6), Vector3(-9.8, 0, -8.4), Vector3(-7.6, 0, -6.6)]:
		_cylinder(0.45, 0.45, 0.05, table + Vector3(0, 0.75, 0), WOOD)
		_cylinder(0.05, 0.05, 0.75, table + Vector3(0, 0.375, 0), Color("6b5a50"))
		for dx in [-0.7, 0.7]:
			_cylinder(0.2, 0.2, 0.45, table + Vector3(dx, 0.225, 0), Color("c98e6b"))


# --- Benches ---------------------------------------------------------------------

func _build_benches() -> void:
	for x in [-4.4, 4.4]:
		for z in [-5.0, -10.0]:
			# A white base, a warm wooden seat and back.
			_box(Vector3(0.8, 0.35, 3.4), Vector3(x, 0.175, z), Color("ece8e1"))
			_box(Vector3(1.0, 0.1, 3.6), Vector3(x, 0.4, z), WOOD)
			_box(Vector3(0.12, 0.5, 3.6), Vector3(x + signf(x) * 0.45, 0.7, z), WOOD)


# --- The split: a departures board on an island between the two ways ---------

func _build_split_and_board() -> void:
	# The island: from 2 m behind the signs all the way to the back wall.
	var front_z := SIGN_Z - 2.0
	_box(Vector3(6.4, 5.0, front_z - BACK_Z), Vector3(0, 2.5, (front_z + BACK_Z) / 2.0), Color("f1eee8"))
	_box(Vector3(6.5, 0.6, front_z - BACK_Z + 0.1), Vector3(0, 4.7, (front_z + BACK_Z) / 2.0), WOOD)

	# The departures board on its front: dark, with glowing rows.
	var board_z := front_z + 0.06
	_box(Vector3(5.0, 2.4, 0.1), Vector3(0, 2.6, board_z), Color("23212b"))
	for row in 6:
		var y := 3.4 - row * 0.32
		_box(Vector3(1.6, 0.14, 0.02), Vector3(-1.45, y, board_z + 0.06), Color("ffd37a"), true)
		_box(Vector3(2.4, 0.14, 0.02), Vector3(0.75, y, board_z + 0.06), Color("e8eef6"), true)
	var title := _label("Departures", 70, Color("ffd37a"))
	title.position = Vector3(0, 4.15, board_z + 0.07)
	add_child(title)

	# The far ends of both ways glow with daylight.
	for side in [-1.0, 1.0]:
		_box(Vector3(6.0, 6.0, 0.05), Vector3(side * 8.5, 3.0, BACK_Z + 0.05), Color("fff6dc"), true)


# --- The yellow overhead signs -----------------------------------------------------

func _build_signs() -> void:
	var left := _sign(-SIGN_X, "International\nTransfer", -1)
	transfer_anchor = _marker(left + Vector3(0, 0, 0.1))
	var right := _sign(SIGN_X, "Arrivals / Exit", 1)
	city_anchor = _marker(right + Vector3(0, 0, 0.1))
	# A small dark note under the right sign, shown when there isn't time
	# to leave the airport.
	_city_note = _label("Not enough time to leave the airport", 64, Color.WHITE)
	_city_note.position = Vector3(SIGN_X, SIGN_Y - SIGN_SIZE.y / 2.0 - 0.35, SIGN_Z + 0.1)
	_city_note.outline_size = 18
	_city_note.outline_modulate = SIGN_BLACK
	_city_note.visible = false
	add_child(_city_note)


# One sign: a yellow board hanging from the ceiling, black text, and a black
# arrow pointing the way (`arrow` = -1 left, 1 right). Returns its middle.
func _sign(x: float, text: String, arrow: int) -> Vector3:
	var middle := Vector3(x, SIGN_Y, SIGN_Z)
	var board := _box(Vector3(SIGN_SIZE.x, SIGN_SIZE.y, 0.15), middle, SIGN_YELLOW, true)
	if arrow > 0:
		_city_board = board
	# Two thin rods up to the ceiling.
	for dx in [-SIGN_SIZE.x * 0.35, SIGN_SIZE.x * 0.35]:
		_box(Vector3(0.05, CEILING - SIGN_Y, 0.05), Vector3(x + dx, (CEILING + SIGN_Y) / 2.0, SIGN_Z), Color("9a958c"))

	var label := _label(text, 80, SIGN_BLACK)
	label.position = middle + Vector3(-arrow * 0.5, 0, 0.09)
	label.line_spacing = -8.0
	add_child(label)

	# The arrow: a short bar and a two-piece arrow head, at the board's end.
	var tip := middle + Vector3(arrow * (SIGN_SIZE.x / 2.0 - 0.35), 0, 0.09)
	_box(Vector3(0.55, 0.12, 0.02), tip - Vector3(arrow * 0.25, 0, 0), SIGN_BLACK, true)
	for up in [-1.0, 1.0]:
		var head := _box(Vector3(0.36, 0.12, 0.02), tip - Vector3(arrow * 0.1, -up * 0.12, 0), SIGN_BLACK, true)
		head.rotation_degrees.z = -up * arrow * 45.0   # slanting back from the tip
	return middle


# Grey out the "Arrivals / Exit" sign (and show why) when there isn't
# enough time to go into the city.
func set_city_locked(locked: bool) -> void:
	_city_board.mesh.surface_set_material(0, _material(SIGN_DIM if locked else SIGN_YELLOW, true))
	_city_note.visible = locked


# --- Travelers ----------------------------------------------------------------------

func _build_people() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	# [position, facing (degrees), seated?]
	var people := [
		[Vector3(-4.6, 0, -4.4), 90.0, true],     # on a bench, reading
		[Vector3(-4.6, 0, -10.8), 90.0, true],
		[Vector3(4.6, 0, -9.4), -90.0, true],
		[Vector3(-9.6, 0, -3.9), 180.0, true],    # at a café table
		[Vector3(-11.0, 0, -7.6), -90.0, false],  # at the café counter
		[Vector3(1.6, 0, -19.0), 180.0, false],   # reading the departures board
		[Vector3(10.4, 0, -12.0), -90.0, false],  # window shopping
	]
	for p in people:
		var person := _person(rng, p[2])
		person.position = p[0]
		person.rotation_degrees.y = p[1]
		add_child(person)
		if not p[2]:
			# A small suitcase beside them.
			_box(Vector3(0.35, 0.55, 0.22), p[0] + Vector3(0.45, 0.275, 0.1), Color.from_hsv(rng.randf(), 0.35, 0.6))

	# Calm travelers strolling back and forth, pulling a suitcase:
	# [from, to, speed in m/s]. Their paths keep clear of the benches,
	# columns and the middle of the hall where you walk.
	var paths := [
		[Vector3(-6.2, 0, -3.0), Vector3(-6.2, 0, -20.0), 0.9],
		[Vector3(6.2, 0, -21.0), Vector3(6.2, 0, -2.5), 0.8],
		[Vector3(-7.0, 0, -18.5), Vector3(7.0, 0, -18.5), 0.7],
		[Vector3(11.8, 0, -3.0), Vector3(11.8, 0, -22.0), 0.85],
	]
	for path in paths:
		var stroller := Node3D.new()
		add_child(stroller)
		var person := _person(rng, false)
		stroller.add_child(person)
		# The suitcase rolls along just behind and beside them.
		_box(Vector3(0.35, 0.5, 0.22), Vector3(0.35, 0.25, -0.5), Color.from_hsv(rng.randf(), 0.35, 0.6), false, stroller)
		_box(Vector3(0.03, 0.4, 0.03), Vector3(0.35, 0.7, -0.4), Color("6b6670"), false, stroller)
		_strollers.append({ "node": stroller, "body": person, "from": path[0], "to": path[1], "speed": path[2] })
	_process(0.0)   # put them in place right away


# Move the strollers. Where each one is comes from the clock
# (Time.get_ticks_msec), not from adding up frames, so they're in exactly
# the same spot in Chapter 0's copy of the hall and in Chapter 1's: the
# handover on the jet bridge stays seamless.
func _process(_delta: float) -> void:
	var seconds := Time.get_ticks_msec() / 1000.0
	for s in _strollers:
		var from: Vector3 = s["from"]
		var to: Vector3 = s["to"]
		var speed: float = s["speed"]
		var trip := from.distance_to(to) / speed           # seconds one way
		var t := fmod(seconds + from.x * 3.0, trip * 2.0) / trip  # 0..2 (there and back)
		var going := t < 1.0
		var along := t if going else 2.0 - t                     # 0..1 along the path
		# Ease at the ends, like a person slowing down to turn around.
		along = smoothstep(0.0, 1.0, along)
		var node: Node3D = s["node"]
		node.position = from.lerp(to, along)
		var heading := (to - from) if going else (from - to)
		node.rotation.y = atan2(heading.x, heading.z)   # face where they're walking
		# A small bounce with each step.
		var body: Node3D = s["body"]
		body.position.y = absf(sin(seconds * 5.0)) * 0.04


func _person(rng: RandomNumberGenerator, seated: bool) -> Person3D:
	var person := Person3D.new()
	person.seated = seated
	person.look = {
		"skin": SKIN[rng.randi() % SKIN.size()],
		"hair": Person.HAIR_COLORS[rng.randi() % 4],
		"top": Color.from_hsv(rng.randf(), 0.3, 0.7),
	}
	return person


# A "blade" sign: a board sticking out from the wall above a shop, so you
# can read its name as you walk down the hall. Text on both faces.
func _blade_sign(text: String, color: Color, side: float, z: float) -> void:
	var at := Vector3(side * (HALF_WIDTH - 2.2), 4.8, z)
	_box(Vector3(4.0, 1.2, 0.14), at, color)
	_box(Vector3(0.06, 0.06, 0.4), at + Vector3(side * 1.9, 0.65, 0), Color("9a958c"))   # bracket
	for face in [1.0, -1.0]:
		var label := _label(text, 150, Color.WHITE)
		label.position = at + Vector3(0, 0, face * 0.1)
		label.rotation_degrees.y = 0.0 if face > 0.0 else 180.0
		add_child(label)


# --- Small helpers ------------------------------------------------------------------

func _marker(at: Vector3) -> Marker3D:
	var marker := Marker3D.new()
	marker.position = at
	add_child(marker)
	return marker


func _label(text: String, font_size: int, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.005    # 100 font pixels = half a metre
	label.modulate = color
	label.outline_size = 0
	label.shaded = false
	label.double_sided = false
	return label


# Add a box of `size` centred at `at`. `glow` boxes ignore lighting, so they
# look lit from within (skylights, windows, signs).
func _box(size: Vector3, at: Vector3, color: Color, glow := false, parent: Node3D = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(mesh, at, color, glow, parent)


func _cylinder(top: float, bottom: float, height: float, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	return _add(mesh, at, color, false, self)


func _sphere(radius: float, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	return _add(mesh, at, color, false, self)


func _add(mesh: PrimitiveMesh, at: Vector3, color: Color, glow: bool, parent: Node3D) -> MeshInstance3D:
	mesh.surface_set_material(0, _material(color, glow))
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at
	parent.add_child(node)
	return node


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
