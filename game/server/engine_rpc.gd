extends SceneTree
const Profile = preload("res://profile.gd")
const Battle = preload("res://battle.gd")
const Endgame = preload("res://endgame.gd")
const Progression = preload("res://progression.gd")
const Replay = preload("res://combat_replay.gd")
const Roster = preload("res://roster.gd")

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 2:
		_reply({"ok":false,"error":"invalid_request"})
		return
	var path: String = args[0]
	var request: Variant = JSON.parse_string(Marshalls.base64_to_utf8(args[1]))
	if not request is Dictionary:
		_reply({"ok":false,"error":"invalid_request"})
		return
	var p = Profile.new()
	var op: String = str(request.get("op",""))
	if op != "create" and not p.load_save(path):
		_reply({"ok":false,"error":"profile_unavailable"})
		return
	var result: Dictionary = {}
	match op:
		"create":
			if FileAccess.file_exists(path):
				_reply({"ok":false,"error":"already_exists"})
				return
		"profile":
			_reply({"ok":true,"profile":_snapshot(p)})
			return
		"summon":
			result = p.summon()
			if result.is_empty():
				_reply({"ok":false,"error":"insufficient_crystals"})
				return
		"summon_multi":
			if p.gems < 10 * Profile.SUMMON_COST:
				_reply({"ok":false,"error":"insufficient_crystals"})
				return
			var drops: Array = []
			for i in range(10):
				drops.append(p.summon())
			result = {"drops":drops}
		"featured_pull":
			var count: int = _number(request.get("count"))
			var featured: int = _number(request.get("featured"))
			var pity: int = _number(request.get("pity"))
			if count not in [1,10] or featured not in [10,11,13] or pity < 0 or pity >= Profile.PITY:
				_reply({"ok":false,"error":"invalid_banner"})
				return
			if p.gems < count * Profile.SUMMON_COST:
				_reply({"ok":false,"error":"insufficient_crystals"})
				return
			var drops: Array = []
			for i in range(count):
				p.gems -= Profile.SUMMON_COST
				pity += 1
				var roll: float = p.rng.randf()
				var rarity: String = "SSR" if pity >= Profile.PITY or roll < 0.05 else ("SR" if roll < 0.30 else "R")
				var pool: Array[int] = Roster.pool_for(rarity)
				var id: int = -1
				if rarity == "SSR":
					pity = 0
					if p.rng.randf() < 0.5:
						id = featured
					else:
						pool.erase(featured)
				if id < 0:
					id = pool[p.rng.randi_range(0,pool.size()-1)]
				var duplicate: bool = p.owns(id)
				if duplicate:
					p.heroes[id]["shards"] = mini(100000,int(p.heroes[id]["shards"])+1)
				else:
					p.heroes[id] = {"level":1,"gear":0,"rank":0,"shards":0}
				p._daily_event("pulls")
				drops.append({"id":id,"duplicate":duplicate,"rarity":rarity})
			result = {"drops":drops,"banner_pity":pity}
		"live_reward":
			var gold: int = _number(request.get("gold"))
			var gems: int = _number(request.get("gems"))
			if gold<0 or gold>1000 or gems<0 or gems>300 or gold+gems==0 or p.gold+gold>100000000 or p.gems+gems>100000000:
				_reply({"ok":false,"error":"invalid_live_reward"})
				return
			p.gold += gold
			p.gems += gems
			result = {"reward":"+%d ouro • +%d cristais" % [gold,gems]}
		"event_battle":
			var stage: int = _number(request.get("stage"))
			if stage<1 or stage>12 or stage>p.stage:
				_reply({"ok":false,"error":"locked_stage"})
				return
			result = _combat(p,"campaign",stage,_number(request.get("seed")),false)
			if result.is_empty():
				_reply({"ok":false,"error":"invalid_battle"})
				return
		"defense_snapshot":
			var ids: Array[int] = _team_ids(request.get("ids"))
			var units: Array = _hero_units(p,ids)
			if units.is_empty():
				_reply({"ok":false,"error":"invalid_formation"})
				return
			result = {"defense":units,"ids":ids}
		"guild_donate":
			if p.gold < 100:
				_reply({"ok":false,"error":"insufficient_gold"})
				return
			p.gold -= 100
			result = {"reward":"100 ouro • +100 contribuição"}
		"arena_battle":
			var left: Array = _hero_units(p,p.team)
			var right: Variant = request.get("defense")
			var b = Battle.new()
			if not right is Array or not b.reset_pvp(left,right,_number(request.get("seed"))):
				_reply({"ok":false,"error":"invalid_battle"})
				return
			var wave: Dictionary = Replay.record(b,"arena",1,1)
			if b.outcome.is_empty():
				_reply({"ok":false,"error":"invalid_battle"})
				return
			result = {"outcome":b.outcome,"history":b.history,"mode":"arena","stage":1,"waves":[wave]}
		"upgrade":
			var id: int = _number(request.get("id"))
			var kind: String = str(request.get("kind",""))
			if not p.upgrade(id,kind):
				_reply({"ok":false,"error":"invalid_upgrade"})
				return
		"formation":
			var raw: Variant = request.get("ids")
			var ids: Array[int] = []
			if raw is Array and raw.size() == 4:
				for id in raw:
					ids.append(_number(id))
			if not p.set_team(ids):
				_reply({"ok":false,"error":"invalid_formation"})
				return
		"equip":
			var hero: int = _number(request.get("id"))
			var raw_relic: Variant = request.get("relic")
			var relic: int = -2
			if (raw_relic is int or raw_relic is float) and raw_relic == -1:
				relic = -1
			else:
				relic = _number(raw_relic)
				if relic < 0:
					relic = -2
			if not p.equip(hero,relic):
				_reply({"ok":false,"error":"invalid_relic"})
				return
		"claim_daily":
			if _number(request.get("day")) != Progression.day() or not p.claim_daily(_number(request.get("index"))):
				_reply({"ok":false,"error":"invalid_daily_claim"})
				return
		"claim_achievement":
			if not p.claim_achievement(_number(request.get("index"))):
				_reply({"ok":false,"error":"invalid_achievement_claim"})
				return
		"battle", "challenge":
			var mode: String = "campaign" if op == "battle" else str(request.get("mode",""))
			var index: int = _number(request.get("stage" if op == "battle" else "index"))
			if mode not in Endgame.MODES or (op == "challenge" and mode == "campaign") or (mode == "survival" and index != 1) or not p.can_challenge(mode,index):
				_reply({"ok":false,"error":"locked_stage" if op=="battle" else "locked_challenge"})
				return
			result = _combat(p,mode,index,_number(request.get("seed")))
			if result.is_empty():
				_reply({"ok":false,"error":"invalid_battle"})
				return
		_:
			_reply({"ok":false,"error":"unknown_action"})
			return
	if not p.save(path):
		_reply({"ok":false,"error":"save_failed"})
		return
	_reply({"ok":true,"profile":_snapshot(p),"result":result})

func _combat(p: RefCounted, mode: String, index: int, seed_value: int, grant: bool = true) -> Dictionary:
	var waves: Array = []
	var carry: Array[int] = []
	var last: Dictionary = {}
	var history: Array[String] = []
	var rewards: Array[String] = []
	var first: int = index
	var final: int = Endgame.WAVES if mode == "survival" else index
	for wave_index in range(first,final+1):
		var stage: int = Endgame.stage_for(mode,wave_index)
		var lv: Array[int] = []
		var gear: Array[int] = []
		var ranks: Array[int] = []
		var relics: Array[Dictionary] = []
		var bonds: Array[int] = []
		for id in p.team:
			lv.append(p.heroes[id]["level"])
			gear.append(p.heroes[id]["gear"])
			ranks.append(p.heroes[id]["rank"])
			relics.append(p.relic_bonus(id))
			bonds.append(p.affinity_shield(id,p.team))
		var b = Battle.new()
		if not b.reset(p.team,lv,stage,gear,ranks,seed_value+wave_index,relics,Endgame.modifiers(mode,wave_index),carry,bonds):
			return {}
		last = Replay.record(b,mode,wave_index,stage)
		if b.outcome.is_empty():
			return {}
		var won: bool = b.outcome == "Vitória"
		var reward: String = "Evento • " + ("progresso confirmado" if won else "sem progresso")
		if grant:
			reward = p.reward(stage,won) if mode=="campaign" else p.reward_endgame(mode,wave_index,won)
			p.record_battle(stage,b.outcome,b.history.size(),mode,wave_index)
			if won:
				p.gain_affinity(p.team)
		last["reward"] = reward
		waves.append(last)
		rewards.append(reward)
		history.assign(b.history)
		if not won:
			break
		carry.clear()
		for i in range(4):
			carry.append(int(b.units[i]["hp"]))
	return {"outcome":last["outcome"],"history":history,"reward":" | ".join(rewards),"stage":last["stage"],"mode":mode,"waves":waves}

func _team_ids(raw: Variant) -> Array[int]:
	var ids: Array[int] = []
	if raw is Array and raw.size()==4:
		for id in raw:
			ids.append(_number(id))
	return ids

func _hero_units(p: RefCounted,ids: Array[int]) -> Array:
	if ids.size()!=4:
		return []
	var lv: Array[int] = []
	var gear: Array[int] = []
	var ranks: Array[int] = []
	var relics: Array[Dictionary] = []
	var bonds: Array[int] = []
	for id in ids:
		if not p.owns(id):
			return []
		lv.append(p.heroes[id]["level"])
		gear.append(p.heroes[id]["gear"])
		ranks.append(p.heroes[id]["rank"])
		relics.append(p.relic_bonus(id))
		bonds.append(p.affinity_shield(id,ids))
	var model = Battle.new()
	if not model.reset(ids,lv,1,gear,ranks,42,relics,{},[],bonds):
		return []
	return model.units.slice(0,4)

func _number(value: Variant) -> int:
	if (value is int or value is float) and value >= 0 and value <= 2147483647 and float(value) == floorf(float(value)):
		return int(value)
	return -1

func _snapshot(p: RefCounted) -> Dictionary:
	p.sync_day()
	return {"gold":p.gold,"gems":p.gems,"pity":p.pity,"stage":p.stage,"cleared":p.cleared,"heroes":p.heroes,"team":p.team,"daily_day":p.daily_day,"daily_counts":p.daily_counts,"daily_claimed":p.daily_claimed,"achievements":p.achievements,"equipped":p.equipped,"records":p.records,"totals":p.totals,"affinity":p.affinity,"tower_best":p.tower_best,"survival_best":p.survival_best,"boss_claims":p.boss_claims}

func _reply(data: Dictionary) -> void:
	print("RPC_RESULT:" + JSON.stringify(data))
	quit(0)
