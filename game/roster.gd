extends RefCounted

# id, name, faction, role, HP, ATK, DEF, speed, Ultimate
const HEROES = [
	["astra", "Astra", "Solar", "Atacante", 105, 27, 6, 17, "Lança solar"],
	["kael", "Kael", "Solar", "Guardião", 145, 19, 12, 10, "Bastião"],
	["lyra", "Lyra", "Lunar", "Suporte", 90, 23, 4, 20, "Luz vital"],
	["rune", "Rune", "Lunar", "Mago", 110, 24, 8, 13, "Eclipse"],
	["nyx", "Nyx", "Lunar", "Assassino", 88, 28, 4, 21, "Golpe das sombras"],
	["sol", "Sol", "Solar", "Suporte", 105, 20, 7, 15, "Renovação"],
	["iris", "Iris", "Solar", "Mago", 95, 26, 5, 16, "Chuva de luz"],
	["orion", "Orion", "Lunar", "Guardião", 155, 18, 13, 9, "Muralha lunar"],
	["vesta", "Vesta", "Solar", "Atacante", 115, 29, 7, 14, "Coração em chamas"],
	["selene", "Selene", "Lunar", "Suporte", 100, 24, 6, 16, "Maré prateada"],
	["helios", "Helios", "Solar", "Guardião", 165, 20, 14, 8, "Aurora invicta"],
	["umbra", "Umbra", "Lunar", "Mago", 98, 31, 5, 19, "Noite eterna"],
	["aurel","Aurel","Solar","Assassino",92,27,5,20,"Alvorada cortante"],
	["seraphine","Seraphine","Lunar","Atacante",120,29,8,15,"Crescente absoluto"],
]
const RARITY = ["R", "R", "R", "R", "SR", "SR", "SR", "SR", "SR", "SR", "SSR", "SSR","SR","SSR"]
const FEATURED = [0,4,10,11,12,13]
const PAIRS = [[0,1,"Astra+Kael"],[2,3,"Lyra+Rune"],[4,11,"Nyx+Umbra"],[8,5,"Vesta+Sol"],[0,12,"Astra+Aurel"],[7,13,"Orion+Seraphine"]]

static func pool_for(rarity: String) -> Array[int]:
	var pool: Array[int] = []
	for id in range(HEROES.size()):
		if RARITY[id] == rarity:
			pool.append(id)
	return pool

static func pair_capacity() -> int:
	return floori(float(HEROES.size()*(HEROES.size()-1))/2.0)

const ENEMIES = [
	["sentinel", "Sentinela", "Solar", "Guardião", 125, 21, 9, 11, "Fortaleza"],
	["specter", "Espectro", "Lunar", "Assassino", 85, 24, 4, 18, "Emboscada"],
	["watcher", "Vigia", "Lunar", "Suporte", 110, 20, 7, 14, "Restauração"],
	["herald", "Arauto", "Solar", "Mago", 95, 25, 5, 15, "Tempestade"],
]

static func make_unit(row: Array, team: int, slot: int, level: int) -> Dictionary:
	var factor: float = 1.0 + 0.10 * (level - 1)
	var hp: int = roundi(int(row[4]) * factor)
	return {"id": row[0], "name": row[1], "faction": row[2], "role": row[3], "team": team, "slot": slot, "level": level, "hp": hp, "max_hp": hp, "atk": roundi(int(row[5]) * factor), "def": roundi(int(row[6]) * factor), "speed": int(row[7]), "energy": 0, "shield": 0, "ultimate": row[8], "burn": 0, "exposed": 0, "weakened": 0, "regen": 0}
