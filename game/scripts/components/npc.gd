# npc.gd
# ---------------------------------------------------------------------------
# A local character you can talk to. Their little story continues on later
# visits: the first chat plays conversations[0], the second conversations[1],
# and so on; once the list runs out, the last one repeats.
#
#     npc_id = "eminonu_hasan_amca"
#     dialogue_file = "res://data/dialogue/city/eminonu_hasan_amca.json"
#     conversations = ["first_visit", "later_visits"]
#
# How many times you've talked is saved in GameState["npc_visits"][npc_id].
#
# Someone who knows Deniz (like Hasan amca) can greet you differently once
# she's sent you her list: set deniz_conversations, used instead of
# conversations while you have her list. Talking to someone on her list
# ticks it ("npc:<npc_id>" in data/quests/deniz_list.json).
# ---------------------------------------------------------------------------
class_name NPC
extends CellNode

## A unique id, used to remember how often you've talked.
@export var npc_id := ""
## The JSON file with this character's conversations (see dialogue.gd).
@export_file("*.json") var dialogue_file := ""
## Conversation ids in that file, in the order they're played.
@export var conversations: Array[String] = []
## The same, for players who have Deniz's list (empty = use conversations).
@export var deniz_conversations: Array[String] = []

## Emitted after each chat (e.g. Susam waits for Hasan amca's first one).
signal talked_to


func _init() -> void:
	tappable = true
	tap_offset = Vector2(0, -50)


# How many times the player has talked to this character so far.
func visits() -> int:
	return int(GameState.data["npc_visits"].get(npc_id, 0))


func interact(district: District) -> void:
	var talks := deniz_conversations if Deniz.has_list() and not deniz_conversations.is_empty() \
		else conversations
	if talks.is_empty():
		return
	await chat(talks[mini(visits(), talks.size() - 1)])
	await district.tick_deniz("npc:" + npc_id)


# Play one of this character's conversations and count it as a visit.
# (A character with its own little story, like Hasan amca, picks the
# conversation itself and calls this.)
func chat(conversation: String) -> void:
	await Dialogue.play(dialogue_file, conversation)
	GameState.data["npc_visits"][npc_id] = visits() + 1
	GameState.save_game()
	talked_to.emit()
