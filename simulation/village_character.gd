class_name VillageCharacter
extends RefCounted
## What a village cares about. It colours every decision, and hard times can change it.

enum Value { PRUDENCE, INDUSTRY, COMFORT }

const VALUE_NAMES: Dictionary[Value, String] = {
	Value.PRUDENCE: "a safe food supply",
	Value.INDUSTRY: "craft and tools",
	Value.COMFORT: "good homes",
}
const LOWEST: float = 0.5
const HIGHEST: float = 1.6
## How much each season adds to the wish for change, or takes from it.
const HUNGER_UNREST: float = 0.14
const DEATH_UNREST: float = 0.06
const GOOD_SEASON_CALM: float = 0.12
const GOOD_SEASON_TRADITION: float = 0.015
const TRADITION_AFTER_CHANGE: float = 0.7

## How much the village cares about each value. 1 is average.
var values: Dictionary[Value, float] = {}
## From 0 to 1, how strongly children are expected to follow their parents.
var tradition: float
## At 1 the village changes its ways.
var unrest: float = 0.0
var changes: int = 0


func _init(rng: RandomNumberGenerator) -> void:
	for value: Value in VALUE_NAMES:
		values[value] = rng.randf_range(LOWEST, HIGHEST)
	tradition = rng.randf_range(0.6, 1.0)


func get_top_value() -> Value:
	var top: Value = Value.PRUDENCE
	for value: Value in values:
		if values[value] > values[top]:
			top = value
	return top


## Takes in how the last season went. Returns a sentence if the village changes its ways.
func live_through_season(
		rng: RandomNumberGenerator, was_hungry: bool, was_plentiful: bool, starved: int) -> String:
	if was_hungry:
		unrest += HUNGER_UNREST
	elif was_plentiful:
		unrest = maxf(unrest - GOOD_SEASON_CALM, 0.0)
		tradition = minf(tradition + GOOD_SEASON_TRADITION, 1.0)
	unrest += starved * DEATH_UNREST
	if unrest < 1.0:
		return ""
	return _change_ways(rng)


## The change is a guess, not a cure: it may help the village or finish it.
func _change_ways(rng: RandomNumberGenerator) -> String:
	var value: Value = rng.randi_range(0, VALUE_NAMES.size() - 1) as Value
	var before: float = values[value]
	values[value] = rng.randf_range(LOWEST, HIGHEST)
	tradition *= TRADITION_AFTER_CHANGE
	unrest = 0.0
	changes += 1
	var direction: String = "more" if values[value] > before else "less"
	return "After hard times the village changes its ways and cares %s about %s." % [
		direction, VALUE_NAMES[value]]
