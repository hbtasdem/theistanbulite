# main.gd
# ---------------------------------------------------------------------------
# The Galata Tower square at golden hour (the Godot version of Game.js).
#
# Scene tree (see scenes/main.tscn); most children are filled in by code:
#   Main
#   ├── SkyLayer (CanvasLayer, behind everything) → Sky: the gradient, always fills the screen
#   ├── Background  sun, sea, sun glints, skyline   ┐
#   ├── Ground      tiles, quay edges, long shadows │ drawn in this order,
#   ├── Shimmer     moving glints on the water      │ back to front
#   ├── Highlight   the tile under the pointer      │
#   ├── Objects     buildings, props, cats, avatar  │ ← Y-sorted
#   ├── Gulls       seagulls, above everything      ┘
#   ├── Camera      camera_rig.gd
#   └── UI          ui.gd (CanvasLayer, pinned to the screen)
#
# Depth sorting: "Objects" has Y-sort turned on, so its children are drawn
# in order of their y position: whoever touches the ground lower on screen
# is nearer to us and drawn on top. Each object's position is the point where
# it touches the ground (the centre of the footprint for buildings).
# ---------------------------------------------------------------------------
extends Node2D

const HORIZON_Y := 120.0        # world y where the sea meets the sky
const AVATAR_SPEED := 115.0     # pixels per second
const CAT_STARTS: Array[Vector2i] = [Vector2i(3, 5), Vector2i(10, 6), Vector2i(5, 12)]

const TAP_MAX_MOVE := 12.0      # a finger that moves further than this is not a tap
const WHEEL_ZOOM_STEP := 0.15   # one mouse wheel notch zooms about 14%

const TOWER_CARD := {
	"title": "Galata Tower",
	"fact": "Built by the Genoese in 1348, the tower once guarded the walls of their trading colony here in Galata.",
	"tip": "Come about an hour before sunset for golden views over the Golden Horn, and expect a queue at the door.",
}
const SIMIT_TOAST := "+1 Simit stamp collected"

const NO_TILE := Vector2i(-1, -1)

@onready var background: Node2D = $Background
@onready var ground: Node2D = $Ground
@onready var shimmer: Node2D = $Shimmer
@onready var highlight_layer: Node2D = $Highlight
@onready var objects: Node2D = $Objects
@onready var gull_layer: Node2D = $Gulls
@onready var camera: CameraRig = $Camera
@onready var ui = $UI

var map := MapData.new()

var avatar: Walker
var avatar_body: Drawing
var near_tower := false         # is the avatar next to the tower right now?
var tower_card_shown := false   # shown once per visit to the tower
var simit_collected := false

var occluders := []             # buildings that fade when the avatar is behind them
var cats := []
var gulls := []
var shimmer_dashes := []
var shimmer_drawing: Drawing
var highlight: Drawing

# Touch input
var touches := {}               # finger index -> screen position, while pressed
var tap = null                  # { index, position } of a possible tap, or null
var pinch = null                # { start_distance, start_zoom } while pinching, or null


func _enter_tree() -> void:
	ScreenHelper.scale_desktop_window(get_window())

	# Make 1 unit = 1 CSS pixel before anything is laid out (see screen_helper.gd),
	# and again whenever the window changes size or the phone rotates.
	ScreenHelper.fit_to_css_pixels(get_window())
	get_window().size_changed.connect(func(): ScreenHelper.fit_to_css_pixels(get_window()))


func _ready() -> void:
	$SkyLayer/Sky.texture = Art.gradient_texture(Art.SKY_STOPS)

	_create_background()
	_create_ground()
	_create_props()
	_create_avatar()
	_create_cats()
	_create_seagulls()
	_create_highlight()

	camera.follow(avatar)

	# Debug overlay: wait until the first frame has been drawn, then record
	# the time since the page started loading (web) or the game started.
	await RenderingServer.frame_post_draw
	ui.set_first_frame_ms(ScreenHelper.startup_ms())


# ---- Background: sun, sea and the old city skyline --------------------------------
# The sky gradient itself is on SkyLayer, behind this, so it always fills the
# screen. Everything here lives in the world and moves with the camera.

func _create_background() -> void:
	var sun := Drawing.new(Art.draw_sun)
	sun.position = Vector2(-380, 60)
	background.add_child(sun)

	# The sea: a small gradient texture stretched very wide...
	var sea := Sprite2D.new()
	sea.texture = Art.gradient_texture(Art.SEA_STOPS)
	sea.centered = false
	sea.position = Vector2(-3000, HORIZON_Y)
	sea.scale = Vector2(6000 / 4.0, 700 / 256.0)
	background.add_child(sea)

	# ...and plain deep blue below it.
	var deep_sea := Drawing.new(func(pen: Pen): pen.rect(Art.rgb(0x3d6f95), -3000, HORIZON_Y + 699, 6000, 3000))
	background.add_child(deep_sea)

	# Golden glints on the water under the sun, gently pulsing.
	var sun_path := Drawing.new(Art.draw_sun_path)
	sun_path.position = Vector2(-380, HORIZON_Y)
	background.add_child(sun_path)
	var pulse := create_tween().set_loops()
	pulse.tween_property(sun_path, "modulate:a", 0.55, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(sun_path, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# The skyline is 1800 px wide. The main copy puts the big mosque at about
	# x = -340, just beyond the water and in front of the sun, where the
	# portrait view sees it. A mirrored copy on each side makes it cover
	# x -2480..2920, wider than the widest view the zoom limits allow.
	#
	# A CanvasGroup draws its children as ONE picture, so making it 70%
	# see-through doesn't show darker patches where shapes overlap.
	var skyline := CanvasGroup.new()
	skyline.self_modulate.a = 0.7
	background.add_child(skyline)
	for copy in [[220.0, false], [-1580.0, true], [2020.0, true]]:
		var part := Drawing.new(Art.draw_skyline)
		part.position = Vector2(copy[0], HORIZON_Y + 4)
		if copy[1]:
			part.scale.x = -1   # mirrored
		skyline.add_child(part)


# ---- Ground and water shimmer ----------------------------------------------------

func _create_ground() -> void:
	# The whole square (tiles, quay edges, long shadows) is one drawing.
	var tiles := Drawing.new(Art.draw_ground.bind(map))
	ground.add_child(tiles)

	# The shimmer is redrawn every frame (see _process), but it is only a few
	# short lines, so this is cheap.
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for gy in MapData.SIZE:
		for gx in MapData.SIZE:
			if map.type_at(Vector2i(gx, gy)) != MapData.Tile.WATER:
				continue
			var c := Iso.tile_center(Vector2i(gx, gy))
			for i in 2:
				shimmer_dashes.append({
					"x": c.x + (rng.randf() - 0.5) * 26,
					"y": c.y + (rng.randf() - 0.5) * 12,
					"length": 8 + rng.randf() * 8,
					"phase": rng.randf() * TAU,
					"gold": rng.randf() < 0.5,
				})

	shimmer_drawing = Drawing.new(_draw_shimmer)
	shimmer.add_child(shimmer_drawing)


func _draw_shimmer(pen: Pen) -> void:
	var time := Time.get_ticks_msec()
	for d in shimmer_dashes:
		# Each dash fades in and out on its own rhythm and drifts a little.
		var strength := sin(time * 0.0018 + d.phase)
		if strength < 0.15:
			continue
		var drift := sin(time * 0.0007 + d.phase * 2) * 4
		var colour := Art.rgb(0xffd98c if d.gold else 0xeaf6ff, strength * 0.6)
		pen.line(colour, Vector2(d.x + drift - d.length / 2, d.y), Vector2(d.x + drift + d.length / 2, d.y), 1.6)


# ---- Buildings and props --------------------------------------------------------

func _create_props() -> void:
	# Galata Tower, anchored at the centre of its 2 x 2 footprint.
	# Buildings sit in a CanvasGroup so they fade as one picture (see _update_occluders).
	var t := map.tower
	var tower := _add_building(Art.draw_tower, Iso.grid_to_world(t.position.x + t.size.x / 2.0, t.position.y + t.size.y / 2.0))
	occluders.append({ "node": tower, "is_tower": true })

	for i in map.houses.size():
		var house: Dictionary = map.houses[i]
		var r: Rect2i = house.rect
		var node := _add_building(Art.draw_house.bind(house, 100 + i), Iso.grid_to_world(r.position.x + r.size.x / 2.0, r.position.y + r.size.y / 2.0))
		occluders.append({ "node": node, "is_tower": false })

	var cart := Drawing.new(Art.draw_simit_cart)
	cart.position = Iso.tile_center(map.simit_cart)
	objects.add_child(cart)

	for table in map.tea_tables:
		var node := Drawing.new(Art.draw_tea_table)
		node.position = Iso.tile_center(table)
		objects.add_child(node)


func _add_building(art: Callable, anchor: Vector2) -> CanvasGroup:
	var group := CanvasGroup.new()
	group.position = anchor
	group.add_child(Drawing.new(art))
	objects.add_child(group)
	return group


# When the avatar walks behind the tower or a house, fade that building
# so the player can still see where they are.
func _update_occluders(delta: float) -> void:
	var a := avatar.lifted_position()
	var ease_amount := 1.0 - pow(0.85, delta * 60.0)   # 0.15 per frame at 60 fps

	for o in occluders:
		var node: CanvasGroup = o.node
		var dx := a.x - node.position.x
		var in_front := node.position.y > avatar.position.y
		# Test two points on the avatar: chest and head.
		var hidden := in_front and (_covers(o.is_tower, dx, a.y - 20 - node.position.y) or _covers(o.is_tower, dx, a.y - 42 - node.position.y))
		var target := 0.55 if hidden else 1.0
		# Ease towards the target so it fades rather than pops.
		node.self_modulate.a = lerpf(node.self_modulate.a, target, ease_amount)


# A rough outline of each building (dx, dy measured from its anchor).
func _covers(is_tower: bool, dx: float, dy: float) -> bool:
	if is_tower:
		return absf(dx) <= 50 and dy >= -280 and dy <= 20
	# A house: inside the walls' outline, above the bottom edges, below the roof.
	return absf(dx) <= 70 and dy <= 32 - absf(dx) / 2 and dy >= -100


# ---- The player's avatar ---------------------------------------------------------

func _create_avatar() -> void:
	avatar = Walker.new(map, map.avatar_start, AVATAR_SPEED)
	avatar.lift.add_child(Drawing.new(Art.draw_shadow))
	avatar_body = Drawing.new(Art.draw_avatar)
	avatar.lift.add_child(avatar_body)
	objects.add_child(avatar)   # added last, so it is drawn in front on a tie

	avatar.stepped.connect(_on_avatar_step)
	avatar.arrived.connect(_on_avatar_arrive)


# Called every time the avatar steps onto a new tile.
func _on_avatar_step(cell: Vector2i) -> void:
	_update_near_tower(cell)

	if not simit_collected and map.is_next_to(cell, Rect2i(map.simit_cart, Vector2i.ONE)):
		simit_collected = true
		ui.show_toast(SIMIT_TOAST)


# Called when the avatar stops at the end of a walk.
func _on_avatar_arrive(cell: Vector2i) -> void:
	_update_near_tower(cell)

	if near_tower and not tower_card_shown:
		tower_card_shown = true
		ui.show_fact_card(TOWER_CARD)


func _update_near_tower(cell: Vector2i) -> void:
	near_tower = map.is_next_to(cell, map.tower)

	# Walking away from the tower closes the card and lets it show again next visit.
	if not near_tower and tower_card_shown:
		tower_card_shown = false
		ui.hide_fact_card()


# ---- Cats --------------------------------------------------------------------------

func _create_cats() -> void:
	for index in CAT_STARTS.size():
		var colours: Dictionary = Art.CAT_COLOURS[index]
		# Cats are slow: 26 to 34 px per second.
		var walker := Walker.new(map, CAT_STARTS[index], 26 + index * 4)
		var shadow := Drawing.new(Art.draw_shadow)
		shadow.scale = Vector2(0.65, 0.65)
		var body := Drawing.new(Art.draw_cat_sitting.bind(colours))
		walker.lift.add_child(shadow)
		walker.lift.add_child(body)
		objects.add_child(walker)

		var cat := { "index": index, "walker": walker, "body": body, "colours": colours }
		cats.append(cat)
		walker.arrived.connect(func(_cell): _cat_rest(cat))

		# Each cat waits a moment before its first stroll.
		_after(1.2 + index * 1.7, func(): _cat_wander(cat))


# Pick a random free tile near the cat and stroll there.
func _cat_wander(cat: Dictionary) -> void:
	var w: Walker = cat.walker
	for tries in 10:
		var target := w.cell + Vector2i(randi_range(-4, 4), randi_range(-4, 4))
		if target != w.cell and map.is_walkable(target) and w.walk_to(target):
			cat.body.set_art(Art.draw_cat_standing.bind(cat.colours))
			return

	# Nowhere to go right now: try again soon.
	_after(1.5, func(): _cat_wander(cat))


# After a stroll the cat sits for a while (or just stands), then wanders again.
func _cat_rest(cat: Dictionary) -> void:
	var sits := randf() < 0.6
	if sits:
		cat.body.set_art(Art.draw_cat_sitting.bind(cat.colours))
	var pause := randf_range(3.0, 7.0) if sits else randf_range(1.2, 3.0)
	_after(pause, func(): _cat_wander(cat))


# Run `callback` after `seconds`.
func _after(seconds: float, callback: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(callback)


# ---- Seagulls --------------------------------------------------------------------

func _create_seagulls() -> void:
	_after(0.8, _spawn_gull)

	var timer := Timer.new()
	timer.wait_time = 2.5
	timer.autostart = true
	timer.timeout.connect(_maybe_spawn_gull)
	add_child(timer)


func _maybe_spawn_gull() -> void:
	if gulls.size() < 3 and randf() < 0.5:
		_spawn_gull()


# A gull enters at one side of the current view, high up, and glides across.
func _spawn_gull() -> void:
	var view := camera.view_rect()
	var from_left := randf() < 0.5
	var y := view.position.y + view.size.y * randf_range(0.06, 0.3)
	var node := Drawing.new(Art.draw_gull.bind(false))
	node.position = Vector2(view.position.x - 30 if from_left else view.end.x + 30, y)
	var s := randf_range(0.8, 1.2)
	node.scale = Vector2(s, s)
	gull_layer.add_child(node)

	gulls.append({
		"node": node,
		"speed": (1 if from_left else -1) * randf_range(45, 75),
		"base_y": y,
		"phase": randf() * 10,
		"end_x": view.end.x + 60 if from_left else view.position.x - 60,
		"next_flap": 0.0,
		"flap_until": 0.0,
		"wings_down": false,
	})


func _update_gulls(time: float, delta: float) -> void:
	for gull in gulls.duplicate():
		var node: Drawing = gull.node
		node.position.x += gull.speed * delta
		node.position.y = gull.base_y + sin(time * 0.0012 + gull.phase) * 8

		# Mostly gliding, with a few wing beats now and then.
		if time > gull.next_flap:
			gull.flap_until = time + 900
			gull.next_flap = time + randf_range(2500, 5000)

		var wings_down: bool = time < gull.flap_until and int(time / 120) % 2 == 1
		if wings_down != gull.wings_down:
			gull.wings_down = wings_down
			node.set_art(Art.draw_gull.bind(wings_down))

		var done: bool = node.position.x > gull.end_x if gull.speed > 0 else node.position.x < gull.end_x
		if done:
			node.queue_free()
			gulls.erase(gull)


# ---- Pointer: highlight, tap-to-walk, pinch and wheel zoom ------------------------

func _create_highlight() -> void:
	highlight = Drawing.new(Art.draw_highlight)
	highlight.visible = false
	highlight_layer.add_child(highlight)

	# A gentle pulse.
	var pulse := create_tween().set_loops()
	pulse.tween_property(highlight, "modulate:a", 0.55, 0.6)
	pulse.tween_property(highlight, "modulate:a", 1.0, 0.6)


# Input that the UI didn't use (a tap on the card's close button never gets here).
#
# "Emulate touch from mouse" is on in project.godot, so a mouse click also
# arrives as a touch (finger 0). That way one piece of code handles taps on
# phones and clicks on desktop. Mouse events are only used for hovering and
# the wheel.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			touches[touch.index] = touch.position
			_on_finger_down(touch)
		else:
			touches.erase(touch.index)
			_on_finger_up(touch)

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if touches.has(drag.index):
			touches[drag.index] = drag.position
			_on_finger_drag(drag)

	elif event is InputEventMouseMotion:
		_show_highlight(_pick_tile(event.position))

	elif event is InputEventMouseButton and event.pressed:
		# Mouse wheel zooms. (factor = how far the wheel turned; 0 if unknown.)
		var notches: float = event.factor if event.factor > 0 else 1.0
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.zoom_by(exp(WHEEL_ZOOM_STEP * notches))
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.zoom_by(exp(-WHEEL_ZOOM_STEP * notches))

	elif event is InputEventMagnifyGesture:
		# Trackpad pinch on a Mac.
		camera.zoom_by(event.factor)


func _on_finger_down(event: InputEventScreenTouch) -> void:
	if touches.size() >= 2:
		# A second finger: start pinching, and cancel the tap.
		tap = null
		var fingers := touches.values()
		pinch = {
			"start_distance": maxf(1.0, fingers[0].distance_to(fingers[1])),
			"start_zoom": camera.zoom_target,
		}
		return

	# A tap is only a tap if it was one finger that barely moved.
	# We remember it here and act when the finger lifts, so a pinch never walks.
	if ui.is_point_on_ui(event.position):
		return
	tap = { "index": event.index, "position": event.position }


func _on_finger_drag(event: InputEventScreenDrag) -> void:
	if pinch != null:
		if touches.size() >= 2:
			var fingers := touches.values()
			var distance: float = fingers[0].distance_to(fingers[1])
			# Fingers apart = zoom in, together = zoom out. Applied straight
			# away (not eased) so the map tracks the fingers.
			camera.set_zoom_target(pinch.start_zoom * distance / pinch.start_distance, true)
		return

	# A finger (or mouse) that moves too far is no longer a tap.
	if tap != null and event.index == tap.index and event.position.distance_to(tap.position) > TAP_MAX_MOVE:
		tap = null

	_show_highlight(_pick_tile(event.position))


func _on_finger_up(event: InputEventScreenTouch) -> void:
	if pinch != null:
		# The pinch ends when fewer than two fingers are left.
		if touches.size() < 2:
			pinch = null
		return

	if tap != null and event.index == tap.index:
		tap = null
		_walk_to_screen_point(event.position)


func _walk_to_screen_point(screen_point: Vector2) -> void:
	var tile := _pick_tile(screen_point)
	if tile == NO_TILE:
		return
	_show_highlight(tile)

	# Tapped a building, prop or water? Walk to the closest free tile instead.
	var target := tile if map.is_walkable(tile) else _nearest_walkable(tile)
	if target != NO_TILE:
		avatar.walk_to(target)


# Which tile is under this point on the screen? Returns NO_TILE if none.
func _pick_tile(screen_point: Vector2) -> Vector2i:
	# Screen -> world: undo the camera's position and zoom.
	var p := get_viewport().get_canvas_transform().affine_inverse() * screen_point
	var n := MapData.SIZE

	# Check the front tiles first: on the raised street, a nearer tile can
	# overlap the one behind it.
	for sum in range((n - 1) * 2, -1, -1):
		for gx in n:
			var gy := sum - gx
			if gy < 0 or gy >= n:
				continue
			var cell := Vector2i(gx, gy)
			var c := Iso.tile_center(cell) - Vector2(0, map.height_at(cell))
			if Iso.point_in_diamond(p, c):
				return cell
	return NO_TILE


func _show_highlight(tile: Vector2i) -> void:
	if tile == NO_TILE:
		highlight.visible = false
		return
	highlight.visible = true
	highlight.position = Iso.tile_center(tile) - Vector2(0, map.height_at(tile))
	# Green on free tiles, red on blocked ones.
	highlight.self_modulate = Art.rgb(0xc8ffb8) if map.is_walkable(tile) else Art.rgb(0xffa898)


# The free tile closest to `tile` (ties: the one closest to the avatar).
func _nearest_walkable(tile: Vector2i) -> Vector2i:
	var best := NO_TILE
	var best_score := INF
	for gy in MapData.SIZE:
		for gx in MapData.SIZE:
			var cell := Vector2i(gx, gy)
			if not map.is_walkable(cell):
				continue
			var score := (cell - tile).length_squared() * 1000 + (cell - avatar.cell).length_squared()
			if score < best_score:
				best_score = score
				best = cell
	return best


# ---- Every frame -----------------------------------------------------------------

func _process(delta: float) -> void:
	var time := float(Time.get_ticks_msec())

	# Avatar: bob up and down while moving, face the walking direction.
	avatar_body.position.y = -absf(sin(time * 0.018)) * 2.5 if avatar.is_moving else 0.0
	avatar_body.scale.x = -1.0 if avatar.facing_left else 1.0

	for cat in cats:
		var w: Walker = cat.walker
		cat.body.position.y = -absf(sin(time * 0.014 + cat.index)) * 1.2 if w.is_moving else 0.0
		cat.body.scale.x = -1.0 if w.facing_left else 1.0

	_update_occluders(delta)
	_update_gulls(time, delta)
	shimmer_drawing.queue_redraw()   # the water glints move every frame
