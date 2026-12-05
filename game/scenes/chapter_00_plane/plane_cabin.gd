# plane_cabin.gd
# ---------------------------------------------------------------------------
# Chapter 0: Landing in Istanbul. This script runs the chapter's FLOW:
#
#   1. "landing"   Window view: the city slides past, touchdown, slow down.
#                  The camera pulls out to the cabin. You're in your seat.
#   2. "seated"    After a pause the seatbelt sign dings off, and the
#                  "Tap to stand up" button appears.
#   3. "standing"  Free to walk. Hints point at the overhead bin (your bag
#                  + the "Freshen up" screen), then at Elif, the attendant.
#   4. "welcomed"  Elif has said hello. With your bag in hand, the door
#                  opens. Walking into it starts the jet bridge walk.
#   5. "done"      Fade to the (placeholder) arrival hall.
#
# The step is saved in GameState["chapter_00_step"] every time it changes,
# so closing the app and coming back continues from the same step.
#
# Scene tree (see plane_cabin.tscn); most children are filled in by code:
#   PlaneCabin
#   ├── Floor        cabin_floor.gd     floor, far walls, windows, jet bridge
#   ├── Actors       (Y-sorted)         seats, passengers, Elif, the player
#   ├── Overhead     cabin_overhead.gd  near walls, door, overhead bins
#   ├── Camera       follow_camera.gd   follows the player
#   ├── HUD          cabin_hud.gd       seatbelt sign, goal, buttons
#   └── WindowLayer
#       └── WindowView window_view.gd   the close-up window and skyline
# ---------------------------------------------------------------------------
extends Node2D

const DIALOGUE_FILE := "res://data/dialogue/chapter_00.json"
const NEXT_SCENE := "res://scenes/chapter_01_arrival/arrival_hall.tscn"

const CABIN_ZOOM := 0.95           # normal view: a tile is about 90 units wide (~50 pt on an iPhone)
const WINDOW_ZOOM := 3.0           # the opening shot, close to the window
const CABIN_OFFSET := Vector2(0, -70)      # look a little above the player's feet
const WINDOW_OFFSET := Vector2(24, -108)   # from the player's seat to their window
const SEATBELT_PAUSE := 2.5        # seconds in your seat before the "ding"
const TAP_MAX_MOVE := 24.0         # a finger that moves further isn't a tap

const PASSENGER_SKIN: Array[Color] = [Color("f1c7a5"), Color("d9a07a"), Color("a86b4c"), Color("6e4430")]

@onready var floor_layer: CabinFloor = $Floor
@onready var actors: Node2D = $Actors
@onready var overhead: CabinOverhead = $Overhead
@onready var camera: FollowCamera = $Camera
@onready var hud: CabinHud = $HUD
@onready var window_view: WindowView = $WindowLayer/WindowView

var layout := CabinLayout.new()
var avatar: Person
var walker: GridWalker

# The tappable things.
var window_spot: Interactable
var bin_spot: Interactable
var attendant_spot: Interactable
var door_spot: Interactable

var _busy := false                 # a cutscene or menu is running: ignore taps
var _exiting := false              # walking out over the jet bridge
var _pending: Interactable = null  # walking over to use this
var _touch_start := Vector2.ZERO


func _ready() -> void:
	_build_cabin()
	hud.stand_pressed.connect(_on_stand_pressed)

	camera.bounds = layout.world_bounds()
	camera.target = avatar
	camera.zoom = Vector2.ONE * CABIN_ZOOM

	# Pick up where the player left off.
	match _step():
		"landing":
			_play_opening()
		"seated":
			avatar.seated = true
			camera.snap_to_target()
			_seatbelt_ding()
		_:
			avatar.seated = false
			hud.set_seatbelt(false)
			camera.snap_to_target()
			_open_door_if_ready()
			_refresh()


# ---------------------------------------------------------------------------
# Building the cabin
# ---------------------------------------------------------------------------

func _build_cabin() -> void:
	# The player first, so that when sitting they're drawn BEHIND their own
	# seat back (Y-sort draws equal heights in tree order).
	avatar = Person.new()
	avatar.look = Person.look_from_avatar(GameState.data["avatar"], GameState.data["chapter_00_freshened"])
	actors.add_child(avatar)
	walker = GridWalker.new()
	avatar.add_child(walker)
	walker.setup(layout.grid, CabinLayout.PLAYER_SEAT)
	walker.stepped.connect(_on_stepped)
	walker.arrived.connect(_on_arrived)

	# Seats, most of them taken. A fixed seed: same passengers every time.
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024
	for cell in layout.seat_cells():
		var look := {}
		var is_ours := cell == CabinLayout.PLAYER_SEAT or cell == CabinLayout.BESIDE_SEAT
		if not is_ours and rng.randf() < 0.7:
			look = _random_look(rng, false)
		actors.add_child(CabinPiece.new(CabinPiece.Kind.SEAT, cell, look))
	for cell in CabinLayout.GALLEY:
		actors.add_child(CabinPiece.new(CabinPiece.Kind.GALLEY, cell))
	for cell in CabinLayout.LAVATORIES:
		actors.add_child(CabinPiece.new(CabinPiece.Kind.LAVATORY, cell))

	# Passengers standing in the aisles, getting their things together.
	for cell in CabinLayout.STANDING:
		var person := Person.new()
		person.look = _random_look(rng, true)
		person.position = Iso.cell_center(cell)
		actors.add_child(person)

	# Elif, the flight attendant.
	var attendant := Person.new()
	attendant.look = { "skin": Color("d9a07a"), "hair": Color("2a1d18"), "top": Color("2f4b7c"),
		"legs": Color("26365a"), "scarf": Color("c8553d") }
	attendant.position = Iso.cell_center(CabinLayout.ATTENDANT)
	actors.add_child(attendant)

	# The tappable things.
	window_spot = _make_spot(floor_layer, CabinFloor.player_window_point(), "Your window", 52,
		[CabinLayout.PLAYER_SEAT], _look_out_window)
	bin_spot = _make_spot(overhead, CabinOverhead.player_bin_point(), "Your bag", 60,
		[CabinLayout.PLAYER_SEAT, CabinLayout.BESIDE_SEAT, Vector2i(9, 2)], _open_bin)
	attendant_spot = _make_spot(attendant, Vector2(0, -62), "Elif", 62,
		layout.walkable_neighbours(CabinLayout.ATTENDANT), _talk_to_attendant)
	door_spot = _make_spot(overhead, Iso.cell_center(CabinLayout.DOOR) + Vector2(0, -60), "Exit", 64,
		[CabinLayout.DOOR], _start_exit)


func _random_look(rng: RandomNumberGenerator, with_bag: bool) -> Dictionary:
	var look := {
		"skin": PASSENGER_SKIN[rng.randi() % PASSENGER_SKIN.size()],
		"hair": Person.HAIR_COLORS[rng.randi() % 3],   # mostly natural colours
		"top": Color.from_hsv(rng.randf(), 0.25, 0.65),  # muted, so the player stands out
		"legs": Color("4a4458"),
	}
	if with_bag:
		look["bag"] = Color.from_hsv(rng.randf(), 0.3, 0.5)
	return look


func _make_spot(parent: Node2D, point: Vector2, hint: String, radius: float,
		approach: Array[Vector2i], on_tap: Callable) -> Interactable:
	var spot := Interactable.new()
	spot.hint_text = hint
	spot.tap_radius = radius
	spot.approach_cells = approach
	# Floor and Overhead sit at (0, 0), so for them a world point is also a
	# local one. For a person, `point` is relative to their feet.
	spot.position = point
	parent.add_child(spot)
	spot.tapped.connect(on_tap)
	return spot


# ---------------------------------------------------------------------------
# Progress
# ---------------------------------------------------------------------------

func _step() -> String:
	return GameState.data["chapter_00_step"]


func _set_step(step: String) -> void:
	GameState.data["chapter_00_step"] = step
	GameState.save_game()
	_refresh()


func _freshened() -> bool:
	return GameState.data["chapter_00_freshened"]


# Turn tappable things on or off, and point the hints at the next thing to
# do, based on where the player is in the chapter.
func _refresh() -> void:
	var step := _step()
	var free_to_roam := step in ["standing", "welcomed"] and not _exiting
	window_spot.enabled = step != "landing" and not _exiting
	bin_spot.enabled = free_to_roam
	attendant_spot.enabled = free_to_roam
	door_spot.enabled = free_to_roam and step == "welcomed" and _freshened()

	for spot in [window_spot, bin_spot, attendant_spot, door_spot]:
		spot.set_hinted(false)
	overhead.bin_highlighted = false
	camera.also_show = null

	var goal := ""
	if step == "seated":
		goal = "Wait for the seatbelt sign"
	elif free_to_roam and not _freshened():
		goal = "Get your bag from the overhead bin"
		bin_spot.set_hinted(true)
		overhead.bin_highlighted = true
	elif free_to_roam and step == "standing":
		goal = "Say hello to Elif at the front"
		attendant_spot.set_hinted(true)
		camera.also_show = attendant_spot   # keep Elif and the player in view
	elif free_to_roam:
		goal = "Head out through the front door"
		door_spot.set_hinted(true)
		camera.also_show = door_spot
	hud.set_goal(goal)
	# The seatbelt sign only matters until you stand up.
	hud.show_seatbelt_sign(step in ["landing", "seated"])


func _open_door_if_ready() -> void:
	if _step() == "welcomed" and _freshened():
		layout.set_door_open(true)
		overhead.door_open = true


# ---------------------------------------------------------------------------
# The chapter's moments
# ---------------------------------------------------------------------------

# 1. Landing, then pull the camera out from the window to the cabin.
func _play_opening() -> void:
	_busy = true
	hud.visible = false
	avatar.seated = true
	camera.zoom = Vector2.ONE * WINDOW_ZOOM
	camera.target_offset = WINDOW_OFFSET
	camera.snap_to_target()
	_refresh()

	await window_view.play_landing()

	window_view.pull_out(1.4)
	var pull := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pull.tween_property(camera, "zoom", Vector2.ONE * CABIN_ZOOM, 2.4)
	pull.tween_property(camera, "target_offset", CABIN_OFFSET, 2.4)
	await pull.finished

	hud.visible = true
	_busy = false
	_set_step("seated")
	_seatbelt_ding()


# 2. Sit for a moment, then the seatbelt sign switches off.
func _seatbelt_ding() -> void:
	hud.set_seatbelt(true)
	_refresh()
	await get_tree().create_timer(SEATBELT_PAUSE).timeout
	AudioManager.play_sfx("seatbelt_ding")
	hud.set_seatbelt(false)
	hud.set_goal("")
	hud.show_toast("Ding! You're free to move about.")
	hud.show_stand_button(true)


func _on_stand_pressed() -> void:
	if _step() != "seated":
		return
	hud.show_stand_button(false)
	AudioManager.play_sfx("stand_up")
	avatar.seated = false
	_set_step("standing")
	hud.show_toast("Tap the floor to walk. Tap glowing things to use them.", 3.5)


# Tapping your window: look outside for as long as you like.
func _look_out_window() -> void:
	_busy = true
	window_view.open_for_looking()
	await window_view.closed
	_busy = false


# 3. The overhead bin: take your bag and freshen up.
func _open_bin() -> void:
	_busy = true
	AudioManager.play_sfx("bin_open")
	var layer := CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	var screen := FreshenUpScreen.new()
	layer.add_child(screen)
	await screen.closed
	layer.queue_free()

	var first_time := not _freshened()
	GameState.data["chapter_00_freshened"] = true
	GameState.save_game()
	avatar.look = Person.look_from_avatar(GameState.data["avatar"], true)
	if first_time:
		hud.show_toast("Bag in hand. Ready for Istanbul!")
	_busy = false
	_open_door_if_ready()
	_refresh()


# 4. Elif's welcome (the words live in data/dialogue/chapter_00.json).
func _talk_to_attendant() -> void:
	_busy = true
	var conversation := "attendant_again" if _step() == "welcomed" else "attendant_welcome"
	await Dialogue.play(DIALOGUE_FILE, conversation)
	_busy = false
	if _step() == "standing":
		_set_step("welcomed")
	_open_door_if_ready()
	_refresh()
	if not _freshened():
		hud.show_toast("Don't forget your bag in the overhead bin!")


# 5. Out of the door, over the jet bridge, into the airport.
func _start_exit() -> void:
	if _exiting:
		return
	_exiting = true
	_pending = null
	_refresh()
	hud.set_goal("")
	hud.show_toast("Hoş geldiniz! Welcome to Istanbul.", 4.0)
	walker.speed = 170.0   # a calm stroll
	walker.walk_to(CabinLayout.BRIDGE_END)
	await walker.arrived

	GameState.data["chapter_00_step"] = "done"
	GameState.data["current_chapter"] = 1
	GameState.save_game()
	SceneRouter.change_scene(NEXT_SCENE)


# ---------------------------------------------------------------------------
# Taps
# ---------------------------------------------------------------------------

# Taps that no button or menu used end up here. With "emulate touch from
# mouse" on, mouse clicks on the Mac arrive as touches too.
func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null:
		return
	if touch.pressed:
		_touch_start = touch.position
		return
	if touch.position.distance_to(_touch_start) > TAP_MAX_MOVE:
		return   # it was a swipe, not a tap
	# Screen position -> world position (undoing the camera's zoom and pan).
	var world := get_canvas_transform().affine_inverse() * touch.position
	_on_tap(world)


func _on_tap(world: Vector2) -> void:
	if _busy or _exiting or Dialogue.is_playing() or window_view.visible:
		return

	var spot := Interactable.find_at(get_tree(), world)
	if spot:
		_use(spot)
		return

	match _step():
		"landing":
			return
		"seated":
			hud.show_toast("Wait for the ding, then tap the button to stand up.")
			return

	var target := layout.nearest_walkable(Iso.to_cell(world), walker.cell)
	_pending = null
	if walker.walk_to(target):
		floor_layer.show_tap_marker(target)


# Use a tappable thing, walking over to it first if needed.
func _use(spot: Interactable) -> void:
	if spot.approach_cells.is_empty() or (walker.cell in spot.approach_cells and not walker.is_walking()):
		spot.tapped.emit()
		return
	if _step() == "seated":
		hud.show_toast("Wait for the ding, then tap the button to stand up.")
		return

	# Of the tiles we could stand on to use it, walk to the nearest one.
	var best := Vector2i.ZERO
	var best_length := -1
	for cell in spot.approach_cells:
		var route := walker.path_to(cell)
		if not route.is_empty() and (best_length < 0 or route.size() < best_length):
			best = cell
			best_length = route.size()
	if best_length < 0:
		hud.show_toast("Can't get there right now.")
		return
	_pending = spot
	walker.walk_to(best)
	floor_layer.show_tap_marker(best)


func _on_arrived(cell: Vector2i) -> void:
	if _pending and cell in _pending.approach_cells:
		var spot := _pending
		_pending = null
		spot.tapped.emit()


func _on_stepped(cell: Vector2i) -> void:
	# Walking into the open doorway (however you got there) starts the exit.
	if cell == CabinLayout.DOOR and not _exiting:
		_start_exit()
