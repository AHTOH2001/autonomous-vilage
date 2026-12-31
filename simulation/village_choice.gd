class_name VillageChoice
extends RefCounted
## One thing the village could do, with the reason and the final score.

## What to build, or null to build nothing.
var definition: BuildingDefinition
var label: String
var reason: String
var score: float


func _init(what: BuildingDefinition, why: String, how_much: float) -> void:
	definition = what
	label = "Build a %s" % what.display_name.to_lower() if what != null else "Save up"
	reason = why
	score = how_much
