extends SceneTree
const Battle = preload("res://battle.gd")
const Replay = preload("res://combat_replay.gd")
const Endgame = preload("res://endgame.gd")
const Profile = preload("res://profile.gd")
var failures: int = 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func snapshot(p: RefCounted) -> Dictionary:
	return {"gold":p.gold,"gems":p.gems,"stage":p.stage,"cleared":p.cleared,"pity":p.pity,"heroes":p.heroes,"team":p.team,"daily_counts":p.daily_counts,"tutorial_seen":p.tutorial_seen}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	print("Engine fixture started")
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 2 and args.size() != 3:
		quit(2)
		return
	var cases: Dictionary = {}
	for stage in range(1,13):
		for tier in range(2):
			var ids: Array[int] = []
			ids.assign([1,0,2,3] if tier == 0 else [7,0,12,13])
			var lv: int = mini(20,stage+1+5*tier)
			var levels: Array[int] = [lv,lv,lv,lv]
			var gear: Array[int] = [tier,tier,tier,tier]
			for seed in [17,42,2026]:
				var b = Battle.new()
				check(b.reset(ids,levels,stage,gear,[0,0,0,0],seed),"campaign reset")
				var wave: Dictionary = Replay.record(b,"campaign",stage,stage)
				check(Replay.valid_wave(wave),"campaign replay")
				cases["campaign:%d:%d:%d" % [stage,tier,seed]] = wave
	print("Campaign cases: ",cases.size())
	for mode in ["tower","boss","survival"]:
		var count: int = 12 if mode == "tower" else (3 if mode == "boss" else 5)
		for index in range(1,count+1):
			var b = Battle.new()
			var stage: int = Endgame.stage_for(mode,index)
			var carry: Array[int] = []
			if mode == "survival" and index > 1:
				carry.assign([0,100,150,200])
			check(b.reset([1,0,12,13],[20,20,20,20],stage,[5,5,5,5],[1,1,1,1],401,[],Endgame.modifiers(mode,index),carry,[4,8,12,0]),"endgame reset")
			var wave: Dictionary = Replay.record(b,mode,index,stage)
			check(Replay.valid_wave(wave),"endgame replay")
			cases["%s:%d" % [mode,index]] = wave
	print("Campaign and endgame cases: ",cases.size())
	var source = Battle.new()
	check(source.reset([1,0,2,3],[10,10,10,10]),"arena source")
	var allies: Array = source.units.slice(0,4)
	for seed in [17,42,2026]:
		var b = Battle.new()
		check(b.reset_pvp(allies,allies,seed),"arena reset")
		var wave: Dictionary = Replay.record(b,"arena",1,1)
		check(Replay.valid_wave(wave),"arena replay")
		cases["arena:%d" % seed] = wave
	print("All replay cases: ",cases.size())
	var p = Profile.new()
	# Synthetic day, within the save schema bound, prevents UTC rollover differences.
	p.sync_day(99999)
	p.rng.seed = 2026
	p.gems = 4000
	var drops: Array = []
	for i in range(40):
		drops.append(p.summon())
	check(p.upgrade(0,"level"),"profile upgrade")
	check(p.upgrade(1,"gear"),"profile gear")
	var rewards: Array = [p.reward(1,true),p.reward(2,true),p.reward(1,true)]
	p.tutorial_seen = true
	var expected: Dictionary = snapshot(p).duplicate(true)
	print("Economy fixture completed")
	check(p.save(args[1]),"profile save")
	var reopened = Profile.new()
	check(reopened.load_save(args[1]) and snapshot(reopened) == expected,"profile roundtrip")
	if args.size() == 3:
		var previous = Profile.new()
		check(previous.load_save(args[2]) and snapshot(previous) == expected,"other engine save compatibility")
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify({"cases":cases,"profile":expected,"drops":drops,"rewards":rewards}))
	file.close()
	print("Engine qualification: ",cases.size()," replay cases; failures: ",failures)
	quit(1 if failures else 0)
