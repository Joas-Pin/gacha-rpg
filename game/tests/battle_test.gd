extends SceneTree
const Battle = preload("res://battle.gd")
var failures: int = 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func simulate(battle: RefCounted) -> Array[String]:
	var steps: int = 0
	while battle.actor() >= 0 and steps < 400:
		check(battle.step(), "Automatic action succeeds")
		for unit in battle.units:
			check(unit["hp"] >= 0 and unit["hp"] <= unit["max_hp"], "HP bounds")
			check(unit["energy"] >= 0 and unit["energy"] <= 2, "Energy bounds")
			check(unit["shield"] >= 0, "Shield nonnegative")
		steps += 1
	check(not battle.outcome.is_empty(), "Battle terminates")
	check(not battle.step(), "No turns after end")
	return battle.history.duplicate()

func _initialize() -> void:
	var battle = Battle.new()
	check(battle.reset(), "Default valid")
	check(battle.units.size() == 8, "Eight combatants")
	check(battle.actor() == 2, "Fastest acts first")
	check(not battle.reset([0, 0, 2, 3]), "Duplicate rejected")
	check(not battle.reset([0, 1, 2, 3], [0, 1, 1, 1]), "Invalid level rejected")
	check(battle.units[0]["atk"] == 30, "Two Solar allies increase attack")
	check(battle.units[2]["def"] == 5, "Two Lunar allies increase defense")
	check(battle.step(), "First action automatic")
	check(battle.units[2]["energy"] == 1, "Energy gained")
	check(battle.units[5]["hp"] < battle.units[5]["max_hp"], "Basic targets weaker front enemy")
	battle.reset()
	var first: Array[String] = simulate(battle)
	check(first.any(func(event: String) -> bool: return event.contains("ULTIMATE")), "Ultimate automatically activated")
	battle.reset()
	check(first == simulate(battle), "Same composition gives deterministic result")
	battle.reset([0, 1, 5, 6], [1, 1, 1, 1])
	check(battle.units[0]["atk"] == 33, "Four Solar allies stronger faction bonus")
	var alternate: Array[String] = simulate(battle)
	check(first != alternate, "Composition changes combat")
	battle.reset([0, 1, 2, 3], [5, 5, 5, 5])
	check(battle.units[0]["max_hp"] == 147, "Levels increase stats")
	simulate(battle)
	check(battle.outcome == "Vitória", "Overleveled party wins reference encounter")
	battle.reset()
	battle.units[2]["energy"] = 2
	battle.units[0]["hp"] = 20
	battle.step()
	check(battle.units[0]["hp"] > 20, "Support ultimate heals injured ally")
	battle.reset([4, 1, 2, 3])
	battle.step()
	check(battle.last_target == 7 and battle.units[7]["hp"] < battle.units[7]["max_hp"], "Assassin prioritizes rear enemy")
	battle.reset([1, 0, 2, 3])
	check(battle.units[0]["id"] == "kael" and battle.units[0]["slot"] == 0, "Formation order preserved")
	check(Battle.faction_bonus(3) == 15, "Three-member synergy")
	battle.reset([1,0,2,3],[2,2,2,2],1)
	var front_def: int = battle.units[0]["def"]
	battle.reset([0,2,1,3],[2,2,2,2],1)
	check(front_def > battle.units[2]["def"], "Guardian benefits from front position")
	battle.reset([1,0,2,3],[12,12,12,12],12)
	check(battle.units[4]["energy"] == 1 and battle.units[4]["max_hp"] > 300, "Final boss starts charged and reinforced")
	var carry: Array[int] = [0,30,40,50]
	var bonds: Array[int] = [0,4,8,12]
	check(battle.reset([1,0,2,3],[12,12,12,12],8,[0,0,0,0],[0,0,0,0],42,[],{"hp":1.2,"atk":1.1},carry,bonds),"Endgame combat configured")
	check(battle.units[0]["hp"] == 0 and battle.units[1]["hp"] == 30 and not battle.order.has(0),"Survival carries HP and fallen heroes")
	check(battle.units[1]["shield"] >= 4,"Affinity shield applied")
	var Endgame = preload("res://endgame.gd")
	check(Endgame.stage_for("tower",6) == 11 and Endgame.stage_for("tower",12) == 12,"Tower no repeated final boss")
	check(battle.reset([1,0,2,3],[20,20,20,20],11,[5,5,5,5],[0,0,0,0],42,[],Endgame.modifiers("tower",7)),"Keeper encounter")
	check(battle.units[6].get("variant","") == "astral_keeper","Keeper variant")
	battle.units[4]["hp"] = 50
	var allies: Array[int] = [4,5,6,7]
	var enemies: Array[int] = [0,1,2,3]
	battle._ultimate(battle.units[6],40,0,4,allies,enemies)
	check(battle.units[4]["hp"] == 72,"Keeper group heal")
	battle.reset([1,0,2,3],[20,20,20,20],11,[5,5,5,5],[0,0,0,0],42,[],Endgame.modifiers("tower",10))
	check(battle.units[7].get("variant","") == "eclipse_echo","Echo variant")
	var hp_before: int = battle.units[0]["hp"]
	battle.units[0]["shield"] = 0
	battle._ultimate(battle.units[7],80,0,0,allies,enemies)
	check(battle.units[0]["hp"] < hp_before,"Echo concentrated strike")
	check(battle.reset([7,0,12,13],[10,10,10,10],1),"Expanded battle")
	check(battle.units[2]["energy"] == 1 and battle.units[3]["shield"] == 12,"New pair bonuses")
	var targets: Array[int] = [4,5,6,7]
	var friends: Array[int] = [0,1,2,3]
	var before_hp: int = battle.units[4]["hp"]
	battle._ultimate(battle.units[2],50,4,0,friends,targets)
	check(battle.units[4]["hp"] < before_hp,"Aurel ultimate damage")
	var splash_hp: int = battle.units[7]["hp"]
	battle._ultimate(battle.units[3],50,4,0,friends,targets)
	check(battle.units[7]["hp"] < splash_hp,"Seraphine secondary damage")
	battle.reset([7,0,12,13],[10,10,10,10],1)
	simulate(battle)
	print("Battle test failures: ", failures)
	quit(1 if failures else 0)
