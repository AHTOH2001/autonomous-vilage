class_name CropPlot
extends Claimable
## One cell of a field.

enum Stage { BARE, GROWING, RIPE }

const GROWING_TICKS: float = 1300.0

var id: int
var cell: Vector2i
var stage: Stage = Stage.BARE
## From 0 to 1. The weather decides how fast it rises.
var growth: float = 0.0


func _init(plot_id: int, at_cell: Vector2i) -> void:
	id = plot_id
	cell = at_cell


func sow() -> void:
	stage = Stage.GROWING
	growth = 0.0


func grow(rate: float) -> void:
	if stage != Stage.GROWING:
		return
	growth = minf(growth + rate / GROWING_TICKS, 1.0)
	if growth >= 1.0:
		stage = Stage.RIPE


func clear() -> void:
	stage = Stage.BARE
	growth = 0.0
