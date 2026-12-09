# mini_activity.gd
# ---------------------------------------------------------------------------
# The base of every cozy mini-activity (pouring tea, feeding cats...): a
# full-screen layer over the district. An activity script extends this,
# builds its own screen, and calls finish() when the player is done.
#
#     extends MiniActivity
#     func _ready() -> void:
#         super._ready()
#         ...build the activity inside `panel`...
#
# Activities are short (1 to 3 minutes), never fail harshly, and are rooted
# in real culture (see docs/city-guide.md).
# ---------------------------------------------------------------------------
class_name MiniActivity
extends Control

signal finished

const BACKDROP := Color(0.1, 0.08, 0.16, 0.55)

## The safe-area column to build the activity in.
var panel: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP   # the district can't be tapped meanwhile

	var dim := ColorRect.new()
	dim.color = BACKDROP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var safe := SafeAreaContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(safe)
	panel = VBoxContainer.new()
	panel.add_theme_constant_override("separation", 18)
	safe.add_child(panel)

	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)


# Close the activity (fades out, then tells the ActivitySpot).
func finish() -> void:
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.25)
	await tween.finished
	finished.emit()
