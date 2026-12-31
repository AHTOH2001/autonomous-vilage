class_name Chapter
extends RefCounted
## The story of one village in short, from its first day to its last.

const NAMES: Array[String] = [
	"Alderbrook", "Ashford", "Birchwick", "Bramblemoor", "Cinderfell", "Crowhurst", "Dunmere",
	"Eastmarsh", "Elmstead", "Fernhollow", "Foxley", "Greywater", "Hazelbeck", "Heronsford",
	"Kestrel Hill", "Larkfield", "Mossgate", "Nettlecombe", "Oakhaven", "Otterby", "Ravensby",
	"Rowanton", "Saltmere", "Sedgewick", "Stonewell", "Thornbury", "Willowby", "Wolfden",
]

var name: String
var start_year: int
## 0 while the village still lives.
var end_year: int = 0
var most_people: int = 0
var ending: String = ""
## Where this village begins in the list of all events.
var first_event: int = 0


func _init(village_name: String, year: int) -> void:
	name = village_name
	start_year = year


func is_over() -> bool:
	return end_year > 0


func describe() -> String:
	if not is_over():
		return "%s, since year %d. At most %d people so far." % [name, start_year, most_people]
	return "%s, years %d to %d. At most %d people. %s" % [
		name, start_year, end_year, most_people, ending]
