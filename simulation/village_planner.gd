class_name VillagePlanner
extends RefCounted
## Carries out what the council decides: starts buildings, lays fields and gives out homes.

## Foundations of an earlier village further from the store are not worth the daily walk.
const REBUILD_RADIUS: float = 13.0
const BUILDING_RADIUS: int = 15
const FIELD_RADIUS: int = 22
## How strongly taste, rather than distance, decides where a building goes.
const SITE_WHIM: float = 5.0
## After deciding to save up, the council waits this long before it meets again.
const COUNCIL_PAUSE: int = Calendar.TICKS_PER_SEASON / 2
## How strongly rich soil draws new fields.
const RICH_SOIL_APPEAL: float = 0.6
## How strongly the memory of a flood keeps buildings away.
const FLOOD_FEAR: float = 3.0
const NO_SITE: Vector2i = Vector2i(-1, -1)
## How far a hungry or a comfortable season shifts what the village believes.
const LESSON_OF_HUNGER: float = 0.7
const LESSON_OF_PLENTY: float = 0.15


static func update(sim: Simulation) -> void:
	_give_homes(sim)
	for building: Building in sim.buildings:
		if not building.is_complete() and not building.is_ruin:
			return

	if sim.tick < sim.next_council_tick:
		return
	sim.council = VillageCouncil.weigh_up(sim)
	var choice: VillageChoice = sim.council[0]
	sim.village_goal = choice.label
	sim.village_reason = choice.reason
	if choice.definition == null and sim.is_food_critical():
		sim.village_goal = "Find food"
		sim.village_reason = "The store is nearly empty, so building has to wait."
	if choice.definition == null:
		sim.next_council_tick = sim.tick + COUNCIL_PAUSE
	elif not _start_building(sim, choice.definition):
		sim.village_goal = "Find room for a %s" % choice.definition.display_name.to_lower()
		sim.village_reason = "There is no free ground close to the storehouse."
		sim.next_council_tick = sim.tick + Calendar.TICKS_PER_SEASON


## Rebuilds a ruin of the same kind if there is one, or marks out a new site.
static func _start_building(sim: Simulation, definition: BuildingDefinition) -> bool:
	var name: String = definition.display_name.to_lower()
	for building: Building in sim.buildings:
		if building.is_ruin and building.definition == definition and _is_worth_rebuilding(sim, building):
			building.start_rebuilding()
			sim.log_event("The village rebuilds a fallen %s." % name)
			return true
	var origin: Vector2i = _find_site(sim, definition.size, BUILDING_RADIUS)
	if origin == NO_SITE:
		return false
	sim.place_building(definition, origin)
	if definition.residents == 0:
		sim.log_event("The village decides to build a %s." % name)
	return true


## Once a season the village looks at its fields and at who does what.
static func plan_season(sim: Simulation) -> void:
	_learn_from_last_season(sim)
	var prudence: float = sim.character.values[VillageCharacter.Value.PRUDENCE]
	var wanted_fields: int = ceili(
			sim.villagers.size() / sim.believed_people_per_field * lerpf(1.0, prudence, 0.4)
			* Faith.get_farming_factor(sim))
	if sim.fields.size() < wanted_fields and sim.is_sowing_time() and not sim.lost_much_grain():
		var origin: Vector2i = _find_site(sim, Field.SIZE, FIELD_RADIUS)
		if origin != NO_SITE:
			sim.lay_field(origin)
	TradePlanner.update(sim)


## The founders only guess how many people a field can feed. Hunger teaches the
## village to farm more, and full stores slowly make it careless.
static func _learn_from_last_season(sim: Simulation) -> void:
	if sim.is_food_critical():
		sim.believed_people_per_field -= LESSON_OF_HUNGER
	elif sim.get_store_fullness() > 0.8:
		sim.believed_people_per_field += LESSON_OF_PLENTY
	sim.believed_people_per_field = clampf(sim.believed_people_per_field, 3.0, 12.0)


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
			if size == Field.SIZE:
				score += sim.count_rich_soil(Rect2i(origin, size)) * RICH_SOIL_APPEAL
			else:
				score -= sim.count_flood_marks(Rect2i(origin, size)) * FLOOD_FEAR
			if score > best_score:
				best_score = score
				best = origin
	return best


static func _is_worth_rebuilding(sim: Simulation, ruin: Building) -> bool:
	var distance: float = Vector2(ruin.origin).distance_to(Vector2(sim.storehouse.origin))
	return not ruin.is_former or distance <= REBUILD_RADIUS
