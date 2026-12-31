extends SceneTree
## Runs the simulation without a screen and checks what step 1 promises.
## godot --headless --path . --script res://tests/run_tests.gd

const SEEDS: Array[int] = [1, 2, 3, 7, 42, 99, 1234, 5150, 80085, 424242]
const MAX_TICKS: int = 30_000

var _failures: int = 0


func _init() -> void:
	_test_camps_build_three_houses()
	_test_same_seed_same_story()
	_test_seeds_differ()
	_test_building_waits_for_the_forest()
	print("All tests passed." if _failures == 0 else "%d checks failed." % _failures)
	quit(mini(_failures, 1))


func _test_camps_build_three_houses() -> void:
	for seed_number: int in SEEDS:
		var sim: Simulation = Simulation.new(seed_number)
		while sim.count_buildings(&"house") < 3 and sim.tick < MAX_TICKS:
			sim.step()
			if sim.tick % 50 == 0:
				_check_world_is_consistent(sim)
		_check(sim.count_buildings(&"house") == 3, "seed %d builds three houses" % seed_number)
		_check_houses_come_from_felled_trees(sim)
		print("seed %d: three houses on day %d, tick %d" % [seed_number, sim.get_day(), sim.tick])


func _test_same_seed_same_story() -> void:
	var first: Simulation = Simulation.new(42)
	var second: Simulation = Simulation.new(42)
	for index: int in 5000:
		first.step()
		second.step()
	_check(first.get_fingerprint() == second.get_fingerprint(), "the same seed repeats exactly")


func _test_seeds_differ() -> void:
	_check(Simulation.new(1).get_fingerprint() != Simulation.new(2).get_fingerprint(),
			"different seeds give different maps")


func _test_building_waits_for_the_forest() -> void:
	var sim: Simulation = Simulation.new(7)
	_keep_nearest_mature_trees(sim, 4)
	for index: int in 3000:
		sim.step()
	var stalled_houses: int = sim.count_buildings(&"house")
	_check(stalled_houses < 3, "building stops when the forest runs out")
	_check(sim.felled_tree_ids.size() == 4, "all four trees were felled before the pause")
	while sim.count_buildings(&"house") < 3 and sim.tick < MAX_TICKS * 2:
		sim.step()
	_check(sim.count_buildings(&"house") == 3, "building resumes when trees regrow")
	print("four trees: %d houses at the pause, three by day %d" % [stalled_houses, sim.get_day()])


func _keep_nearest_mature_trees(sim: Simulation, amount: int) -> void:
	var camp: Vector2 = Vector2(sim.storehouse.origin)
	var kept: Array[ForestTree] = []
	for tree: ForestTree in sim.trees.values():
		if tree.get_stage(0) == ForestTree.Stage.MATURE and sim.grid.is_reachable(tree.cell):
			kept.append(tree)
	kept.sort_custom(func(a: ForestTree, b: ForestTree) -> bool:
			return camp.distance_to(Vector2(a.cell)) < camp.distance_to(Vector2(b.cell)))
	sim.trees.clear()
	for tree: ForestTree in kept.slice(0, amount):
		sim.trees[tree.cell] = tree


## Logs may never appear, vanish or be promised twice.
func _check_world_is_consistent(sim: Simulation) -> void:
	_check(sim.logs.size() == sim.felled_tree_ids.size() * Simulation.LOGS_PER_TREE,
			"every log comes from a felled tree")
	var carried: int = 0
	for villager: Villager in sim.villagers:
		carried += villager.carried.size()
		_check(sim.grid.is_walkable(villager.cell), "%s stands on open ground" % villager.name)
	_check(carried == sim.count_logs(TimberLog.Place.CARRIED), "carried logs are in someone's hands")
	var built: int = 0
	for building: Building in sim.buildings:
		built += building.logs.size()
		_check(building.logs_on_the_way >= 0 and building.get_missing_logs() >= building.logs_on_the_way
				or building.logs_on_the_way == 0, "promised logs match what the site needs")
	_check(built == sim.count_logs(TimberLog.Place.IN_BUILDING), "built logs are in a building")


func _check_houses_come_from_felled_trees(sim: Simulation) -> void:
	for building: Building in sim.buildings:
		if building == sim.storehouse:
			continue
		_check(building.logs.size() == building.definition.get_total_logs(), "a house has all its logs")
		for timber: TimberLog in building.logs:
			_check(sim.felled_tree_ids.has(timber.tree_id), "a built log has a source tree")


func _check(passed: bool, what: String) -> void:
	if not passed:
		_failures += 1
		printerr("FAILED: ", what)
