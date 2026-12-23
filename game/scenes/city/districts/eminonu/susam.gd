# susam.gd
# ---------------------------------------------------------------------------
# Susam ("sesame"), Hasan amca's cat in Eminönü (docs/story-thread.md).
#
#   - She waits under Hasan amca's simit cart, for sesame seeds.
#   - After your first chat with him, she gets up and walks, slowly, to
#     Yeni Mosque's courtyard, and sits by the steps. She shows you the way
#     without an arrow. (Next time you come, she's already there.)
#   - Tapping her is optional: she blinks at you, and Hasan amca calls over
#     with a real tip about Istanbul's street cats.
#
# Her look is a placeholder child (a CAT PlaceholderArt), like everything else.
# ---------------------------------------------------------------------------
class_name Susam
extends CellNode

## Hasan amca: she sets off after your first chat with him.
@export var owner_npc: NPC
## Where she ends up: a cell by Yeni Mosque's steps.
@export var courtyard_cell := Vector2i.ZERO
## She's a cat: she strolls, she doesn't hurry.
@export var walk_speed := 55.0

var _walker: GridWalker


func _init() -> void:
	solid = false        # she never blocks your way
	tappable = true
	hint_text = "Susam"
	tap_offset = Vector2(0, -30)


func _ready() -> void:
	# Already shown the way on an earlier visit? Then she's at the mosque.
	if owner_npc and owner_npc.visits() > 0:
		cell = courtyard_cell
	super._ready()
	if owner_npc:
		owner_npc.talked_to.connect(_on_owner_talked_to)


func _on_owner_talked_to() -> void:
	if owner_npc.visits() != 1 or _walker:
		return   # only after the very first chat
	var district := get_parent().get_parent() as District
	await get_tree().create_timer(0.8).timeout
	_walker = GridWalker.new()
	_walker.speed = walk_speed
	add_child(_walker)
	_walker.setup(district.grid, cell)
	_walker.stepped.connect(func(now: Vector2i): cell = now)
	_walker.walk_to(courtyard_cell)
	district.show_toast("Susam stretches, and trots off towards Yeni Mosque.", 3.5)


func interact(district: District) -> void:
	await TipCard.show_card(district.ui_layer, {
		"kind": "SUSAM",
		"title": "Susam blinks at you, slowly",
		"text": "Hasan amca calls over: \"Street cats here belong to the whole street. "
			+ "The neighbours feed them and give them names. Let her come to you.\"",
	})
