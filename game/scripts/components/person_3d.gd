# person_3d.gd
# ---------------------------------------------------------------------------
# A greybox person in 3D, built from simple shapes: capsules for the body
# and legs, spheres for the head, hair and a friendly face (two eyes and
# rosy cheeks). Real models will replace this.
#
#     var attendant := Person3D.new()
#     attendant.look = { "skin": ..., "hair": ..., "top": ..., "scarf": ..., "hat": ... }
#     attendant.seated = false
#     attendant.head_turn = 40.0      # look a bit to their left
#     attendant.waving = true         # a gentle, friendly wave
#     add_child(attendant)
#
# It uses the same "look" Dictionary as the 2D Person (person.gd).
# The node's position is where the feet touch the floor (or, when seated,
# the middle of the seat on the floor). It faces +Z: turn it with
# rotation.y = PI to face the other way (like passengers facing forward).
# Sizes are in metres. Set the options BEFORE add_child().
# ---------------------------------------------------------------------------
class_name Person3D
extends Node3D

const EYE := Color("2a2230")
const CHEEK := Color(0.95, 0.55, 0.5)

var look: Dictionary = {}
var seated := false
## Turn the head, in degrees (+ = to the person's left, - = to their right).
var head_turn := 0.0
## Raise one hand and wave it slowly.
var waving := false

var _wave_arm: Node3D   # the waving arm's shoulder (it rocks back and forth)
var _time := 0.0


func _ready() -> void:
	var skin: Color = look.get("skin", Color("d9a07a"))
	var hair: Color = look.get("hair", Color("3b2a20"))
	var top: Color = look.get("top", Color("8a8fa3"))
	var legs: Color = look.get("legs", Color("3a3550"))

	# Seated people sit on a cushion and only their upper body shows.
	var hip := 0.52 if seated else 0.92
	if not seated:
		_capsule(0.13, 0.9, Vector3(0, 0.45, 0), legs, self)

	_capsule(0.21, 0.66, Vector3(0, hip + 0.3, 0), top, self)          # body

	if look.has("scarf"):
		_box(Vector3(0.3, 0.07, 0.26), Vector3(0, hip + 0.6, 0), look["scarf"], self)

	# The head turns as one piece: face, hair and all.
	var head := Node3D.new()
	head.position = Vector3(0, hip + 0.78, 0)
	head.rotation_degrees.y = head_turn
	add_child(head)
	_sphere(0.12, Vector3.ZERO, skin, head)                             # head
	_sphere(0.128, Vector3(0, 0.03, -0.03), hair, head)                 # hair (back of head)
	for side in [-1.0, 1.0]:
		_sphere(0.016, Vector3(side * 0.042, 0.015, 0.108), EYE, head)  # eyes
		_sphere(0.02, Vector3(side * 0.065, -0.03, 0.09), CHEEK, head)  # rosy cheeks
	if look.has("hat"):
		# A small round hat, tilted a little to one side.
		var hat := CylinderMesh.new()
		hat.top_radius = 0.075
		hat.bottom_radius = 0.085
		hat.height = 0.08
		_add(hat, Vector3(0.02, 0.13, -0.01), look["hat"], head).rotation_degrees.z = -10.0

	if waving:
		# A shoulder that rocks gently; the arm points up from it.
		_wave_arm = Node3D.new()
		_wave_arm.position = Vector3(-0.2, hip + 0.52, 0.02)
		add_child(_wave_arm)
		_capsule(0.05, 0.42, Vector3(0, 0.2, 0), top, _wave_arm)
		_sphere(0.055, Vector3(0, 0.43, 0), skin, _wave_arm)             # hand


func _process(delta: float) -> void:
	if _wave_arm:
		_time += delta
		_wave_arm.rotation.z = 0.25 + sin(_time * 4.0) * 0.35


func _capsule(radius: float, height: float, at: Vector3, color: Color, parent: Node3D) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	_add(mesh, at, color, parent)


func _sphere(radius: float, at: Vector3, color: Color, parent: Node3D) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	_add(mesh, at, color, parent)


func _box(size: Vector3, at: Vector3, color: Color, parent: Node3D) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(mesh, at, color, parent)


func _add(mesh: Mesh, at: Vector3, color: Color, parent: Node3D) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	mesh.surface_set_material(0, material)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part
