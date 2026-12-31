class_name VillagerBody
extends RefCounted
## Moves a villager and hands each tick of their task to the right kind of work.

const REST_TICKS: int = 25
## From this hunger people put down their work to eat, if there is food in store.
const TOO_HUNGRY_TO_WORK: float = 0.8
## Routes are longer than the straight line.
const DETOUR: float = 1.4


static func act(sim: Simulation, villager: Villager) -> void:
	if _should_stop_to_eat(sim, villager):
		abandon(villager)
	if villager.is_moving():
		walk(sim, villager)
		return
	if villager.task == null:
		_start(villager, VillagerMind.decide(sim, villager))
	match villager.task.kind:
		VillagerTask.Kind.REST:
			_rest(sim, villager)
		VillagerTask.Kind.EAT:
			FoodWork.eat(sim, villager)
		VillagerTask.Kind.FORAGE:
			FoodWork.forage(sim, villager)
		VillagerTask.Kind.SOW:
			FoodWork.sow(sim, villager)
		VillagerTask.Kind.WEED:
			FoodWork.weed(sim, villager)
		VillagerTask.Kind.HARVEST:
			FoodWork.harvest(sim, villager)
		VillagerTask.Kind.STORE_FOOD, VillagerTask.Kind.STORE_GOODS:
			store_items(sim, villager)
		VillagerTask.Kind.FELL_TREE:
			WoodWork.fell_tree(sim, villager)
		VillagerTask.Kind.PLANT_TREE:
			WoodWork.plant_tree(sim, villager)
		VillagerTask.Kind.SUPPLY_SITE:
			WoodWork.supply_site(sim, villager)
		VillagerTask.Kind.BUILD:
			WoodWork.build(sim, villager)
		VillagerTask.Kind.REPAIR:
			WoodWork.repair(sim, villager)
		VillagerTask.Kind.TAKE_TOOL:
			CraftWork.take_tool(sim, villager)
		VillagerTask.Kind.MINE:
			CraftWork.mine(sim, villager)
		VillagerTask.Kind.FORGE:
			CraftWork.forge(sim, villager)
		VillagerTask.Kind.FIGHT_FIRE:
			sim.dangers.fire.fight(sim, villager)
		VillagerTask.Kind.FLEE:
			sim.dangers.wolves.flee(sim, villager)
		VillagerTask.Kind.DRIVE_OFF:
			sim.dangers.wolves.drive_off(sim, villager)
		VillagerTask.Kind.CARE:
			SicknessDanger.care_for(sim, villager)
		VillagerTask.Kind.SALVAGE:
			WoodWork.salvage(sim, villager)
		VillagerTask.Kind.PRAY:
			Faith.pray(sim, villager)


## Moves the task on a step and starts walking. With stop_beside, they halt one
## cell before the target.
static func go_to(
		sim: Simulation, villager: Villager, target: Vector2i, stop_beside: bool = false) -> void:
	villager.task.step += 1
	if villager.cell == target:
		return
	villager.path = sim.grid.find_path(villager.cell, target)
	if villager.path.is_empty():
		abandon(villager)
		return
	if stop_beside:
		villager.path.pop_back()
	villager.destination = villager.path.back() if villager.is_moving() else villager.cell


## Spends one tick of work and returns what it is worth. Skill, tools and health count.
static func spend_effort(sim: Simulation, villager: Villager) -> float:
	var effort: float = villager.get_efficiency(villager.task.trade, sim.tick)
	if villager.task.trade == villager.job:
		villager.tool_life = maxf(villager.tool_life - 1.0, 0.0)
	return effort * 0.5 if villager.health < 0.5 or villager.is_sick() else effort


## Adds a tick of work. Returns true when it is done.
static func work(sim: Simulation, villager: Villager, ticks_needed: int) -> bool:
	villager.task.ticks_worked += spend_effort(sim, villager)
	return villager.task.ticks_worked >= ticks_needed


static func pick_up(villager: Villager, item: Item) -> void:
	item.place = Item.Place.CARRIED
	item.claimed_by = villager.id
	item.cell = villager.cell
	villager.carried.append(item)


static func put_in_store(sim: Simulation, villager: Villager) -> void:
	for item: Item in villager.carried:
		sim.store_item(item)
	villager.carried.clear()


## Fetches items from the ground and brings them to the storehouse.
static func store_items(sim: Simulation, villager: Villager) -> void:
	match villager.task.step:
		0:
			go_to(sim, villager, villager.task.target_cell)
		1:
			for item: Item in villager.task.claims:
				pick_up(villager, item)
			go_to(sim, villager, sim.storehouse.get_door_cell())
		_:
			put_in_store(sim, villager)
			finish(villager)


static func finish(villager: Villager) -> void:
	for claim: Claimable in villager.task.claims:
		if claim.claimed_by == villager.id:
			claim.claimed_by = -1
	villager.task = null


## Drops everything where they stand, so that nothing stays lost or promised.
static func abandon(villager: Villager) -> void:
	if villager.task != null:
		if villager.task.kind == VillagerTask.Kind.SUPPLY_SITE:
			villager.task.building.on_the_way[villager.task.cargo] -= villager.task.claims.size()
		finish(villager)
	for item: Item in villager.carried:
		item.place = Item.Place.GROUND
		item.claimed_by = -1
		item.cell = villager.cell
	villager.carried.clear()
	villager.path.clear()
	villager.move_progress = 0.0


static func _should_stop_to_eat(sim: Simulation, villager: Villager) -> bool:
	if villager.task == null or not villager.is_hungry():
		return false
	if villager.task.is_urgent() or not villager.carried.is_empty():
		return false
	# The further away the food is, the sooner they have to leave.
	var way: float = Vector2(villager.cell).distance_to(Vector2(sim.storehouse.origin))
	if villager.hunger < TOO_HUNGRY_TO_WORK and villager.can_travel(way * DETOUR):
		return false
	return sim.find_stored_meal() != null


static func _start(villager: Villager, task: VillagerTask) -> void:
	villager.task = task
	for claim: Claimable in task.claims:
		claim.claimed_by = villager.id
	if task.kind == VillagerTask.Kind.SUPPLY_SITE:
		var promised: int = task.building.on_the_way.get(task.cargo, 0)
		task.building.on_the_way[task.cargo] = promised + task.claims.size()


## One tick of walking along the path.
static func walk(sim: Simulation, villager: Villager) -> void:
	if not sim.grid.is_walkable(villager.path[0]):
		# Something was built in the way since the route was chosen.
		villager.move_progress = 0.0
		villager.path = sim.grid.find_path(villager.cell, villager.destination)
		if villager.path.is_empty():
			abandon(villager)
		return
	villager.move_progress += villager.get_move_rate()
	if villager.move_progress >= 0.999:
		villager.move_progress = 0.0
		villager.cell = villager.path.pop_front()
		for item: Item in villager.carried:
			item.cell = villager.cell


static func _rest(sim: Simulation, villager: Villager) -> void:
	if villager.task.step > 0:
		if work(sim, villager, REST_TICKS):
			finish(villager)
		return
	var place: Building = villager.home if villager.home != null else sim.storehouse
	var spot: Vector2i = place.get_door_cell() + Vector2i(
			sim.rng.randi_range(-3, 3), sim.rng.randi_range(0, 3))
	if not sim.grid.is_reachable(spot) or not sim.grid.is_walkable(spot):
		spot = villager.cell
	go_to(sim, villager, spot)
