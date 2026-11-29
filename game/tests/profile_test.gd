extends SceneTree
const Profile = preload("res://profile.gd")
const Battle = preload("res://battle.gd")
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
	var b = Battle.new()
	check(b.reset([1, 0, 2, 3], [2, 2, 2, 2], 4, [1, 0, 0, 0], [0, 0, 0, 0]), "Campaign battle configured")
	check(b.units[4]["level"] == 4 and str(b.units[4]["name"]).begins_with("Chefe"), "Boss scaling")
	check(b.units[0]["shield"] == 15, "Pair synergy")
	print("Profile test failures: ", failures)
	quit(1 if failures else 0)
