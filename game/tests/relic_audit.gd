extends SceneTree
const Battle = preload("res://battle.gd")
const Endgame = preload("res://endgame.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_csv_line(PackedStringArray(["mode","index","relics","wins","losses","draws","tier"]))
	var model = Battle.new()
	var team: Array[int] = [1,0,2,3]
	var relics: Array[Dictionary] = [{"hp":36,"atk":0,"def":3},{"hp":0,"atk":7,"def":0},{"hp":18,"atk":0,"def":2},{"hp":45,"atk":8,"def":4}]
	var total: int = 0
	for tier in range(2):
		var level: int = 15 if tier == 0 else 20
		var upgrade: int = 2 if tier == 0 else 5
		var levels: Array[int] = [level,level,level,level]
		var gear: Array[int] = [upgrade,upgrade,upgrade,upgrade]
		for mode in ["tower","boss","campaign"]:
			var maximum: int = 3 if mode == "boss" else 12
			for index in range(1,maximum+1):
				for equipped in range(2):
					var wins: int = 0
					var losses: int = 0
					var draws: int = 0
					for seed in range(12):
						var items: Array[Dictionary] = []
						if equipped == 1:
							items.assign(relics)
						if not model.reset(team,levels,Endgame.stage_for(mode,index),gear,[0,0,0,0],1000+seed,items,Endgame.modifiers(mode,index)):
							quit(1)
							return
						var turns: int = 0
						while model.actor() >= 0 and turns < 400:
							if not model.step():
								quit(1)
								return
							turns += 1
						match model.outcome:
							"Vitória": wins += 1
							"Derrota": losses += 1
							"Empate": draws += 1
							_: 
								quit(1)
								return
						total += 1
					file.store_csv_line(PackedStringArray([mode,str(index),str(equipped),str(wins),str(losses),str(draws),str(tier)]))
	file.close()
	print("Relic audit: ",total," battles")
	quit(0 if total == 1296 else 1)
