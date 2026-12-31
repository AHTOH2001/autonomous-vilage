class_name Calendar
extends RefCounted
## Turns ticks into seasons and years. A year is one round of four seasons.

enum Season { SPRING, SUMMER, AUTUMN, WINTER }

const TICKS_PER_SEASON: int = 900
const TICKS_PER_YEAR: int = TICKS_PER_SEASON * 4
const SEASON_NAMES: Array[String] = ["Spring", "Summer", "Autumn", "Winter"]


static func get_season(tick: int) -> Season:
	return (tick / TICKS_PER_SEASON % 4) as Season


static func get_year(tick: int) -> int:
	return tick / TICKS_PER_YEAR + 1


## From 0 to 1, how much of the current season has passed.
static func get_season_progress(tick: int) -> float:
	return float(tick % TICKS_PER_SEASON) / TICKS_PER_SEASON


static func describe(tick: int) -> String:
	return "Year %d, %s" % [get_year(tick), SEASON_NAMES[get_season(tick)].to_lower()]
