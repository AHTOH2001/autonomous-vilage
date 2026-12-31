extends SceneTree
## Runs the simulation without a screen and checks what each step promises.
## godot --headless --path . --script res://tests/run_tests.gd

const SEEDS: Array[int] = [1, 7, 42, 1234, 80085]
const YEARS: int = 6

var _failures: int = 0
var _reported: Dictionary[String, bool] = {}


func _init() -> void:
	for seed_number: int in SEEDS:
		_test_village(seed_number)
	_test_same_seed_same_story()
	_test_building_waits_for_the_forest()
	_test_hungry_people_eat_from_a_full_store()
	_test_a_village_without_food_dies_out()
	_test_children_grow_up_and_work()
	_test_untended_grain_is_lost()
	_test_neglected_houses_collapse()
	_test_people_mostly_do_their_own_trade()
	print("All tests passed." if _failures == 0 else "%d checks failed." % _failures)
	quit(mini(_failures, 1))


func _test_village(seed_number: int) -> void:
	var sim: Simulation = Simulation.new(seed_number)
	while sim.tick < YEARS * Calendar.TICKS_PER_YEAR:
		sim.step()
		if sim.tick % 50 == 0:
			_check_world_is_consistent(sim)
	_check(sim.count_buildings(&"house") >= 2, "seed %d houses its settlers" % seed_number)
	_check(sim.fields.size() > 0, "seed %d farms" % seed_number)
	_check(sim.births > 0, "seed %d has children" % seed_number)
	for building: Building in sim.buildings:
		if building.is_complete() and building != sim.storehouse:
			_check(building.logs.size() == building.definition.get_total_logs(),
					"a finished building has all its logs")
	print("seed %d: %d people after %d years" % [seed_number, sim.villagers.size(), YEARS])


func _test_same_seed_same_story() -> void:
	var first: Simulation = Simulation.new(42)
	var second: Simulation = Simulation.new(42)
	for index: int in Calendar.TICKS_PER_YEAR * 3:
		first.step()
		second.step()
	_check(first.get_fingerprint() == second.get_fingerprint(), "the same seed repeats exactly")
	_check(Simulation.new(1).get_fingerprint() != Simulation.new(2).get_fingerprint(),
			"different seeds give different maps")


func _test_building_waits_for_the_forest() -> void:
	var sim: Simulation = Simulation.new(7)
	_keep_mature_trees(sim, 2)
	for index: int in Calendar.TICKS_PER_YEAR:
		sim.step()
	_check(sim.count_buildings(&"house") == 0, "building stops when the forest runs out")
	_check(sim.felled_tree_ids.size() == 2, "both trees were felled before the pause")
	while sim.count_buildings(&"house") == 0 and sim.tick < Calendar.TICKS_PER_YEAR * 12:
		sim.step()
	_check(sim.count_buildings(&"house") > 0, "building resumes when trees regrow")


func _test_hungry_people_eat_from_a_full_store() -> void:
	var sim: Simulation = Simulation.new(3)
	for index: int in 400:
		sim.store_item(Item.new(Item.Kind.GRAIN, -1, sim.storehouse.get_door_cell(), 0))
	while sim.tick < Calendar.TICKS_PER_YEAR:
		sim.step()
		for villager: Villager in sim.villagers:
			_check(not villager.is_starving(), "nobody starves beside a full store")


func _test_a_village_without_food_dies_out() -> void:
	var sim: Simulation = Simulation.new(5)
	sim.larder.clear()
	sim.bushes.clear()
	while not sim.is_abandoned() and sim.tick < Calendar.TICKS_PER_YEAR * 2:
		# Whatever grows is lost, so there is nothing to eat at all.
		for field: Field in sim.fields:
			for plot: CropPlot in field.plots:
				plot.clear()
		sim.step()
	_check(sim.is_abandoned(), "a village without food dies out")
	_check(sim.graves.size() == Simulation.SETTLERS + sim.births, "everyone has a grave")
	for index: int in Calendar.TICKS_PER_YEAR:
		sim.step()
	_check(sim.buildings.size() > 0, "the world goes on after the village is gone")


func _test_children_grow_up_and_work() -> void:
	var sim: Simulation = Simulation.new(9)
	var child: Villager = sim.villagers[0]
	child.birth_tick = -(Villager.ADULT_AGE * Calendar.TICKS_PER_YEAR) + 100
	child.job = Villager.Job.CHILD
	for index: int in Calendar.TICKS_PER_SEASON + 1:
		sim.step()
	_check(child.job != Villager.Job.CHILD, "children take up a job when they grow up")


func _test_untended_grain_is_lost() -> void:
	var weedy: CropPlot = CropPlot.new(1, Vector2i.ZERO)
	weedy.sow()
	for index: int in int(CropPlot.TICKS_TO_CHOKE) + 2:
		weedy.grow(1.0, 1.0)
	_check(weedy.stage == CropPlot.Stage.BARE, "weeds choke grain that nobody tends")
	var late: CropPlot = CropPlot.new(2, Vector2i.ZERO)
	late.sow()
	while late.stage == CropPlot.Stage.GROWING:
		late.pull_weeds()
		late.grow(1.0, 1.0)
	_check(late.stage == CropPlot.Stage.RIPE, "weeded grain ripens")
	for index: int in CropPlot.TICKS_TO_WITHER + 1:
		late.grow(1.0, 1.0)
	_check(late.stage == CropPlot.Stage.BARE, "ripe grain withers if nobody cuts it")


func _test_neglected_houses_collapse() -> void:
	var sim: Simulation = Simulation.new(7)
	while sim.count_buildings(&"house") == 0:
		sim.step()
	for villager: Villager in sim.villagers.duplicate():
		sim.bury(villager, "a test")
	for index: int in Calendar.TICKS_PER_YEAR * 5:
		sim.step()
	_check(sim.count_buildings(&"house") == 0, "houses of a dead village fall into ruins")
	_check_world_is_consistent(sim)


func _test_people_mostly_do_their_own_trade() -> void:
	var own: int = 0
	var other: int = 0
	for seed_number: int in [2, 4, 7]:
		var sim: Simulation = Simulation.new(seed_number)
		while sim.tick < Calendar.TICKS_PER_YEAR * 5:
			sim.step()
			for villager: Villager in sim.villagers:
				if villager.task == null or villager.job == Villager.Job.CHILD:
					continue
				if villager.task.trade == villager.job:
					own += 1
				elif villager.task.trade != Villager.Job.CHILD:
					other += 1
	print("work in their own trade: %d%%" % (own * 100 / (own + other)))
	_check(own > other * 3, "people mostly do their own trade")


func _keep_mature_trees(sim: Simulation, amount: int) -> void:
	var kept: Array[ForestTree] = []
	for tree: ForestTree in sim.trees.values():
		if tree.get_stage(0) == ForestTree.Stage.MATURE and sim.grid.is_reachable(tree.cell):
			kept.append(tree)
	sim.trees.clear()
	for tree: ForestTree in kept.slice(0, amount):
		sim.trees[tree.cell] = tree


## Logs may never appear, vanish or be promised twice, and nobody may get stuck.
func _check_world_is_consistent(sim: Simulation) -> void:
	var loose_logs: int = 0
	var carried_items: int = 0
	for item: Item in sim.items:
		loose_logs += 0 if item.is_food() else 1
		carried_items += 1 if item.place == Item.Place.CARRIED else 0
	var built_logs: int = 0
	for building: Building in sim.buildings:
		built_logs += building.logs.size()
		_check(building.logs_on_the_way >= 0 and (building.logs_on_the_way == 0
				or building.get_missing_logs() >= building.logs_on_the_way),
				"promised logs match what the site needs")
	_check(loose_logs + built_logs + sim.logs_used_up == sim.felled_tree_ids.size() * Simulation.LOGS_PER_TREE,
			"every log comes from a felled tree")
	var in_hands: int = 0
	for villager: Villager in sim.villagers:
		in_hands += villager.carried.size()
		_check(sim.grid.is_walkable(villager.cell), "%s stands on open ground" % villager.name)
	_check(in_hands == carried_items, "carried items are in someone's hands")


func _check(passed: bool, what: String) -> void:
	if not passed and not _reported.has(what):
		_reported[what] = true
		_failures += 1
		printerr("FAILED: ", what)
