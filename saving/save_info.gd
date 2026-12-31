class_name SaveInfo
extends RefCounted
## What the list of saved games shows about one file.

var path: String
var village: String
var year: int
var people: int
var run_seed: int
var saved_at: int
var is_automatic: bool


func describe() -> String:
	var when: Dictionary = Time.get_datetime_dict_from_unix_time(
			saved_at + int(Time.get_time_zone_from_system()["bias"]) * 60)
	return "%s, year %d, %s    %02d.%02d. %02d:%02d%s" % [
		village, year, "empty" if people == 0 else "%d people" % people,
		when["day"], when["month"], when["hour"], when["minute"],
		"    (automatic)" if is_automatic else ""]
