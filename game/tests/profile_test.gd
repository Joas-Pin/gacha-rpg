extends SceneTree
const Profile = preload("res://profile.gd")
const Battle = preload("res://battle.gd")
const Roster = preload("res://roster.gd")
var failures: int = 0

func check(value: bool, msg: String) -> void:
	if not value:
		failures += 1
		push_error(msg)

func _initialize() -> void:
	var p = Profile.new()
	check(p.heroes.size() == 4, "Four starter heroes")
	check(not p.set_team([0, 0, 1, 2]), "No duplicate formation")
	check(not p.set_team([0, 1, 2, 11]), "No unowned heroes")
	var gold: int = p.gold
	check(p.upgrade(0, "level") and p.heroes[0]["level"] == 3 and p.gold < gold, "Paid by earned gold")
	check(p.upgrade(0, "gear") and p.heroes[0]["gear"] == 1, "Gear upgrade")
	p.heroes[0]["shards"] = 3
	check(p.upgrade(0, "rank") and p.heroes[0]["rank"] == 1 and p.heroes[0]["shards"] == 0, "Ascension")
	p.pity = 29
	var result: Dictionary = p.summon()
	check(result["rarity"] == "SSR" and p.pity == 0 and p.owns(result["id"]), "Guaranteed summon")
	check(p.gems == 400, "Currency charged once")
	p.gems = 0
	check(p.summon().is_empty(), "Insufficient funds")
	p.reward(2, true)
	check(p.cleared == 0, "Locked stage not rewarded")
	p.reward(1, false)
	check(p.gold < gold, "Defeat gives no rewards")
	p.reward(1, true)
	check(p.stage == 2 and p.gems == 100, "First clear unlocks stage")
	p.reward(1, true)
	check(p.gems == 100, "First clear crystals not repeated")
	var path: String = "user://profile-test.cfg"
	for suffix in ["",".bak",".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	check(p.save(path), "Save succeeds")
	var q = Profile.new()
	check(q.load_save(path), "Load succeeds")
	check(q.heroes == p.heroes and q.gems == p.gems and q.team == p.team and q.cleared == p.cleared, "Roundtrip")
	var previous_gold: int = p.gold
	p.gold += 50
	check(p.save(path), "Second save succeeds")
	var invalid := ConfigFile.new()
	invalid.set_value("profile","version",999)
	check(invalid.save(path) == OK, "Invalid primary fixture")
	var restored = Profile.new()
	check(restored.load_save(path) and restored.recovered and restored.gold == previous_gold, "Previous valid save recovered")
	check(restored.save(path), "Recovered save can be committed")
	var again = Profile.new()
	check(again.load_save(path) and not again.recovered and again.gold == previous_gold, "Recovery roundtrip")
	check(invalid.save(path) == OK and invalid.save(path + ".bak") == OK,"Corrupt both generations fixture")
	check(again.save(path),"Rebuild valid generations")
	check(invalid.save(path) == OK,"Corrupt rebuilt primary")
	var rebuilt = Profile.new()
	check(rebuilt.load_save(path) and rebuilt.recovered and rebuilt.gold == previous_gold,"Invalid backup replaced by valid generation")
	for suffix in ["",".bak",".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	var economy = Profile.new()
	economy.gems = 3000
	economy.rng.seed = 12345
	for i in range(30):
		check(not economy.summon().is_empty(), "Summon funded")
	check(economy.gems == 0 and economy.pity < 30, "Thirty pulls conserve currency")
	var before: int = economy.gold
	economy.reward(1,true)
	economy.reward(1,true)
	economy.reward(1,false)
	check(economy.gold == before+65 and economy.gems == 100, "First and repeat reward ledger")
	var expanded = Profile.new()
	expanded.sync_day()
	expanded.reward(1,true)
	expanded.reward(1,true)
	expanded.reward(1,true)
	var prior_gold: int = expanded.gold
	check(expanded.claim_daily(0) and not expanded.claim_daily(0) and expanded.gold == prior_gold+60,"Daily reward once")
	var today: int = expanded.daily_day
	expanded.sync_day(today-1)
	check(expanded.daily_claimed.has(0),"Clock rollback does not reset")
	expanded.sync_day(today+1)
	check(expanded.daily_claimed.is_empty() and expanded.daily_counts["wins"] == 0,"Next day resets")
	check(not expanded.equip(0,0),"Locked relic rejected")
	expanded.reward(2,true)
	check(expanded.equip(0,0) and expanded.equip(1,0) and not expanded.equipped.has(0),"Unique relic transfers")
	expanded.record_battle(2,"Vitória",25)
	var code: String = expanded.export_code()
	var imported = Profile.new()
	check(imported.import_code(code) and imported.equipped == expanded.equipped and imported.records == expanded.records and imported.gold == expanded.gold,"Portable backup roundtrip")
	var saved_gold: int = imported.gold
	check(not imported.import_code(code+"x") and imported.gold == saved_gold,"Corrupt backup rejected without mutation")
	var late = Profile.new()
	check(not late.can_challenge("tower",1) and not late.can_challenge("survival",1),"Endgame locks")
	late.cleared = 12
	late.stage = 12
	var base_gold: int = late.gold
	check(late.reward_endgame("tower",2,true) == "Sem recompensa.","Cannot skip tower floors")
	late.reward_endgame("tower",1,true)
	late.reward_endgame("tower",1,true)
	check(late.tower_best == 1 and late.gold == base_gold+75 and late.cleared == 12,"Tower first reward once")
	late.reward_endgame("survival",2,true)
	check(late.survival_best == 0,"Cannot skip survival records")
	late.reward_endgame("survival",1,true)
	late.reward_endgame("survival",1,true)
	check(late.survival_best == 1,"Survival record")
	late.reward_endgame("boss",1,true)
	var boss_gold: int = late.gold
	late.reward_endgame("boss",1,true)
	check(late.gold == boss_gold and late.boss_claims == [1],"Boss reward once")
	check(late.save_preset(0) and late.set_team([0,1,2,3]) and late.load_preset(0) and late.team == [1,0,2,3],"Preset roundtrip")
	for i in range(12):
		late.gain_affinity(late.team)
	check(late.affinity_shield(0,late.team) == 12,"Affinity cap")
	var restored_late = Profile.new()
	check(restored_late.import_code(late.export_code()) and restored_late.tower_best == 1 and restored_late.survival_best == 1 and restored_late.presets == late.presets and restored_late.affinity == late.affinity,"Endgame portable save")
	var legacy = late._config()
	legacy.set_value("profile","version",2)
	legacy.erase_section("endgame")
	check(restored_late._load_config(legacy) and restored_late.tower_best == 0 and restored_late.affinity.is_empty(),"V2 migration")
	check(Roster.HEROES.size() == 14 and Roster.RARITY.size() == Roster.HEROES.size(),"Expanded roster")
	check(Roster.pool_for("R").size() == 4 and Roster.pool_for("SR").size() == 7 and Roster.pool_for("SSR").size() == 3,"Rarity pools")
	check(Roster.HEROES[0][0] == "astra" and Roster.HEROES[11][0] == "umbra","Original IDs remain stable")
	var expansion_profile = Profile.new()
	for id in range(Roster.HEROES.size()):
		expansion_profile.heroes[id] = {"level":2,"gear":0,"rank":0,"shards":0}
	for i in range(Roster.HEROES.size()-1):
		for j in range(i+1,Roster.HEROES.size()):
			expansion_profile.affinity["%d:%d" % [i,j]] = 5
	check(expansion_profile.set_team([0,12,7,13]) and expansion_profile.save_preset(1),"New heroes in preset")
	var expansion_copy = Profile.new()
	check(expansion_copy.import_code(expansion_profile.export_code()) and expansion_copy.affinity.size() == 91 and expansion_copy.team == [0,12,7,13] and expansion_copy.presets == expansion_profile.presets,"Expanded save and pair capacity")
	var rolls = Profile.new()
	rolls.gems = 100000
	rolls.rng.seed = 123456
	var seen_ids: Array[int] = []
	for i in range(1000):
		var drop: Dictionary = rolls.summon()
		if not seen_ids.has(drop["id"]):
			seen_ids.append(drop["id"])
	check(seen_ids.size() == Roster.HEROES.size() and rolls.gems == 0,"All hero IDs reachable by seeded summons")
	var b = Battle.new()
	check(b.reset([1, 0, 2, 3], [2, 2, 2, 2], 4, [1, 0, 0, 0], [0, 0, 0, 0]), "Campaign battle configured")
	check(b.units[4]["level"] == 4 and str(b.units[4]["name"]).begins_with("Chefe"), "Boss scaling")
	check(b.units[0]["shield"] == 15, "Pair synergy")
	print("Profile test failures: ", failures)
	quit(1 if failures else 0)
