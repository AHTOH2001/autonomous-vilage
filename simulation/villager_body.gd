class_name VillagerBody
extends RefCounted
## Carries out a villager's task one tick at a time: walking, working and carrying.

const FELL_TICKS: int = 70
const FELL_TICKS_WITH_HUT: int = 45
const PLANT_TICKS: int = 30
const REST_TICKS: int = 25


static func act(sim: Simulation, villager: Villager) -> void:
	if villager.is_moving():
		_walk(sim, villager)
		return
	if villager.task == null:
		villager.task = VillagerMind.decide(sim, villager)
		_reserve(villager)
	match villager.task.kind:
		VillagerTask.Kind.REST:
			_rest(sim, villager)
		VillagerTask.Kind.FELL_TREE:
			_fell_tree(sim, villager)
		VillagerTask.Kind.PLANT_TREE:
			_plant_tree(sim, villager)
		VillagerTask.Kind.STORE_LOGS:
			_store_logs(sim, villager)
		VillagerTask.Kind.SUPPLY_SITE:
			_supply_site(sim, villager)
		VillagerTask.Kind.BUILD:
			_build(sim, villager)


static func _walk(sim: Simulation, villager: Villager) -> void:
	if not sim.grid.is_walkable(villager.path[0]):
		# Something was built in the way since the route was chosen.
		villager.move_progress = 0.0
		villager.path = sim.grid.find_path(villager.cell, villager.destination)
		if villager.path.is_empty():
			_give_up(villager)
		return
	villager.move_progress += villager.get_move_rate()
	if villager.move_progress >= 0.999:
		villager.move_progress = 0.0
		villager.cell = villager.path.pop_front()
		for timber: TimberLog in villager.carried:
			timber.cell = villager.cell


## Starts walking. With stop_beside, they halt one cell before the target.
static func _go_to(
		sim: Simulation, villager: Villager, target: Vector2i, stop_beside: bool = false) -> void:
	villager.task.step += 1
	if villager.cell == target:
		return
	villager.path = sim.grid.find_path(villager.cell, target)
	if villager.path.is_empty():
		_give_up(villager)
		return
	if stop_beside:
		villager.path.pop_back()
	villager.destination = villager.path.back() if villager.is_moving() else villager.cell


static func _rest(sim: Simulation, villager: Villager) -> void:
	if villager.task.step == 0:
		var spot: Vector2i = sim.storehouse.get_door_cell() + Vector2i(
				sim.rng.randi_range(-3, 3), sim.rng.randi_range(0, 3))
		if not sim.grid.is_reachable(spot) or not sim.grid.is_walkable(spot):
			spot = villager.cell
		_go_to(sim, villager, spot)
	elif _work(villager, REST_TICKS):
		_finish(villager)


static func _fell_tree(sim: Simulation, villager: Villager) -> void:
	if villager.task.step == 0:
		_go_to(sim, villager, villager.task.tree.cell, true)
		return
	var has_hut: bool = sim.count_buildings(VillagePlanner.HUT.id) > 0
	if _work(villager, FELL_TICKS_WITH_HUT if has_hut else FELL_TICKS):
		sim.fell_tree(villager.task.tree)
		_finish(villager)


static func _plant_tree(sim: Simulation, villager: Villager) -> void:
	if villager.task.step == 0:
		_go_to(sim, villager, villager.task.tree.cell, true)
	elif _work(villager, PLANT_TICKS):
		sim.replant(villager.task.tree)
		_finish(villager)


static func _store_logs(sim: Simulation, villager: Villager) -> void:
	match villager.task.step:
		0:
			_go_to(sim, villager, villager.task.logs[0].cell)
		1:
			_pick_up(villager)
			_go_to(sim, villager, sim.storehouse.get_door_cell())
		_:
			for timber: TimberLog in villager.carried:
				timber.place = TimberLog.Place.STORED
			villager.carried.clear()
			_finish(villager)


static func _supply_site(sim: Simulation, villager: Villager) -> void:
	match villager.task.step:
		0:
			_go_to(sim, villager, sim.storehouse.get_door_cell())
		1:
			_pick_up(villager)
			_go_to(sim, villager, villager.task.building.get_door_cell())
		_:
			for timber: TimberLog in villager.carried:
				timber.place = TimberLog.Place.IN_BUILDING
				villager.task.building.logs.append(timber)
				villager.task.building.logs_on_the_way -= 1
			villager.carried.clear()
			_finish(villager)


static func _build(sim: Simulation, villager: Villager) -> void:
	var building: Building = villager.task.building
	if villager.task.step == 0:
		_go_to(sim, villager, _get_work_spot(building, villager.id))
	elif not building.can_be_worked_on():
		_finish(villager)
	elif building.add_work():
		sim.finish_stage(building)
		_finish(villager)


## Builders spread out: each one works at a different corner.
static func _get_work_spot(building: Building, villager_id: int) -> Vector2i:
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


static func _pick_up(villager: Villager) -> void:
	for timber: TimberLog in villager.task.logs:
		timber.place = TimberLog.Place.CARRIED
		villager.carried.append(timber)


static func _work(villager: Villager, ticks_needed: int) -> bool:
	villager.task.ticks_worked += 1
	return villager.task.ticks_worked >= ticks_needed


static func _reserve(villager: Villager) -> void:
	var task: VillagerTask = villager.task
	if task.tree != null:
		task.tree.reserved_by = villager.id
	for timber: TimberLog in task.logs:
		timber.reserved_by = villager.id
	if task.kind == VillagerTask.Kind.SUPPLY_SITE:
		task.building.logs_on_the_way += task.logs.size()


static func _finish(villager: Villager) -> void:
	var task: VillagerTask = villager.task
	if task.tree != null:
		task.tree.reserved_by = -1
	for timber: TimberLog in task.logs:
		timber.reserved_by = -1
	villager.task = null


## Drops everything where they stand so that no log or promise is lost.
static func _give_up(villager: Villager) -> void:
	for timber: TimberLog in villager.carried:
		timber.place = TimberLog.Place.GROUND
		timber.cell = villager.cell
	villager.carried.clear()
	if villager.task.kind == VillagerTask.Kind.SUPPLY_SITE:
		villager.task.building.logs_on_the_way -= villager.task.logs.size()
	_finish(villager)
