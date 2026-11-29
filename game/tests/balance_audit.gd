extends SceneTree
const Battle = preload("res://battle.gd")
const SEEDS = 12
const TEAMS = [
	["starter",[0,1,2,3]],
	["solar",[1,0,5,6]],
	["lunar",[7,4,9,11]],
	["mixed",[10,8,2,11]],
	["aggressive",[0,4,6,11]]
]
var failures: int = 0

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Expected balance CSV path")
		quit(2)
		return
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	if file == null:
		push_error("Cannot open balance output")
		quit(1)
		return
	file.store_csv_line(PackedStringArray(["team","stage","tier","battles","wins","losses","draws","mean_turns","mean_rounds"]))
	var total: int = 0
	var battle = Battle.new()
	for row in TEAMS:
		var ids: Array[int] = []
		ids.assign(row[1])
		for stage in range(1,13):
			for tier in range(2):
				var level: int = mini(20,stage+(3 if tier == 1 else 0))
				var levels: Array[int] = [level,level,level,level]
				var gear: Array[int] = [tier,tier,tier,tier]
				var ranks: Array[int] = [0,0,0,0]
				var wins: int = 0
				var losses: int = 0
				var draws: int = 0
				var turns: int = 0
				var rounds: int = 0
				for seed in range(SEEDS):
					if not battle.reset(ids,levels,stage,gear,ranks,1000+seed):
						failures += 1
						continue
					var count: int = 0
					while battle.actor() >= 0 and count < 400:
						if not battle.step():
							failures += 1
							break
						count += 1
					match battle.outcome:
						"Vitória": wins += 1
						"Derrota": losses += 1
						"Empate": draws += 1
						_: failures += 1
					turns += count
					rounds += battle.round_number
					total += 1
				file.store_csv_line(PackedStringArray([str(row[0]),str(stage),str(tier),str(SEEDS),str(wins),str(losses),str(draws),"%.2f" % (float(turns)/SEEDS),"%.2f" % (float(rounds)/SEEDS)]))
	file.close()
	print("Balance audit: ",total," battles; failures: ",failures)
	quit(0 if failures == 0 and total == 1440 else 1)
