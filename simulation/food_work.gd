class_name FoodWork
extends RefCounted
## Carries out work with food, one tick at a time.

const EAT_TICKS: int = 12
const FORAGE_TICKS: int = 50
const SOW_TICKS: int = 36
const WEED_TICKS: int = 24
const HARVEST_TICKS: int = 22


static func eat(sim: Simulation, villager: Villager) -> void:
	if villager.task.step == 0:
		VillagerBody.go_to(sim, villager, sim.storehouse.get_door_cell())
	elif VillagerBody.work(sim, villager, EAT_TICKS):
		sim.eat(villager, villager.task.claims[0] as Item)
		VillagerBody.finish(villager)


static func forage(sim: Simulation, villager: Villager) -> void:
	var bush: BerryBush = villager.task.claims[0] as BerryBush
	match villager.task.step:
		0:
			VillagerBody.go_to(sim, villager, bush.cell, true)
		1:
			if not bush.is_ripe(sim.tick):
				VillagerBody.finish(villager)
			elif VillagerBody.work(sim, villager, FORAGE_TICKS):
				for item: Item in sim.pick_bush(bush):
					VillagerBody.pick_up(villager, item)
				_eat_from_hands(sim, villager)
				VillagerBody.go_to(sim, villager, sim.storehouse.get_door_cell())
		_:
			VillagerBody.put_in_store(sim, villager)
			VillagerBody.finish(villager)


static func sow(sim: Simulation, villager: Villager) -> void:
	var plot: CropPlot = villager.task.claims[0] as CropPlot
	if villager.task.step == 0:
		VillagerBody.go_to(sim, villager, plot.cell)
	elif not sim.is_sowing_time():
		VillagerBody.finish(villager)
	elif VillagerBody.work(sim, villager, SOW_TICKS):
		plot.sow()
		sim.plots_sown += 1
		VillagerBody.finish(villager)


static func weed(sim: Simulation, villager: Villager) -> void:
	var plot: CropPlot = villager.task.claims[0] as CropPlot
	if villager.task.step == 0:
		VillagerBody.go_to(sim, villager, plot.cell)
	elif plot.stage != CropPlot.Stage.GROWING:
		VillagerBody.finish(villager)
	elif VillagerBody.work(sim, villager, WEED_TICKS):
		plot.pull_weeds()
		VillagerBody.finish(villager)


## Cuts plot after plot until their arms are full, then walks to the store once.
static func harvest(sim: Simulation, villager: Villager) -> void:
	var task: VillagerTask = villager.task
	var plot: CropPlot = task.claims.back() as CropPlot
	match task.step:
		0:
			VillagerBody.go_to(sim, villager, plot.cell)
		1:
			if plot.stage == CropPlot.Stage.RIPE:
				if not VillagerBody.work(sim, villager, HARVEST_TICKS):
					return
				for item: Item in sim.cut_plot(plot):
					VillagerBody.pick_up(villager, item)
				_eat_from_hands(sim, villager)
				var next: CropPlot = sim.find_plot(villager.cell, CropPlot.Stage.RIPE)
				if next != null and villager.carried.size() + sim.get_plot_meals(next) <= Villager.FOOD_LIMIT:
					next.claimed_by = villager.id
					task.claims.append(next)
					task.ticks_worked = 0.0
					task.step = 0
					return
			VillagerBody.go_to(sim, villager, sim.storehouse.get_door_cell())
		_:
			VillagerBody.put_in_store(sim, villager)
			VillagerBody.finish(villager)


static func _eat_from_hands(sim: Simulation, villager: Villager) -> void:
	while villager.is_hungry() and not villager.carried.is_empty():
		sim.eat(villager, villager.carried.pop_back())
