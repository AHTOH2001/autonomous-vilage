class_name TradePlanner
extends RefCounted
## Decides who does which work. Young people look to their parents first.

## Chance to follow a parent after a childhood without hunger, and after a hard one.
const FOLLOW_AFTER_GOOD_YEARS: float = 0.9
const FOLLOW_AFTER_HARD_YEARS: float = 0.15
## Share of childhood spent starving that counts as a thoroughly hard childhood.
const HARD_CHILDHOOD: float = 0.1
const MINERS_PER_LODGE: int = 2
const SMITHS_PER_SMITHY: int = 1


static func update(sim: Simulation) -> void:
	var adults: Array[Villager] = sim.get_adults()
	var shortage: Dictionary[Villager.Job, int] = _get_wanted(sim, adults.size())
	for villager: Villager in adults:
		if villager.job != Villager.Job.CHILD:
			shortage[villager.job] -= 1
	for villager: Villager in adults:
		if villager.job != Villager.Job.CHILD:
			continue
		if villager.parents.is_empty():
			# The founders already know their trade.
			villager.take_job(_get_most_short(shortage), sim.tick - Calendar.TICKS_PER_YEAR * 5)
			villager.job_reason = "Founded the village"
		else:
			_come_of_age(sim, villager, shortage)
		shortage[villager.job] -= 1
	for villager: Villager in adults:
		if not is_possible(sim, villager.job):
			shortage[villager.job] += 1
			_retrain(sim, villager, _get_most_short(shortage), "Their old trade had no workplace left")
			shortage[villager.job] -= 1
	_staff_empty_workplaces(sim, adults, shortage)
	if Calendar.get_season(sim.tick) == Calendar.Season.WINTER:
		_retrain_one(sim, adults, shortage)
	sim.count_workers()
	_assign_workplaces(sim)


## From 0 for a childhood without hunger to 1 for a hard one.
static func get_hardship(villager: Villager) -> float:
	var childhood: float = Villager.ADULT_AGE * Calendar.TICKS_PER_YEAR
	return clampf(villager.starving_ticks_as_child / childhood / HARD_CHILDHOOD, 0.0, 1.0)


## True if the village has a place where this trade can be done.
static func is_possible(sim: Simulation, job: Villager.Job) -> bool:
	match job:
		Villager.Job.MINER:
			return sim.count_buildings(VillageCouncil.LODGE.id) > 0 and not sim.rocks.is_empty()
		Villager.Job.SMITH:
			return sim.count_buildings(VillageCouncil.SMITHY.id) > 0
	return true


## After good years people keep to what their parents did. After hard years they
## break with it, for better or worse.
static func _come_of_age(
		sim: Simulation, villager: Villager, shortage: Dictionary[Villager.Job, int]) -> void:
	var hardship: float = get_hardship(villager)
	var parent: Villager = villager.parents[sim.rng.randi_range(0, 1)]
	var chance: float = lerpf(FOLLOW_AFTER_GOOD_YEARS, FOLLOW_AFTER_HARD_YEARS, hardship)
	chance *= lerpf(0.7, 1.0, sim.character.tradition)
	if parent.job != Villager.Job.CHILD and is_possible(sim, parent.job) and sim.rng.randf() < chance:
		villager.take_job(parent.job, sim.tick)
		villager.follows = parent
		villager.job_reason = "Learned the trade from %s" % parent.name
		sim.followed_parent += 1
		sim.log_event("%s comes of age and becomes a %s like %s." % [
			villager.name, villager.get_job_name().to_lower(), parent.name])
		return
	var others: Array[Villager.Job] = []
	for job: Villager.Job in shortage:
		if job != villager.parents[0].job and job != villager.parents[1].job and is_possible(sim, job):
			others.append(job)
	if hardship > 0.5 and not others.is_empty():
		villager.take_job(others[sim.rng.randi_range(0, others.size() - 1)], sim.tick)
		villager.job_reason = "Broke with the family trade after a hungry childhood"
	else:
		villager.take_job(_get_most_short(shortage), sim.tick)
		villager.job_reason = "The village needed another %s" % villager.get_job_name().to_lower()
	sim.chose_own_way += 1
	sim.log_event("%s comes of age and becomes a %s. %s." % [
		villager.name, villager.get_job_name().to_lower(),
		"A hungry childhood turned them from the family trade" if hardship > 0.5
		else "The village needs one"])


## A new workplace needs someone who makes it their trade, so the village does not
## wait for winter. The least experienced person in the largest trade takes it on,
## but nobody is taken out of a family trade for it.
static func _staff_empty_workplaces(
		sim: Simulation, adults: Array[Villager],
		shortage: Dictionary[Villager.Job, int]) -> void:
	if sim.is_food_critical():
		return
	for job: Villager.Job in [Villager.Job.MINER, Villager.Job.SMITH]:
		if shortage[job] <= 0 or adults.any(func(other: Villager) -> bool: return other.job == job):
			continue
		var candidate: Villager = null
		for villager: Villager in adults:
			if (villager.follows != null or villager.job == Villager.Job.MINER
					or villager.job == Villager.Job.SMITH):
				continue
			if (candidate == null or shortage[villager.job] < shortage[candidate.job]
					or (villager.job == candidate.job
							and villager.job_start_tick > candidate.job_start_tick)):
				candidate = villager
		if candidate == null:
			return
		shortage[candidate.job] += 1
		_retrain(sim, candidate, job, "Took over an empty workplace")
		shortage[job] -= 1
		sim.log_event("%s becomes the village's %s." % [
			candidate.name, candidate.get_job_name().to_lower()])


## People keep their trade for years. Only in winter may the least experienced
## person in an overstaffed trade learn a new one, and tradition often prevents it.
## Those who carry on a family trade only give it up when food is short.
static func _retrain_one(
		sim: Simulation, adults: Array[Villager],
		shortage: Dictionary[Villager.Job, int]) -> void:
	var newest: Villager = null
	for villager: Villager in adults:
		if villager.follows != null and not sim.is_food_critical():
			continue
		if shortage[villager.job] < 0 and (
				newest == null or villager.job_start_tick > newest.job_start_tick):
			newest = villager
	var short_job: Villager.Job = _get_most_short(shortage)
	if newest == null or shortage[short_job] <= 0:
		return
	if not sim.is_food_critical() and sim.rng.randf() < sim.character.tradition * 0.5:
		return
	_retrain(sim, newest, short_job, "Retrained because the village was short of hands")


static func _retrain(
		sim: Simulation, villager: Villager, job: Villager.Job, reason: String) -> void:
	villager.take_job(job, sim.tick)
	villager.follows = null
	villager.job_reason = reason


static func _get_wanted(sim: Simulation, adults: int) -> Dictionary[Villager.Job, int]:
	var prudence: float = sim.character.values[VillageCharacter.Value.PRUDENCE]
	var industry: float = sim.character.values[VillageCharacter.Value.INDUSTRY]
	var comfort: float = sim.character.values[VillageCharacter.Value.COMFORT]
	var per_field: float = 1.7 if sim.lost_much_grain() else 1.2
	var needs: Dictionary[Villager.Job, float] = {
		Villager.Job.FARMER: (0.6 + sim.fields.size() * per_field) * lerpf(1.0, prudence, 0.3),
		Villager.Job.FORAGER: 2.2 if sim.get_store_fullness() > 0.5 else 3.2,
		Villager.Job.WOODCUTTER: 1.5,
		Villager.Job.BUILDER: (1.0 + sim.buildings.size() * 0.12) * lerpf(1.0, comfort, 0.3),
		Villager.Job.MINER: 1.4 * industry,
		Villager.Job.SMITH: 1.2 * industry,
	}
	var limits: Dictionary[Villager.Job, int] = {
		Villager.Job.MINER: MINERS_PER_LODGE if is_possible(sim, Villager.Job.MINER) else 0,
		Villager.Job.SMITH: SMITHS_PER_SMITHY if is_possible(sim, Villager.Job.SMITH) else 0,
	}
	var wanted: Dictionary[Villager.Job, int] = {}
	for job: Villager.Job in needs:
		wanted[job] = 0
	for index: int in adults:
		var best: Villager.Job = Villager.Job.FARMER
		for job: Villager.Job in needs:
			if wanted[job] >= limits.get(job, adults):
				continue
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


static func _assign_workplaces(sim: Simulation) -> void:
	for villager: Villager in sim.villagers:
		villager.workplace = null
		for building: Building in sim.buildings:
			if building.is_complete() and building.definition.trade == villager.job:
				if villager.job != Villager.Job.CHILD:
					villager.workplace = building
