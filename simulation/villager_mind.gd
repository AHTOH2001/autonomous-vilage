class_name VillagerMind
extends RefCounted
## Lists what a villager could do now and scores each option. The best score wins.

const DISTANCE_COST: float = 0.01
const HELPING_OUT: float = 0.5
const LOG_RESERVE: int = 8


static func decide(sim: Simulation, villager: Villager) -> VillagerTask:
	var options: Array[VillagerTask] = [
		VillagerTask.new(VillagerTask.Kind.REST, 0.1, "Rest", "There is nothing useful to do.")
	]
	match villager.job:
		Villager.Job.WOODCUTTER:
			_consider_felling(sim, villager, options)
			_consider_planting(sim, villager, options)
		Villager.Job.BUILDER:
			_consider_building(sim, villager, options)
			_consider_supplying(sim, villager, options, HELPING_OUT)
			_consider_storing(sim, villager, options, HELPING_OUT)
		Villager.Job.CARRIER:
			_consider_supplying(sim, villager, options, 1.0)
			_consider_storing(sim, villager, options, 1.0)
	options.sort_custom(_is_better)
	villager.options = options
	return options[0]


static func _is_better(a: VillagerTask, b: VillagerTask) -> bool:
	return a.kind < b.kind if is_equal_approx(a.score, b.score) else a.score > b.score


static func _consider_felling(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	var shortage: int = sim.get_log_demand(LOG_RESERVE) - sim.get_log_supply()
	if shortage <= 0:
		return
	var tree: ForestTree = _find_nearest_tree(sim, villager, ForestTree.Stage.MATURE)
	if tree == null:
		return
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.FELL_TREE,
			1.0 - _travel_cost(villager.cell, tree.cell),
			"Fell a tree",
			"The village is short of %d logs." % shortage)
	option.tree = tree
	options.append(option)


static func _consider_planting(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	var stump: ForestTree = _find_nearest_tree(sim, villager, ForestTree.Stage.STUMP)
	if stump == null:
		return
	var stumps: int = sim.count_stumps()
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.PLANT_TREE,
			minf(0.6 + 0.08 * stumps, 1.1) - _travel_cost(villager.cell, stump.cell),
			"Plant a tree",
			"%d stumps are waiting to be replanted." % stumps)
	option.tree = stump
	options.append(option)


static func _consider_storing(
		sim: Simulation, villager: Villager, options: Array[VillagerTask], will: float) -> void:
	var nearest: TimberLog = null
	var nearest_distance: float = INF
	for timber: TimberLog in sim.logs:
		if timber.place != TimberLog.Place.GROUND or timber.reserved_by >= 0:
			continue
		var distance: float = Vector2(villager.cell).distance_squared_to(Vector2(timber.cell))
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = timber
	if nearest == null:
		return
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.STORE_LOGS,
			(0.8 - _travel_cost(villager.cell, nearest.cell)) * will,
			"Bring logs to the storehouse",
			"Logs are lying where a tree was felled.")
	for timber: TimberLog in sim.logs:
		if (timber.place == TimberLog.Place.GROUND and timber.reserved_by < 0
				and timber.cell == nearest.cell and option.logs.size() < Villager.CARRY_LIMIT):
			option.logs.append(timber)
	options.append(option)


static func _consider_supplying(
		sim: Simulation, villager: Villager, options: Array[VillagerTask], will: float) -> void:
	for building: Building in sim.buildings:
		var missing: int = building.get_missing_logs() - building.logs_on_the_way
		if missing <= 0:
			continue
		var available: Array[TimberLog] = []
		for timber: TimberLog in sim.logs:
			if (timber.place == TimberLog.Place.STORED and timber.reserved_by < 0
					and available.size() < mini(missing, Villager.CARRY_LIMIT)):
				available.append(timber)
		if available.is_empty():
			return
		var option: VillagerTask = VillagerTask.new(
				VillagerTask.Kind.SUPPLY_SITE,
				(1.0 - _travel_cost(villager.cell, sim.storehouse.get_door_cell())) * will,
				"Bring logs to the %s" % building.definition.display_name.to_lower(),
				"The %s needs %d more logs." % [building.get_stage_name(), missing])
		option.building = building
		option.logs = available
		options.append(option)


static func _consider_building(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	for building: Building in sim.buildings:
		if not building.can_be_worked_on():
			continue
		var option: VillagerTask = VillagerTask.new(
				VillagerTask.Kind.BUILD,
				1.0 - _travel_cost(villager.cell, building.get_door_cell()),
				"Work on the %s" % building.definition.display_name.to_lower(),
				"All logs for the %s have arrived." % building.get_stage_name())
		option.building = building
		options.append(option)


static func _find_nearest_tree(
		sim: Simulation, villager: Villager, stage: ForestTree.Stage) -> ForestTree:
	var nearest: ForestTree = null
	var nearest_distance: float = INF
	for tree: ForestTree in sim.trees.values():
		if tree.reserved_by >= 0:
			continue
		var distance: float = Vector2(villager.cell).distance_squared_to(Vector2(tree.cell))
		if distance >= nearest_distance or tree.get_stage(sim.tick) != stage:
			continue
		if sim.grid.is_reachable(tree.cell):
			nearest = tree
			nearest_distance = distance
	return nearest


static func _travel_cost(from: Vector2i, to: Vector2i) -> float:
	return minf(Vector2(from).distance_to(Vector2(to)) * DISTANCE_COST, 0.5)
