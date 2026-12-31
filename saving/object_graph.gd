class_name ObjectGraph
extends RefCounted
## Turns the simulation and everything it refers to into plain data, and back.
## Each object is written once and referred to by number, so circles are no problem.
## Plain data also means that opening a save file can never run code from it.

const OBJECT: String = "o"
const RESOURCE: String = "r"
const KEYS: String = "k"
const VALUES: String = "v"
const CLASS: String = "class"
const PROPERTIES: String = "properties"
const SIMULATION_FOLDER: String = "res://simulation/"
const DATA_FOLDER: String = "res://data/"

var _numbers: Dictionary[Object, int] = {}
var _objects: Array[Object] = []


## The first entry of the result is the root.
func encode(root: Object) -> Array:
	_encode_value(root)
	var records: Array = []
	# The list grows while new objects are found.
	while records.size() < _objects.size():
		records.append(_encode_object(_objects[records.size()]))
	return records


## Returns null if the data does not fit this version of the game.
func decode(records: Array) -> Object:
	var paths: Dictionary[String, String] = _get_class_paths()
	for record: Dictionary in records:
		var object: Object = _create_blank(record.get(CLASS, ""), paths)
		if object == null:
			return null
		_objects.append(object)
	for index: int in records.size():
		_fill_object(_objects[index], records[index][PROPERTIES])
	return _objects[0] if not _objects.is_empty() else null


func _encode_value(value: Variant) -> Variant:
	match typeof(value):
		TYPE_OBJECT:
			if value == null:
				return null
			if value is Resource:
				return {RESOURCE: (value as Resource).resource_path}
			var object: Object = value
			if not _numbers.has(object):
				_numbers[object] = _objects.size()
				_objects.append(object)
			return {OBJECT: _numbers[object]}
		TYPE_ARRAY:
			return (value as Array).map(_encode_value)
		TYPE_DICTIONARY:
			var dictionary: Dictionary = value
			return {
				KEYS: dictionary.keys().map(_encode_value),
				VALUES: dictionary.values().map(_encode_value),
			}
	return value


func _decode_value(value: Variant) -> Variant:
	if value is Array:
		return (value as Array).map(_decode_value)
	if not value is Dictionary:
		return value
	var dictionary: Dictionary = value
	if dictionary.has(OBJECT):
		return _objects[dictionary[OBJECT]]
	if dictionary.has(RESOURCE):
		var path: String = dictionary[RESOURCE]
		return load(path) if path.begins_with(DATA_FOLDER) and not path.contains("..") else null
	var result: Dictionary = {}
	var values: Array = dictionary[VALUES]
	for index: int in values.size():
		result[_decode_value(dictionary[KEYS][index])] = _decode_value(values[index])
	return result


func _encode_object(object: Object) -> Dictionary:
	if object is RandomNumberGenerator:
		var rng: RandomNumberGenerator = object
		return {CLASS: "RandomNumberGenerator", PROPERTIES: {"seed": rng.seed, "state": rng.state}}
	if object is WorldGrid:
		return {CLASS: "WorldGrid", PROPERTIES: (object as WorldGrid).to_data()}
	var properties: Dictionary = {}
	for property: Dictionary in object.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			properties[property["name"]] = _encode_value(object.get(property["name"]))
	var script: Script = object.get_script()
	return {CLASS: String(script.get_global_name()), PROPERTIES: properties}


## Properties that a save does not have, because it is older, keep their default.
func _fill_object(object: Object, properties: Dictionary) -> void:
	if object is WorldGrid:
		(object as WorldGrid).from_data(properties)
		return
	for property: String in properties:
		var value: Variant = _decode_value(properties[property])
		var current: Variant = object.get(property)
		if current is Array and value is Array:
			# Assigning keeps the element type of the existing array.
			(current as Array).assign(value)
		elif current is Dictionary and value is Dictionary:
			(current as Dictionary).assign(value)
		else:
			object.set(property, value)


static func _get_class_paths() -> Dictionary[String, String]:
	var paths: Dictionary[String, String] = {}
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		if String(entry["path"]).begins_with(SIMULATION_FOLDER):
			paths[String(entry["class"])] = entry["path"]
	return paths


## Makes an object whose contents do not matter yet. Some classes need more than
## empty arguments to be created at all.
static func _create_blank(type: String, paths: Dictionary[String, String]) -> Object:
	match type:
		"RandomNumberGenerator":
			return RandomNumberGenerator.new()
		"Simulation":
			return Simulation.new(0, true)
		"VillageCharacter":
			return VillageCharacter.new(RandomNumberGenerator.new())
		"PowerUse":
			return PowerUse.new(Spirit.POWERS[0], Vector2i.ZERO, 0)
		"WorldGrid":
			return WorldGrid.new(Vector2i.ONE)
		"Grave":
			var someone: Villager = Villager.new(0, "", Villager.Sex.FEMALE, 0, Vector2i.ZERO)
			return Grave.new(someone, "", Vector2i.ZERO, 0)
	if not paths.has(type):
		return null
	var script: GDScript = load(paths[type])
	var arguments: Array = []
	for method: Dictionary in script.get_script_method_list():
		if method["name"] == "_init":
			for argument: Dictionary in method["args"]:
				arguments.append(type_convert(null, argument["type"]))
			break
	return script.callv(&"new", arguments)
