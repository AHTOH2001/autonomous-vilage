class_name VillagePlanner
extends RefCounted
## Decides what the village builds next and where.

const HUT: BuildingDefinition = preload("res://data/buildings/woodcutter_hut.tres")
const HOUSE: BuildingDefinition = preload("res://data/buildings/house.tres")
const SEARCH_RADIUS: int = 13
## How strongly taste, rather than distance, decides where a building goes.
const SITE_WHIM: float = 5.0


static func update(sim: Simulation) -> void:
	for building: Building in sim.buildings:
		if not building.is_complete():
			sim.village_goal = "Build a %s" % building.definition.display_name.to_lower()
			return

	var definition: BuildingDefinition = _choose_next(sim)
	if definition == null:
		sim.village_goal = "Keep a small stock of logs"
		sim.village_reason = "Everyone has a home."
		return
	var origin: Vector2i = _find_site(sim, definition)
	if origin == Vector2i(-1, -1):
		sim.village_goal = "Find room for a %s" % definition.display_name.to_lower()
		sim.village_reason = "There is no free ground close to the storehouse."
		return
	sim.place_building(definition, origin)
	sim.village_goal = "Build a %s" % definition.display_name.to_lower()


static func _choose_next(sim: Simulation) -> BuildingDefinition:
	if sim.count_buildings(HUT.id) == 0:
		sim.village_reason = "With a proper workplace, trees can be felled faster."
		return HUT
	var homeless: int = sim.villagers.size() - sim.count_buildings(HOUSE.id) * HOUSE.residents
	if homeless > 0:
		sim.village_reason = "%d people still sleep outside." % homeless
		return HOUSE
	return null


static func _find_site(sim: Simulation, definition: BuildingDefinition) -> Vector2i:
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: float = -INF
	var center: Vector2i = sim.storehouse.get_door_cell()
	for y: int in range(-SEARCH_RADIUS, SEARCH_RADIUS + 1):
		for x: int in range(-SEARCH_RADIUS, SEARCH_RADIUS + 1):
			var origin: Vector2i = center + Vector2i(x, y)
			if not sim.is_site_free(Rect2i(origin, definition.size)):
				continue
			var distance: float = Vector2(origin).distance_to(Vector2(center))
			var score: float = sim.rng.randf() * SITE_WHIM - distance
			if score > best_score:
				best_score = score
				best = origin
	return best
