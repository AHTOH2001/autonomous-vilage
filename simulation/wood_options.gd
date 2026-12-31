class_name WoodOptions
extends RefCounted
## What a villager could do about wood and buildings.

const LOG_RESERVE: int = 8
const SALVAGE_DISTANCE: float = 45.0


static func add_to(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	_consider_felling(sim, villager, options)
	_consider_planting(sim, villager, options)
	_consider_building(sim, villager, options)
	_consider_repairing(sim, villager, options)
	_consider_supplying(sim, villager, options)
	_consider_storing(sim, villager, options)
	_consider_salvaging(sim, villager, options)


static func _consider_felling(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	var shortage: int = LOG_RESERVE + sim.get_site_demand(Item.Kind.LOG) - sim.get_log_supply()
	if shortage <= 0:
		return
	var tree: ForestTree = _find_nearest_tree(sim, villager, sim.trees.values(), ForestTree.Stage.MATURE)
	if tree == null:
		return
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.FELL_TREE,
			(1.0 - VillagerMind.get_travel_cost(villager.cell, tree.cell))
					* VillagerMind.get_will(sim, villager, Villager.Job.WOODCUTTER),
			"Fell a tree", "The village is short of %d logs." % shortage)
	option.trade = Villager.Job.WOODCUTTER
	option.target_cell = tree.cell
	option.claims.append(tree)
	options.append(option)


static func _consider_planting(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	var stumps: int = sim.stumps.size()
	if stumps == 0:
		return
	var stump: ForestTree = _find_nearest_tree(sim, villager, sim.stumps, ForestTree.Stage.STUMP)
	if stump == null:
		return
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.PLANT_TREE,
			(minf(0.6 + 0.08 * stumps, 1.1)
					- VillagerMind.get_travel_cost(villager.cell, stump.cell))
					* VillagerMind.get_will(sim, villager, Villager.Job.WOODCUTTER),
			"Plant a tree", "%d stumps are waiting to be replanted." % stumps)
	option.trade = Villager.Job.WOODCUTTER
	option.target_cell = stump.cell
	option.claims.append(stump)
	options.append(option)


static func _consider_salvaging(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	var nearest: Building = null
	var nearest_distance: float = SALVAGE_DISTANCE
	for building: Building in sim.buildings:
		if not building.is_ruin or not building.is_former:
			continue
		if building.materials.is_empty() or not building.repair.is_free():
			continue
		var distance: float = Vector2(villager.cell).distance_to(Vector2(building.origin))
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = building
	if nearest == null:
		return
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.SALVAGE,
			(0.95 - VillagerMind.get_travel_cost(villager.cell, nearest.origin))
					* VillagerMind.get_will(sim, villager, Villager.Job.BUILDER),
			"Search the ruins", "Those who lived here before left wood and stone behind.")
	option.trade = Villager.Job.BUILDER
	option.building = nearest
	option.target_cell = nearest.origin
	option.claims.append(nearest.repair)
	options.append(option)


static func _consider_storing(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	var nearest: Item = null
	var nearest_distance: float = INF
	for item: Item in sim.items:
		if item.place != Item.Place.GROUND or item.is_food() or not item.is_free():
			continue
		var distance: float = Vector2(villager.cell).distance_squared_to(Vector2(item.cell))
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = item
	if nearest == null:
		return
	var way_back: float = Vector2(nearest.cell).distance_to(Vector2(sim.storehouse.origin))
	if not villager.can_travel(sqrt(nearest_distance) + way_back):
		return
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.STORE_GOODS,
			(1.05 - VillagerMind.get_travel_cost(villager.cell, nearest.cell))
					* VillagerMind.get_will(sim, villager, Villager.Job.WOODCUTTER),
			"Bring %s to the storehouse" % Item.KIND_NAMES[nearest.kind],
			"Useful things are lying on the ground.")
	option.trade = Villager.Job.WOODCUTTER
	option.target_cell = nearest.cell
	for item: Item in sim.items:
		if (item.place == Item.Place.GROUND and not item.is_food() and item.is_free()
				and item.cell == nearest.cell and option.claims.size() < Villager.HEAVY_LIMIT):
			option.claims.append(item)
	options.append(option)


static func _consider_supplying(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	for building: Building in sim.buildings:
		for kind: Item.Kind in Building.MATERIALS:
			var missing: int = building.get_missing(kind) - building.on_the_way.get(kind, 0)
			if missing > 0:
				_consider_bringing(sim, villager, options, building, kind, missing)


static func _consider_bringing(
		sim: Simulation, villager: Villager, options: Array[VillagerTask],
		building: Building, kind: Item.Kind, missing: int) -> void:
	var available: Array[Claimable] = []
	for item: Item in sim.items:
		if (item.place == Item.Place.STORED and item.kind == kind and item.is_free()
				and available.size() < mini(missing, Villager.HEAVY_LIMIT)):
			available.append(item)
	if available.is_empty():
		return
	var store_door: Vector2i = sim.storehouse.get_door_cell()
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.SUPPLY_SITE,
			(1.0 - VillagerMind.get_travel_cost(villager.cell, store_door))
					* VillagerMind.get_will(sim, villager, Villager.Job.BUILDER),
			"Bring %s to the %s" % [
				Item.KIND_NAMES[kind], building.definition.display_name.to_lower()],
			"The %s still needs %d %s." % [
				building.get_stage_name(), missing, Item.KIND_NAMES[kind]])
	option.trade = Villager.Job.BUILDER
	option.building = building
	option.cargo = kind
	option.claims = available
	options.append(option)


static func _consider_building(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	for building: Building in sim.buildings:
		if not building.can_be_worked_on():
			continue
		var option: VillagerTask = VillagerTask.new(
				VillagerTask.Kind.BUILD,
				(1.0 - VillagerMind.get_travel_cost(villager.cell, building.get_door_cell()))
						* VillagerMind.get_will(sim, villager, Villager.Job.BUILDER),
				"Work on the %s" % building.definition.display_name.to_lower(),
				"Everything for the %s has arrived." % building.get_stage_name())
		option.trade = Villager.Job.BUILDER
		option.building = building
		options.append(option)


## A repair takes one log, which the builder fetches on the way.
static func _consider_repairing(
		sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	var worst: Building = null
	for building: Building in sim.buildings:
		if not building.needs_repair() or not building.repair.is_free():
			continue
		if building.definition.residents > 0 and sim.is_empty_home(building):
			continue
		if worst == null or building.condition < worst.condition:
			worst = building
	if worst == null:
		return
	var timber: Item = sim.find_stored(Item.Kind.LOG)
	if timber == null:
		return
	var option: VillagerTask = VillagerTask.new(
			VillagerTask.Kind.REPAIR,
			(1.3 - 0.6 * worst.condition
					- VillagerMind.get_travel_cost(villager.cell, worst.get_door_cell()))
					* VillagerMind.get_will(sim, villager, Villager.Job.BUILDER),
			"Repair the %s" % worst.definition.display_name.to_lower(),
			"It is down to %d%% and would collapse in the end." % roundi(worst.condition * 100.0))
	option.trade = Villager.Job.BUILDER
	option.building = worst
	option.claims = [timber, worst.repair]
	options.append(option)


static func _find_nearest_tree(
		sim: Simulation, villager: Villager,
		candidates: Array[ForestTree], stage: ForestTree.Stage) -> ForestTree:
	var nearest: ForestTree = null
	var nearest_distance: float = INF
	for tree: ForestTree in candidates:
		if not tree.is_free():
			continue
		var distance: float = Vector2(villager.cell).distance_squared_to(Vector2(tree.cell))
		if distance >= nearest_distance or tree.get_stage(sim.tick) != stage:
			continue
		if sim.grid.is_reachable(tree.cell):
			nearest = tree
			nearest_distance = distance
	return nearest
