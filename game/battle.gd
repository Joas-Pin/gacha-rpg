extends RefCounted

const Roster = preload("res://roster.gd")
const ENERGY_MAX = 2
const ROUND_LIMIT = 50
# Stage 1 is onboarding. Region boundaries introduce deliberate difficulty steps.
const ENEMY_HP = [1.0,1.03,1.06,1.12,1.10,1.13,1.16,1.23,1.20,1.24,1.28,1.30]
const ENEMY_ATK = [1.0,1.02,1.05,1.10,1.09,1.12,1.16,1.21,1.20,1.24,1.28,1.29]

static func faction_bonus(count: int) -> int:
	return 20 if count == 4 else (15 if count == 3 else (10 if count == 2 else 0))
var units: Array[Dictionary] = []
var round_number: int = 1
var cursor: int = 0
var order: Array[int] = []
var history: Array[String] = []
var outcome: String = ""
var last_actor: int = -1
var last_target: int = -1
var rng := RandomNumberGenerator.new()
var pvp: bool = false
var tie_side: int = 0

func valid_team(ids: Array[int], levels: Array[int]) -> bool:
	if ids.size() != 4 or levels.size() != 4:
		return false
	var seen: Dictionary = {}
	for i in range(4):
		if ids[i] < 0 or ids[i] >= Roster.HEROES.size() or seen.has(ids[i]) or levels[i] < 1 or levels[i] > 20:
			return false
		seen[ids[i]] = true
	return true

func reset(ids: Array[int] = [0, 1, 2, 3], levels: Array[int] = [1, 1, 1, 1], stage: int = 1, gear: Array[int] = [0, 0, 0, 0], ranks: Array[int] = [0, 0, 0, 0], seed_value: int = 42, relics: Array[Dictionary] = [], modifiers: Dictionary = {}, carry: Array[int] = [], bonds: Array[int] = []) -> bool:
	if not valid_team(ids, levels) or gear.size() != 4 or ranks.size() != 4 or stage < 1 or stage > 12:
		return false
	if not carry.is_empty() and (carry.size() != 4 or carry.max() <= 0):
		return false
	pvp = false
	units.clear()
	history.clear()
	outcome = ""
	last_actor = -1
	last_target = -1
	rng.seed = seed_value
	round_number = 1
	for i in range(4):
		var hero: Dictionary = Roster.make_unit(Roster.HEROES[ids[i]], 0, i, levels[i])
		hero["atk"] += clampi(gear[i], 0, 5) * 3 + clampi(ranks[i], 0, 3) * 2
		hero["def"] += clampi(gear[i], 0, 5)
		hero["max_hp"] += clampi(ranks[i], 0, 3) * 12
		if relics.size() == 4:
			hero["max_hp"] += clampi(int(relics[i].get("hp",0)),0,45)
			hero["atk"] += clampi(int(relics[i].get("atk",0)),0,8)
			hero["def"] += clampi(int(relics[i].get("def",0)),0,4)
		hero["hp"] = hero["max_hp"]
		units.append(hero)
	for i in range(4):
		var enemy: Dictionary = Roster.make_unit(Roster.ENEMIES[i], 1, i, stage)
		enemy["max_hp"] = roundi(enemy["max_hp"] * ENEMY_HP[stage-1])
		enemy["hp"] = enemy["max_hp"]
		enemy["atk"] = roundi(enemy["atk"] * ENEMY_ATK[stage-1])
		if stage % 4 == 0 and i == 0:
			var boss_index: int = int(stage / 4) - 1
			enemy["id"] = ["boss_solar","boss_lunar","boss_eclipse"][boss_index]
			enemy["name"] = ["Chefe: Arconte Solar","Chefe: Guardião Lunar","Chefe: Senhor do Eclipse"][boss_index]
			enemy["ultimate"] = ["Coroa do meio-dia","Muralha da lua","Eclipse final"][boss_index]
			enemy["max_hp"] += 35 + (stage-4)*4
			if stage >= 8:
				enemy["energy"] = 1
			enemy["hp"] = enemy["max_hp"]
		var variant: String = str(modifiers.get("variant",""))
		if i == 2 and variant == "astral_keeper":
			enemy["variant"] = variant
			enemy["name"] = "Custódio Astral"
			enemy["ultimate"] = "Voto das estrelas"
		elif i == 3 and variant == "eclipse_echo":
			enemy["variant"] = variant
			enemy["name"] = "Eco do Eclipse"
			enemy["ultimate"] = "Ruptura estelar"
		units.append(enemy)
	for team in range(2):
		var counts: Dictionary = faction_counts(team)
		for unit in units:
			if unit["team"] != team:
				continue
			var count: int = counts[unit["faction"]]
			if count >= 2:
				var bonus: float = float(faction_bonus(count))/100.0
				var stat: String = "atk" if unit["faction"] == "Solar" else "def"
				unit[stat] = ceili(int(unit[stat]) * (1.0 + bonus))
	# Guarding the front is more effective; casters benefit from a rear position.
	for unit in units:
		if unit["role"] == "Guardião" and unit["slot"] < 2:
			unit["def"] = ceili(int(unit["def"])*1.15)
		elif unit["role"] in ["Mago","Suporte"] and unit["slot"] >= 2:
			unit["atk"] = ceili(int(unit["atk"])*1.05)
	_apply_pairs()
	for i in range(4):
		if bonds.size() == 4:
			units[i]["shield"] += clampi(bonds[i],0,12)
		if carry.size() == 4:
			units[i]["hp"] = clampi(carry[i],0,units[i]["max_hp"])
	for i in range(4,8):
		units[i]["max_hp"] = roundi(int(units[i]["max_hp"])*clampf(float(modifiers.get("hp",1.0)),0.5,2.0))
		units[i]["hp"] = units[i]["max_hp"]
		units[i]["atk"] = roundi(int(units[i]["atk"])*clampf(float(modifiers.get("atk",1.0)),0.5,2.0))
	_prepare_round()
	return true

# Both sides are server-built hero snapshots, already carrying identical
# faction, equipment, affinity and pair rules. No campaign enemy multipliers.
func reset_pvp(left: Array, right: Array, seed_value: int) -> bool:
	if left.size()!=4 or right.size()!=4:
		return false
	units.clear()
	for side in range(2):
		var source: Array = left if side==0 else right
		for i in range(4):
			var u: Dictionary = source[i].duplicate(true)
			u["team"] = side
			u["slot"] = i
			units.append(u)
	history.clear()
	outcome = ""
	last_actor = -1
	last_target = -1
	round_number = 1
	rng.seed = seed_value
	pvp = true
	tie_side = seed_value % 2
	_prepare_round()
	return true

func _apply_pairs() -> void:
	var present: Dictionary = {}
	for i in range(4):
		present[units[i]["id"]] = i
	if present.has("astra") and present.has("kael"):
		units[present["kael"]]["shield"] = 15
	if present.has("lyra") and present.has("rune"):
		units[present["rune"]]["shield"] = 10
	if present.has("nyx") and present.has("umbra"):
		units[present["nyx"]]["energy"] = 1
	if present.has("vesta") and present.has("sol"):
		units[present["vesta"]]["regen"] = 2
	if present.has("astra") and present.has("aurel"):
		units[present["aurel"]]["energy"] = 1
	if present.has("orion") and present.has("seraphine"):
		units[present["seraphine"]]["shield"] += 12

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
			if pvp and units[a]["team"] != units[b]["team"]:
				return int(units[a]["team"]) == (tie_side+round_number)%2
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
	else:
		var rear: Array[int] = []
		for i in pool:
			if units[i]["slot"] >= 2:
				rear.append(i)
		if not rear.is_empty():
			pool = rear
	pool.sort_custom(func(a: int, b: int) -> bool:
		if units[a]["hp"] == units[b]["hp"]:
			return a < b
		return units[a]["hp"] < units[b]["hp"])
	return pool[0]

func _damage(target: int, power: int) -> int:
	var victim: Dictionary = units[target]
	var defense: int = int(victim["def"])
	if victim["exposed"] > 0:
		defense = roundi(defense * 0.6)
	var damage: int = maxi(1, power - defense)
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
	last_target = -1
	var source: Dictionary = units[a]
	if source["burn"] > 0:
		source["burn"] -= 1
		source["hp"] = maxi(0, int(source["hp"]) - 6)
	if source["regen"] > 0:
		source["regen"] -= 1
		if source["hp"] > 0:
			source["hp"] = mini(int(source["max_hp"]), int(source["hp"]) + 6)
	if source["hp"] <= 0:
		history.append("%s caiu por queimadura" % source["name"])
		_finish_turn()
		return true
	var power: int = int(source["atk"])
	if source["weakened"] > 0:
		power = maxi(1, roundi(power * 0.75))
		source["weakened"] -= 1
	var enemies: Array[int] = _living(1 - int(source["team"]))
	var allies: Array[int] = _living(int(source["team"]))
	var target: int = _target(source, enemies)
	last_target = target
	var heal_target: int = _weakest_ally(allies)
	var use_ultimate: bool = source["energy"] >= ENERGY_MAX
	if source["role"] == "Suporte" and units[heal_target]["hp"] == units[heal_target]["max_hp"]:
		use_ultimate = false
	var report: String
	if use_ultimate:
		source["energy"] = 0
		var detail: String = _ultimate(source, power, target, heal_target, allies, enemies)
		report = "%s | ULTIMATE %s: %s" % [source["name"], source["ultimate"], detail]
	else:
		var critical: bool = rng.randf() < (0.15 if source["role"] == "Assassino" else 0.10)
		var damage: int = _damage(target, roundi(power * (1.5 if critical else 1.0)))
		source["energy"] = mini(ENERGY_MAX, int(source["energy"]) + 1)
		report = "%s atacou %s: %d de dano%s" % [source["name"], units[target]["name"], damage, " CRÍTICO" if critical else ""]
	if source["exposed"] > 0:
		source["exposed"] -= 1
	history.append(report)
	_finish_turn()
	return true

func _status(target: int, key: String, duration: int) -> void:
	if units[target]["hp"] > 0 and rng.randf() < 0.85:
		units[target][key] = maxi(int(units[target][key]), duration)

func _ultimate(source: Dictionary, power: int, target: int, heal_target: int, allies: Array[int], enemies: Array[int]) -> String:
	match str(source.get("variant","")):
		"astral_keeper":
			var total: int = 0
			for i in allies:
				var heal: int = mini(int(units[i]["max_hp"])-int(units[i]["hp"]),roundi(power*0.55))
				units[i]["hp"] += heal
				total += heal
			return "%d HP restaurados pela constelação" % total
		"eclipse_echo":
			var hit: int = _damage(target,roundi(power*1.75))
			_status(target,"exposed",2)
			return "%d dano; exposição possível" % hit
	match source["id"]:
		"boss_solar":
			var total: int = 0
			for i in enemies:
				total += _damage(i,roundi(power*1.10))
			return "%d dano solar em área" % total
		"boss_lunar":
			for i in allies:
				units[i]["shield"] = maxi(int(units[i]["shield"]),int(source["def"]) * 3)
			return "barreira lunar"
		"boss_eclipse":
			var total: int = 0
			for i in enemies:
				total += _damage(i,roundi(power*1.10))
				_status(i,"weakened",2)
			return "%d dano e enfraquecimento possível" % total
		"astra":
			var hit: int = _damage(target, power * 2)
			_status(target, "exposed", 2)
			return "%d dano; exposição possível" % hit
		"nyx":
			return "%d dano de execução" % _damage(target, roundi(power * (2.5 if units[target]["hp"] * 2 < units[target]["max_hp"] else 1.8)))
		"aurel":
			var hit: int = _damage(target,roundi(power*1.9))
			_status(target,"weakened",2)
			return "%d dano de emboscada; enfraquecimento possível" % hit
		"seraphine":
			var total: int = _damage(target,roundi(power*1.65))
			for i in enemies:
				if i != target:
					total += _damage(i,roundi(power*0.45))
			return "%d dano de crescente" % total
		"vesta":
			var hit: int = _damage(target, roundi(power * 1.7))
			_status(target, "burn", 3)
			return "%d dano; queimadura possível" % hit
		"rune", "umbra", "iris":
			var total: int = 0
			var multiplier: float = 1.2 if source["id"] == "rune" else 1.1
			var effect: String = "weakened" if source["id"] == "rune" else ("burn" if source["id"] == "umbra" else "exposed")
			for i in enemies:
				total += _damage(i, roundi(power * multiplier))
				_status(i, effect, 2)
			return "%d dano em área e efeito possível" % total
		"sol", "selene":
			var total: int = 0
			for i in allies:
				var heal: int = mini(int(units[i]["max_hp"]) - int(units[i]["hp"]), power)
				units[i]["hp"] += heal
				total += heal
				if source["id"] == "sol":
					units[i]["regen"] = 2
				else:
					units[i]["burn"] = 0
					units[i]["weakened"] = 0
			return "%d HP para equipe" % total
		"orion", "helios":
			for i in allies:
				var amount: int = int(source["def"]) * (3 if units[i]["slot"] < 2 else 2)
				units[i]["shield"] = maxi(int(units[i]["shield"]), amount)
				if source["id"] == "helios":
					units[i]["regen"] = 2
			return "proteção da equipe"
	match source["role"]:
		"Suporte":
			var friend: Dictionary = units[heal_target]
			var heal: int = mini(int(friend["max_hp"]) - int(friend["hp"]), power * 2)
			friend["hp"] += heal
			return "%s +%d HP" % [friend["name"], heal]
		"Guardião":
			for i in allies:
				units[i]["shield"] = maxi(int(units[i]["shield"]), int(source["def"]) * 2)
			return "escudo para %d aliados" % allies.size()
		"Mago":
			var total: int = 0
			for i in enemies:
				total += _damage(i, roundi(power * 1.2))
			return "%d de dano em área" % total
		_:
			return "%d dano concentrado" % _damage(target, power * 2)

func _finish_turn() -> void:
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

func _check_outcome() -> void:
	if _living(0).is_empty():
		outcome = "Derrota"
	elif _living(1).is_empty():
		outcome = "Vitória"
