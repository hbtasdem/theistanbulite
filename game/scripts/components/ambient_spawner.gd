# ambient_spawner.gd
# ---------------------------------------------------------------------------
# Ambient life for a district: passers-by strolling between random spots,
# seagulls gliding overhead, and a few cats lounging about. None of them
# block the player: they don't mark any tiles as solid.
#
# Put one under the district's World node and set how many of each.
# (Sounds come later, with the audio pass.)
# ---------------------------------------------------------------------------
class_name AmbientSpawner
extends Node2D

@export var passers_by := 4
@export var seagulls := 3
@export var cats := 2
## Always the same people and cats in the same places (change for variety).
@export var random_seed := 1

var _rng := RandomNumberGenerator.new()


# Called by the District once its walking grid is ready.
func spawn(district: District) -> void:
	y_sort_enabled = true   # sort our people and cats with everything else
	_rng.seed = random_seed
	var free_cells := district.walkable_cells()
	if free_cells.is_empty():
		return
	for i in passers_by:
		_add_passer_by(district, free_cells)
	for i in cats:
		var cat := PlaceholderArt.new()
		cat.name = "cat_%d_placeholder" % i
		cat.kind = PlaceholderArt.Kind.CAT
		cat.color = [Color("e0a96d"), Color("8e8a86"), Color("2e2a2a"), Color("f2ede4")][_rng.randi() % 4]
		cat.position = Iso.cell_center(free_cells[_rng.randi() % free_cells.size()])
		add_child(cat)
	for i in seagulls:
		var gull := Seagull.new()
		gull.name = "seagull_%d_placeholder" % i
		gull.center = Iso.cell_center(free_cells[_rng.randi() % free_cells.size()]) + Vector2(0, -160)
		gull.radius = _rng.randf_range(120.0, 260.0)
		gull.speed = _rng.randf_range(0.25, 0.45) * (1.0 if i % 2 == 0 else -1.0)
		gull.phase = _rng.randf() * TAU
		add_child(gull)


# Someone strolling: walks to a random spot, pauses, picks another.
func _add_passer_by(district: District, free_cells: Array[Vector2i]) -> void:
	var person := Person.new()
	person.name = "passer_by_placeholder"
	person.add_to_group(PlaceholderArt.GROUP)
	person.look = {
		"skin": Person.SKIN_TONES[_rng.randi() % Person.SKIN_TONES.size()],
		"hair": Person.HAIR_COLORS[_rng.randi() % Person.HAIR_COLORS.size()],
		"top": Person.TOP_COLORS[_rng.randi() % Person.TOP_COLORS.size()],
	}
	add_child(person)
	var walker := GridWalker.new()
	walker.speed = _rng.randf_range(60.0, 90.0)   # slower than the player: calm
	person.add_child(walker)
	walker.setup(district.grid, free_cells[_rng.randi() % free_cells.size()])
	walker.arrived.connect(func(_cell):
		await get_tree().create_timer(_rng.randf_range(1.0, 4.0)).timeout
		if is_instance_valid(walker):
			walker.walk_to(free_cells[_rng.randi() % free_cells.size()]))
	walker.walk_to(free_cells[_rng.randi() % free_cells.size()])


# A seagull gliding in a slow, wide oval above the district.
class Seagull extends Node2D:
	var center := Vector2.ZERO
	var radius := 200.0
	var speed := 0.3
	var phase := 0.0

	func _ready() -> void:
		add_to_group(PlaceholderArt.GROUP)
		z_index = 40   # above the rooftops

	func _process(delta: float) -> void:
		phase += speed * delta
		position = center + Vector2(cos(phase) * radius, sin(phase) * radius * 0.35)
		queue_redraw()

	func _draw() -> void:
		var flap := sin(phase * 25.0) * 4.0
		draw_polyline(PackedVector2Array([
			Vector2(-14, -2 + flap), Vector2(-6, -6), Vector2(0, 0), Vector2(6, -6), Vector2(14, -2 + flap)]),
			Color("f7f8fa"), 3.0, true)
		draw_circle(Vector2(0, 0), 2.5, Color("f7f8fa"))
