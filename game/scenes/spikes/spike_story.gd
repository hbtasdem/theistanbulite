# spike_story.gd
# ---------------------------------------------------------------------------
# SPIKE (a throwaway try-out, see scenes/spikes/README.md): Hasan amca's
# little story, the same as in the Eminönü district (hasan_amca.gd and
# susam.gd), but without needing a District. Both style try-outs use it,
# so they play the same story and can be compared fairly:
#
#   talk to Hasan amca -> make a simit -> Susam runs off -> find her in
#   Yeni Mosque's courtyard.
#
# It uses the same saved data as the district (npc_visits,
# activities_done, completed_quests), and ticks Deniz's list the same way.
# ---------------------------------------------------------------------------
class_name SpikeStory

const HASAN := "eminonu_hasan_amca"
const HASAN_FILE := "res://data/dialogue/city/eminonu_hasan_amca.json"
const SIMIT_SCENE := "res://scenes/city/activities/simit_making/simit_making.tscn"


# Talk to Hasan amca (and maybe make a simit). `ui` is where the simit
# activity opens. Returns true if Susam has just run off.
static func talk_to_hasan(ui: CanvasLayer, hud: ChapterHud) -> bool:
	var made := made_simit()
	var visits := int(GameState.data["npc_visits"].get(HASAN, 0))
	var conversation := "later_visits"
	if not made:
		if visits == 0:
			conversation = "first_visit_deniz" if Deniz.has_list() else "first_visit"
		else:
			conversation = "offer_again"
	elif Susam.is_missing():
		conversation = "find_susam"
	await Dialogue.play(HASAN_FILE, conversation)
	GameState.data["npc_visits"][HASAN] = visits + 1
	GameState.save_game()
	var ran_off := false
	if Dialogue.last_step == "lets_make":
		var activity: MiniActivity = load(SIMIT_SCENE).instantiate()
		ui.add_child(activity)
		await activity.finished
		activity.queue_free()
		if not made:
			GameState.data["activities_done"].append(Susam.SIMIT)
			GameState.save_game()
			await Dialogue.play(HASAN_FILE, "susam_gone")
			hud.set_goal(Susam.GOAL)
			ran_off = true
	var item := Deniz.tick("npc:" + HASAN)
	if not item.is_empty():
		hud.show_toast("Ticked off Deniz's list: %s" % item.get("short", ""), 3.5)
	return ran_off


static func made_simit() -> bool:
	return Susam.SIMIT in GameState.data["activities_done"]


# Is Susam in the courtyard (she ran off, or you already found her)?
static func susam_in_courtyard() -> bool:
	return made_simit()


# Tap Susam: feed her if she's missing, otherwise a slow blink.
static func tap_susam(ui: CanvasLayer, hud: ChapterHud) -> void:
	if Susam.is_missing():
		GameState.data["completed_quests"].append(Susam.QUEST)
		GameState.save_game()
		hud.set_goal("Explore Eminönü")
		await TipCard.show_card(ui, {
			"kind": "SUSAM",
			"title": "You found Susam!",
			"text": "She was curled up by the fountain. She sniffs Hasan amca's cat food, eats every bit, "
				+ "then rubs against your legs and purrs.\n\nReal tip: Istanbul's street cats belong to the "
				+ "whole street. Neighbours feed them, name them and take them to the vet. If you want to "
				+ "help, leave a little dry food and water, and let the cat come to you.",
		})
		return
	await TipCard.show_card(ui, {
		"kind": "SUSAM",
		"title": "Susam blinks at you, slowly",
		"text": "In cat, a slow blink means \"I trust you\". Blink back!",
	})
