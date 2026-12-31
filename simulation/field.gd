class_name Field
extends RefCounted
## A piece of farmland made of crop plots.

const SIZE: Vector2i = Vector2i(4, 4)

var id: int
var origin: Vector2i
var plots: Array[CropPlot] = []


func _init(field_id: int, at_origin: Vector2i) -> void:
	id = field_id
	origin = at_origin


func get_rect() -> Rect2i:
	return Rect2i(origin, SIZE)


func count_plots(stage: CropPlot.Stage) -> int:
	var count: int = 0
	for plot: CropPlot in plots:
		if plot.stage == stage:
			count += 1
	return count


func count_weedy_plots() -> int:
	var count: int = 0
	for plot: CropPlot in plots:
		if plot.is_weedy():
			count += 1
	return count
