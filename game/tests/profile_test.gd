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
	check(p.save(path), "Save succeeds")
	var q = Profile.new()
	check(q.load_save(path), "Load succeeds")
	check(q.heroes == p.heroes and q.gems == p.gems and q.team == p.team and q.cleared == p.cleared, "Roundtrip")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var b = Battle.new()
	check(b.reset([1, 0, 2, 3], [2, 2, 2, 2], 4, [1, 0, 0, 0], [0, 0, 0, 0]), "Campaign battle configured")
	check(b.units[4]["level"] == 4 and str(b.units[4]["name"]).begins_with("Chefe"), "Boss scaling")
	check(b.units[0]["shield"] == 15, "Pair synergy")
	print("Profile test failures: ", failures)
	quit(1 if failures else 0)
