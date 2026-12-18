class_name GameData
extends RefCounted
## Loads and exposes the data-driven content packs under res://data/.
## Nothing here depends on the UI, so tests and headless tools can use it.

static var resources: Dictionary = {}
static var resource_categories: Dictionary = {}
static var buildings: Dictionary = {}
static var building_categories: Array = []
static var technologies: Dictionary = {}
static var tech_eras: Array = []
static var great_works: Dictionary = {}
static var governments: Dictionary = {}
static var laws: Dictionary = {}
static var class_names: Dictionary = {}
static var cultures: Dictionary = {}
static var leader_traits: Dictionary = {}
static var given_names: Array = []
static var epithets: Array = []
static var backgrounds: Array = []
static var disasters: Dictionary = {}
static var epidemic_config: Dictionary = {}
static var _loaded: bool = false
static var _load_error: String = ""
static var _food_cache: Array[String] = []
static var _food_lookup: Dictionary = {}
static var _food_nutrition_cache: PackedFloat64Array = PackedFloat64Array()
# Cached read-only views of the data packs for hot simulation loops.
static var data_version: int = 0
static var building_meta: Dictionary = {}
static var building_ids: Array[String] = []
static var resource_ids: Array[String] = []
static var resource_meta: Dictionary = {}

const CLASS_IDS: Array[String] = ["farmers", "laborers", "artisans", "merchants", "scholars", "officials", "landowners"]
const GREAT_WORK_BRANCHES: Array[String] = ["commerce", "industry", "civic"]
const CLASS_SENSITIVITY: Dictionary = {"farmers": 0.9, "laborers": 1.1, "artisans": 0.9, "merchants": 0.7, "scholars": 0.6, "officials": -0.2, "landowners": 0.6}


static func load_all(force: bool = false) -> bool:
	if _loaded and not force:
		return true
	_load_error = ""
	_food_cache.clear()
	_food_lookup.clear()
	_food_nutrition_cache = PackedFloat64Array()
	var res_doc: Variant = _read_json("res://data/resources/resources.json")
	if res_doc == null:
		return false
	resources = res_doc.get("resources", {})
	resource_categories = res_doc.get("categories", {})
	var bld_doc: Variant = _read_json("res://data/buildings/buildings.json")
	if bld_doc == null:
		return false
	buildings = bld_doc.get("buildings", {})
	building_categories = bld_doc.get("categories", [])
	var tech_doc: Variant = _read_json("res://data/technologies/technologies.json")
	if tech_doc == null:
		return false
	technologies = tech_doc.get("technologies", {})
	tech_eras = tech_doc.get("eras", [])
	var work_doc: Variant = _read_json("res://data/works/great_works.json")
	if work_doc == null:
		return false
	great_works = work_doc.get("great_works", {})
	var gov_doc: Variant = _read_json("res://data/governments/governments.json")
	if gov_doc == null:
		return false
	governments = gov_doc.get("governments", {})
	var law_doc: Variant = _read_json("res://data/governments/laws.json")
	if law_doc == null:
		return false
	laws = law_doc.get("laws", {})
	class_names = law_doc.get("class_names", {})
	var cul_doc: Variant = _read_json("res://data/cultures/cultures.json")
	if cul_doc == null:
		return false
	cultures = cul_doc.get("cultures", {})
	var lead_doc: Variant = _read_json("res://data/cultures/leaders.json")
	if lead_doc == null:
		return false
	leader_traits = lead_doc.get("traits", {})
	given_names = lead_doc.get("given_names", [])
	epithets = lead_doc.get("epithets", [])
	backgrounds = lead_doc.get("backgrounds", [])
	var evt_doc: Variant = _read_json("res://data/events/world_events.json")
	if evt_doc == null:
		return false
	disasters = evt_doc.get("disasters", {})
	epidemic_config = evt_doc.get("epidemic", {})
	var errors: Array[String] = _validate()
	if not errors.is_empty():
		_load_error = "; ".join(errors)
		push_error("GameData validation failed: " + _load_error)
		return false
	_loaded = true
	data_version += 1
	_food_cache.clear()
	_food_lookup.clear()
	_food_nutrition_cache = PackedFloat64Array()
	food_ids()
	_build_meta_cache()
	return true


static func _build_meta_cache() -> void:
	building_meta.clear()
	building_ids.clear()
	for bid: String in buildings:
		building_ids.append(bid)
		var b: Dictionary = buildings[bid]
		var eff: Dictionary = b.get("effects", {})
		var recipe: Dictionary = b.get("recipe", {})
		building_meta[bid] = {
			"upkeep": float(b.get("upkeep", 0.0)),
			"jobs": float(b.get("jobs", 0.0)),
			"max_level": int(b.get("max_level", 1)),
			"has_recipe": not recipe.is_empty(),
			"recipe": recipe,
			"output": str(recipe.get("output", "")),
			"amount": float(recipe.get("amount", 0.0)),
			"inputs": recipe.get("inputs", {}),
			"need": str(recipe.get("need", "")),
			"eff_housing": float(eff.get("housing", 0.0)),
			"eff_storage": float(eff.get("storage", 0.0)),
			"eff_health": float(eff.get("health", 0.0)),
			"eff_water": float(eff.get("water", 0.0)),
			"eff_education": float(eff.get("education", 0.0)),
			"eff_research": float(eff.get("research", 0.0)),
			"eff_admin": float(eff.get("admin", 0.0)),
			"eff_commerce": float(eff.get("commerce", 0.0)),
			"eff_order": float(eff.get("order", 0.0)),
			"eff_legitimacy": float(eff.get("legitimacy", 0.0)),
			"eff_plague": float(eff.get("plague_resistance", 0.0)),
		}
	resource_ids.clear()
	resource_meta.clear()
	for rid: String in resources:
		var r: Dictionary = resources[rid]
		resource_ids.append(rid)
		resource_meta[rid] = {
			"base_price": float(r.get("base_price", 1.0)),
			"nutrition": float(r.get("nutrition", 1.0)),
			"is_food": bool(_food_lookup.has(rid)),
			"is_durable": bool(rid in ["tools", "stone", "clay", "iron_ore", "copper_ore", "coal", "iron", "copper", "building_materials", "lumber", "timber"]),
		}


static func ensure_meta() -> void:
	if building_meta.size() != buildings.size() or resource_meta.size() != resources.size():
		if _food_cache.is_empty():
			food_ids()
		_build_meta_cache()


static func load_error() -> String:
	return _load_error


static func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		_load_error = "Missing data file: " + path
		push_error(_load_error)
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		_load_error = "Cannot open data file: " + path
		push_error(_load_error)
		return null
	var text: String = f.get_as_text()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		_load_error = "Invalid JSON in " + path
		push_error(_load_error)
		return null
	return parsed


static func _validate() -> Array[String]:
	var errors: Array[String] = []
	if resources.is_empty():
		errors.append("No resources defined")
	if buildings.is_empty():
		errors.append("No buildings defined")
	if technologies.is_empty():
		errors.append("No technologies defined")
	if governments.is_empty():
		errors.append("No governments defined")
	if cultures.is_empty():
		errors.append("No cultures defined")
	# Check resource references in buildings.
	for bid: String in buildings:
		var b: Dictionary = buildings[bid]
		for gid: String in b.get("cost", {}).get("goods", {}):
			if not resources.has(gid):
				errors.append("Building %s costs unknown resource %s" % [bid, gid])
		var recipe: Dictionary = b.get("recipe", {})
		if not recipe.is_empty():
			var out_id: String = recipe.get("output", "")
			if not resources.has(out_id):
				errors.append("Building %s produces unknown resource %s" % [bid, out_id])
			for in_id: String in recipe.get("inputs", {}):
				if not resources.has(in_id):
					errors.append("Building %s needs unknown resource %s" % [bid, in_id])
		if str(b.get("requires_tech", "")) != "" and not technologies.has(str(b.get("requires_tech", ""))):
			errors.append("Building %s requires unknown tech %s" % [bid, str(b.get("requires_tech", ""))])
	# Check technology prerequisites and unlocks.
	for tid: String in technologies:
		var t: Dictionary = technologies[tid]
		for pre: String in t.get("prereqs", []):
			if not technologies.has(pre):
				errors.append("Tech %s requires unknown tech %s" % [tid, pre])
		for ubid: String in t.get("unlocks", []):
			if not buildings.has(ubid):
				errors.append("Tech %s unlocks unknown building %s" % [tid, ubid])
	for lid: String in laws:
		var l: Dictionary = laws[lid]
		var req: String = str(l.get("requires_tech", ""))
		if req != "" and not technologies.has(req):
			errors.append("Law %s requires unknown tech %s" % [lid, req])
	# Check Great Works data.
	if great_works.is_empty():
		errors.append("No Great Works defined")
	for wid: String in great_works:
		var wd: Dictionary = great_works[wid]
		if str(wd.get("name", "")) == "" or float(wd.get("gold", 0.0)) <= 0.0 or float(wd.get("effort", 0.0)) <= 0.0:
			errors.append("Great Work %s is malformed" % wid)
		var wbranch: String = str(wd.get("branch", ""))
		if wbranch != "" and not GREAT_WORK_BRANCHES.has(wbranch):
			errors.append("Great Work %s uses unknown branch %s" % [wid, wbranch])
		for gid: String in wd.get("goods", {}):
			if not resources.has(gid):
				errors.append("Great Work %s costs unknown resource %s" % [wid, gid])
	return errors


static func resource_name(rid: String) -> String:
	return str(resources.get(rid, {}).get("name", rid.capitalize()))


static func resource_color(rid: String) -> Color:
	return Color(str(resources.get(rid, {}).get("color", "#B0B7C3")))


static func building_name(bid: String) -> String:
	return str(buildings.get(bid, {}).get("name", bid.capitalize()))


static func tech_name(tid: String) -> String:
	return str(technologies.get(tid, {}).get("name", tid.capitalize()))


static func law_name(lid: String) -> String:
	return str(laws.get(lid, {}).get("name", lid.capitalize()))


static func government_name(gid: String) -> String:
	return str(governments.get(gid, {}).get("name", gid.capitalize()))


static func culture_name(cid: String) -> String:
	return str(cultures.get(cid, {}).get("name", cid.capitalize()))


static func trait_name(tid: String) -> String:
	return str(leader_traits.get(tid, {}).get("name", tid.capitalize()))


static func food_nutrition() -> PackedFloat64Array:
	var ids: Array[String] = food_ids()
	if _food_nutrition_cache.size() != ids.size():
		if resource_meta.size() != resources.size():
			ensure_meta()
		_food_nutrition_cache.resize(ids.size())
		for i: int in range(ids.size()):
			_food_nutrition_cache[i] = float((resource_meta.get(ids[i], {}) as Dictionary).get("nutrition", 1.0))
	return _food_nutrition_cache


static func food_ids() -> Array[String]:
	# Edible goods: everything in the food category plus flour, which hungry
	# towns can eat as a plain porridge when no baker is at hand.
	if _food_cache.is_empty():
		for rid: String in resources:
			if str(resources[rid].get("category", "")) == "food" or rid == "flour":
				_food_cache.append(rid)
				_food_lookup[rid] = true
	return _food_cache


static func is_food(rid: String) -> bool:
	if _food_cache.is_empty():
		food_ids()
	return _food_lookup.has(rid)


static func era_name(era: int) -> String:
	var idx: int = clampi(era - 1, 0, maxi(tech_eras.size() - 1, 0))
	return str(tech_eras[idx]) if not tech_eras.is_empty() else "Age"


static func class_display(cid: String) -> String:
	return str(class_names.get(cid, cid.capitalize()))
