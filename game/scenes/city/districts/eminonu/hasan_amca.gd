# hasan_amca.gd
# ---------------------------------------------------------------------------
# Hasan amca, the simit seller by Yeni Mosque (docs/story-thread.md). His
# little story in Eminönü, in order:
#
#   1. You chat, and he offers to show you how to make a simit.
#   2. Say yes, and you make one at his worktable (the SimitTable, an
#      ActivitySpot that opens the simit-making activity).
#   3. The first time, he then notices Susam, his cat, has run off: the
#      oven scared her. He asks you to find her in Yeni Mosque's courtyard
#      (Susam takes it from there, see susam.gd).
#
# Say "maybe later", and he asks again next time. Once you've made a simit,
# you can always make another. His lines are in
# data/dialogue/city/eminonu_hasan_amca.json. Talking to him ticks his item
# on Deniz's list.
# ---------------------------------------------------------------------------
extends NPC

## His worktable: the simit-making activity.
@export var simit_table: ActivitySpot
## His cat, who runs off the first time the oven is lit.
@export var susam: Susam


func interact(district: District) -> void:
	var made_simit := _made_simit()
	await chat(_conversation(made_simit))
	if Dialogue.last_step == "lets_make":
		await simit_table.interact(district)
		if not made_simit and _made_simit():
			# The very first simit: and where's Susam?
			await chat("susam_gone")
			await susam.go_missing(district)
	await district.tick_deniz("npc:" + npc_id)


# Which conversation to play now.
func _conversation(made_simit: bool) -> String:
	if not made_simit:
		if visits() == 0:
			return "first_visit_deniz" if Deniz.has_list() else "first_visit"
		return "offer_again"
	if Susam.is_missing():
		return "find_susam"
	return "later_visits"


func _made_simit() -> bool:
	return simit_table.activity_id in GameState.data["activities_done"]
