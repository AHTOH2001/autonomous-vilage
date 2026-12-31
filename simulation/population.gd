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


static func create_settlers(sim: Simulation, amount: int) -> void:
	for index: int in amount:
		var sex: Villager.Sex = (index % 2) as Villager.Sex
		var born: int = -roundi(sim.rng.randf_range(16.0, 28.0) * Calendar.TICKS_PER_YEAR)
		var cell: Vector2i = sim.storehouse.get_door_cell() + Vector2i(index % 4 - 1, index / 4)
		var settler: Villager = Villager.new(sim.take_id(), pick_name(sim, sex), sex, born, cell)
		settler.toughness = _pick_toughness(sim)
		settler.helpfulness = _pick_helpfulness(sim)
		settler.superstition = _pick_superstition(sim)
		settler.hunger = sim.rng.randf() * 0.4
		sim.villagers.append(settler)
	_bring_family(sim)


## The first two settlers arrive as a couple with half-grown children, so the
## village sees a new generation take up work within a few years.
static func _bring_family(sim: Simulation) -> void:
	var father: Villager = sim.villagers[0]
	var mother: Villager = sim.villagers[1]
	if father.sex == Villager.Sex.FEMALE:
		mother = sim.villagers[0]
		father = sim.villagers[1]
	father.partner = mother
	mother.partner = father
	for parent: Villager in [father, mother]:
		parent.birth_tick = -roundi(sim.rng.randf_range(30.0, 34.0) * Calendar.TICKS_PER_YEAR)
	for age: float in [sim.rng.randf_range(10.5, 12.5), sim.rng.randf_range(8.0, 10.0)]:
		var sex: Villager.Sex = sim.rng.randi_range(0, 1) as Villager.Sex
		var child: Villager = Villager.new(sim.take_id(), pick_name(sim, sex), sex,
				-roundi(age * Calendar.TICKS_PER_YEAR), mother.cell)
		child.parents = [mother, father]
		child.toughness = _pick_toughness(sim)
		child.helpfulness = _pick_helpfulness(sim)
		child.superstition = _pick_superstition(sim)
		child.hunger = sim.rng.randf() * 0.4
		sim.villagers.append(child)


static func update_season(sim: Simulation) -> void:
	_form_couples(sim)
	for villager: Villager in sim.villagers.duplicate():
		if _may_give_birth(sim, villager):
			_give_birth(sim, villager)
		var years_over: int = villager.get_age(sim.tick) - OLD_AGE
		if years_over > 0 and sim.rng.randf() < years_over * DEATH_CHANCE_PER_YEAR_OVER:
			sim.bury(villager, "old age")


static func pick_name(sim: Simulation, sex: Villager.Sex) -> String:
	var names: Array[String] = (
			FEMALE_NAMES if sex == Villager.Sex.FEMALE else MALE_NAMES).duplicate()
	for villager: Villager in sim.villagers:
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
