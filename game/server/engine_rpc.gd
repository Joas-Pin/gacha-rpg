extends SceneTree
const Profile = preload("res://profile.gd")
const Battle = preload("res://battle.gd")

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
		"battle":
			var stage: int = _number(request.get("stage"))
			if stage < 1 or stage > p.stage:
				_reply({"ok":false,"error":"locked_stage"})
				return
			var lv: Array[int] = []
			var gear: Array[int] = []
			var ranks: Array[int] = []
			for id in p.team:
				lv.append(p.heroes[id]["level"])
				gear.append(p.heroes[id]["gear"])
				ranks.append(p.heroes[id]["rank"])
			var b = Battle.new()
			if not b.reset(p.team, lv, stage, gear, ranks, _number(request.get("seed"))):
				_reply({"ok":false,"error":"invalid_battle"})
				return
			var steps: int = 0
			while b.actor() >= 0 and steps < 400:
				b.step()
				steps += 1
			result = {"outcome":b.outcome,"history":b.history,"reward":p.reward(stage,b.outcome == "Vitória")}
		_:
			_reply({"ok":false,"error":"unknown_action"})
			return
	if not p.save(path + ".tmp") or DirAccess.rename_absolute(path + ".tmp", path) != OK:
		_reply({"ok":false,"error":"save_failed"})
		return
	_reply({"ok":true,"profile":_snapshot(p),"result":result})

func _number(value: Variant) -> int:
	if (value is int or value is float) and value >= 0 and value <= 2147483647 and float(value) == floorf(float(value)):
		return int(value)
	return -1

func _snapshot(p: RefCounted) -> Dictionary:
	return {"gold":p.gold,"gems":p.gems,"pity":p.pity,"stage":p.stage,"cleared":p.cleared,"heroes":p.heroes,"team":p.team}

func _reply(data: Dictionary) -> void:
	print("RPC_RESULT:" + JSON.stringify(data))
	quit(0)
