extends RefCounted

const Roster = preload("res://roster.gd")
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
	if first:
		cleared = battle_stage
		stage = mini(12, cleared + 1)
		gems += 100
	return "+%d ouro%s" % [earned, " • +100 cristais • primeira vitória" if first else ""]

func save(path: String = SAVE_PATH) -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("profile", "version", 1)
	cfg.set_value("profile", "gold", gold)
	cfg.set_value("profile", "gems", gems)
	cfg.set_value("profile", "pity", pity)
	cfg.set_value("profile", "cleared", cleared)
	cfg.set_value("profile", "heroes", heroes)
	cfg.set_value("profile", "team", team)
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
	if cfg.load(path) != OK or cfg.get_value("profile", "version", 0) != 1:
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
	heroes = cleaned
	team = ids
	gold = clampi(cfg.get_value("profile", "gold", 0), 0, 100000000)
	gems = clampi(cfg.get_value("profile", "gems", 0), 0, 100000000)
	pity = clampi(cfg.get_value("profile", "pity", 0), 0, PITY - 1)
	cleared = clampi(cfg.get_value("profile", "cleared", 0), 0, 12)
	stage = mini(12, cleared + 1)
	return true
