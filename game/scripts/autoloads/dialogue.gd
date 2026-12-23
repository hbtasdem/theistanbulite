# dialogue.gd  (autoload name: Dialogue)
# ---------------------------------------------------------------------------
# Plays conversations written in JSON files in data/dialogue/.
#
#     await Dialogue.play("res://data/dialogue/chapter_00.json", "attendant_welcome")
#     # ...runs after the conversation has ended
#
# FILE FORMAT. A file holds several conversations. Each conversation has
# a "start" step and a set of named steps:
#
#   {
#     "attendant_welcome": {
#       "start": "hello",
#       "steps": {
#         "hello": {
#           "speaker": "Elif",
#           "lines": ["Hoş geldiniz!", "Welcome to Istanbul."],
#           "next": "ask"
#         },
#         "ask": {
#           "speaker": "Elif",
#           "lines": ["First time here?"],
#           "choices": [
#             { "text": "Yes!",           "next": "tips" },
#             { "text": "I've been before", "next": "bye" }
#           ]
#         },
#         ...
#       }
#     }
#   }
#
# A step shows its lines one by one. Then, if it has "choices", the player
# picks one and we go to that choice's "next" step. Otherwise we go to the
# step's own "next". No "next" and no choices = the conversation ends.
#
# After a conversation, `last_step` holds the id of the step it ended on,
# so a script can see which answer the player picked:
#
#     await Dialogue.play(file, "first_visit")
#     if Dialogue.last_step == "lets_make":
#         ...
#
# Mistakes in a file (a missing step, a typo) are reported in the Output
# panel and end the conversation early. They never crash the game.
# ---------------------------------------------------------------------------
extends CanvasLayer

signal started(conversation_id: String)
signal finished(conversation_id: String)

var _cache := {}   # file path -> parsed contents, so each file loads once
var _box: DialogueBox
var _playing := false
## The step the last conversation ended on (see the top of this file).
var last_step := ""


func _ready() -> void:
	layer = 50   # above the game and its HUD, below SceneRouter's fade (100)
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box = DialogueBox.new()
	_box.visible = false
	add_child(_box)


func is_playing() -> bool:
	return _playing


# Play one conversation from a file. Use `await` to wait until it's over.
func play(file_path: String, conversation_id: String) -> void:
	if _playing:
		push_warning("Dialogue: already playing, ignored '%s'" % conversation_id)
		return

	var conversation := _load_conversation(file_path, conversation_id)
	if conversation.is_empty():
		return

	var steps: Dictionary = conversation.get("steps", {})
	var step_id := str(conversation.get("start", ""))

	_playing = true
	last_step = ""
	_box.visible = true
	started.emit(conversation_id)

	var safety := 0   # protects against two steps pointing at each other forever
	while step_id != "" and safety < 200:
		safety += 1
		if not steps.has(step_id):
			push_error("Dialogue: step '%s' not found in '%s'" % [step_id, conversation_id])
			break
		var step: Dictionary = steps[step_id]
		last_step = step_id
		var speaker := str(step.get("speaker", ""))

		var lines: Array = step.get("lines", [])
		var choices: Array = step.get("choices", [])

		for i in lines.size():
			_box.show_line(speaker, str(lines[i]))
			# The last line of a step with choices stays up while the
			# answers are shown, so don't wait for a tap on that one.
			var is_question := i == lines.size() - 1 and not choices.is_empty()
			if not is_question:
				await _box.advanced

		if choices.is_empty():
			step_id = str(step.get("next", ""))
		else:
			var texts: Array = []
			for choice in choices:
				texts.append(choice.get("text", "..."))
			_box.show_choices(texts)
			var picked: int = await _box.choice_picked
			step_id = str(choices[picked].get("next", ""))

	_box.visible = false
	_playing = false
	finished.emit(conversation_id)


# Read (and remember) a dialogue file, and return one conversation from it.
# Returns an empty Dictionary if anything is wrong.
func _load_conversation(file_path: String, conversation_id: String) -> Dictionary:
	if not _cache.has(file_path):
		if not FileAccess.file_exists(file_path):
			push_error("Dialogue: file not found: %s" % file_path)
			return {}
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(file_path))
		if typeof(parsed) != TYPE_DICTIONARY:
			push_error("Dialogue: %s is not valid JSON (check commas and quotes)" % file_path)
			return {}
		_cache[file_path] = parsed

	var conversation = _cache[file_path].get(conversation_id)
	if typeof(conversation) != TYPE_DICTIONARY:
		push_error("Dialogue: no conversation '%s' in %s" % [conversation_id, file_path])
		return {}
	return conversation
