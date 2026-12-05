# person_3d.gd
# ---------------------------------------------------------------------------
# A greybox person in 3D, built from simple shapes: capsules for the body
# and legs, spheres for the head and hair. Real models will replace this.
#
#     var attendant := Person3D.new()
#     attendant.look = { "skin": ..., "hair": ..., "top": ..., "scarf": ... }
#     attendant.seated = false
#     add_child(attendant)
#
# It uses the same "look" Dictionary as the 2D Person (person.gd).
# The node's position is where the feet touch the floor (or, when seated,
# the middle of the seat on the floor). It faces +Z: turn it with
# rotation.y = PI to face the other way (like passengers facing forward).
# Sizes are in metres.
# ---------------------------------------------------------------------------
class_name Person3D
extends Node3D

var look: Dictionary = {}
var seated := false


func _ready() -> void:
	var skin: Color = look.get("skin", Color("d9a07a"))
	var hair: Color = look.get("hair", Color("3b2a20"))
	var top: Color = look.get("top", Color("8a8fa3"))
	var legs: Color = look.get("legs", Color("3a3550"))

	# Seated people sit on a cushion and only their upper body shows.
	var hip := 0.52 if seated else 0.92
	if not seated:
		_capsule(0.13, 0.9, Vector3(0, 0.45, 0), legs)

	_capsule(0.21, 0.66, Vector3(0, hip + 0.3, 0), top)                 # body
	var head := Vector3(0, hip + 0.78, 0)
	_sphere(0.12, head, skin)                                          # head
	_sphere(0.128, head + Vector3(0, 0.03, -0.03), hair)               # hair (back of head)

	if look.has("scarf"):
		_box(Vector3(0.3, 0.07, 0.26), Vector3(0, hip + 0.6, 0), look["scarf"])


func _capsule(radius: float, height: float, at: Vector3, color: Color) -> void:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	_add(mesh, at, color)


func _sphere(radius: float, at: Vector3, color: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	_add(mesh, at, color)


func _box(size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add(mesh, at, color)


func _add(mesh: Mesh, at: Vector3, color: Color) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	mesh.surface_set_material(0, material)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	add_child(part)
