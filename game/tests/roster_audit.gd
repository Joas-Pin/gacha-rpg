extends SceneTree
const Battle = preload("res://battle.gd")
const Roster = preload("res://roster.gd")
const SEEDS = 3

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		quit(2)
		return
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	if file == null:
		quit(2)
		return
	file.store_csv_line(PackedStringArray(["composition","stage","tier","wins","losses","draws","turns"]))
	var battle = Battle.new()
	var combinations: int = 0
	var total: int = 0
	var failures: int = 0
	for a in range(9):
		for b in range(a+1,10):
			for c in range(b+1,11):
				for d in range(c+1,12):
					var ids: Array[int] = [a,b,c,d]
					# Canonical order: guard, attacker, assassin, mage, support; ID breaks ties.
					var priority := {"Guardião":0,"Atacante":1,"Assassino":2,"Mago":3,"Suporte":4}
					ids.sort_custom(func(x: int,y: int) -> bool:
						var px: int = priority[Roster.HEROES[x][3]]
						var py: int = priority[Roster.HEROES[y][3]]
						return x < y if px == py else px < py)
					var names := PackedStringArray()
					for id in ids:
						names.append(str(Roster.HEROES[id][0]))
					combinations += 1
					for stage in range(1,13):
						for tier in range(2):
							var level: int = mini(20,stage+3*tier)
							var levels: Array[int] = [level,level,level,level]
							var gear: Array[int] = [tier,tier,tier,tier]
							var ranks: Array[int] = [0,0,0,0]
							var wins: int = 0
							var losses: int = 0
							var draws: int = 0
							var turns: int = 0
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
								total += 1
							file.store_csv_line(PackedStringArray(["+".join(names),str(stage),str(tier),str(wins),str(losses),str(draws),str(turns)]))
	file.close()
	print("Roster audit: ",combinations," combinations; ",total," battles; failures: ",failures)
	quit(0 if combinations == 495 and total == 35640 and failures == 0 else 1)
