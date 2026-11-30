extends RefCounted
const TOWER_MAX = 12
const WAVES = 5
const BOSS_STAGES = [4,8,12]
const MODES = ["campaign","tower","survival","boss"]

static func unlocked(mode: String, cleared: int) -> bool:
	match mode:
		"tower": return cleared >= 8
		"survival": return cleared >= 12
		"boss": return cleared >= 4
		"campaign": return true
	return false

static func stage_for(mode: String, index: int) -> int:
	match mode:
		"tower": return [7,8,9,10,11,11,11,11,11,11,11,12][clampi(index-1,0,11)]
		"survival": return [5,7,8,11,12][clampi(index-1,0,4)]
		"boss": return BOSS_STAGES[clampi(index-1,0,2)]
	return clampi(index,1,12)

static func modifiers(mode: String, index: int) -> Dictionary:
	match mode:
		"tower": return {"hp":1.0+0.026*index,"atk":1.0+0.018*index,"variant":"eclipse_echo" if index >= 10 else ("astral_keeper" if index >= 7 else "")}
		"survival": return {"hp":0.82+0.035*index,"atk":0.80+0.035*index}
		"boss": return {"hp":1.20,"atk":1.12}
	return {"hp":1.0,"atk":1.0}

static func title(mode: String, index: int) -> String:
	match mode:
		"arena": return "Arena competitiva"
		"tower": return "Torre • andar %d" % index
		"survival": return "Sobrevivência • onda %d/%d" % [index,WAVES]
		"boss": return ["Provação Solar","Provação Lunar","Provação do Eclipse"][clampi(index-1,0,2)]
	return "Fase %d" % index

static func pair_key(a: int,b: int) -> String:
	return "%d:%d" % [mini(a,b),maxi(a,b)]
