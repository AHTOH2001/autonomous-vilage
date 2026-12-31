class_name SamplePlayer
extends RefCounted
## Stands in for a person at the screen, so that tests can see what powers do to villages.

const THINKING_TICKS: int = 100


static func act(sim: Simulation, style: String) -> void:
	if style == "none" or sim.tick % THINKING_TICKS != 0 or sim.fields.is_empty():
		return
	var field: Field = sim.fields[sim.tick / THINKING_TICKS % sim.fields.size()]
	if field.plots[5].stage != CropPlot.Stage.GROWING:
		return
	var center: Vector2i = field.get_rect().get_center()
	if style == "kind":
		if sim.moisture < 1.0 and field.plots[5].water < 0.3:
			sim.spirit.use_power(sim, Spirit.POWERS[0], center)
		elif not sim.rich_soil.has(center):
			sim.spirit.use_power(sim, Spirit.POWERS[1], center)
	elif style == "cruel":
		sim.spirit.use_power(sim, Spirit.POWERS[4], center)
