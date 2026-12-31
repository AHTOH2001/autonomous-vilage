class_name VillagePlanner
extends RefCounted
## Decides what the village builds next and where, and who gets which job.

const HUT: BuildingDefinition = preload("res://data/buildings/woodcutter_hut.tres")
const HOUSE: BuildingDefinition = preload("res://data/buildings/house.tres")
const BUILDING_RADIUS: int = 15
const FIELD_RADIUS: int = 22
## How strongly taste, rather than distance, decides where a building goes.
const SITE_WHIM: float = 5.0
const NO_SITE: Vector2i = Vector2i(-1, -1)
## How far a hungry or a comfortable season shifts what the village believes.
const LESSON_OF_HUNGER: float = 0.7
const LESSON_OF_PLENTY: float = 0.15


static func update(sim: Simulation) -> void:
	_give_homes(sim)
	for building: Building in sim.buildings:
		if not building.is_complete():
			sim.village_goal = "Build a %s" % building.definition.display_name.to_lower()
			return

	if sim.tick < sim.next_site_search_tick:
		return
	var definition: BuildingDefinition = _choose_next(sim)
	if definition == null:
		sim.village_goal = "Keep the stores filled"
		sim.village_reason = "Everyone has a home."
		return
	var origin: Vector2i = _find_site(sim, definition.size, BUILDING_RADIUS)
	if origin == NO_SITE:
		sim.village_goal = "Find room for a %s" % definition.display_name.to_lower()
		sim.village_reason = "There is no free ground close to the storehouse."
		sim.next_site_search_tick = sim.tick + Calendar.TICKS_PER_SEASON
		return
	sim.place_building(definition, origin)
	sim.village_goal = "Build a %s" % definition.display_name.to_lower()


## Once a season the village looks at its fields and at who does what.
static func plan_season(sim: Simulation) -> void:
	_learn_from_last_season(sim)
	var wanted_fields: int = ceili(sim.villagers.size() / sim.believed_people_per_field)
	if sim.fields.size() < wanted_fields and sim.is_sowing_time():
		var origin: Vector2i = _find_site(sim, Field.SIZE, FIELD_RADIUS)
		if origin != NO_SITE:
			sim.lay_field(origin)
	assign_jobs(sim)


## The founders only guess how many people a field can feed. Hunger teaches the
## village to farm more, and full stores slowly make it careless.
static func _learn_from_last_season(sim: Simulation) -> void:
	if sim.is_food_critical():
		sim.believed_people_per_field -= LESSON_OF_HUNGER
	elif sim.get_store_fullness() > 0.8:
		sim.believed_people_per_field += LESSON_OF_PLENTY
	sim.believed_people_per_field = clampf(sim.believed_people_per_field, 3.0, 12.0)


## Compares the jobs people have with the jobs the village needs. New adults get
## the job that is most short of hands, and one other person may switch.
static func assign_jobs(sim: Simulation) -> void:
	var adults: Array[Villager] = sim.get_adults()
	var shortage: Dictionary[Villager.Job, int] = _get_wanted_jobs(sim, adults.size())
	for villager: Villager in adults:
		if villager.job != Villager.Job.CHILD:
			shortage[villager.job] -= 1
	for villager: Villager in adults:
		if villager.job == Villager.Job.CHILD:
			villager.job = _get_most_short(shortage)
			shortage[villager.job] -= 1
	var short_job: Villager.Job = _get_most_short(shortage)
	if shortage[short_job] <= 0:
		return
	for villager: Villager in adults:
		if shortage[villager.job] < 0:
			villager.job = short_job
			return


static func _get_wanted_jobs(sim: Simulation, adults: int) -> Dictionary[Villager.Job, int]:
	var needs: Dictionary[Villager.Job, float] = {
		Villager.Job.FARMER: 1.0 + sim.fields.size() * 0.8,
		Villager.Job.FORAGER: 2.2 if sim.get_store_fullness() > 0.5 else 3.2,
		Villager.Job.WOODCUTTER: 1.8,
		Villager.Job.BUILDER: 1.4,
		Villager.Job.CARRIER: 1.2,
	}
	var wanted: Dictionary[Villager.Job, int] = {}
	for job: Villager.Job in needs:
		wanted[job] = 0
	for index: int in adults:
		var best: Villager.Job = Villager.Job.FARMER
		for job: Villager.Job in needs:
			if needs[job] / (wanted[job] + 1) > needs[best] / (wanted[best] + 1):
				best = job
		wanted[best] += 1
	return wanted


static func _get_most_short(shortage: Dictionary[Villager.Job, int]) -> Villager.Job:
	var most_short: Villager.Job = Villager.Job.FARMER
	for job: Villager.Job in shortage:
		if shortage[job] > shortage[most_short]:
			most_short = job
	return most_short


static func _choose_next(sim: Simulation) -> BuildingDefinition:
	var homeless: int = 0
	for villager: Villager in sim.villagers:
		if villager.home == null:
			homeless += 1
	if homeless > 0:
		sim.village_reason = "%d people sleep outside." % homeless
		return HOUSE
	if sim.count_buildings(HUT.id) == 0:
		sim.village_reason = "With a proper workplace, trees can be felled faster."
		return HUT
	return null


## Couples share a home and children live with a parent.
static func _give_homes(sim: Simulation) -> void:
	for villager: Villager in sim.villagers:
		if villager.home != null:
			continue
		var family: Array[Villager] = villager.parents.duplicate()
		if villager.partner != null:
			family.push_front(villager.partner)
		for relative: Villager in family:
			if relative.home != null and sim.has_room(relative.home):
				villager.home = relative.home
				break
		if villager.home != null:
			continue
		for building: Building in sim.buildings:
			if building.is_complete() and sim.has_room(building):
				villager.home = building
				break


static func _find_site(sim: Simulation, size: Vector2i, radius: int) -> Vector2i:
	var best: Vector2i = NO_SITE
	var best_score: float = -INF
	var center: Vector2i = sim.storehouse.get_door_cell()
	for y: int in range(-radius, radius + 1):
		for x: int in range(-radius, radius + 1):
			var origin: Vector2i = center + Vector2i(x, y)
			if not sim.is_site_free(Rect2i(origin, size)):
				continue
			var distance: float = Vector2(origin).distance_to(Vector2(center))
			var score: float = sim.rng.randf() * SITE_WHIM - distance
			if score > best_score:
				best_score = score
				best = origin
	return best
