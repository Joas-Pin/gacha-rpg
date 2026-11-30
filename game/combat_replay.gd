extends RefCounted
# Versioned presentation-only snapshots. Never call Battle.step() when playing.
const Roster = preload("res://roster.gd")
const Endgame = preload("res://endgame.gd")
const VERSION = 1
const FIELDS = ["hp","shield","energy","burn","exposed","weakened","regen"]

static func frame(b: RefCounted) -> Dictionary:
	var state: Array = []
	for u in b.units:
		var row: Array = []
		for key in FIELDS:
			row.append(int(u[key]))
		state.append(row)
	return {"state":state,"round":b.round_number,"order":b.order.duplicate(),"cursor":b.cursor,"actor":b.last_actor,"target":b.last_target,"outcome":b.outcome,"message":"" if b.history.is_empty() else b.history[-1]}

static func integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) == floorf(float(value)) and value >= low and value <= high

static func valid_wave(wave: Variant) -> bool:
	if not wave is Dictionary or not integer(wave.get("version"),VERSION,VERSION) or not integer(wave.get("stage"),1,12) or not integer(wave.get("index"),1,12):
		return false
	if not (wave.get("mode") in Endgame.MODES or wave.get("mode")=="arena") or not wave.get("reward") is String:
		return false
	var mode: String = str(wave["mode"])
	var index: int = int(wave["index"])
	if index > (1 if mode=="arena" else (5 if mode=="survival" else (3 if mode=="boss" else 12))) or int(wave["stage"]) != Endgame.stage_for(mode,index):
		return false
	var units: Variant = wave.get("units")
	var frames: Variant = wave.get("frames")
	if not units is Array or units.size() != 8 or not frames is Array or frames.size() < 2 or frames.size() > 401:
		return false
	for i in range(8):
		var u: Variant = units[i]
		if not u is Dictionary:
			return false
		for field in ["id","name","role","faction","ultimate"]:
			if not u.get(field) is String or str(u[field]).length() > 128:
				return false
		if not integer(u.get("team"),0 if i<4 else 1,0 if i<4 else 1):
			return false
		if not integer(u.get("slot"),i%4,i%4) or not integer(u.get("level"),1,20) or not integer(u.get("max_hp"),1,100000) or not integer(u.get("speed"),1,1000):
			return false
	for n in range(frames.size()):
		var f: Variant = frames[n]
		if not f is Dictionary or not integer(f.get("round"),1,50) or not integer(f.get("actor"),-1,7) or not integer(f.get("target"),-1,7):
			return false
		if not f.get("message") is String or str(f["message"]).length()>512:
			return false
		var order: Variant = f.get("order")
		var states: Variant = f.get("state")
		if not order is Array or order.is_empty() or order.size()>8 or not integer(f.get("cursor"),0,order.size() if f.get("outcome")!="" else order.size()-1) or not states is Array or states.size()!=8:
			return false
		var seen: Array[int] = []
		for id in order:
			if not integer(id,0,7) or seen.has(int(id)):
				return false
			seen.append(int(id))
		for i in range(8):
			var row: Variant = states[i]
			if not row is Array or row.size()!=FIELDS.size():
				return false
			for k in range(FIELDS.size()):
				var maximum: int = int(units[i]["max_hp"]) if k==0 else (100000 if k==1 else (2 if k==2 else 50))
				if not integer(row[k],0,maximum):
					return false
		var outcome: Variant = f.get("outcome")
		if n == frames.size()-1:
			if not outcome in ["Vitória","Derrota","Empate"] or outcome != wave.get("outcome"):
				return false
			var ally_alive: bool = false
			var enemy_alive: bool = false
			for i in range(4):
				ally_alive = ally_alive or int(states[i][0])>0
				enemy_alive = enemy_alive or int(states[i+4][0])>0
			if outcome != ("Derrota" if not ally_alive else ("Vitória" if not enemy_alive else "Empate")):
				return false
		elif outcome != "":
			return false
		if n == 0 and (int(f["actor"]) != -1 or f["message"] != ""):
			return false
		if n > 0 and (int(f["actor"]) < 0 or str(f["message"]).is_empty()):
			return false
	return true

static func valid_bundle(waves: Variant) -> bool:
	if not waves is Array or waves.is_empty() or waves.size()>5:
		return false
	for i in range(waves.size()):
		if not valid_wave(waves[i]):
			return false
		if (waves.size()>1 or waves[i]["mode"]=="survival") and (waves[i]["mode"]!="survival" or int(waves[i]["index"])!=i+1):
			return false
		if i < waves.size()-1 and waves[i]["outcome"]!="Vitória":
			return false
		if i > 0:
			var previous: Dictionary = waves[i-1]["frames"][-1]
			for slot in range(4):
				if waves[i]["units"][slot]["id"] != waves[i-1]["units"][slot]["id"] or int(waves[i]["frames"][0]["state"][slot][0]) != int(previous["state"][slot][0]):
					return false
	return true

static func apply(b: RefCounted, wave: Dictionary, index: int) -> void:
	if index == 0:
		b.units.clear()
		for u in wave["units"]:
			b.units.append(u.duplicate(true))
		b.history.clear()
	var f: Dictionary = wave["frames"][index]
	for i in range(8):
		for k in range(FIELDS.size()):
			b.units[i][FIELDS[k]] = int(f["state"][i][k])
	b.round_number = int(f["round"])
	b.order.clear()
	for id in f["order"]:
		b.order.append(int(id))
	b.cursor = int(f["cursor"])
	b.last_actor = int(f["actor"])
	b.last_target = int(f["target"])
	b.outcome = str(f["outcome"])
	if index > 0:
		b.history.append(str(f["message"]))

# Authoritative recording helper (also used by deterministic test fixtures).
static func record(b: RefCounted, mode: String, index: int, stage: int) -> Dictionary:
	var wave: Dictionary = {"version":VERSION,"mode":mode,"index":index,"stage":stage,"units":b.units.duplicate(true),"frames":[frame(b)]}
	var steps: int = 0
	while b.actor() >= 0 and steps < 400:
		b.step()
		wave["frames"].append(frame(b))
		steps += 1
	wave["outcome"] = b.outcome
	wave["reward"] = ""
	return wave
