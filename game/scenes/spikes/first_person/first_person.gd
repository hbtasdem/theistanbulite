# first_person.gd
# ---------------------------------------------------------------------------
# SPIKE, style 3: "first person" (see scenes/spikes/README.md).
#
# You stand IN Eminönü and look around, like the tower top. Two viewpoints:
#   square     facing Yeni Mosque. Turn left: the quay and the Galata
#              Bridge. Turn right: the Spice Bazaar's gate. Close by:
#              Hasan amca and his cart, the pigeons.
#   courtyard  inside the mosque's courtyard: arcades all round, the
#              şadırvan in front of you (Susam hides here once she's run off)
#
# Drag left and right to look around. Tap things to use them. Tap the
# white arrows on the ground to step to the other viewpoint.
# Near things are drawn big, far things small and pale: that's what makes
# it feel like you're standing there.
# ---------------------------------------------------------------------------
extends Node2D

const TAP_MAX_MOVE := 24.0
const SUSAM_FUR := Color("e39a4c")
const HASAN_LOOK := {"hair": Color(0.85, 0.85, 0.83), "skin": Color(0.82, 0.62, 0.48),
	"top": Color(0.95, 0.94, 0.9)}

var view := "square"
var hud: ChapterHud
var ui: CanvasLayer
var _pan := 0.0                # how far we've turned: the left edge of the screen, in panorama pixels
var _time := 0.0
var _busy := false
var _pressed := false
var _press_at := Vector2.ZERO
var _dragged := 0.0


func _ready() -> void:
	hud = ChapterHud.new()
	add_child(hud)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	hud.set_goal(Susam.GOAL if Susam.is_missing() else
		("Say hi to Hasan amca" if not SpikeStory.made_simit() else "Explore Eminönü"))
	hud.show_toast("Spike: first person. Drag to look around, tap things to use them.", 4.0)
	_look_at(view, 1.5)   # facing the mosque


func _screen() -> Vector2:
	return get_viewport_rect().size


# How wide this viewpoint's panorama is, in screens.
func _width() -> float:
	return _screen().x * (3.0 if view == "square" else 2.2)


# Turn to face a point (in screens from the panorama's left edge).
func _look_at(id: String, centre_in_screens: float) -> void:
	view = id
	_pan = clampf(centre_in_screens * _screen().x - _screen().x / 2.0, 0.0, _width() - _screen().x)
	queue_redraw()


# The things you can tap: id, centre (in panorama pixels), and tap radius.
func _things() -> Array:
	var w := _screen().x
	var h := _screen().y
	match view:
		"square":
			var list := [["hasan", Vector2(w * 0.86, h * 0.7), 160.0], ["pigeons", Vector2(w * 1.55, h * 0.83), 110.0],
				["to_courtyard", Vector2(w * 1.85, h * 0.9), 90.0], ["bridge", Vector2(w * 0.35, h * 0.52), 120.0],
				["bazaar", Vector2(w * 2.5, h * 0.6), 140.0]]
			if not SpikeStory.susam_in_courtyard():
				list.append(["susam", Vector2(w * 0.62, h * 0.9), 80.0])
			return list
		"courtyard":
			var list := [["fountain", Vector2(w * 1.1, h * 0.66), 150.0], ["to_square", Vector2(w * 0.3, h * 0.92), 90.0]]
			if SpikeStory.susam_in_courtyard():
				list.append(["susam", Vector2(w * 1.45, h * 0.86), 100.0])
			return list
	return []


# --- Looking around and tapping -------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			_pressed = true
			_press_at = button.position
			_dragged = 0.0
		else:
			_pressed = false
			if _dragged < TAP_MAX_MOVE:
				_tap(button.position + Vector2(_pan, 0))
		return
	var motion := event as InputEventMouseMotion
	if motion and _pressed:
		_dragged += motion.relative.length()
		_pan = clampf(_pan - motion.relative.x, 0.0, _width() - _screen().x)


func _tap(point: Vector2) -> void:
	for thing in _things():
		if point.distance_to(thing[1]) < thing[2]:
			_use(thing[0])
			return


func _use(id: String) -> void:
	_busy = true
	match id:
		"hasan":
			var ran_off: bool = await SpikeStory.talk_to_hasan(ui, hud)
			if ran_off:
				hud.show_toast("Susam's gone! The courtyard is to the right of the mosque.", 4.0)
		"susam":
			await SpikeStory.tap_susam(ui, hud)
		"pigeons":
			hud.show_toast("The pigeons scatter... and land right back where they were.", 3.0)
		"bridge":
			hud.show_toast("The Galata Bridge, with fishermen all along it. (The bridge walk is coming soon!)", 3.5)
		"bazaar":
			hud.show_toast("The Spice Bazaar: spices, Turkish delight and dried fruit since the 1660s.", 3.5)
		"fountain":
			hud.show_toast("The şadırvan: people wash here before prayer. Please don't splash!", 3.5)
		"to_courtyard":
			await _step(func(): _look_at("courtyard", 1.1))
		"to_square":
			await _step(func(): _look_at("square", 1.6))
	_busy = false


# Step to another viewpoint: a quick fade to white and back.
func _step(change: Callable) -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate", Color(1.4, 1.4, 1.4, 0.0), 0.25)
	await tween.finished
	change.call()
	tween = create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.3)
	await tween.finished


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


# --- Drawing (placeholder art) ------------------------------------------------

func _draw() -> void:
	var size := _screen()
	draw_set_transform(Vector2(-_pan, 0))
	var width := _width()
	var horizon := size.y * 0.5
	SpikeDraw.sky(self, Rect2(0, 0, width, horizon + 60))
	if view == "square":
		_draw_square(size, width, horizon)
	else:
		_draw_courtyard(size, width, horizon)
	for i in _things().size():
		var thing: Array = _things()[i]
		if not str(thing[0]).begins_with("to_"):
			SpikeDraw.sparkle(self, thing[1] + Vector2(thing[2] * 0.5, -thing[2] * 0.6), _time, i * 1.7)
	draw_set_transform(Vector2.ZERO)


# The ground, with paving lines running towards the horizon.
func _ground(width: float, from_y: float, color: Color) -> void:
	var size := _screen()
	draw_rect(Rect2(0, from_y, width, size.y - from_y), color)
	for i in 7:
		var y := from_y + (size.y - from_y) * pow(i / 7.0, 1.8)
		draw_line(Vector2(0, y), Vector2(width, y), color.darkened(0.05), 2.0)


# A white arrow on the ground: step this way.
func _floor_arrow(at: Vector2, label: String) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(-40, 20), at + Vector2(0, -30), at + Vector2(40, 20),
		at + Vector2(16, 20), at + Vector2(16, 50), at + Vector2(-16, 50), at + Vector2(-16, 20)]),
		Color(1, 1, 1, 0.75 + 0.2 * sin(_time * 3.0)))
	draw_string(ThemeDB.fallback_font, at + Vector2(-120, 90), label, HORIZONTAL_ALIGNMENT_CENTER, 240, 28,
		Color(0.17, 0.13, 0.22))


func _draw_square(size: Vector2, width: float, horizon: float) -> void:
	var w := size.x
	# Far away (small, pale): the city all round.
	SpikeDraw.city(self, 0, width, horizon - 40, SpikeDraw.HAZE, 5)
	# Turn left: the Golden Horn, the bridge, Galata Tower across the water.
	draw_rect(Rect2(0, horizon - 40, w * 1.0, 100), SpikeDraw.WATER)
	SpikeDraw.city(self, 0, w * 0.9, horizon - 40, Color("e2cfc6"), 17)
	SpikeDraw.galata_tower(self, Vector2(w * 0.5, horizon - 60), 0.8, Color("cbb8ae"))
	draw_rect(Rect2(0, horizon + 16, w * 0.75, 10), Color("8a8f99"))   # the bridge
	SpikeDraw.ferry(self, Vector2(w * 0.2, horizon + 54), 0.6)
	# Straight ahead: Yeni Mosque, big.
	_ground(width, horizon + 60, Color("efe4cf"))
	SpikeDraw.mosque(self, Vector2(w * 1.5, horizon + 110), 0.95)
	# Turn right: the Spice Bazaar's gate.
	SpikeDraw.bazaar(self, w * 2.1, w * 2.95, horizon + 130, 200)
	# Close by (big): the pigeons, Hasan amca and his cart, Susam.
	SpikeDraw.pigeons(self, Vector2(w * 1.55, size.y * 0.85), 2.2, _time)
	SpikeDraw.cart(self, Vector2(w * 0.7, size.y * 0.97), 2.1)
	draw_set_transform(Vector2(w * 0.92 - _pan, size.y * 0.98), 0.0, Vector2.ONE * 3.2)
	Person.draw_figure(self, HASAN_LOOK, false, Vector2.ZERO)
	draw_set_transform(Vector2(-_pan, 0))
	if not SpikeStory.susam_in_courtyard():
		SpikeDraw.cat(self, Vector2(w * 0.6, size.y * 0.95), 2.0, SUSAM_FUR, _time)
	_floor_arrow(Vector2(w * 1.85, size.y * 0.86), "Courtyard")


func _draw_courtyard(size: Vector2, width: float, horizon: float) -> void:
	var w := size.x
	SpikeDraw.city(self, 0, width, horizon - 120, SpikeDraw.HAZE, 13)
	# The mosque rises over the arcade straight ahead.
	SpikeDraw.mosque(self, Vector2(w * 1.1, horizon - 10), 1.2)
	SpikeDraw.arcade(self, -20, width + 20, horizon + 120, 230, 9)
	_ground(width, horizon + 120, Color("f2ead9"))
	SpikeDraw.fountain(self, Vector2(w * 1.1, size.y * 0.8), 1.8)
	SpikeDraw.pigeons(self, Vector2(w * 0.7, size.y * 0.88), 2.0, _time)
	if SpikeStory.susam_in_courtyard():
		SpikeDraw.cat(self, Vector2(w * 1.45, size.y * 0.92), 2.2, SUSAM_FUR, _time)
	_floor_arrow(Vector2(w * 0.3, size.y * 0.86), "Back to the square")
