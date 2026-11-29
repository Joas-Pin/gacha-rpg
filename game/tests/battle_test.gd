extends SceneTree
const Battle = preload("res://battle.gd")
var failures: int = 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func _initialize() -> void:
	var battle = Battle.new()
	battle.reset()
	check(battle.units.size() == 8, "Eight combatants")
	check(battle.actor() == 2, "Fastest acts first")
	check(not battle.act(0), "Friendly fire rejected")
	check(not battle.act(4, true), "Skill requires energy")
	check(battle.actor() == 2, "Invalid action does not consume turn")
	var hp: int = battle.units[4]["hp"]
	check(battle.act(4), "Basic attack succeeds")
	check(battle.units[4]["hp"] == hp - 14, "Damage subtracts defense")
	check(battle.units[2]["energy"] == 1, "Basic attack builds energy")
	var steps: int = 0
	while battle.actor() >= 0 and steps < 250:
		var a: int = battle.actor()
		var ok: bool
		if battle.units[a]["team"] == 1:
			ok = battle.enemy_act()
		else:
			var targets: Array[int] = battle.targets()
			ok = battle.act(targets[0], battle.units[a]["energy"] >= 2)
		check(ok, "Legal action succeeds")
		for unit in battle.units:
			check(unit["hp"] >= 0 and unit["hp"] <= unit["max_hp"], "HP bounds")
		steps += 1
	check(not battle.outcome.is_empty(), "Battle terminates")
	check(battle.actor() == -1, "No actor after completion")
	check(not battle.act(4), "No actions after completion")
	battle.reset()
	check(battle.outcome.is_empty() and battle.actor() == 2 and battle.history.is_empty(), "Reset clears state")
	print("Battle test failures: ", failures)
	quit(1 if failures else 0)
