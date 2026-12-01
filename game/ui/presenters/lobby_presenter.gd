extends RefCounted
# Pure read models. Never mutate gameplay, copy a remote profile to local or issue a command.
const Journey = preload("res://journey_guide.gd")
const Roster = preload("res://roster.gd")
const Progression = preload("res://progression.gd")

static func local(profile) -> Dictionary:
	var ready: bool = false
	if profile.daily_day == Progression.day():
		ready = _claimable(profile.daily_counts,profile.daily_claimed)
	return {"online":false,"name":"Viajante","gold":profile.gold,"gems":profile.gems,
		"stage":profile.stage,"cleared":profile.cleared,"heroes":profile.heroes.size(),
		"goal":Journey.next_goal(profile)["text"],"missions_ready":ready,
		"status":"Progresso local","pending":false,"busy":false,"available":true}

static func remote(snapshot: Dictionary, username: String, message: String, pending: bool, busy: bool, revision: int) -> Dictionary:
	var available: bool = not snapshot.is_empty() and revision >= 0
	var stage: int = clampi(int(snapshot.get("stage",1)),1,12)
	var cleared: int = clampi(int(snapshot.get("cleared",0)),0,12)
	var goal: String = "Explore os desafios da constelação." if cleared == 12 else "Avance para a fase %02d." % stage
	return {"online":true,"name":username if not username.is_empty() else "Viajante",
		"gold":int(snapshot.get("gold",0)),"gems":int(snapshot.get("gems",0)),
		"stage":stage,"cleared":cleared,"heroes":snapshot.get("heroes",{}).size(),
		"goal":goal if available else "Sincronize o perfil remoto antes de jogar.",
		"missions_ready":available and int(snapshot.get("daily_day",0)) == Progression.day() and _claimable(snapshot.get("daily_counts",{}),snapshot.get("daily_claimed",[])),
		"status":message if not message.is_empty() else ("Perfil remoto" if available else "Perfil indisponível"),
		"pending":pending,"busy":busy,"available":available}

static func _claimable(counts: Dictionary,claimed: Array) -> bool:
	for i in range(Progression.DAILY.size()):
		var mission: Array = Progression.DAILY[i]
		if i not in claimed and int(counts.get(mission[0],0)) >= int(mission[2]):
			return true
	return false
