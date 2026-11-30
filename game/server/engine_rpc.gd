extends SceneTree
const Profile = preload("res://profile.gd")
const Battle = preload("res://battle.gd")
const Endgame = preload("res://endgame.gd")
const Progression = preload("res://progression.gd")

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
		"battle":
			var stage: int = _number(request.get("stage"))
			if stage < 1 or stage > p.stage:
				_reply({"ok":false,"error":"locked_stage"})
				return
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
			if not b.reset(p.team, lv, stage, gear, ranks, _number(request.get("seed")),relics,Endgame.modifiers("campaign",stage),[],bonds):
				_reply({"ok":false,"error":"invalid_battle"})
				return
			var steps: int = 0
			while b.actor() >= 0 and steps < 400:
				b.step()
				steps += 1
			if b.outcome.is_empty():
				_reply({"ok":false,"error":"invalid_battle"})
				return
			var reward: String = p.reward(stage,b.outcome == "Vitória")
			p.record_battle(stage,b.outcome,b.history.size(),"campaign",stage)
			if b.outcome == "Vitória":
				p.gain_affinity(p.team)
			result = {"outcome":b.outcome,"history":b.history,"reward":reward,"stage":stage}
		_:
			_reply({"ok":false,"error":"unknown_action"})
			return
	if not p.save(path):
		_reply({"ok":false,"error":"save_failed"})
		return
	_reply({"ok":true,"profile":_snapshot(p),"result":result})

func _number(value: Variant) -> int:
	if (value is int or value is float) and value >= 0 and value <= 2147483647 and float(value) == floorf(float(value)):
		return int(value)
	return -1

func _snapshot(p: RefCounted) -> Dictionary:
	p.sync_day()
	return {"gold":p.gold,"gems":p.gems,"pity":p.pity,"stage":p.stage,"cleared":p.cleared,"heroes":p.heroes,"team":p.team,"daily_day":p.daily_day,"daily_counts":p.daily_counts,"daily_claimed":p.daily_claimed,"achievements":p.achievements,"equipped":p.equipped,"records":p.records,"totals":p.totals,"affinity":p.affinity}

func _reply(data: Dictionary) -> void:
	print("RPC_RESULT:" + JSON.stringify(data))
	quit(0)
