class_name Rock
extends Claimable
## An outcrop that miners break down piece by piece. Unlike a tree, it never grows back.

const PIECES: int = 12

var id: int
var cell: Vector2i
## What it gives: stone or ore.
var yields: Item.Kind
var pieces_left: int = PIECES


func _init(rock_id: int, at_cell: Vector2i, kind: Item.Kind) -> void:
	id = rock_id
	cell = at_cell
	yields = kind
