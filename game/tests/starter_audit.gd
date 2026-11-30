extends SceneTree
const Profile = preload("res://profile.gd")
const Battle = preload("res://battle.gd")
func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var results: Array = []
	var failures: int = 0
	for tier in range(2):
		var wins: int = 0
		var losses: int = 0
		var draws: int = 0
		var turns: int = 0
		var profile = Profile.new()
		if tier == 1:
			for id in profile.team:
				if not profile.upgrade(id,"level"):
					failures += 1
		for seed in range(64):
			var battle = Battle.new()
			var levels: Array[int] = []
			var zeros: Array[int] = [0,0,0,0]
			for id in profile.team:
				levels.append(profile.heroes[id]["level"])
			if not battle.reset(profile.team,levels,1,zeros,zeros,10000+seed):
				failures += 1
				continue
			var count: int = 0
			while battle.actor() >= 0 and count < 400:
				if not battle.step():
					failures += 1
					break
				count += 1
			match battle.outcome:
				"Vitória": wins += 1
				"Derrota": losses += 1
				"Empate": draws += 1
				_: failures += 1
			turns += count
		results.append({"tier":tier,"wins":wins,"losses":losses,"draws":draws,"remaining_gold":profile.gold,"mean_turns":float(turns)/64.0})
		if wins+losses+draws != 64 or wins == 0:
			failures += 1
	# Upgrade budget must be attainable with original starting gold.
	if results[1]["remaining_gold"] != 320:
		failures += 1
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify({"seed_count":64,"stage":1,"results":results,"failures":failures},"  "))
	file.close()
	print("Starter qualification: ",JSON.stringify(results)," failures: ",failures)
	quit(0 if failures==0 else 1)
