# npc.gd
# ---------------------------------------------------------------------------
# A local character you can talk to. Their little story continues on later
# visits: the first chat plays conversations[0], the second conversations[1],
# and so on; once the list runs out, the last one repeats.
#
#     npc_id = "galata_simit_seller"
#     dialogue_file = "res://data/dialogue/city/galata_simit_seller.json"
#     conversations = ["first_visit", "second_visit", "later_visits"]
#
# How many times you've talked is saved in GameState["npc_visits"][npc_id].
# ---------------------------------------------------------------------------
class_name NPC
extends CellNode

## A unique id, used to remember how often you've talked.
@export var npc_id := ""
## The JSON file with this character's conversations (see dialogue.gd).
@export_file("*.json") var dialogue_file := ""
## Conversation ids in that file, in the order they're played.
@export var conversations: Array[String] = []


func _init() -> void:
	tappable = true
	tap_offset = Vector2(0, -50)


# How many times the player has talked to this character so far.
func visits() -> int:
	return int(GameState.data["npc_visits"].get(npc_id, 0))


func interact(_district: District) -> void:
	if conversations.is_empty():
		return
	var index := mini(visits(), conversations.size() - 1)
	await Dialogue.play(dialogue_file, conversations[index])
	GameState.data["npc_visits"][npc_id] = visits() + 1
	GameState.save_game()
