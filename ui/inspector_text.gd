class_name InspectorText
extends RefCounted
## Describes a villager, building or tree in words, including why it does what it does.


static func describe(sim: Simulation, subject: RefCounted) -> String:
	if subject is Villager:
		return _describe_villager(subject)
	if subject is Building:
		return _describe_building(sim, subject)
	if subject is ForestTree:
		return _describe_tree(sim, subject)
	return _describe_village(sim)


static func _describe_village(sim: Simulation) -> String:
	var lines: Array[String] = [
		"[b]The village[/b]",
		"%d people" % sim.villagers.size(),
		"",
		"[b]Goal[/b]\n%s" % sim.village_goal,
		"[b]Why[/b]\n%s" % sim.village_reason,
		"",
		"[color=#ffffff90]Click a person, building or tree to look closer.[/color]",
	]
	return "\n".join(lines)


static func _describe_villager(villager: Villager) -> String:
	var lines: Array[String] = [
		"[b]%s[/b]" % villager.name,
		Villager.JOB_NAMES[villager.job],
		"Carrying %d logs" % villager.carried.size(),
	]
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


static func _describe_building(sim: Simulation, building: Building) -> String:
	var lines: Array[String] = ["[b]%s[/b]" % building.definition.display_name]
	if building == sim.storehouse:
		lines.append("%d logs in store" % sim.count_logs(TimberLog.Place.STORED))
		lines.append("%d logs still lying in the forest" % sim.count_logs(TimberLog.Place.GROUND))
		return "\n".join(lines)
	if building.is_complete():
		lines.append("Finished")
	else:
		lines.append("Building the %s" % building.get_stage_name())
		if building.can_be_worked_on():
			lines.append("%d%% done" % roundi(building.get_stage_progress() * 100.0))
		else:
			lines.append("Waiting for %d logs" % building.get_missing_logs())
	var sources: Dictionary[int, bool] = {}
	for timber: TimberLog in building.logs:
		sources[timber.tree_id] = true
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
	lines.append("%d days old" % (tree.get_age(sim.tick) / Simulation.TICKS_PER_DAY))
	if stage == ForestTree.Stage.MATURE:
		lines.append("Would give %d logs" % Simulation.LOGS_PER_TREE)
	else:
		var share: float = tree.get_age(sim.tick) / ForestTree.MATURE_AGE
		lines.append("%d%% grown" % roundi(share * 100.0))
	if tree.planted_by_villager:
		lines.append("Planted by a woodcutter")
	return "\n".join(lines)
