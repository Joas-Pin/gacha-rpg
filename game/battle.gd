extends RefCounted

const Roster = preload("res://roster.gd")
const ENERGY_MAX = 2
const ROUND_LIMIT = 50
var units: Array[Dictionary] = []
var round_number: int = 1
var cursor: int = 0
var order: Array[int] = []
var history: Array[String] = []
var outcome: String = ""
var last_actor: int = -1

func valid_team(ids: Array[int], levels: Array[int]) -> bool:
	if ids.size() != 4 or levels.size() != 4:
		return false
	var seen: Dictionary = {}
	for i in range(4):
		if ids[i] < 0 or ids[i] >= Roster.HEROES.size() or seen.has(ids[i]) or levels[i] < 1 or levels[i] > 5:
			return false
		seen[ids[i]] = true
	return true

func reset(ids: Array[int] = [0, 1, 2, 3], levels: Array[int] = [1, 1, 1, 1]) -> bool:
	if not valid_team(ids, levels):
		return false
	units.clear()
	history.clear()
	outcome = ""
	last_actor = -1
	round_number = 1
	for i in range(4):
		units.append(Roster.make_unit(Roster.HEROES[ids[i]], 0, i, levels[i]))
	for i in range(4):
		units.append(Roster.make_unit(Roster.ENEMIES[i], 1, i, 1))
	for team in range(2):
		var counts: Dictionary = faction_counts(team)
		for unit in units:
			if unit["team"] != team:
				continue
			var count: int = counts[unit["faction"]]
			if count >= 2:
				var bonus: float = 0.20 if count == 4 else 0.10
				var stat: String = "atk" if unit["faction"] == "Solar" else "def"
				unit[stat] = ceili(int(unit[stat]) * (1.0 + bonus))
	_prepare_round()
	return true

func faction_counts(team: int) -> Dictionary:
	var counts: Dictionary = {"Solar": 0, "Lunar": 0}
	for unit in units:
		if unit["team"] == team:
			counts[unit["faction"]] += 1
	return counts

func _prepare_round() -> void:
	order.clear()
	for i in range(units.size()):
		if units[i]["hp"] > 0:
			order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		if units[a]["speed"] == units[b]["speed"]:
			return a < b
		return units[a]["speed"] > units[b]["speed"])
	cursor = 0

func actor() -> int:
	if not outcome.is_empty() or order.is_empty():
		return -1
	return order[cursor]

func _living(team: int) -> Array[int]:
	var result: Array[int] = []
	for i in range(units.size()):
		if units[i]["team"] == team and units[i]["hp"] > 0:
			result.append(i)
	return result

func _target(source: Dictionary, candidates: Array[int]) -> int:
	var pool: Array[int] = candidates.duplicate()
	if source["role"] != "Assassino":
		var front: Array[int] = []
		for i in pool:
			if units[i]["slot"] < 2:
				front.append(i)
		if not front.is_empty():
			pool = front
	pool.sort_custom(func(a: int, b: int) -> bool:
		if units[a]["hp"] == units[b]["hp"]:
			return a < b
		return units[a]["hp"] < units[b]["hp"])
	return pool[0]

func _damage(target: int, power: int) -> int:
	var victim: Dictionary = units[target]
	var damage: int = maxi(1, power - int(victim["def"]))
	var blocked: int = mini(damage, int(victim["shield"]))
	victim["shield"] -= blocked
	var actual: int = mini(int(victim["hp"]), damage - blocked)
	victim["hp"] -= actual
	return actual

func _weakest_ally(allies: Array[int]) -> int:
	var chosen: int = allies[0]
	for i in allies:
		if float(units[i]["hp"]) / float(units[i]["max_hp"]) < float(units[chosen]["hp"]) / float(units[chosen]["max_hp"]):
			chosen = i
	return chosen

func step() -> bool:
	var a: int = actor()
	if a < 0:
		return false
	last_actor = a
	var source: Dictionary = units[a]
	var enemies: Array[int] = _living(1 - int(source["team"]))
	var allies: Array[int] = _living(int(source["team"]))
	var target: int = _target(source, enemies)
	var heal_target: int = _weakest_ally(allies)
	var use_ultimate: bool = source["energy"] >= ENERGY_MAX
	if source["role"] == "Suporte" and units[heal_target]["hp"] == units[heal_target]["max_hp"]:
		use_ultimate = false
	var report: String
	if use_ultimate:
		source["energy"] = 0
		var detail: String = ""
		match source["role"]:
			"Suporte":
				var friend: Dictionary = units[heal_target]
				var heal: int = mini(int(friend["max_hp"]) - int(friend["hp"]), int(source["atk"]) * 2)
				friend["hp"] += heal
				detail = "%s +%d HP" % [friend["name"], heal]
			"Guardião":
				for i in allies:
					units[i]["shield"] = maxi(int(units[i]["shield"]), int(source["def"]) * 2)
				detail = "escudo para %d aliados" % allies.size()
			"Mago":
				var total: int = 0
				for i in enemies:
					total += _damage(i, roundi(int(source["atk"]) * 1.2))
				detail = "%d de dano em área" % total
			_:
				var damage: int = _damage(target, int(source["atk"]) * 2)
				detail = "%s -%d HP" % [units[target]["name"], damage]
		report = "%s | ULTIMATE %s: %s" % [source["name"], source["ultimate"], detail]
	else:
		var damage: int = _damage(target, int(source["atk"]))
		source["energy"] = mini(ENERGY_MAX, int(source["energy"]) + 1)
		report = "%s atacou %s: %d de dano" % [source["name"], units[target]["name"], damage]
	history.append(report)
	_check_outcome()
	if outcome.is_empty():
		cursor += 1
		while cursor < order.size() and units[order[cursor]]["hp"] <= 0:
			cursor += 1
		if cursor >= order.size():
			if round_number >= ROUND_LIMIT:
				outcome = "Empate"
			else:
				round_number += 1
				_prepare_round()
	return true

func _check_outcome() -> void:
	if _living(0).is_empty():
		outcome = "Derrota"
	elif _living(1).is_empty():
		outcome = "Vitória"
