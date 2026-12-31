class_name CropPlot
extends Claimable
## One cell of a field. Grain needs weeding while it grows and withers if it is cut too late.

enum Stage { BARE, GROWING, RIPE }

const GROWING_TICKS: float = 1300.0
## Untended weeds choke the grain after about this many ticks.
const TICKS_TO_CHOKE: float = 800.0
## Weeds are worth pulling from this level.
const WEEDY: float = 0.35
const TICKS_TO_WITHER: int = Calendar.TICKS_PER_SEASON / 2

var id: int
var cell: Vector2i
var stage: Stage = Stage.BARE
## From 0 to 1. The weather and the weeds decide how fast it rises.
var growth: float = 0.0
## From 0 for clean soil to 1 when the grain is choked.
var weeds: float = 0.0
var ripe_ticks: int = 0


func _init(plot_id: int, at_cell: Vector2i) -> void:
	id = plot_id
	cell = at_cell


func is_weedy() -> bool:
	return stage == Stage.GROWING and weeds >= WEEDY


func sow() -> void:
	clear()
	stage = Stage.GROWING


func pull_weeds() -> void:
	weeds = 0.0


## One tick of growing. Returns true if the grain was lost to weeds or neglect.
func grow(growth_rate: float, weed_rate: float) -> bool:
	match stage:
		Stage.GROWING:
			weeds += weed_rate / TICKS_TO_CHOKE
			growth += growth_rate * (1.0 - weeds) / GROWING_TICKS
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
