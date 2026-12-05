# plane_cabin.gd
# ---------------------------------------------------------------------------
# Chapter 0: Landing in Istanbul, seen through the player's own eyes
# (first person). This script runs the chapter's FLOW:
#
#   1. "landing"   Window view: the city slides past, touchdown, slow down.
#                  Then we pull back from the window to your seat.
#   2. "seated"    After a pause the seatbelt sign dings off and the
#                  "Tap to stand up" button appears.
#   3. "standing"  You step into your aisle and look up at your bin: tap it
#                  for your bag (and the "Freshen up" screen). Then you face
#                  down the aisle: tap Elif (or anywhere) to walk to her.
#   4. "welcomed"  Elif has said hello. The door opens; tap it to walk out
#                  over the jet bridge.
#   5. "done"      Walk on, down the jet bridge, straight into Chapter 1
#                  (the IST hall) with no cut: see _walk_out().
#
# The step is saved in GameState["chapter_00_step"] every time it changes,
# so closing the app and coming back continues from the same step.
#
# The camera ("Eyes") moves between named POSES: where your eyes are and
# which way you look. Scene tree (see plane_cabin.tscn):
#   PlaneCabin
#   ├── Cabin         cabin_3d.gd      the 3D greybox cabin, built in code
#   ├── (Hall)        ist_hall_3d.gd   the IST hall at the end of the jet
#   │                                  bridge (added in code, see _ready)
#   ├── Sun           soft morning light coming through the left windows
#   ├── Environment   background colour and soft ambient light
#   ├── Eyes          the Camera3D: what the player sees
#   ├── Hotspots      (CanvasLayer) tappable rings/hints over 3D objects
#   ├── HUD           cabin_hud.gd     seatbelt sign, goal, buttons
#   └── WindowLayer
#       └── WindowView window_view.gd  the close-up window and skyline
# ---------------------------------------------------------------------------
extends Node3D

const DIALOGUE_FILE := "res://data/dialogue/chapter_00.json"
const NEXT_SCENE := "res://scenes/chapter_01_airport/ist_hall.tscn"

const SEATBELT_PAUSE := 2.5    # seconds in your seat before the "ding"
const WALK_SECONDS := 5.0      # the walk down the aisle to Elif
const TAP_MAX_MOVE := 24.0     # a finger that moves further isn't a tap

@onready var cabin: Cabin3D = $Cabin
@onready var eyes: Camera3D = $Eyes
@onready var hotspots: CanvasLayer = $Hotspots
@onready var hud: CabinHud = $HUD
@onready var window_view: WindowView = $WindowLayer/WindowView

# The tappable things.
var window_spot: Interactable
var bin_spot: Interactable
var elif_spot: Interactable
var door_spot: Interactable

var _place := "seat"           # where you are: "seat", "aisle", "elif" or "door"
var _busy := false             # a cutscene or menu is running: ignore taps
var _walking := false          # walking: makes the camera bob gently
var _bob_time := 0.0
var _touch_start := Vector2.ZERO


func _ready() -> void:
	# The IST hall waits at the far end of the jet bridge: the plane, the
	# bridge and the hall are one world (see IstHall3D.placement()).
	var hall := IstHall3D.new()
	hall.transform = IstHall3D.placement()
	add_child(hall)
	# Our own copy of the light settings: we change them on the way out, and
	# the copy in the scene file must stay as it is for next time.
	$Environment.environment = $Environment.environment.duplicate()

	_make_spots()
	hud.stand_pressed.connect(_on_stand_pressed)

	# Pick up where the player left off.
	match _step():
		"landing":
			_play_opening()
		"seated":
			_set_pose("seated")
			_place = "seat"
			_seatbelt_ding()
		"standing":
			_set_pose("aisle" if _freshened() else "at_bin")
			_place = "aisle"
			hud.set_seatbelt(false)
			_refresh()
		_:   # "welcomed" (or "done", which Boot normally skips)
			_set_pose("facing_door")
			_place = "elif"
			hud.set_seatbelt(false)
			_open_door(0.0)
			_refresh()


# ---------------------------------------------------------------------------
# Camera poses
# ---------------------------------------------------------------------------

# Every place the camera can be. "yaw" turns left (+) or right (-), "pitch"
# looks up (+) or down (-), both in degrees. Positions are in metres (see
# the map at the top of cabin_3d.gd).
func _pose(pose_name: String) -> Dictionary:
	var seat_z := cabin.row_z(Cabin3D.PLAYER_ROW)
	var aisle := Cabin3D.AISLE_X
	var door_z := (Cabin3D.DOOR_Z0 + Cabin3D.DOOR_Z1) / 2.0
	match pose_name:
		"window_close":   # leaning towards your window (the opening shot)
			return { "at": Vector3(0.35, 1.15, seat_z + 0.05), "yaw": 70.0, "pitch": 0.0 }
		"seated":         # sitting in your seat, looking ahead (window on the left)
			return { "at": Vector3(0.5, 1.2, seat_z + 0.12), "yaw": 12.0, "pitch": -3.0 }
		"at_bin":         # standing in the aisle, looking up at your bin
			return { "at": Vector3(aisle, 1.6, seat_z + 0.95), "yaw": 18.0, "pitch": 12.0 }
		"aisle":          # standing in the aisle, looking towards the front
			return { "at": Vector3(aisle, 1.6, seat_z + 0.95), "yaw": 0.0, "pitch": -6.0 }
		"at_elif":        # stopped in front of Elif
			return { "at": Vector3(aisle, 1.6, 2.55), "yaw": 0.0, "pitch": -6.0 }
		"facing_door":    # same spot, turned to the open door
			return { "at": Vector3(aisle, 1.6, 2.55), "yaw": 35.0, "pitch": -4.0 }
		"galley":         # in front of the first row, on the way to the door
			return { "at": Vector3(0.85, 1.6, 1.45), "yaw": 70.0, "pitch": -3.0 }
		"in_doorway":
			return { "at": Vector3(0.2, 1.6, door_z), "yaw": 90.0, "pitch": -2.0 }
		"bridge_middle":  # halfway down the jet bridge: Chapter 1 takes over here
			return { "at": Vector3(-Cabin3D.BRIDGE_LENGTH / 2.0, 1.6, door_z), "yaw": 90.0, "pitch": 0.0 }
	push_error("Unknown pose: " + pose_name)
	return _pose("aisle")


# Jump straight to a pose.
func _set_pose(pose_name: String) -> void:
	var pose := _pose(pose_name)
	eyes.position = pose["at"]
	eyes.rotation_degrees = Vector3(pose["pitch"], pose["yaw"], 0)


# Glide to a pose over `seconds`. Use with `await`.
func _move_eyes(pose_name: String, seconds: float, trans := Tween.TRANS_SINE) -> void:
	var pose := _pose(pose_name)
	var tween := create_tween().set_parallel().set_trans(trans).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(eyes, "position", pose["at"], seconds)
	tween.tween_property(eyes, "rotation_degrees", Vector3(pose["pitch"], pose["yaw"], 0), seconds)
	await tween.finished


func _process(delta: float) -> void:
	# A gentle up-and-down "head bob" while walking.
	if _walking:
		_bob_time += delta
		eyes.v_offset = sin(_bob_time * 8.0) * 0.025
	else:
		eyes.v_offset = lerpf(eyes.v_offset, 0.0, 10.0 * delta)


# ---------------------------------------------------------------------------
# Tappable things
# ---------------------------------------------------------------------------

func _make_spots() -> void:
	window_spot = _spot(cabin.window_anchor, "Your window", 60.0, _look_out_window)
	bin_spot = _spot(cabin.bin_anchor, "Your bag", 80.0, _open_bin)
	elif_spot = _spot(cabin.elif_anchor, "Elif", 80.0, _on_elif_tapped)
	door_spot = _spot(cabin.door_anchor, "Exit", 90.0, _walk_out)


# A 2D tappable ring that follows a 3D point on screen.
func _spot(anchor: Node3D, hint: String, radius: float, on_tap: Callable) -> Interactable:
	var spot := Interactable.new()
	spot.hint_text = hint
	spot.tap_radius = radius
	spot.anchor_3d = anchor
	hotspots.add_child(spot)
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


# Turn tappable things on or off and point the hint at the next thing to
# do, based on the step and where you are.
func _refresh() -> void:
	var step := _step()
	window_spot.enabled = _place in ["seat", "aisle"] and step in ["seated", "standing"]
	bin_spot.enabled = _place == "aisle" and step == "standing"
	elif_spot.enabled = _freshened() and _place in ["aisle", "elif"] and step in ["standing", "welcomed"]
	door_spot.enabled = step == "welcomed" and _place == "elif"

	for spot in [window_spot, bin_spot, elif_spot, door_spot]:
		spot.set_hinted(false)
	cabin.set_bin_glow(false)

	var goal := ""
	if step == "seated":
		goal = "Wait for the seatbelt sign"
	elif step == "standing" and not _freshened():
		goal = "Get your bag from the overhead bin"
		bin_spot.set_hinted(true)
		cabin.set_bin_glow(_place == "aisle")
	elif step == "standing":
		goal = "Walk down the aisle to Elif"
		elif_spot.set_hinted(true)
	elif step == "welcomed" and _place == "elif":
		goal = "Step out through the door"
		door_spot.set_hinted(true)
	hud.set_goal(goal)
	hud.show_seatbelt_sign(step in ["landing", "seated"])


# ---------------------------------------------------------------------------
# The chapter's moments
# ---------------------------------------------------------------------------

# 1. Landing, then pull back from the window to your seat.
func _play_opening() -> void:
	_busy = true
	hud.visible = false
	_set_pose("window_close")
	_refresh()

	await window_view.play_landing()

	# First the window close-up fades away while we're still leaning at
	# the real (3D) window, then we sit back in our seat. Doing these one
	# after the other means the close-up never floats over the moving cabin.
	await window_view.pull_out(0.9)
	await _move_eyes("seated", 2.4)

	hud.visible = true
	_busy = false
	_place = "seat"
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
	if _step() != "seated" or _busy:
		return
	_busy = true
	hud.show_stand_button(false)
	AudioManager.play_sfx("stand_up")
	_set_step("standing")
	await _move_eyes("at_bin", 1.8)   # step out into the aisle, look up
	_place = "aisle"
	_busy = false
	_refresh()


# Tapping your window: look outside for as long as you like.
func _look_out_window() -> void:
	_busy = true
	window_view.open_for_looking()
	await window_view.closed
	_busy = false


# 3a. The overhead bin: open it, take your bag and freshen up.
func _open_bin() -> void:
	_busy = true
	AudioManager.play_sfx("bin_open")
	var lid := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	lid.tween_property(cabin.bin_lid_pivot, "rotation_degrees:z", 75.0, 0.5)
	await lid.finished

	var layer := CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	var screen := FreshenUpScreen.new()
	layer.add_child(screen)
	hotspots.visible = false   # hide the world's hint labels behind the menu
	await screen.closed
	hotspots.visible = true
	layer.queue_free()

	create_tween().tween_property(cabin.bin_lid_pivot, "rotation_degrees:z", 0.0, 0.4)
	var first_time := not _freshened()
	GameState.data["chapter_00_freshened"] = true
	GameState.save_game()
	if first_time:
		hud.show_toast("Bag in hand. Ready for Istanbul!")
		await _move_eyes("aisle", 1.4)   # turn to face down the aisle
	_busy = false
	_refresh()


func _on_elif_tapped() -> void:
	if _place == "aisle":
		_walk_to_elif()
	else:
		_talk_to_elif()


# 3b. Walk straight down your aisle and stop in front of Elif.
func _walk_to_elif() -> void:
	_busy = true
	elif_spot.set_hinted(false)
	hud.set_goal("")
	_walking = true
	var target := _pose("at_elif")
	var walk := create_tween().set_parallel()
	walk.tween_property(eyes, "position", target["at"], WALK_SECONDS) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Turn towards her near the end of the walk.
	walk.tween_property(eyes, "rotation_degrees", Vector3(target["pitch"], target["yaw"], 0), 1.5) \
		.set_delay(WALK_SECONDS - 1.5).set_trans(Tween.TRANS_SINE)
	await walk.finished
	_walking = false
	_place = "elif"
	_talk_to_elif()


# 4. Elif's welcome (the words live in data/dialogue/chapter_00.json).
func _talk_to_elif() -> void:
	_busy = true
	var conversation := "attendant_again" if _step() == "welcomed" else "attendant_welcome"
	await Dialogue.play(DIALOGUE_FILE, conversation)
	if _step() == "standing":
		_set_step("welcomed")
		_open_door(1.2)
		await _move_eyes("facing_door", 1.4)
	_busy = false
	_refresh()


# Slide the door panel forward, into the wall. 0 seconds = instantly.
func _open_door(seconds: float) -> void:
	var open_at := Vector3(-0.15, 0, Cabin3D.DOOR_Z0 - 0.95)
	if seconds <= 0.0:
		cabin.door_panel.position = open_at
		return
	AudioManager.play_sfx("door_open")
	create_tween().set_trans(Tween.TRANS_SINE).tween_property(cabin.door_panel, "position", open_at, seconds)


# 5. Out of the door and down the jet bridge, straight into the airport.
# There is no fade: halfway down the bridge we switch to Chapter 1's scene,
# which contains the same bridge and hall and starts with the camera
# exactly where ours is. On the way, the cabin's warm light blends into the
# hall's daylight, so nothing jumps at the switch.
func _walk_out() -> void:
	_busy = true
	_place = "door"
	_refresh()
	hud.set_goal("")
	hud.show_toast("Hoş geldiniz! Welcome to Istanbul.", 3.0)
	# Start loading Chapter 1 in the background now, so it's ready in time.
	ResourceLoader.load_threaded_request(NEXT_SCENE)

	_walking = true
	await _move_eyes("galley", 1.6)
	_blend_into_daylight(1.4 + _bridge_seconds())
	await _move_eyes("in_doorway", 1.4)
	# Down the bridge at a steady walking pace (the same speed Chapter 1 uses).
	await _move_eyes("bridge_middle", _bridge_seconds(), Tween.TRANS_LINEAR)

	GameState.data["chapter_00_step"] = "done"
	GameState.data["chapter_01_step"] = "bridge"
	GameState.data["current_chapter"] = 1
	GameState.save_game()

	# Hand over: where our eyes are, seen from the hall.
	IstHall3D.handoff_eyes = IstHall3D.placement().affine_inverse() * eyes.transform
	IstHall3D.handoff_bob_time = _bob_time
	IstHall3D.has_handoff = true
	var next: PackedScene = ResourceLoader.load_threaded_get(NEXT_SCENE)
	SceneRouter.swap_scene_now(next)


# How long the walk from the doorway to the middle of the bridge takes.
func _bridge_seconds() -> float:
	return _pose("in_doorway")["at"].distance_to(_pose("bridge_middle")["at"]) / IstHall3D.BRIDGE_SPEED


# Slowly turn the cabin's light into the hall's daylight over `seconds`.
func _blend_into_daylight(seconds: float) -> void:
	var environment: Environment = $Environment.environment
	var sun: DirectionalLight3D = $Sun
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tween.tween_property(environment, "background_color", IstHall3D.BACKGROUND, seconds)
	tween.tween_property(environment, "ambient_light_color", IstHall3D.AMBIENT_COLOR, seconds)
	tween.tween_property(environment, "ambient_light_energy", IstHall3D.AMBIENT_ENERGY, seconds)
	tween.tween_property(sun, "light_color", IstHall3D.SUN_COLOR, seconds)
	tween.tween_property(sun, "light_energy", IstHall3D.SUN_ENERGY, seconds)
	tween.tween_property(sun, "rotation", IstHall3D.SUN_ROTATION, seconds)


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
	_on_tap(touch.position)


# `point` is a screen position; the hotspots live in screen space too.
func _on_tap(point: Vector2) -> void:
	if _busy or Dialogue.is_playing() or window_view.visible:
		return

	var spot := Interactable.find_at(get_tree(), point)
	if spot:
		spot.tapped.emit()
		return

	# A tap on nothing in particular: nudge the player towards the goal.
	match _step():
		"seated":
			hud.show_toast("Wait for the ding, then tap the button to stand up.")
		"standing":
			if not _freshened():
				hud.show_toast("Your bag first: tap the glowing bin above your seat.")
			elif _place == "aisle":
				_walk_to_elif()   # anywhere ahead: off you go down the aisle
		"welcomed":
			hud.show_toast("Tap the open door when you're ready.")
