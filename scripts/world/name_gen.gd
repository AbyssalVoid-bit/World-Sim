class_name NameGen
extends RefCounted
## Generates readable, culture-flavored names from syllable templates.

const WORLD_PREFIXES: Array[String] = ["Eld", "Aeth", "Ver", "Thal", "Or", "Kal", "Sol", "Nim", "Mar", "Aur", "Yss", "Dro"]
const WORLD_SUFFIXES: Array[String] = ["oria", "enmar", "heim", "vale", "reach", "march", "aria", "ond", "eth", "ysia", "or", "adia"]
const SETTLEMENT_SUFFIXES: Array[String] = ["", "", "", "ford", "holm", "wick", "stead", "gate", "haven", "fell", "mere", "rest"]


static func world_name(rng: RandomNumberGenerator) -> String:
	for attempt: int in range(12):
		var a: String = WORLD_PREFIXES[rng.randi_range(0, WORLD_PREFIXES.size() - 1)]
		var b: String = WORLD_SUFFIXES[rng.randi_range(0, WORLD_SUFFIXES.size() - 1)]
		var candidate: String = a + b
		if candidate.length() >= 5:
			return candidate
	return "Eldoria"


static var _syl_version: int = -1
static var _syl_cache: Dictionary = {}


static func _civ_def(culture_id: String) -> Dictionary:
	return GameData.cultures.get(culture_id, {})


static func _syl_arrays(culture_id: String) -> Dictionary:
	if _syl_version != GameData.data_version:
		_syl_version = GameData.data_version
		_syl_cache = {}
		for cid: Variant in GameData.cultures:
			var def: Dictionary = GameData.cultures[cid]
			var syl_v: Variant = def.get("syllables", {})
			_syl_cache[str(cid)] = syl_v if typeof(syl_v) == TYPE_DICTIONARY else {}
	return _syl_cache.get(culture_id, {})


static func _syllable(culture_id: String, key: String) -> String:
	var arr: Array = _syl_arrays(culture_id).get(key, [])
	if arr.is_empty():
		return ""
	return str(arr[randi() % arr.size()])


static func _pick_syl(rng: RandomNumberGenerator, culture_id: String, key: String) -> String:
	var arr: Array = _syl_arrays(culture_id).get(key, [])
	if arr.is_empty():
		return "a"
	return str(arr[rng.randi_range(0, arr.size() - 1)])


static func civ_name(culture_id: String, rng: RandomNumberGenerator, used: Dictionary) -> String:
	for attempt: int in range(25):
		var start: String = _pick_syl(rng, culture_id, "start")
		var mid: String = _pick_syl(rng, culture_id, "mid")
		var end: String = _pick_syl(rng, culture_id, "end")
		var candidate: String = start + end
		var roll: float = rng.randf()
		if roll < 0.55:
			candidate = start + mid + end
		elif roll > 0.9:
			candidate = start + mid + start.to_lower() + end
		candidate = candidate.capitalize()
		if candidate.length() >= 4 and not used.has(candidate):
			used[candidate] = true
			return candidate
	var fallback: String = str(_civ_def(culture_id).get("name", "Realm")) + " " + str(used.size() + 1)
	used[fallback] = true
	return fallback


static func adjective_for(culture_id: String, name: String) -> String:
	var ending: String = name.substr(maxi(0, name.length() - 1))
	if "aeiou".contains(ending.to_lower()):
		return name + "n"
	return name + "ian"


static func settlement_name(culture_id: String, rng: RandomNumberGenerator, used: Dictionary) -> String:
	for attempt: int in range(30):
		var start: String = _pick_syl(rng, culture_id, "start")
		var mid: String = _pick_syl(rng, culture_id, "mid")
		var end: String = _pick_syl(rng, culture_id, "end")
		var candidate: String = start + end
		var roll: float = rng.randf()
		if roll < 0.4:
			candidate = start + mid + end
		elif roll < 0.6:
			candidate = start + mid
		if rng.randf() < 0.32:
			candidate += SETTLEMENT_SUFFIXES[rng.randi_range(0, SETTLEMENT_SUFFIXES.size() - 1)]
		candidate = _title_case(candidate)
		if candidate.length() >= 4 and not used.has(candidate):
			used[candidate] = true
			return candidate
	var fallback: String = "New " + _title_case(_pick_syl(rng, culture_id, "start") + _pick_syl(rng, culture_id, "end"))
	var n: int = 2
	var unique: String = fallback
	while used.has(unique):
		unique = "%s %d" % [fallback, n]
		n += 1
	used[unique] = true
	return unique


static func dynasty_name(culture_id: String, rng: RandomNumberGenerator) -> String:
	var start: String = _pick_syl(rng, culture_id, "start")
	var end: String = _pick_syl(rng, culture_id, "end")
	return _title_case(start + end)


static func person_name(culture_id: String, rng: RandomNumberGenerator, dynasty: String = "") -> String:
	var given: Array = GameData.given_names
	var epithets: Array = GameData.epithets
	var first: String = str(given[rng.randi_range(0, given.size() - 1)]) if not given.is_empty() else "Ari"
	# Occasionally use a culture-flavored first name instead of the shared pool.
	if rng.randf() < 0.35:
		first = _title_case(_pick_syl(rng, culture_id, "start") + _pick_syl(rng, culture_id, "mid"))
	var epithet: String = str(epithets[rng.randi_range(0, epithets.size() - 1)]) if not epithets.is_empty() else ""
	var use_epithet: bool = rng.randf() < 0.55
	var full: String = first
	if dynasty != "":
		full = first + " " + dynasty
	if use_epithet and epithet != "":
		full += " " + epithet
	return full


static func _title_case(s: String) -> String:
	if s.is_empty():
		return s
	return s.substr(0, 1).to_upper() + s.substr(1).to_lower()
