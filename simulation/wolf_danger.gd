class_name WolfDanger
extends RefCounted
## Wolves live off the forest. In winter, and where the forest is thin, they come to the
## village and hunt whoever is alone. Several people together can drive them off.

const WINTER_CHANCE: float = 0.14
const THIN_FOREST_CHANCE: float = 0.3
## With this many grown trees or more, the forest feeds its wolves.
const RICH_FOREST: float = 420.0
const START_DISTANCE: float = 20.0
const HUNTING_DISTANCE: float = 16.0
const COMPANY: float = 3.5
## This many adults together scare a wolf.
const SAFE_COMPANY: int = 3
const BITE: float = 0.16
const BITE_INTERVAL: int = 20
const FEAR_DISTANCE: float = 6.0
const SCARED_TICKS: int = 160
const FIGHT_TICKS: int = 12

var pack: Array[Wolf] = []
var den: Vector2i
## A pack that has eaten or lost too many goes home.
var is_leaving: bool = false


func start_season(sim: Simulation) -> void:
	var season: Calendar.Season = Calendar.get_season(sim.tick)
	if season == Calendar.Season.SPRING:
		is_leaving = true
	if season != Calendar.Season.WINTER or not pack.is_empty() or sim.is_abandoned():
		return
	var grown: int = 0
	for tree: ForestTree in sim.trees.values():
		grown += 1 if tree.get_stage(sim.tick) == ForestTree.Stage.MATURE else 0
	var hunger: float = clampf(1.0 - grown / RICH_FOREST, 0.0, 1.0)
	if sim.rng.randf() < WINTER_CHANCE + THIN_FOREST_CHANCE * hunger:
		come(sim, "Wolves find too little in the thin forest and come closer." if hunger > 0.4
				else "A hard winter drives wolves out of the forest.")


func come(sim: Simulation, text: String) -> void:
	var start: Vector2i = _find_den(sim)
	if start == Vector2i(-1, -1):
		return
	den = start
	is_leaving = false
	for index: int in sim.rng.randi_range(2, 4):
		pack.append(Wolf.new(sim.take_id(), den))
	sim.dangers.report(sim, "wolves", text, den)


func move(sim: Simulation) -> void:
	for wolf: Wolf in pack:
		if wolf.path.is_empty():
			continue
		if not sim.grid.is_walkable(wolf.path[0]):
			wolf.path.clear()
			wolf.move_progress = 0.0
			continue
		var distance: float = Vector2(wolf.cell).distance_to(Vector2(wolf.path[0]))
		wolf.move_progress += 1.0 / (Wolf.TICKS_PER_CELL * distance)
		if wolf.move_progress >= 0.999:
			wolf.move_progress = 0.0
			wolf.cell = wolf.path.pop_front()


func update(sim: Simulation) -> void:
	for wolf: Wolf in pack.duplicate():
		if wolf.health <= 0.0:
			pack.erase(wolf)
			sim.log_event("A wolf is killed.")
			is_leaving = is_leaving or pack.size() <= 1
			continue
		if is_leaving and wolf.cell == den:
			pack.erase(wolf)
			continue
		if _count_adults_near(sim, wolf.cell, COMPANY) >= SAFE_COMPANY:
			wolf.scared_until = sim.tick + SCARED_TICKS
		if is_leaving or sim.tick < wolf.scared_until:
			_walk_to(sim, wolf, den)
			continue
		_hunt(sim, wolf)
	_warn_people(sim)


func add_options(sim: Simulation, villager: Villager, options: Array[VillagerTask]) -> void:
	if pack.is_empty():
		return
	var wolf: Wolf = _get_nearest_wolf(villager.cell)
	var distance: float = Vector2(wolf.cell).distance_to(Vector2(villager.cell))
	var company: int = _count_adults_near(sim, villager.cell, COMPANY)
	if distance <= FEAR_DISTANCE and company < SAFE_COMPANY:
		options.append(VillagerTask.new(
				VillagerTask.Kind.FLEE, 3.5, "Run from the wolves", "A wolf is close and they are alone."))
	var from_store: float = Vector2(wolf.cell).distance_to(Vector2(sim.storehouse.origin))
	if (villager.is_adult(sim.tick) and villager.health > 0.6 and from_store <= 14.0
			and sim.tick >= wolf.scared_until and not is_leaving):
		var option: VillagerTask = VillagerTask.new(
				VillagerTask.Kind.DRIVE_OFF, 1.7 + 0.1 * company
						- VillagerMind.get_travel_cost(villager.cell, wolf.cell),
				"Drive off the wolves", "Wolves are close to the village.")
		option.wolf = wolf
		options.append(option)


func raise_alarm(sim: Simulation) -> void:
	for wolf: Wolf in pack:
		var from_store: float = Vector2(wolf.cell).distance_to(Vector2(sim.storehouse.origin))
		if from_store <= 12.0 and sim.tick >= wolf.scared_until and not is_leaving:
			Dangers.call_for_help(sim, wolf.cell, 4, 14.0)
			return


func flee(sim: Simulation, villager: Villager) -> void:
	if villager.task.step == 0:
		VillagerBody.go_to(sim, villager, sim.storehouse.get_door_cell())
	elif VillagerBody.work(sim, villager, 30):
		VillagerBody.finish(villager)


func drive_off(sim: Simulation, villager: Villager) -> void:
	var wolf: Wolf = villager.task.wolf
	if not pack.has(wolf) or villager.task.step > 4:
		VillagerBody.finish(villager)
	elif Vector2(wolf.cell).distance_to(Vector2(villager.cell)) > 1.6:
		villager.task.ticks_worked = 0.0
		VillagerBody.go_to(sim, villager, wolf.cell, true)
	elif VillagerBody.work(sim, villager, FIGHT_TICKS):
		_strike(sim, villager, wolf)
		VillagerBody.finish(villager)


func _hunt(sim: Simulation, wolf: Wolf) -> void:
	var prey: Villager = null
	var nearest: float = HUNTING_DISTANCE
	for villager: Villager in sim.villagers:
		if _count_adults_near(sim, villager.cell, COMPANY) >= SAFE_COMPANY:
			continue
		var distance: float = Vector2(wolf.cell).distance_to(Vector2(villager.cell))
		if distance < nearest:
			nearest = distance
			prey = villager
	if prey == null:
		if wolf.path.is_empty():
			_prowl(sim, wolf)
		return
	if nearest > 1.6:
		_walk_to(sim, wolf, prey.cell)
		return
	wolf.path.clear()
	wolf.move_progress = 0.0
	if sim.tick % BITE_INTERVAL != 0:
		return
	prey.hurt(BITE / prey.toughness * (1.0 if prey.is_adult(sim.tick) else 1.5), "wolves")
	if prey.is_adult(sim.tick):
		_strike(sim, prey, wolf)
	if prey.health <= 0.0:
		is_leaving = true
		Faith.blame(sim, "wolves")


## People with a good tool are better armed.
func _strike(sim: Simulation, villager: Villager, wolf: Wolf) -> void:
	wolf.health -= sim.rng.randf_range(0.08, 0.2) * (1.8 if villager.tool_life > 0.0 else 1.0)
	if wolf.health < 0.4:
		wolf.scared_until = sim.tick + SCARED_TICKS


## They circle the village at a distance and wait for someone to come out alone.
func _prowl(sim: Simulation, wolf: Wolf) -> void:
	var center: Vector2 = Vector2(sim.storehouse.origin)
	var spot: Vector2i = Vector2i(center + Vector2.from_angle(sim.rng.randf() * TAU)
			* sim.rng.randf_range(10.0, 15.0))
	if sim.grid.is_reachable(spot):
		_walk_to(sim, wolf, spot)


func _walk_to(sim: Simulation, wolf: Wolf, target: Vector2i) -> void:
	if not wolf.path.is_empty() and wolf.path.back() == target:
		return
	var path: Array[Vector2i] = sim.grid.find_path(wolf.cell, target)
	# Keep the step in progress, so that it does not jump back.
	if wolf.move_progress > 0.0 and not wolf.path.is_empty() and (path.is_empty() or path[0] != wolf.path[0]):
		var next: Vector2i = wolf.path[0]
		path = sim.grid.find_path(next, target)
		path.push_front(next)
	wolf.path = path


## People who notice a wolf nearby stop what they are doing and think again.
func _warn_people(sim: Simulation) -> void:
	if pack.is_empty():
		return
	for villager: Villager in sim.villagers:
		if villager.task == null or villager.task.is_urgent():
			continue
		var wolf: Wolf = _get_nearest_wolf(villager.cell)
		if (Vector2(wolf.cell).distance_to(Vector2(villager.cell)) <= FEAR_DISTANCE
				and _count_adults_near(sim, villager.cell, COMPANY) < SAFE_COMPANY):
			VillagerBody.abandon(villager)


func _get_nearest_wolf(cell: Vector2i) -> Wolf:
	var nearest: Wolf = pack[0]
	for wolf: Wolf in pack:
		if (Vector2(wolf.cell).distance_squared_to(Vector2(cell))
				< Vector2(nearest.cell).distance_squared_to(Vector2(cell))):
			nearest = wolf
	return nearest


static func _count_adults_near(sim: Simulation, cell: Vector2i, distance: float) -> int:
	var count: int = 0
	for villager: Villager in sim.villagers:
		if (villager.job != Villager.Job.CHILD
				and Vector2(villager.cell).distance_to(Vector2(cell)) <= distance):
			count += 1
	return count


static func _find_den(sim: Simulation) -> Vector2i:
	for attempt: int in 60:
		var cell: Vector2i = Vector2i(
				sim.rng.randi_range(0, sim.grid.size.x - 1), sim.rng.randi_range(0, sim.grid.size.y - 1))
		if (sim.grid.is_reachable(cell) and sim.grid.is_walkable(cell)
				and Vector2(cell).distance_to(Vector2(sim.storehouse.origin)) >= START_DISTANCE):
			return cell
	return Vector2i(-1, -1)
