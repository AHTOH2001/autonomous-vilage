class_name PowerDefinition
extends Resource
## One thing the spirit can do to the land. Edit the .tres files in data/powers.

enum Kind { RAIN, RICH_SOIL, FOREST, DROUGHT, BLIGHT }

@export var kind: Kind
@export var display_name: String
@export_multiline var description: String
## How people speak of it, as in "think someone sent the rain".
@export var spoken_name: String
@export var cost: float = 20.0
## In cells, around the chosen spot.
@export var radius: float = 4.0
@export var duration_ticks: int = 40
@export var works_in_winter: bool = false
## From 0 to 1, how hard it is to take for plain luck.
@export var strangeness: float = 0.0
@export var color: Color = Color.WHITE
