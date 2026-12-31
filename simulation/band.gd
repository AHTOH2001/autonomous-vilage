class_name Band
extends RefCounted
## A group of travellers on the map. They are not part of any village yet.

enum State { ARRIVING, SCAVENGING, LEAVING }

var members: Array[Villager] = []
var state: State = State.ARRIVING
## Where they came onto the map, and where they leave it again.
var entry: Vector2i
var target: Vector2i
var scavenge_until: int = -1
## In their own words, why they do what they do now.
var reason: String = ""


func _init(entry_cell: Vector2i, target_cell: Vector2i) -> void:
	entry = entry_cell
	target = target_cell
