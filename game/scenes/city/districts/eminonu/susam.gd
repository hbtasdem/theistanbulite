# susam.gd
# ---------------------------------------------------------------------------
# Susam ("sesame"), Hasan amca's cat in Eminönü (docs/story-thread.md).
#
#   - She waits under Hasan amca's simit cart, for sesame seeds.
#   - The first time you make a simit with him, the oven's crackle scares
#     her off. Hasan amca asks you to find her, and gives you a little cat
#     food (see hasan_amca.gd). Then:
#       - the camera glides over to show where she's hiding: by the
#         fountain in Yeni Mosque's courtyard
#       - the goal at the top says "Find Susam in Yeni Mosque's courtyard"
#       - she has a bouncing "Susam" label over her
#   - Tap her to feed her: she eats, rubs against your legs, and you get a
#     real tip about Istanbul's street cats.
#   - After that, she lives in the courtyard. Tap her any time.
#
# Whether you've found her is saved in GameState["completed_quests"] as
# "eminonu_find_susam" (so leaving and coming back keeps the goal).
# Her look is a placeholder child (a CAT PlaceholderArt), like everything else.
# ---------------------------------------------------------------------------
class_name Susam
extends CellNode

const QUEST := "eminonu_find_susam"
const SIMIT := "simit_making"   # Hasan amca's activity: she runs off the first time
const GOAL := "Find Susam in Yeni Mosque's courtyard"

## Where she hides: a cell by the fountain in Yeni Mosque's courtyard.
@export var courtyard_cell := Vector2i.ZERO


func _init() -> void:
	solid = false        # she never blocks your way
	tappable = true
	hint_text = "Susam"
	tap_offset = Vector2(0, -30)


# Has she run off, and you haven't found her yet?
static func is_missing() -> bool:
	return SIMIT in GameState.data["activities_done"] \
		and not QUEST in GameState.data["completed_quests"]


func _ready() -> void:
	# Once the oven has scared her off, she lives in the courtyard.
	if SIMIT in GameState.data["activities_done"]:
		cell = courtyard_cell
	super._ready()
	if is_missing():
		_show_missing.call_deferred()   # after the District has built its HUD


# Hasan amca has just asked you to find her. She's already slipped away to
# the courtyard: show the player where, then point at her.
func go_missing(district: District) -> void:
	cell = courtyard_cell
	position = anchor_point()
	district.camera.target = self
	district.camera.target_offset = Vector2(0, -40)
	district.show_toast("There she is, hiding by the fountain in Yeni Mosque's courtyard!", 3.5)
	await get_tree().create_timer(2.6).timeout
	district.follow_player()
	_show_missing()


func _show_missing() -> void:
	var district := get_parent().get_parent() as District
	district.set_goal(GOAL)
	interactable.set_hinted(true)


func interact(district: District) -> void:
	if is_missing():
		GameState.data["completed_quests"].append(QUEST)
		GameState.save_game()
		interactable.set_hinted(false)
		district.set_goal("")
		await TipCard.show_card(district.ui_layer, {
			"kind": "SUSAM",
			"title": "You found Susam!",
			"text": "She was curled up by the fountain. She sniffs Hasan amca's cat food, eats every bit, "
				+ "then rubs against your legs and purrs.\n\nReal tip: Istanbul's street cats belong to the "
				+ "whole street. Neighbours feed them, name them and take them to the vet. If you want to "
				+ "help, leave a little dry food and water, and let the cat come to you.",
		})
		district.show_toast("Hasan amca will be so happy. Go and tell him!", 3.0)
		return
	await TipCard.show_card(district.ui_layer, {
		"kind": "SUSAM",
		"title": "Susam blinks at you, slowly",
		"text": "In cat, a slow blink means \"I trust you\". Blink back!",
	})
