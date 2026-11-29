extends RefCounted

var units: Array[Dictionary] = []
var round_number: int = 1
var cursor: int = 0
var order: Array[int] = []
var history: Array[String] = []
var outcome: String = ""

func reset() -> void:
	units.clear()
	history.clear()
	outcome = ""
	round_number = 1
	var roster: Array = [
		["Astra", 0, 105, 27, 6, 17],
		["Kael", 0, 145, 19, 12, 10],
		["Lyra", 0, 90, 23, 4, 20],
		["Rune", 0, 110, 24, 8, 13],
		["Sentinela", 1, 125, 21, 9, 11],
		["Espectro", 1, 85, 24, 4, 18],
		["Vigia", 1, 110, 20, 7, 14],
		["Arauto", 1, 95, 25, 5, 15]
	]
	for row in roster:
		units.append({"name": row[0], "team": row[1], "hp": row[2], "max_hp": row[2], "atk": row[3], "def": row[4], "speed": row[5], "energy": 0})
	_prepare_round()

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

func targets() -> Array[int]:
	var result: Array[int] = []
	var a: int = actor()
	if a < 0:
		return result
	for i in range(units.size()):
		if units[i]["team"] != units[a]["team"] and units[i]["hp"] > 0:
			result.append(i)
	return result

func act(target: int, skill: bool = false) -> bool:
	var a: int = actor()
	if a < 0 or not targets().has(target):
		return false
	var source: Dictionary = units[a]
	var victim: Dictionary = units[target]
	if skill and source["energy"] < 2:
		return false
	var power: int = int(source["atk"]) * (2 if skill else 1)
	var damage: int = maxi(1, power - int(victim["def"]))
	victim["hp"] = maxi(0, int(victim["hp"]) - damage)
	source["energy"] = 0 if skill else mini(2, int(source["energy"]) + 1)
	history.append("%s %s %s: %d de dano" % [source["name"], "atingiu com poder" if skill else "atacou", victim["name"], damage])
	_check_outcome()
	if outcome.is_empty():
		cursor += 1
		while cursor < order.size() and units[order[cursor]]["hp"] <= 0:
			cursor += 1
		if cursor >= order.size():
			round_number += 1
			_prepare_round()
	return true

func _check_outcome() -> void:
	var alive: Array[int] = [0, 0]
	for unit in units:
		if unit["hp"] > 0:
			alive[int(unit["team"])] += 1
	if alive[0] == 0:
		outcome = "Derrota"
	elif alive[1] == 0:
		outcome = "Vitória"

func enemy_act() -> bool:
	var a: int = actor()
	if a < 0 or units[a]["team"] != 1:
		return false
	var candidates: Array[int] = targets()
	candidates.sort_custom(func(x: int, y: int) -> bool:
		if units[x]["hp"] == units[y]["hp"]:
			return x < y
		return units[x]["hp"] < units[y]["hp"])
	return act(candidates[0], units[a]["energy"] >= 2)
