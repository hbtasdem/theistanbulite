# postcard_scenes.gd
# ---------------------------------------------------------------------------
# SPIKE, style 2: "postcard scenes" (see scenes/spikes/README.md).
#
# Eminönü as three hand-framed portrait scenes instead of a map:
#   square     Yeni Mosque big in the back; Hasan amca's cart and the
#              pigeons in front
#   courtyard  the mosque's arcades all round, the şadırvan in the middle
#              (Susam hides here once she's run off)
#   quay       the Golden Horn, the Galata Bridge, Galata Tower across the
#              water, a ferry and a seagull
#
# Each scene has three layers: the big landmark in the BACK (true to size,
# it never gets in your way), a clear strip in the MIDDLE where you and the
# things you can tap stand, and the far city as soft, pale shapes.
# Tap a spot on the strip to walk there; tap something to use it. The
# arrows at the bottom corners take you to the next scene.
# ---------------------------------------------------------------------------
extends Node2D

const WALK_SPEED := 320.0             # pixels per second
const PERSON_SCALE := 1.15
const TAP_MAX_MOVE := 24.0
const SUSAM_FUR := Color("e39a4c")

# The scenes, and which scene each corner arrow leads to.
const LINKS := {
	"square": {"left": ["quay", "‹  Quay"], "right": ["courtyard", "Courtyard  ›"]},
	"courtyard": {"left": ["square", "‹  Square"]},
	"quay": {"right": ["square", "Square  ›"]},
}

var scene_id := "square"
var hud: ChapterHud
var ui: CanvasLayer
var _player: Person
var _time := 0.0
var _busy := false
var _press_at := Vector2.ZERO
var _arrows: Array[Button] = []


func _ready() -> void:
	_player = Person.new()
	_player.look = Person.look_from_avatar(GameState.data["avatar"])
	_player.scale = Vector2.ONE * PERSON_SCALE
	add_child(_player)
	hud = ChapterHud.new()
	add_child(hud)
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	hud.set_goal("Say hi to Hasan amca" if not SpikeStory.made_simit() else "Explore Eminönü")
	if Susam.is_missing():
		hud.set_goal(Susam.GOAL)
	hud.show_toast("Spike: postcard scenes. Tap the strip to walk, tap things to use them.", 4.0)
	_go_to("square", 0.3)


# --- Layout ---------------------------------------------------------------------

func _screen() -> Vector2:
	return get_viewport_rect().size


# Where feet stand on the walking strip.
func _feet_y() -> float:
	return _screen().y * 0.8


# The things you can tap in the current scene: id, x (as a share of the
# screen width), and how wide the tap area is.
func _things() -> Array:
	match scene_id:
		"square":
			var list := [["hasan", 0.3, 220.0], ["pigeons", 0.68, 160.0]]
			if not SpikeStory.susam_in_courtyard():
				list.append(["susam", 0.13, 90.0])
			return list
		"courtyard":
			var list := [["fountain", 0.5, 200.0]]
			if SpikeStory.susam_in_courtyard():
				list.append(["susam", 0.74, 110.0])
			return list
		"quay":
			return [["ferry", 0.75, 220.0], ["gull", 0.2, 90.0]]
	return []


func _go_to(id: String, player_x := 0.5) -> void:
	scene_id = id
	_player.position = Vector2(_screen().x * player_x, _feet_y())
	for arrow in _arrows:
		arrow.queue_free()
	_arrows.clear()
	var links: Dictionary = LINKS[id]
	for side in links:
		var arrow := Button.new()
		arrow.text = links[side][1]
		arrow.custom_minimum_size = Vector2(220, 84)
		arrow.add_theme_font_size_override("font_size", 28)
		var target: String = links[side][0]
		var arrive_x := 0.85 if side == "left" else 0.15
		arrow.pressed.connect(func():
			if not _busy:
				_go_to(target, arrive_x))
		ui.add_child(arrow)
		arrow.position = Vector2(24 if side == "left" else _screen().x - 244, _screen().y - 120)
		_arrows.append(arrow)
	queue_redraw()


# --- Tapping and walking -----------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT or _busy:
		return
	if button.pressed:
		_press_at = button.position
		return
	if button.position.distance_to(_press_at) > TAP_MAX_MOVE:
		return
	var at := button.position
	for thing in _things():
		var x: float = thing[1] * _screen().x
		var w: float = thing[2]
		if absf(at.x - x) < w / 2.0 and at.y > _feet_y() - 260 and at.y < _feet_y() + 40:
			_use(thing[0], x)
			return
	# Tapped the strip: walk there.
	if at.y > _feet_y() - 120 and at.y < _feet_y() + 60:
		_walk_to(at.x)


func _walk_to(x: float) -> void:
	var target := clampf(x, 40, _screen().x - 40)
	var tween := create_tween()
	tween.tween_property(_player, "position:x", target, absf(target - _player.position.x) / WALK_SPEED)
	await tween.finished


func _use(id: String, x: float) -> void:
	_busy = true
	# Stand beside it, not on top of it.
	var side := -1.0 if _player.position.x < x else 1.0
	await _walk_to(x + side * 90.0)
	match id:
		"hasan":
			var ran_off: bool = await SpikeStory.talk_to_hasan(ui, hud)
			if ran_off:
				hud.show_toast("Susam's gone! Take the arrow to the courtyard.", 4.0)
		"susam":
			await SpikeStory.tap_susam(ui, hud)
		"pigeons":
			hud.show_toast("The pigeons scatter... and land right back where they were.", 3.0)
		"fountain":
			hud.show_toast("The şadırvan: people wash here before prayer. Please don't splash!", 3.5)
		"ferry":
			hud.show_toast("Ferries to Kadıköy leave about every 20 minutes. (Coming soon!)", 3.5)
		"gull":
			hud.show_toast("Secret: this seagull is watching every simit on the quay. Hold yours tight!", 3.5)
	_busy = false
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


# --- Drawing (placeholder art) ------------------------------------------------

func _draw() -> void:
	var size := _screen()
	var feet := _feet_y()
	var back := size.y * 0.64        # where the back layer meets the ground
	SpikeDraw.sky(self, Rect2(Vector2.ZERO, Vector2(size.x, back)))
	match scene_id:
		"square":
			_draw_square(size, back, feet)
		"courtyard":
			_draw_courtyard(size, back, feet)
		"quay":
			_draw_quay(size, back, feet)
	# A sparkle over each thing you can tap.
	for i in _things().size():
		var thing: Array = _things()[i]
		SpikeDraw.sparkle(self, Vector2(thing[1] * size.x + 40, feet - 200), _time, i * 1.7)


func _ground(size: Vector2, back: float, color: Color) -> void:
	draw_rect(Rect2(0, back, size.x, size.y - back), color)
	# A few paving lines, so the ground reads as a square.
	for i in 8:
		var y := back + (size.y - back) * pow(i / 8.0, 1.6)
		draw_line(Vector2(0, y), Vector2(size.x, y), color.darkened(0.06), 2.0)


func _draw_square(size: Vector2, back: float, feet: float) -> void:
	SpikeDraw.city(self, 0, size.x, back - 150, SpikeDraw.HAZE, 3)
	SpikeDraw.mosque(self, Vector2(size.x * 0.5, back), size.x / 760.0)
	_ground(size, back, Color("efe4cf"))
	SpikeDraw.pigeons(self, Vector2(size.x * 0.68, feet - 10), 1.2, _time)
	SpikeDraw.cart(self, Vector2(size.x * 0.17, feet), 1.0)
	# Hasan amca, the same size as you.
	draw_set_transform(Vector2(size.x * 0.3, feet), 0.0, Vector2.ONE * PERSON_SCALE)
	Person.draw_figure(self, {"hair": Color(0.85, 0.85, 0.83), "skin": Color(0.82, 0.62, 0.48),
		"top": Color(0.95, 0.94, 0.9)}, false, Vector2.ZERO)
	draw_set_transform(Vector2.ZERO)
	if not SpikeStory.susam_in_courtyard():
		SpikeDraw.cat(self, Vector2(size.x * 0.13, feet + 10), 1.0, SUSAM_FUR, _time)


func _draw_courtyard(size: Vector2, back: float, feet: float) -> void:
	SpikeDraw.city(self, 0, size.x, back - 260, SpikeDraw.HAZE, 9)
	SpikeDraw.mosque(self, Vector2(size.x * 0.5, back - 90), size.x / 640.0)
	# The portico in front of the mosque, and the side arcades.
	SpikeDraw.arcade(self, -20, size.x + 20, back, 150, 6)
	_ground(size, back, Color("f2ead9"))
	SpikeDraw.fountain(self, Vector2(size.x * 0.5, feet - 30), 1.15)
	SpikeDraw.pigeons(self, Vector2(size.x * 0.25, feet + 20), 1.1, _time)
	if SpikeStory.susam_in_courtyard():
		SpikeDraw.cat(self, Vector2(size.x * 0.74, feet), 1.0, SUSAM_FUR, _time)


func _draw_quay(size: Vector2, back: float, feet: float) -> void:
	# Galata across the water: a soft hill of houses, with the tower on top.
	var shore := size.y * 0.44
	draw_rect(Rect2(0, shore - 60, size.x, 60), Color("d9c9c0"))
	SpikeDraw.city(self, 0, size.x, shore, Color("e2cfc6"), 21)
	SpikeDraw.galata_tower(self, Vector2(size.x * 0.62, shore - 60), 1.0, Color("cbb8ae"))
	draw_rect(Rect2(0, shore, size.x, back - shore), SpikeDraw.WATER)
	# The Galata Bridge, low across the water, with fishing lines.
	var deck := shore + (back - shore) * 0.35
	draw_rect(Rect2(-10, deck, size.x * 0.7, 16), Color("8a8f99"))
	for i in 12:
		var x := 20.0 + i * size.x * 0.055
		draw_line(Vector2(x, deck), Vector2(x, deck - 26), Color("5a5f69"), 2.0)
		draw_line(Vector2(x, deck - 26), Vector2(x + 30, deck + 40), Color(1, 1, 1, 0.5), 1.0)
	SpikeDraw.ferry(self, Vector2(size.x * 0.75, back - 10), 1.0)
	_ground(size, back, Color("d8c7ae"))
	draw_rect(Rect2(0, back, size.x, 10), Color("bba98f"))   # the quay's edge
	SpikeDraw.gull(self, Vector2(size.x * 0.2, feet - 20), 1.4, _time)
