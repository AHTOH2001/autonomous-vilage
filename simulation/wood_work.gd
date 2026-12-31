class_name WoodWork
extends RefCounted
## Carries out work with trees, logs and buildings, one tick at a time.

const FELL_TICKS: int = 160
const FELL_TICKS_WITH_HUT: int = 110
const PLANT_TICKS: int = 60
const REPAIR_TICKS: int = 130
const SALVAGE_TICKS: int = 70


static func fell_tree(sim: Simulation, villager: Villager) -> void:
	var tree: ForestTree = villager.task.claims[0] as ForestTree
	if sim.trees.get(tree.cell) != tree or tree.felled_tick >= 0:
		# Fire or a storm got there first.
		VillagerBody.abandon(villager)
		return
	if villager.task.step == 0:
		VillagerBody.go_to(sim, villager, tree.cell, true)
		return
	var has_hut: bool = sim.count_buildings(VillageCouncil.HUT.id) > 0
	var effort: float = VillagerBody.spend_effort(sim, villager)
	villager.task.ticks_worked += effort
	tree.chopped += effort
	if tree.chopped >= (FELL_TICKS_WITH_HUT if has_hut else FELL_TICKS):
		sim.fell_tree(tree)
		VillagerBody.finish(villager)


static func plant_tree(sim: Simulation, villager: Villager) -> void:
	var stump: ForestTree = villager.task.claims[0] as ForestTree
	if villager.task.step == 0:
		VillagerBody.go_to(sim, villager, stump.cell, true)
	elif VillagerBody.work(sim, villager, PLANT_TICKS):
		sim.replant(stump)
		VillagerBody.finish(villager)


static func supply_site(sim: Simulation, villager: Villager) -> void:
	var building: Building = villager.task.building
	match villager.task.step:
		0:
			VillagerBody.go_to(sim, villager, sim.storehouse.get_door_cell())
		1:
			for item: Item in villager.task.claims:
				VillagerBody.pick_up(villager, item)
			VillagerBody.go_to(sim, villager, building.get_door_cell())
		_:
			building.on_the_way[villager.task.cargo] -= villager.carried.size()
			for item: Item in villager.carried:
				sim.build_in(item, building)
			villager.carried.clear()
			VillagerBody.finish(villager)


static func build(sim: Simulation, villager: Villager) -> void:
	var building: Building = villager.task.building
	if villager.task.step == 0:
		VillagerBody.go_to(sim, villager, get_work_spot(building, villager.id))
	elif not building.can_be_worked_on():
		VillagerBody.finish(villager)
	else:
		var effort: float = VillagerBody.spend_effort(sim, villager)
		villager.task.ticks_worked += effort
		if building.add_work(effort):
			sim.finish_stage(building)
			VillagerBody.finish(villager)


static func repair(sim: Simulation, villager: Villager) -> void:
	var building: Building = villager.task.building
	match villager.task.step:
		0:
			VillagerBody.go_to(sim, villager, sim.storehouse.get_door_cell())
		1:
			VillagerBody.pick_up(villager, villager.task.claims[0] as Item)
			VillagerBody.go_to(sim, villager, get_work_spot(building, villager.id))
		_:
			if not building.is_complete():
				# It collapsed before help arrived.
				VillagerBody.abandon(villager)
			elif VillagerBody.work(sim, villager, REPAIR_TICKS):
				building.mend()
				sim.use_up(villager.carried.pop_back())
				VillagerBody.finish(villager)


## Pulls usable pieces out of an old ruin and brings them to the storehouse.
static func salvage(sim: Simulation, villager: Villager) -> void:
	var ruin: Building = villager.task.building
	match villager.task.step:
		0:
			VillagerBody.go_to(sim, villager, get_work_spot(ruin, villager.id))
		1:
			if not ruin.is_ruin or ruin.materials.is_empty():
				VillagerBody.finish(villager)
			elif VillagerBody.work(sim, villager, SALVAGE_TICKS):
				for index: int in mini(Villager.HEAVY_LIMIT, ruin.materials.size()):
					VillagerBody.pick_up(villager, sim.take_from_ruin(ruin))
				sim.clear_ruin_if_empty(ruin)
				VillagerBody.go_to(sim, villager, sim.storehouse.get_door_cell())
		_:
			VillagerBody.put_in_store(sim, villager)
			VillagerBody.finish(villager)


## Builders spread out: each one works at a different corner.
static func get_work_spot(building: Building, villager_id: int) -> Vector2i:
	var around: Rect2i = building.get_rect().grow(1)
	var last: Vector2i = around.end - Vector2i.ONE
	match villager_id % 4:
		0:
			return around.position
		1:
			return last
		2:
			return Vector2i(last.x, around.position.y)
		_:
			return Vector2i(around.position.x, last.y)
