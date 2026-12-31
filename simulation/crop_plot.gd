class_name CropPlot
extends Claimable
## One cell of a field. Grain needs weeding while it grows and withers if it is cut too late.

enum Stage { BARE, GROWING, RIPE }

const GROWING_TICKS: float = 1300.0
## Untended weeds choke the grain after about this many ticks.
const TICKS_TO_CHOKE: float = 800.0
## Weeds are worth pulling from this level.
const WEEDY: float = 0.35
## Grain likes slightly damp soil. How fast it grows and how many meals it gives, by how
## far the water in the soil is from that.
const BEST_MOISTURE: float = 1.0
const GROWTH_BY_DISTANCE: Array[float] = [1.15, 1.0, 0.8, 0.75, 0.4, 0.2]
const MEALS_BY_DISTANCE: Array[float] = [4.0, 3.0, 2.0, 1.0, 1.0, 1.0]
## Extra water, or a lack of it, evens out in about this many ticks.
const DRYING_TICKS: float = 1500.0
const TICKS_TO_WITHER: int = Calendar.TICKS_PER_SEASON / 2

var id: int
var cell: Vector2i
var stage: Stage = Stage.BARE
## From 0 to 1. The weather and the weeds decide how fast it rises.
var growth: float = 0.0
## From 0 for clean soil to 1 when the grain is choked.
var weeds: float = 0.0
var ripe_ticks: int = 0
## Water that rain or drought added, on top of the weather of the year.
var water: float = 0.0
var _moisture_sum: float = 0.0
var _growing_ticks: int = 0


func _init(plot_id: int, at_cell: Vector2i) -> void:
	id = plot_id
	cell = at_cell


static func get_growth_rate(moisture: float) -> float:
	return _read_curve(GROWTH_BY_DISTANCE, moisture)


static func get_meals(moisture: float) -> float:
	return _read_curve(MEALS_BY_DISTANCE, moisture)


static func _read_curve(curve: Array[float], moisture: float) -> float:
	var distance: float = clampf(absf(moisture - BEST_MOISTURE), 0.0, curve.size() - 1.0)
	var index: int = mini(floori(distance), curve.size() - 2)
	return lerpf(curve[index], curve[index + 1], distance - index)


## The harvest depends on the soil during the whole time the grain grew.
func get_average_moisture() -> float:
	return _moisture_sum / maxi(_growing_ticks, 1)


func dry_out() -> void:
	water = move_toward(water, 0.0, 1.5 / DRYING_TICKS)


func is_weedy() -> bool:
	return stage == Stage.GROWING and weeds >= WEEDY


func sow() -> void:
	clear()
	stage = Stage.GROWING


func pull_weeds() -> void:
	weeds = 0.0


## One tick of growing. Returns true if the grain was lost to weeds or neglect.
func grow(moisture: float, weed_rate: float, richness: float = 1.0) -> bool:
	match stage:
		Stage.GROWING:
			weeds += weed_rate / TICKS_TO_CHOKE
			_moisture_sum += moisture + water
			_growing_ticks += 1
			growth += get_growth_rate(moisture + water) * richness * (1.0 - weeds) / GROWING_TICKS
			if weeds >= 1.0:
				clear()
				return true
			if growth >= 1.0:
				growth = 1.0
				weeds = 0.0
				stage = Stage.RIPE
		Stage.RIPE:
			ripe_ticks += 1
			if ripe_ticks > TICKS_TO_WITHER:
				clear()
				return true
	return false


func clear() -> void:
	stage = Stage.BARE
	growth = 0.0
	weeds = 0.0
	ripe_ticks = 0
	_moisture_sum = 0.0
	_growing_ticks = 0
