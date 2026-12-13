# city_data.gd
# ---------------------------------------------------------------------------
# Reads the city's data files in data/city/ (each file is read once, then
# remembered). See docs/city-guide.md for what's in them.
#
#     CityData.district("galata")        # { "name": "Galata", "exits": [...], ... }
#     CityData.districts()               # every district, by id
#     CityData.transit("tunel")          # one way of travelling
#     CityData.routes_from("airport", "galata")   # ways to get from A to B
#     CityData.collectible("galata")     # { "postcard": {...}, "souvenir": {...} }
#     CityData.map_info()                # the city map's size and the airport pin
#
# A missing file or id gives an empty Dictionary (and a message in the
# Output panel), never a crash.
# ---------------------------------------------------------------------------
class_name CityData
extends RefCounted

const FOLDER := "res://data/city/"

static var _cache := {}   # file name -> parsed contents


static func districts() -> Dictionary:
	return _file("districts.json")


static func district(id: String) -> Dictionary:
	return _entry("districts.json", id)


static func transit(id: String) -> Dictionary:
	return _entry("transit.json", id)


# Every way of travelling from `from` (e.g. "airport") to district `to`,
# quickest first. Each one also gets its "id".
static func routes_from(from: String, to: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var all := _file("transit.json")
	for id in all:
		var route = all[id]
		if route is Dictionary and route.get("from", "") == from and route.get("to", "") == to:
			var copy: Dictionary = route.duplicate()
			copy["id"] = id
			result.append(copy)
	result.sort_custom(func(a, b): return a.get("real_minutes", 0) < b.get("real_minutes", 0))
	return result


static func collectible(id: String) -> Dictionary:
	return _entry("collectibles.json", id)


static func map_info() -> Dictionary:
	return _file("map.json")


# One entry of a file, or {} (with a message) if it isn't there.
static func _entry(file_name: String, id: String) -> Dictionary:
	var entry = _file(file_name).get(id)
	if entry is Dictionary:
		return entry
	push_error("CityData: no '%s' in %s" % [id, file_name])
	return {}


static func _file(file_name: String) -> Dictionary:
	if not _cache.has(file_name):
		var path := FOLDER + file_name
		var parsed = null
		if FileAccess.file_exists(path):
			parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			_cache[file_name] = parsed
		else:
			push_error("CityData: could not read %s (missing, or not valid JSON)" % path)
			_cache[file_name] = {}
	return _cache[file_name]
