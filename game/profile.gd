extends RefCounted

const Roster = preload("res://roster.gd")
const Progression = preload("res://progression.gd")
const SAVE_PATH = "user://profile.cfg"
const SUMMON_COST = 100
const PITY = 30
var gold: int = 600
var gems: int = 500
var pity: int = 0
var stage: int = 1
var cleared: int = 0
var heroes: Dictionary = {}
var team: Array[int] = [1, 0, 2, 3]
var rng := RandomNumberGenerator.new()
var recovered: bool = false
var daily_day: int = 0
var daily_counts: Dictionary = {"wins":0,"pulls":0,"upgrades":0}
var daily_claimed: Array = []
var achievements: Array = []
var equipped: Dictionary = {}
var records: Array = []
var totals: Dictionary = {"Vitória":0,"Derrota":0,"Empate":0}
var tutorial_seen: bool = false

func _init() -> void:
	rng.randomize()
	for id in range(4):
		heroes[id] = {"level": 2, "gear": 0, "rank": 0, "shards": 0}

func owns(id: int) -> bool:
	return heroes.has(id)

func level_cost(id: int) -> int:
	return 35 * int(heroes[id]["level"])

func gear_cost(id: int) -> int:
	return 90 * (int(heroes[id]["gear"]) + 1)

func upgrade(id: int, kind: String) -> bool:
	if not owns(id):
		return false
	var h: Dictionary = heroes[id]
	match kind:
		"level":
			if h["level"] >= 20 or gold < level_cost(id):
				return false
			gold -= level_cost(id)
			h["level"] += 1
		"gear":
			if h["gear"] >= 5 or gold < gear_cost(id):
				return false
			gold -= gear_cost(id)
			h["gear"] += 1
		"rank":
			if h["rank"] >= 3 or h["shards"] < 3:
				return false
			h["shards"] -= 3
			h["rank"] += 1
		_:
			return false
	_daily_event("upgrades")
	return true

func summon() -> Dictionary:
	if gems < SUMMON_COST:
		return {}
	gems -= SUMMON_COST
	pity += 1
	var roll: float = rng.randf()
	var rarity: String = "SSR" if pity >= PITY or roll < 0.05 else ("SR" if roll < 0.30 else "R")
	if rarity == "SSR":
		pity = 0
	var pool: Array[int] = []
	for i in range(Roster.HEROES.size()):
		if Roster.RARITY[i] == rarity:
			pool.append(i)
	var id: int = pool[rng.randi_range(0, pool.size() - 1)]
	var duplicate: bool = owns(id)
	if duplicate:
		heroes[id]["shards"] += 1
	else:
		heroes[id] = {"level": 1, "gear": 0, "rank": 0, "shards": 0}
	_daily_event("pulls")
	return {"id": id, "duplicate": duplicate, "rarity": rarity}

func set_team(ids: Array[int]) -> bool:
	if ids.size() != 4:
		return false
	var seen: Dictionary = {}
	for id in ids:
		if not owns(id) or seen.has(id):
			return false
		seen[id] = true
	team.assign(ids)
	return true

func reward(battle_stage: int, won: bool) -> String:
	if not won or battle_stage < 1 or battle_stage > stage:
		return "Sem recompensa."
	var first: bool = battle_stage > cleared
	var earned: int = 35 + battle_stage * 15 if first else 15
	gold += earned
	_daily_event("wins")
	if first:
		cleared = battle_stage
		stage = mini(12, cleared + 1)
		gems += 100
	return "+%d ouro%s" % [earned, " • +100 cristais • primeira vitória" if first else ""]

func _config() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "version", 2)
	cfg.set_value("profile", "gold", gold)
	cfg.set_value("profile", "gems", gems)
	cfg.set_value("profile", "pity", pity)
	cfg.set_value("profile", "cleared", cleared)
	cfg.set_value("profile", "heroes", heroes)
	cfg.set_value("profile", "team", team)
	cfg.set_value("progression","daily_day",daily_day)
	cfg.set_value("progression","daily_counts",daily_counts)
	cfg.set_value("progression","daily_claimed",daily_claimed)
	cfg.set_value("progression","achievements",achievements)
	cfg.set_value("progression","equipped",equipped)
	cfg.set_value("progression","records",records)
	cfg.set_value("progression","totals",totals)
	cfg.set_value("progression","tutorial_seen",tutorial_seen)
	return cfg

func save(path: String = SAVE_PATH) -> bool:
	var cfg := _config()
	# Write and validate before replacing the primary. Keep the previous valid generation.
	var temp: String = path + ".tmp"
	var backup: String = path + ".bak"
	if cfg.save(temp) != OK:
		return false
	var verifier = get_script().new()
	if not verifier._load_one(temp):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return false
	var absolute: String = ProjectSettings.globalize_path(path)
	var temporary: String = ProjectSettings.globalize_path(temp)
	var previous: String = ProjectSettings.globalize_path(backup)
	if FileAccess.file_exists(path) and verifier._load_one(path):
		if DirAccess.copy_absolute(absolute,previous) != OK:
			return false
	elif not FileAccess.file_exists(backup):
		# First generation also gets a recovery copy.
		if DirAccess.copy_absolute(temporary,previous) != OK:
			return false
	# Godot rename replaces an existing target; if it fails, backup remains.
	return DirAccess.rename_absolute(temporary,absolute) == OK

func load_save(path: String = SAVE_PATH) -> bool:
	recovered = false
	if _load_one(path):
		return true
	if _load_one(path + ".bak"):
		recovered = true
		return true
	if _load_one(path + ".tmp"):
		recovered = true
		return true
	return false

func _load_one(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return false
	return _load_config(cfg)

func _load_config(cfg: ConfigFile) -> bool:
	var version: Variant = cfg.get_value("profile","version",0)
	if version not in [1,2]:
		return false
	var raw: Variant = cfg.get_value("profile", "heroes", {})
	var formation: Variant = cfg.get_value("profile", "team", [])
	if not raw is Dictionary or not formation is Array:
		return false
	var cleaned: Dictionary = {}
	for id in raw:
		if not id is int or id < 0 or id >= Roster.HEROES.size() or not raw[id] is Dictionary:
			return false
		var h: Dictionary = raw[id]
		for key in ["level", "gear", "rank", "shards"]:
			if not h.has(key) or not h[key] is int:
				return false
		cleaned[id] = {"level": clampi(h["level"], 1, 20), "gear": clampi(h["gear"], 0, 5), "rank": clampi(h["rank"], 0, 3), "shards": clampi(h["shards"], 0, 100000)}
	if formation.size() != 4:
		return false
	var ids: Array[int] = []
	for id in formation:
		if not id is int or not cleaned.has(id) or ids.has(id):
			return false
		ids.append(id)
	for key in ["gold", "gems", "pity", "cleared"]:
		if not cfg.get_value("profile", key, 0) is int:
			return false
	var extension: Dictionary = _read_progression(cfg,cleaned,clampi(cfg.get_value("profile","cleared",0),0,12))
	if extension.is_empty():
		return false
	daily_day = extension["day"]
	daily_counts = extension["counts"]
	daily_claimed = extension["daily"]
	achievements = extension["achievements"]
	equipped = extension["equipped"]
	records = extension["records"]
	totals = extension["totals"]
	tutorial_seen = extension["tutorial"]
	heroes = cleaned
	team = ids
	gold = clampi(cfg.get_value("profile", "gold", 0), 0, 100000000)
	gems = clampi(cfg.get_value("profile", "gems", 0), 0, 100000000)
	pity = clampi(cfg.get_value("profile", "pity", 0), 0, PITY - 1)
	cleared = clampi(cfg.get_value("profile", "cleared", 0), 0, 12)
	stage = mini(12, cleared + 1)
	return true

func sync_day(now: int = -1) -> void:
	var today: int = Progression.day() if now < 0 else now
	if today > daily_day:
		daily_day = today
		daily_counts = {"wins":0,"pulls":0,"upgrades":0}
		daily_claimed.clear()

func _daily_event(key: String) -> void:
	sync_day()
	daily_counts[key] = mini(100000,int(daily_counts[key])+1)

func claim_daily(index: int) -> bool:
	sync_day()
	if index < 0 or index >= Progression.DAILY.size() or daily_claimed.has(index):
		return false
	var mission: Array = Progression.DAILY[index]
	if daily_counts[mission[0]] < mission[2]:
		return false
	daily_claimed.append(index)
	gold += mission[3]
	gems += mission[4]
	return true

func achievement_progress(index: int) -> int:
	return heroes.size() if index == 3 else cleared

func claim_achievement(index: int) -> bool:
	if index < 0 or index >= Progression.ACHIEVEMENTS.size() or achievements.has(index):
		return false
	var task: Array = Progression.ACHIEVEMENTS[index]
	if achievement_progress(index) < task[2]:
		return false
	achievements.append(index)
	gold += task[3]
	gems += task[4]
	return true

func equip(hero: int, relic: int) -> bool:
	if not owns(hero):
		return false
	if relic == -1:
		equipped.erase(hero)
		return true
	if relic < 0 or relic >= Progression.RELICS.size() or cleared < Progression.RELICS[relic][5]:
		return false
	for other in equipped.keys():
		if equipped[other] == relic:
			equipped.erase(other)
	equipped[hero] = relic
	return true

func relic_bonus(hero: int) -> Dictionary:
	if not equipped.has(hero):
		return {"hp":0,"atk":0,"def":0}
	var item: Array = Progression.RELICS[equipped[hero]]
	return {"hp":item[2],"atk":item[3],"def":item[4]}

func record_battle(battle_stage: int, result: String, turns: int) -> void:
	if battle_stage < 1 or battle_stage > 12 or not totals.has(result) or turns < 1 or turns > 400:
		return
	totals[result] = mini(1000000,int(totals[result])+1)
	records.push_front({"stage":battle_stage,"result":result,"turns":turns})
	if records.size() > 20:
		records.pop_back()

func _read_progression(cfg: ConfigFile, owned: Dictionary, progress: int) -> Dictionary:
	var day: Variant = cfg.get_value("progression","daily_day",0)
	var counts: Variant = cfg.get_value("progression","daily_counts",{"wins":0,"pulls":0,"upgrades":0})
	var claims: Variant = cfg.get_value("progression","daily_claimed",[])
	var awards: Variant = cfg.get_value("progression","achievements",[])
	var items: Variant = cfg.get_value("progression","equipped",{})
	var logs: Variant = cfg.get_value("progression","records",[])
	var stats: Variant = cfg.get_value("progression","totals",{"Vitória":0,"Derrota":0,"Empate":0})
	var tutorial: Variant = cfg.get_value("progression","tutorial_seen",false)
	if not day is int or day < 0 or day > 100000 or not counts is Dictionary or not claims is Array or not awards is Array or not items is Dictionary or not logs is Array or not stats is Dictionary or not tutorial is bool:
		return {}
	for key in ["wins","pulls","upgrades"]:
		if not counts.get(key) is int or counts[key] < 0 or counts[key] > 100000:
			return {}
	for key in ["Vitória","Derrota","Empate"]:
		if not stats.get(key) is int or stats[key] < 0 or stats[key] > 1000000:
			return {}
	for pair in [[claims,3],[awards,4]]:
		var seen: Array = []
		for id in pair[0]:
			if not id is int or id < 0 or id >= pair[1] or seen.has(id):
				return {}
			seen.append(id)
	var used: Array = []
	for hero in items:
		var item: Variant = items[hero]
		if not hero is int or not owned.has(hero) or not item is int or item < 0 or item >= Progression.RELICS.size() or used.has(item) or progress < Progression.RELICS[item][5]:
			return {}
		used.append(item)
	if logs.size() > 20:
		return {}
	for row in logs:
		if not row is Dictionary or not row.get("stage") is int or row["stage"] < 1 or row["stage"] > 12 or not row.get("turns") is int or row["turns"] < 1 or row["turns"] > 400 or not row.get("result") in ["Vitória","Derrota","Empate"]:
			return {}
	return {"day":day,"counts":counts,"daily":claims,"achievements":awards,"equipped":items,"records":logs,"totals":stats,"tutorial":tutorial}

func export_code() -> String:
	var payload: String = Marshalls.utf8_to_base64(_config().encode_to_text())
	return "ASTRAL2."+payload.sha256_text()+"."+payload

func import_code(code: String) -> bool:
	if code.length() > 65536:
		return false
	var parts: PackedStringArray = code.strip_edges().split(".")
	if parts.size() != 3 or parts[0] != "ASTRAL2" or parts[1] != parts[2].sha256_text():
		return false
	var cfg := ConfigFile.new()
	if cfg.parse(Marshalls.base64_to_utf8(parts[2])) != OK:
		return false
	return _load_config(cfg)
