# ist_hall.gd
# ---------------------------------------------------------------------------
# Chapter 1: the main hall of Istanbul Airport, in first person. This script
# runs the chapter's FLOW (saved in GameState["chapter_01_step"]):
#
#   1. "bridge"  Still walking in over the jet bridge, straight on from
#                Chapter 0 (no cut, no fade), easing to a stop in the hall.
#   2. "hall"    In the big bright hall. Your phone peeks in from the right:
#                swipe it in and scan your boarding pass (that starts the
#                layover clock). Tap anywhere to walk to the yellow signs.
#   3. "signs"   Under the signs. A tip card (once). Tap a sign to choose:
#                  International Transfer -> stay in the airport
#                  Arrivals / Exit       -> into the city
#                The signs only work after the scan, and Arrivals is locked
#                if there isn't time to leave the airport safely.
#   4. The camera rises and pulls back into the isometric view, and the
#      next (isometric) scene takes over.
#
# Scene tree (see ist_hall.tscn):
#   IstHall
#   ├── Hall          ist_hall_3d.gd   the 3D greybox hall, built in code
#   ├── (Plane)       cabin_3d.gd      the plane and its jet bridge, behind
#   │                                  you (added in code, see _ready)
#   ├── Sun, Environment               bright daylight
#   ├── Eyes          the Camera3D: what the player sees
#   ├── Hotspots      (CanvasLayer 3) tappable rings over the signs
#   ├── HUD           (made in code)  goal, layover clock, toasts
#   └── PhoneLayer    (CanvasLayer 20) the phone; tip cards go above it
# ---------------------------------------------------------------------------
extends Node3D

const STAY_SCENE := "res://scenes/chapter_01_airport/stay_in_airport.tscn"
const CITY_SCENE := "res://scenes/city/city_map/city_map.tscn"   # pick where to go first
const TIPS_FILE := "res://data/tips/airport.json"

const WALK_SECONDS := 6.0       # from the hall entrance to the signs
const PULL_BACK_SECONDS := 2.6  # rising up into the isometric view
const TAP_MAX_MOVE := 24.0      # a finger that moves further isn't a tap

@onready var hall: IstHall3D = $Hall
@onready var eyes: Camera3D = $Eyes
@onready var hotspots: CanvasLayer = $Hotspots
@onready var phone_layer: CanvasLayer = $PhoneLayer

var hud: ChapterHud
var phone: Phone
var transfer_spot: Interactable
var city_spot: Interactable

var _reading_deniz := false   # at the signs: Deniz's text first, then the tip
var _busy := false              # walking or a cutscene: ignore taps
var _walking := false           # makes the camera bob gently
var _bob_time := 0.0
var _touch_start := Vector2.ZERO
var _tip_layer: CanvasLayer


func _ready() -> void:
	# The plane you just left, at the far end of its jet bridge. It's the
	# same world as Chapter 0, seen from the hall's side.
	var plane := Cabin3D.new()
	plane.transform = IstHall3D.placement().affine_inverse()
	add_child(plane)
	_use_hall_daylight()

	hud = ChapterHud.new()
	add_child(hud)
	_tip_layer = CanvasLayer.new()
	_tip_layer.layer = 30   # above the phone
	add_child(_tip_layer)

	# The phone, with the boarding pass scanner on it.
	phone = preload("res://ui/phone/phone.tscn").instantiate()
	phone_layer.add_child(phone)
	var scanner := TicketScannerApp.new()
	phone.set_app(scanner)
	scanner.scanned.connect(_on_scanned)

	transfer_spot = _spot(hall.transfer_anchor, "Stay in the airport", _on_sign.bind("transfer"))
	city_spot = _spot(hall.city_anchor, "Into the city", _on_sign.bind("city"))

	Layover.running = true   # time passes here (once the pass is scanned)
	Layover.time_short.connect(_on_time_short)
	Deniz.changed.connect(_refresh)   # her list arrives a moment after the scan

	match _step():
		"bridge":
			_walk_in()
		"hall":
			_set_pose("hall_entry")
			_arrive_in_hall()
		_:   # "signs" (or a choice that wasn't finished)
			_set_pose("at_signs")
			_set_step("signs")
			phone.peek()
	_refresh()


func _exit_tree() -> void:
	Layover.running = false


# ---------------------------------------------------------------------------
# Camera poses
# ---------------------------------------------------------------------------

# "yaw" turns left (+) or right (-), "pitch" looks up (+) or down (-), in
# degrees. Positions in metres (see the map at the top of ist_hall_3d.gd).
func _pose(pose_name: String) -> Dictionary:
	match pose_name:
		"bridge_middle":  # halfway down the jet bridge (where Chapter 0 hands over)
			return { "at": Vector3(0, 1.6, Cabin3D.BRIDGE_LENGTH / 2.0), "yaw": 0.0, "pitch": 0.0 }
		"hall_door":      # stepping through the doorway into the hall
			return { "at": Vector3(0, 1.6, 0.5), "yaw": 0.0, "pitch": 0.0 }
		"hall_entry":     # just inside the hall, looking up a little: so big!
			return { "at": Vector3(0, 1.6, -1.5), "yaw": 0.0, "pitch": 6.0 }
		"at_signs":       # under the signs, looking up at them
			return { "at": Vector3(0, 1.6, -14.5), "yaw": 0.0, "pitch": 10.0 }
	push_error("Unknown pose: " + pose_name)
	return _pose("hall_entry")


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
	# The Arrivals sign locks itself as soon as there isn't time any more.
	hall.set_city_locked(_city_locked())


# ---------------------------------------------------------------------------
# Progress
# ---------------------------------------------------------------------------

func _step() -> String:
	return GameState.data["chapter_01_step"]


func _set_step(step: String) -> void:
	GameState.data["chapter_01_step"] = step
	GameState.save_game()
	_refresh()


# Is there NOT enough time to go into the city (or no boarding pass yet)?
func _city_locked() -> bool:
	return Layover.is_active() and not Layover.can_fit(Layover.CITY_TRIP_MINUTES)


# Update the goal text and the sign hotspots.
func _refresh() -> void:
	var at_signs := _step() == "signs"
	# The signs work once you're there and the tip is done (not while busy).
	var choosing := at_signs and not _busy
	transfer_spot.enabled = choosing
	city_spot.enabled = choosing
	transfer_spot.set_hinted(choosing and Layover.is_active())
	city_spot.set_hinted(choosing and Layover.is_active() and not _city_locked())

	var gate: String = Layover.trip().get("gate", "")
	if _reading_deniz:
		hud.set_goal("Deniz texted you! Swipe your phone in to read it" if Deniz.unread() > 0 else "")
	elif _busy and _step() == "bridge":
		hud.set_goal("")
	elif not Layover.is_active():
		hud.set_goal("Swipe your phone in and scan your boarding pass")
	elif Layover.is_time_short():
		hud.set_goal("Time to head to gate %s: follow International Transfer" % gate)
	elif at_signs and Deniz.has_list():
		hud.set_goal("Choose your way. Deniz's list is out in the city")
	elif at_signs:
		hud.set_goal("Choose your way")
	elif Deniz.has_list():
		hud.set_goal("Deniz sent you a list! Follow the yellow signs")
	else:
		hud.set_goal("Follow the yellow signs")


# ---------------------------------------------------------------------------
# The chapter's moments
# ---------------------------------------------------------------------------

# 1. Off the plane, over the jet bridge, into the hall. No stops.
# Coming straight from Chapter 0, we start exactly where its camera was
# (IstHall3D.handoff_eyes), so the walk carries on without a cut.
func _walk_in() -> void:
	_busy = true
	if IstHall3D.has_handoff:
		eyes.transform = IstHall3D.handoff_eyes
		_bob_time = IstHall3D.handoff_bob_time
		IstHall3D.has_handoff = false
	else:
		_set_pose("bridge_middle")   # e.g. the app was reopened mid-walk
	_refresh()
	_walking = true

	# Walk on at the same steady speed to the doorway...
	var door: Vector3 = _pose("hall_door")["at"]
	var seconds := eyes.position.distance_to(door) / IstHall3D.BRIDGE_SPEED
	var walk := create_tween()
	walk.tween_property(eyes, "position", door, seconds)
	await walk.finished
	# ...then slow down gently, just inside the hall. (An "ease out" over
	# 2 m that starts at walking speed takes about PI/2 * 2 / speed seconds.)
	await _move_eyes_out("hall_entry", PI / 2.0 * 2.0 / IstHall3D.BRIDGE_SPEED)
	_walking = false
	_set_step("hall")
	_arrive_in_hall()


# Like _move_eyes, but starting at full speed and slowing down at the end.
func _move_eyes_out(pose_name: String, seconds: float) -> void:
	var pose := _pose(pose_name)
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(eyes, "position", pose["at"], seconds)
	tween.tween_property(eyes, "rotation_degrees", Vector3(pose["pitch"], pose["yaw"], 0), seconds)
	await tween.finished


# The hall's daylight (the same values Chapter 0 blends into on the bridge).
func _use_hall_daylight() -> void:
	$Environment.environment = $Environment.environment.duplicate()   # our own copy
	var environment: Environment = $Environment.environment
	environment.background_color = IstHall3D.BACKGROUND
	environment.ambient_light_color = IstHall3D.AMBIENT_COLOR
	environment.ambient_light_energy = IstHall3D.AMBIENT_ENERGY
	$Sun.light_color = IstHall3D.SUN_COLOR
	$Sun.light_energy = IstHall3D.SUN_ENERGY
	$Sun.rotation = IstHall3D.SUN_ROTATION


# 2. In the hall: the phone peeks in.
func _arrive_in_hall() -> void:
	_busy = false
	hud.show_toast("Welcome to Istanbul Airport!")
	await get_tree().create_timer(0.6).timeout
	phone.peek()
	_refresh()


func _on_scanned() -> void:
	_refresh()
	hud.show_toast("Boarding pass scanned. Your layover clock is running.")
	await get_tree().create_timer(1.4).timeout
	phone.tuck()


# 3. Walk down the middle of the hall to the signs.
func _walk_to_signs() -> void:
	_busy = true
	hud.set_goal("")
	_walking = true
	await _move_eyes("at_signs", WALK_SECONDS)
	_walking = false
	_set_step("signs")

	# Deniz's text comes first. The Touristanbul tip waits until you've
	# read it and put the phone away (then you choose your way).
	await _wait_for_deniz()

	# A real tip, once: shown the first time you reach the signs.
	await TipCard.show_tip(_tip_layer, TIPS_FILE, "touristanbul")
	_busy = false
	_refresh()
	if not Layover.is_active():
		hud.show_toast("Scan your boarding pass first: it's on your phone.")
		phone.wiggle()


# Before the tip at the signs: wait for Deniz's list to arrive, for you to
# read it on the phone, and for the phone to be swiped away again.
func _wait_for_deniz() -> void:
	while Deniz.list_coming():
		await get_tree().process_frame
	if Deniz.unread() > 0:
		_reading_deniz = true
		_refresh()
		phone.wiggle()
		while Deniz.unread() > 0:
			await get_tree().process_frame
	_reading_deniz = true
	while phone.is_open() or Deniz.banner_showing():
		await get_tree().process_frame
	_reading_deniz = false
	await get_tree().create_timer(0.4).timeout


# 4. A sign was tapped.
func _on_sign(choice: String) -> void:
	if not Layover.is_active():
		hud.show_toast("Scan your boarding pass first: swipe your phone in from the right.")
		phone.wiggle()
		return
	if choice == "city" and _city_locked():
		hud.show_toast("There isn't time to leave the airport safely today. Your gate is through Transfer.", 4.0)
		return
	AudioManager.play_sfx("ui_tap")
	_set_step(choice)
	_pull_back_to_iso(STAY_SCENE if choice == "transfer" else CITY_SCENE)


# The camera rises and pulls back until we look down at the hall from the
# isometric angle, then the next (isometric) scene takes over.
#
# How it looks isometric: the camera moves far away while its view angle
# (fov) narrows, so things keep their size but the perspective flattens.
# The ceiling and the near walls lift away, like opening a dollhouse.
func _pull_back_to_iso(next_scene: String) -> void:
	_busy = true
	phone.slide_out()
	hotspots.visible = false
	hud.set_goal("")

	# Where to end up: looking down at the middle of the hall (focus) from
	# 30 degrees above, turned 45 degrees, from `distance` metres away.
	var focus := Vector3(-3, 0, -18)
	var yaw := 45.0
	var pitch := -30.0
	var distance := 72.0
	var look := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0)) * Vector3.FORWARD
	var end_at := focus - look * distance

	var lift := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	for node in hall.cutaway:
		var away := 30.0 if node.position.y > IstHall3D.CEILING - 1.0 else -IstHall3D.CEILING - 1.0
		lift.tween_property(node, "position:y", node.position.y + away, 1.2)
	lift.chain().tween_callback(func():
		for node in hall.cutaway:
			node.visible = false)   # gone completely once lifted away

	var rise := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	rise.tween_property(eyes, "position", end_at, PULL_BACK_SECONDS)
	rise.tween_property(eyes, "rotation_degrees", Vector3(pitch, yaw, 0), PULL_BACK_SECONDS)
	rise.tween_property(eyes, "fov", 32.0, PULL_BACK_SECONDS)
	await rise.finished
	SceneRouter.change_scene(next_scene)


func _on_time_short() -> void:
	hud.show_toast("Time to head to your gate. Plenty of time if you go now!", 4.0)
	_refresh()


# ---------------------------------------------------------------------------
# Taps
# ---------------------------------------------------------------------------

# A 2D tappable ring that follows a 3D point on screen.
func _spot(anchor: Node3D, hint: String, on_tap: Callable) -> Interactable:
	var spot := Interactable.new()
	spot.hint_text = hint
	spot.tap_radius = 120.0   # the signs are big: so is the tap area
	spot.anchor_3d = anchor
	hotspots.add_child(spot)
	spot.tapped.connect(on_tap)
	return spot


# Taps that no button or menu used end up here (mouse clicks on the Mac
# arrive as touches too, thanks to "emulate touch from mouse").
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


func _on_tap(point: Vector2) -> void:
	if _busy or phone.covers(point) or _tip_layer.get_child_count() > 0 or Deniz.banner_covers(point):
		return
	var spot := Interactable.find_at(get_tree(), point)
	if spot:
		spot.tapped.emit()
		return
	match _step():
		"hall":
			_walk_to_signs()   # tap anywhere: off you go, following the signs
		"signs":
			if not Layover.is_active():
				hud.show_toast("Scan your boarding pass first: it's on your phone.")
				phone.wiggle()
			else:
				hud.show_toast("Tap a yellow sign to choose your way.")
