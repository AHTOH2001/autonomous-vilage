class_name Population
extends RefCounted
## Families, births, old age and death.

const FEMALE_NAMES: Array[String] = [
	"Ada", "Cerys", "Edda", "Greta", "Ines", "Kaya", "Mira", "Oona", "Runa", "Tilda", "Vera",
	"Astrid", "Bryn", "Dalia", "Elke", "Freya", "Hanna", "Isolde", "Liv", "Maren", "Nessa",
	"Petra", "Rosa", "Signe", "Thea", "Una", "Wilma", "Yrsa", "Zelda", "Alma",
]
const MALE_NAMES: Array[String] = [
	"Bram", "Dov", "Finn", "Hale", "Joren", "Leif", "Nils", "Pavel", "Sten", "Aldo", "Bruno",
	"Cole", "Dag", "Emil", "Gus", "Hugo", "Ivo", "Jory", "Klaus", "Lars", "Milo", "Otto",
	"Piet", "Rolf", "Sven", "Tomas", "Ulf", "Viggo", "Wim", "Yann",
]
const TRAVELLER_TRADES: Array[Villager.Job] = [
	Villager.Job.FARMER, Villager.Job.FARMER, Villager.Job.FORAGER,
	Villager.Job.WOODCUTTER, Villager.Job.BUILDER,
]
const PAIRING_CHANCE: float = 0.4
const MIN_PARENT_AGE: int = 16
const MAX_MOTHER_AGE: int = 42
const TICKS_BETWEEN_BIRTHS: int = Calendar.TICKS_PER_SEASON * 5
const BIRTH_CHANCE: float = 0.16
## Couples who are homeless or see an empty store rarely have children.
const HARD_TIMES_FACTOR: float = 0.15
## The store is reassuring from this fullness upwards.
const REASSURING_FULLNESS: float = 0.6
const OLD_AGE: int = 45
const DEATH_CHANCE_PER_YEAR_OVER: float = 0.006


## Creates people who are not part of the village yet. A band with a family has two
## half-grown children along, so that a new generation takes up work within a few years.
static func create_band(
		sim: Simulation, adults: int, cell: Vector2i, has_family: bool) -> Array[Villager]:
	var band: Array[Villager] = []
	for index: int in adults:
		var sex: Villager.Sex = (index % 2) as Villager.Sex
		var member: Villager = _create_person(
				sim, sex, sim.rng.randf_range(16.0, 28.0), cell, band)
		member.job = TRAVELLER_TRADES[sim.rng.randi_range(0, TRAVELLER_TRADES.size() - 1)]
		member.job_start_tick = sim.tick - Calendar.TICKS_PER_YEAR * 2
		band.append(member)
	if has_family:
		_add_family(sim, band)
	return band


static func create_settlers(sim: Simulation, amount: int) -> void:
	var door: Vector2i = sim.storehouse.get_door_cell()
	sim.villagers = create_band(sim, amount, door, true)
	for index: int in sim.villagers.size():
		var settler: Villager = sim.villagers[index]
		settler.job = Villager.Job.CHILD
		settler.cell = door + Vector2i(index % 4 - 1, index / 4)
		settler.destination = settler.cell


static func _add_family(sim: Simulation, band: Array[Villager]) -> void:
	var mother: Villager = band[0]
	var father: Villager = band[1]
	father.partner = mother
	mother.partner = father
	for parent: Villager in [father, mother]:
		parent.birth_tick = sim.tick - roundi(sim.rng.randf_range(30.0, 34.0) * Calendar.TICKS_PER_YEAR)
	for age: float in [sim.rng.randf_range(10.5, 12.5), sim.rng.randf_range(8.0, 10.0)]:
		var sex: Villager.Sex = sim.rng.randi_range(0, 1) as Villager.Sex
		var child: Villager = _create_person(sim, sex, age, mother.cell, band)
		child.parents = [mother, father]
		band.append(child)


static func _create_person(
		sim: Simulation, sex: Villager.Sex, age: float, cell: Vector2i,
		company: Array[Villager]) -> Villager:
	var person: Villager = Villager.new(sim.take_id(), pick_name(sim, sex, company), sex,
			sim.tick - roundi(age * Calendar.TICKS_PER_YEAR), cell)
	person.last_birth_tick = sim.tick - Calendar.TICKS_PER_YEAR
	person.toughness = _pick_toughness(sim)
	person.helpfulness = _pick_helpfulness(sim)
	person.superstition = _pick_superstition(sim)
	person.hunger = sim.rng.randf() * 0.4
	return person


static func update_season(sim: Simulation) -> void:
	_form_couples(sim)
	for villager: Villager in sim.villagers.duplicate():
		if _may_give_birth(sim, villager):
			_give_birth(sim, villager)
		var years_over: int = villager.get_age(sim.tick) - OLD_AGE
		if years_over > 0 and sim.rng.randf() < years_over * DEATH_CHANCE_PER_YEAR_OVER:
			sim.bury(villager, "old age")


static func pick_name(
		sim: Simulation, sex: Villager.Sex, company: Array[Villager] = []) -> String:
	var names: Array[String] = (
			FEMALE_NAMES if sex == Villager.Sex.FEMALE else MALE_NAMES).duplicate()
	for villager: Villager in sim.villagers + company:
		names.erase(villager.name)
	if names.is_empty():
		names = FEMALE_NAMES if sex == Villager.Sex.FEMALE else MALE_NAMES
	return names[sim.rng.randi_range(0, names.size() - 1)]


static func _pick_toughness(sim: Simulation) -> float:
	return sim.rng.randf_range(0.6, 1.7)


static func _pick_helpfulness(sim: Simulation) -> float:
	return sim.rng.randf_range(0.05, 0.26)


static func _pick_superstition(sim: Simulation) -> float:
	return sim.rng.randf_range(0.2, 1.0)


static func _form_couples(sim: Simulation) -> void:
	for woman: Villager in sim.villagers:
		if woman.sex != Villager.Sex.FEMALE or not _is_single(sim, woman):
			continue
		for man: Villager in sim.villagers:
			if man.sex != Villager.Sex.MALE or not _is_single(sim, man):
				continue
			if absi(man.birth_tick - woman.birth_tick) > 15 * Calendar.TICKS_PER_YEAR:
				continue
			if not woman.is_family_of(man) and sim.rng.randf() < PAIRING_CHANCE:
				woman.partner = man
				man.partner = woman
				_move_in_together(sim, woman, man)
				break


static func _move_in_together(sim: Simulation, woman: Villager, man: Villager) -> void:
	for pair: Array in [[woman, man], [man, woman]]:
		var host: Villager = pair[0]
		var guest: Villager = pair[1]
		if host.home != null and host.home != guest.home and sim.has_room(host.home):
			guest.home = host.home
			return


static func _is_single(sim: Simulation, villager: Villager) -> bool:
	return villager.partner == null and villager.get_age(sim.tick) >= MIN_PARENT_AGE


static func _may_give_birth(sim: Simulation, villager: Villager) -> bool:
	if villager.sex != Villager.Sex.FEMALE or villager.partner == null:
		return false
	if villager.get_age(sim.tick) > MAX_MOTHER_AGE or villager.health < 0.8:
		return false
	if sim.tick - villager.last_birth_tick < TICKS_BETWEEN_BIRTHS:
		return false
	var confidence: float = minf(sim.get_store_fullness() / REASSURING_FULLNESS, 1.0)
	if villager.home == null:
		confidence = 0.0
	return sim.rng.randf() < BIRTH_CHANCE * lerpf(HARD_TIMES_FACTOR, 1.0, confidence)


static func _give_birth(sim: Simulation, mother: Villager) -> void:
	var sex: Villager.Sex = sim.rng.randi_range(0, 1) as Villager.Sex
	var child: Villager = Villager.new(
			sim.take_id(), pick_name(sim, sex), sex, sim.tick, mother.cell)
	child.toughness = _pick_toughness(sim)
	child.helpfulness = _pick_helpfulness(sim)
	child.parents = [mother, mother.partner]
	Faith.inherit(child)
	if mother.home != null and sim.has_room(mother.home):
		child.home = mother.home
	mother.last_birth_tick = sim.tick
	sim.villagers.append(child)
	sim.births += 1
	sim.log_event("%s is born to %s and %s." % [child.name, mother.name, mother.partner.name])
