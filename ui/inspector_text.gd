class_name InspectorText
extends RefCounted
## Describes a villager, building or tree in words, including why it does what it does.


static func describe(sim: Simulation, subject: RefCounted) -> String:
	if subject is Villager:
		return _describe_villager(sim, subject)
	if subject is Building:
		return _describe_building(sim, subject)
	if subject is ForestTree:
		return _describe_tree(sim, subject)
	if subject is BerryBush:
		return _describe_bush(sim, subject)
	if subject is Field:
		return _describe_field(subject)
	if subject is Grave:
		return _describe_grave(subject)
	return _describe_village(sim)


static func _describe_village(sim: Simulation) -> String:
	var lines: Array[String] = ["[b]The village[/b]"]
	if sim.is_abandoned():
		lines.append("Empty since year %d" % sim.graves.back().year)
	else:
		var jobs: Dictionary[Villager.Job, int] = {}
		for villager: Villager in sim.villagers:
			jobs[villager.job] = jobs.get(villager.job, 0) + 1
		for job: Villager.Job in Villager.JOB_NAMES:
			if jobs.has(job):
				lines.append("%s  %d" % [Villager.JOB_NAMES[job], jobs[job]])
		lines.append("\nThey think one field feeds %d people." % roundi(sim.believed_people_per_field))
	lines.append_array([
		"",
		"[b]Goal[/b]\n%s" % sim.village_goal,
		"[b]Why[/b]\n%s" % sim.village_reason,
		"",
		"%d born, %d buried" % [sim.births, sim.graves.size()],
		"",
		"[color=#ffffff90]Click a person, building, field, bush or tree to look closer.[/color]",
	])
	return "\n".join(lines)


static func _describe_villager(sim: Simulation, villager: Villager) -> String:
	if not sim.villagers.has(villager):
		return "[b]%s[/b]\nDied" % villager.name
	var lines: Array[String] = [
		"[b]%s[/b], %d" % [villager.name, villager.get_age(sim.tick)],
		_describe_job(sim, villager),
		"Health %d%%, %s" % [roundi(villager.health * 100.0), _describe_hunger(villager)],
	]
	if villager.partner != null:
		lines.append("Lives with %s" % villager.partner.name)
	if not villager.parents.is_empty():
		lines.append("Child of %s and %s" % [villager.parents[0].name, villager.parents[1].name])
	if villager.home == null:
		lines.append("Has no home")
	if villager.task != null:
		lines.append_array([
			"",
			"[b]Doing[/b]\n%s" % villager.task.label,
			"[b]Why[/b]\n%s" % villager.task.reason,
		])
	if villager.options.size() > 1:
		lines.append("\n[b]What they weighed up[/b]")
		for option: VillagerTask in villager.options:
			lines.append("%d  %s" % [roundi(option.score * 100.0), option.label])
	return "\n".join(lines)


static func _describe_job(sim: Simulation, villager: Villager) -> String:
	if villager.job == Villager.Job.CHILD:
		return "Child"
	var skill: float = villager.get_efficiency(villager.job, sim.tick)
	var level: String = "Skilled" if skill >= 1.0 else "New"
	var attitude: String = "rarely helps others"
	if villager.helpfulness > 0.22:
		attitude = "willing to help others"
	elif villager.helpfulness > 0.14:
		attitude = "reluctant to help others"
	return "%s %s, %s" % [level, Villager.JOB_NAMES[villager.job].to_lower(), attitude]


static func _describe_hunger(villager: Villager) -> String:
	if villager.is_starving():
		return "[color=#ff8080]starving[/color]"
	return "hungry" if villager.is_hungry() else "well fed"


static func _describe_bush(sim: Simulation, bush: BerryBush) -> String:
	if bush.is_ripe(sim.tick):
		return "[b]Berry bush[/b]\nRipe, enough for %d meals" % BerryBush.MEALS
	if sim.tick < bush.ready_tick:
		return "[b]Berry bush[/b]\nPicked bare and recovering"
	return "[b]Berry bush[/b]\nBears berries in summer and autumn"


static func _describe_field(field: Field) -> String:
	return "[b]Field[/b]\n%d plots growing, %d of them weedy\n%d plots ripe\n%d plots bare" % [
		field.count_plots(CropPlot.Stage.GROWING),
		field.count_weedy_plots(),
		field.count_plots(CropPlot.Stage.RIPE),
		field.count_plots(CropPlot.Stage.BARE),
	]


static func _describe_grave(grave: Grave) -> String:
	return "[b]%s[/b]\nDied of %s in year %d, aged %d" % [
		grave.name, grave.cause, grave.year, grave.age]


static func _describe_building(sim: Simulation, building: Building) -> String:
	var lines: Array[String] = ["[b]%s[/b]" % building.definition.display_name]
	if building == sim.storehouse:
		lines.append("Condition %d%%" % roundi(building.condition * 100.0))
		lines.append("%d meals in store" % sim.larder.size())
		lines.append("%d logs in store" % sim.count_logs(Item.Place.STORED))
		lines.append("%d logs still lying in the forest" % sim.count_logs(Item.Place.GROUND))
		return "\n".join(lines)
	if building.is_ruin:
		return lines[0] + "\nIn ruins"
	if building.is_complete():
		lines.append("Condition %d%%" % roundi(building.condition * 100.0))
		var residents: Array[String] = []
		for villager: Villager in sim.villagers:
			if villager.home == building:
				residents.append(villager.name)
		if not residents.is_empty():
			lines.append("Home of %s" % ", ".join(residents))
		elif building.definition.residents > 0:
			lines.append("Nobody lives here")
	else:
		lines.append("Building the %s" % building.get_stage_name())
		if building.can_be_worked_on():
			lines.append("%d%% done" % roundi(building.get_stage_progress() * 100.0))
		else:
			lines.append("Waiting for %d logs" % building.get_missing_logs())
	var sources: Dictionary[int, bool] = {}
	for timber: Item in building.logs:
		sources[timber.source_id] = true
	lines.append("")
	lines.append("%d of %d logs" % [building.logs.size(), building.definition.get_total_logs()])
	lines.append("From %d different trees" % sources.size())
	return "\n".join(lines)


static func _describe_tree(sim: Simulation, tree: ForestTree) -> String:
	var titles: Dictionary[ForestTree.Stage, String] = {
		ForestTree.Stage.SAPLING: "Sapling",
		ForestTree.Stage.YOUNG: "Young tree",
		ForestTree.Stage.MATURE: "Mature tree",
		ForestTree.Stage.STUMP: "Stump",
	}
	var stage: ForestTree.Stage = tree.get_stage(sim.tick)
	var lines: Array[String] = ["[b]%s[/b]" % titles[stage]]
	if stage == ForestTree.Stage.STUMP:
		lines.append("Waiting to be replanted")
		return "\n".join(lines)
	lines.append("%.1f years old" % (tree.get_age(sim.tick) / Calendar.TICKS_PER_YEAR))
	if stage == ForestTree.Stage.MATURE:
		lines.append("Would give %d logs" % Simulation.LOGS_PER_TREE)
	else:
		var share: float = tree.get_age(sim.tick) / ForestTree.MATURE_AGE
		lines.append("%d%% grown" % roundi(share * 100.0))
	if tree.planted_by_villager:
		lines.append("Planted by a woodcutter")
	return "\n".join(lines)
