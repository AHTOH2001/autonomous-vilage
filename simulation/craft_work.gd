class_name CraftWork
extends RefCounted
## Carries out mining and smithing, one tick at a time.

const MINE_TICKS: int = 130
const FORGE_TICKS: int = 220
const PIECES_PER_TRIP: int = 2


static func take_tool(sim: Simulation, villager: Villager) -> void:
	if villager.task.step == 0:
		VillagerBody.go_to(sim, villager, sim.storehouse.get_door_cell())
		return
	sim.use_up(villager.task.claims[0] as Item)
	villager.tool_life = Villager.TOOL_LIFE
	VillagerBody.finish(villager)


static func mine(sim: Simulation, villager: Villager) -> void:
	var rock: Rock = villager.task.claims[0] as Rock
	match villager.task.step:
		0:
			VillagerBody.go_to(sim, villager, rock.cell, true)
		1:
			if VillagerBody.work(sim, villager, MINE_TICKS):
				for item: Item in sim.break_rock(rock, PIECES_PER_TRIP):
					VillagerBody.pick_up(villager, item)
				VillagerBody.go_to(sim, villager, sim.storehouse.get_door_cell())
		_:
			VillagerBody.put_in_store(sim, villager)
			VillagerBody.finish(villager)


## Turns one ore and one log into a tool at the smithy.
static func forge(sim: Simulation, villager: Villager) -> void:
	var smithy: Building = villager.task.building
	match villager.task.step:
		0:
			VillagerBody.go_to(sim, villager, sim.storehouse.get_door_cell())
		1:
			for claim: Claimable in villager.task.claims:
				if claim is Item:
					VillagerBody.pick_up(villager, claim as Item)
			VillagerBody.go_to(sim, villager, smithy.get_door_cell())
		2:
			if not smithy.is_complete():
				VillagerBody.abandon(villager)
			elif VillagerBody.work(sim, villager, FORGE_TICKS):
				for item: Item in villager.carried:
					sim.use_up(item)
				villager.carried.clear()
				VillagerBody.pick_up(villager, sim.create_tool(smithy))
				VillagerBody.go_to(sim, villager, sim.storehouse.get_door_cell())
		_:
			VillagerBody.put_in_store(sim, villager)
			VillagerBody.finish(villager)
