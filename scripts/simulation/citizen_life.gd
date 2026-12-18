class_name CitizenLife
extends RefCounted
## Deep individual citizen model: identity, life stages, temperament, skills,
## needs, opinions, family, bonds, schedules, decisions, career, migration.
## All randomness is local and deterministic (world seed + citizen id + year).

const SCHEMA_VERSION: int = 2
const MAX_BONDS: int = 9
const MAX_DECISIONS: int = 16
const MAX_ARCHIVE: int = 40
const MAX_HOUSEHOLD_MEMBERS: int = 8
const PERIODS: Array[String] = ["dawn", "morning", "midday", "afternoon", "evening", "night"]
const PERIOD_NAMES: Dictionary = {"dawn": "Dawn", "morning": "Morning", "midday": "Midday", "afternoon": "Afternoon", "evening": "Evening", "night": "Night"}
const TEMPERAMENT_NAMES: Dictionary = {
	"ambition": "Ambitious", "compassion": "Compassionate", "caution": "Cautious",
	"curiosity": "Curious", "sociability": "Sociable", "industry": "Hard-working",
	"piety": "Devout", "loyalty": "Loyal", "thrift": "Thrifty", "boldness": "Bold",
}
const SKILL_NAMES: Dictionary = {
	"farming": "Farming", "craft": "Craft", "trade": "Trade", "learning": "Learning",
	"leadership": "Leadership", "combat": "Combat", "care": "Healing and care", "faith": "Faith",
}
const NEED_NAMES: Dictionary = {
	"food": "Food", "shelter": "Shelter", "safety": "Safety", "belonging": "Belonging",
	"esteem": "Esteem", "purpose": "Purpose", "leisure": "Leisure", "faith": "Faith",
}
const OPINION_NAMES: Dictionary = {
	"government": "Government", "ruler": "Ruler", "taxes": "Taxes", "faith": "Faith",
	"community": "Community", "war": "War effort", "laws": "Laws",
}
const NEIGHBORHOOD_BY_CLASS: Dictionary = {
	"farmers": "Fieldside Quarter", "laborers": "Riverside Quarter", "artisans": "Artisan Row",
	"merchants": "Market Quarter", "scholars": "Temple Hill", "officials": "Citadel Quarter",
	"landowners": "Citadel Quarter",
}
const NEIGHBORHOODS: Array[String] = [
	"Fieldside Quarter", "Riverside Quarter", "Artisan Row", "Market Quarter",
	"Temple Hill", "Citadel Quarter", "Old Town",
]
const NEIGHBORHOOD_BASE: Dictionary = {
	"Fieldside Quarter": 0.42, "Riverside Quarter": 0.34, "Artisan Row": 0.44,
	"Market Quarter": 0.48, "Temple Hill": 0.52, "Citadel Quarter": 0.62, "Old Town": 0.4,
}
const TRAITS: Array[String] = [
	"ambitious", "compassionate", "cautious", "curious", "loyal", "proud", "pious",
	"practical", "restless", "stubborn", "generous", "shrewd", "brave", "patient",
]
const FEARS: Array[String] = ["famine", "war", "plague", "poverty", "disgrace", "the gods", "strangers", "failure"]
const ASPIRATIONS_BY_CLASS: Dictionary = {
	"farmers": ["land", "family", "faith", "community", "wealth"],
	"laborers": ["family", "wealth", "community", "faith", "land"],
	"artisans": ["mastery", "wealth", "community", "family", "knowledge"],
	"merchants": ["wealth", "influence", "family", "knowledge", "mastery"],
	"scholars": ["knowledge", "mastery", "influence", "faith", "community"],
	"officials": ["influence", "order", "knowledge", "family", "wealth"],
	"landowners": ["influence", "land", "family", "order", "mastery"],
}
const OCCUPATIONS_BY_CLASS: Dictionary = {
	"farmers": ["Farmer", "Herder", "Orchard keeper", "Vine grower", "Ploughman"],
	"laborers": ["Laborer", "Water carrier", "Road mender", "Quarry hand", "Mill hand"],
	"artisans": ["Blacksmith", "Carpenter", "Mason", "Weaver", "Baker", "Potter", "Tanner"],
	"merchants": ["Merchant", "Trader", "Shopkeeper", "Caravan master", "Factor"],
	"scholars": ["Scholar", "Scribe", "Teacher", "Physician", "Astronomer"],
	"officials": ["Clerk", "Tax collector", "Magistrate", "Steward", "Herald"],
	"landowners": ["Landowner", "Estate steward", "Rentier", "Patron"],
}
const CLASS_LIVING_BASE: Dictionary = {
	"landowners": 0.82, "merchants": 0.72, "officials": 0.62, "scholars": 0.52,
	"artisans": 0.42, "farmers": 0.34, "laborers": 0.24,
}
const CLASS_INCOME_MULT: Dictionary = {
	"landowners": 2.4, "merchants": 1.9, "officials": 1.5, "scholars": 1.1,
	"artisans": 1.0, "farmers": 0.8, "laborers": 0.62,
}
const ACTION_LABELS: Dictionary = {
	"work": "Focused on work", "study": "Studied letters and a trade", "socialize": "Visited neighbours and friends",
	"leisure": "Rested and enjoyed simple pastimes", "pray": "Attended prayers", "courtship": "Courted a partner",
	"start_family": "Planned for children", "community_project": "Joined a community project",
	"seek_office": "Sought public office", "change_craft": "Changed craft", "improve_home": "Improved the home",
	"migrate": "Left for another town",
}
const POSSESSION_POOL: Dictionary = {
	"farmers": [["Hoe and sickle", 4.0], ["Grain chest", 8.0], ["Milking goat", 14.0], ["Wool cloak", 9.0], ["Plough share", 18.0]],
	"laborers": [["Wool cloak", 8.0], ["Copper kettle", 6.0], ["Work boots", 5.0], ["Market basket", 3.0], ["Prayer beads", 4.0]],
	"artisans": [["Tool roll", 7.0], ["Workbench", 16.0], ["Wool cloak", 9.0], ["Brass lamp", 11.0], ["Apprentice contract", 12.0]],
	"merchants": [["Ledger book", 10.0], ["Pack mule", 22.0], ["Fine cloak", 20.0], ["Scales and weights", 12.0], ["Strongbox", 26.0]],
	"scholars": [["Writing slate", 4.0], ["Book of hours", 18.0], ["Ink and quills", 6.0], ["Brass lamp", 11.0], ["Star chart", 20.0]],
	"officials": [["Seal ring", 16.0], ["Ledger book", 10.0], ["Fine cloak", 20.0], ["Writing desk", 24.0], ["Horse", 40.0]],
	"landowners": [["Fine cloak", 20.0], ["Horse", 40.0], ["Silver cup", 28.0], ["Estate ledger", 14.0], ["Hunting hound", 30.0]],
}


static func _local_rng(world: Variant, salt: String) -> RandomNumberGenerator:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	var base_seed: int = int(world.seed_value) if world != null else 1
	r.seed = hash("%d:%s" % [base_seed, salt])
	return r


static func rng_for(world: Variant, c: Dictionary, purpose: String, year: int = -1) -> RandomNumberGenerator:
	var y: int = int(world.year) if year < 0 and world != null else year
	return _local_rng(world, "%s:%d:%d:%d" % [purpose, int(c.get("id", 0)), y, int(c.get("look", 0))])


static func life_stage_for(age: int) -> String:
	if age < 13:
		return "Child"
	if age < 18:
		return "Youth"
	if age < 60:
		return "Adult"
	return "Elder"


static func skill_for_occupation(occupation: String, class_id: String) -> String:
	var job: String = occupation.to_lower()
	if job.contains("farmer") or job.contains("herd") or job.contains("orchard") or job.contains("vine") or job.contains("plough") or job.contains("grower") or job.contains("shepherd"):
		return "farming"
	if job.contains("smith") or job.contains("carpenter") or job.contains("mason") or job.contains("weaver") or job.contains("baker") or job.contains("potter") or job.contains("tanner") or job.contains("craft") or job.contains("artisan"):
		return "craft"
	if job.contains("merchant") or job.contains("trader") or job.contains("shop") or job.contains("caravan") or job.contains("factor"):
		return "trade"
	if job.contains("scholar") or job.contains("scribe") or job.contains("teacher") or job.contains("physician") or job.contains("astronomer"):
		return "learning"
	if job.contains("clerk") or job.contains("tax") or job.contains("magistrate") or job.contains("steward") or job.contains("herald") or job.contains("landowner") or job.contains("rentier") or job.contains("patron"):
		return "leadership"
	if job.contains("soldier") or job.contains("guard") or job.contains("militia") or job.contains("watch"):
		return "combat"
	if job.contains("healer") or job.contains("midwife") or job.contains("nurse") or job.contains("herbalist"):
		return "care"
	if job.contains("priest") or job.contains("monk") or job.contains("acolyte") or job.contains("shrine"):
		return "faith"
	match class_id:
		"farmers": return "farming"
		"artisans": return "craft"
		"merchants": return "trade"
		"scholars": return "learning"
		"officials", "landowners": return "leadership"
		_: return "craft"


static func class_index(class_id: String) -> int:
	var ids: Array = ["laborers", "farmers", "artisans", "merchants", "scholars", "officials", "landowners"]
	return ids.find(class_id)


static func living_standard_label(score: float) -> String:
	if score < 0.28:
		return "Struggling"
	if score < 0.45:
		return "Modest"
	if score < 0.62:
		return "Comfortable"
	if score < 0.8:
		return "Prosperous"
	return "Wealthy"


static func neighborhood_for_class(class_id: String) -> String:
	return str(NEIGHBORHOOD_BY_CLASS.get(class_id, "Old Town"))


static func _pick(rng: RandomNumberGenerator, arr: Array) -> Variant:
	if arr.is_empty():
		return null
	return arr[rng.randi_range(0, arr.size() - 1)]


static func _surname_of(full_name: String) -> String:
	var base: String = full_name.strip_edges()
	var ep: int = base.find(" the ")
	if ep >= 0:
		base = base.substr(0, ep)
	var parts: PackedStringArray = base.split(" ", false)
	if parts.size() >= 2:
		return parts[parts.size() - 1]
	return base


static func _living_all(s: Variant) -> Array:
	var out: Array = []
	if s == null:
		return out
	if s.citizens is Array:
		out.append_array(s.citizens)
	if s.household_members is Array:
		out.append_array(s.household_members)
	return out


static func _pending_count(pending: Array) -> int:
	var n: int = 0
	for pv: Variant in pending:
		if typeof(pv) == TYPE_DICTIONARY:
			n += 1
	return n


static func _trait_list(rng: RandomNumberGenerator) -> Array:
	var pool: Array = TRAITS.duplicate()
	var out: Array = []
	for i: int in range(2):
		if pool.is_empty():
			break
		var idx: int = rng.randi_range(0, pool.size() - 1)
		out.append(pool[idx])
		pool.remove_at(idx)
	return out


static func _initial_temperament(rng: RandomNumberGenerator, traits: Array, class_id: String, age: int) -> Dictionary:
	var t: Dictionary = {}
	for key: String in TEMPERAMENT_NAMES.keys():
		t[key] = snappedf(clampf(0.5 + rng.randf_range(-0.16, 0.16), 0.05, 0.95), 0.01)
	var bumps: Dictionary = {
		"ambitious": {"ambition": 0.28}, "compassionate": {"compassion": 0.28},
		"cautious": {"caution": 0.26}, "curious": {"curiosity": 0.27},
		"loyal": {"loyalty": 0.27}, "proud": {"ambition": 0.14, "loyalty": -0.06},
		"pious": {"piety": 0.28}, "practical": {"thrift": 0.22, "industry": 0.14},
		"restless": {"boldness": 0.2, "sociability": 0.14, "caution": -0.12},
		"stubborn": {"boldness": 0.14, "caution": -0.08, "ambition": 0.08},
		"generous": {"compassion": 0.2, "thrift": -0.12},
		"shrewd": {"thrift": 0.2, "ambition": 0.12},
		"brave": {"boldness": 0.28, "caution": -0.1},
		"patient": {"caution": 0.16, "industry": 0.12, "boldness": -0.08},
	}
	for tr: Variant in traits:
		var b: Dictionary = bumps.get(str(tr), {})
		for k: String in b.keys():
			t[k] = float(t[k]) + float(b[k])
	match class_id:
		"farmers": t["industry"] = float(t["industry"]) + 0.1; t["thrift"] = float(t["thrift"]) + 0.08
		"laborers": t["industry"] = float(t["industry"]) + 0.08; t["boldness"] = float(t["boldness"]) + 0.05
		"artisans": t["industry"] = float(t["industry"]) + 0.1; t["curiosity"] = float(t["curiosity"]) + 0.08
		"merchants": t["thrift"] = float(t["thrift"]) + 0.1; t["ambition"] = float(t["ambition"]) + 0.1
		"scholars": t["curiosity"] = float(t["curiosity"]) + 0.16; t["caution"] = float(t["caution"]) + 0.06
		"officials": t["loyalty"] = float(t["loyalty"]) + 0.1; t["ambition"] = float(t["ambition"]) + 0.08
		"landowners": t["ambition"] = float(t["ambition"]) + 0.12; t["loyalty"] = float(t["loyalty"]) + 0.08
	if age < 25:
		t["boldness"] = float(t["boldness"]) + 0.08; t["caution"] = float(t["caution"]) - 0.06
	elif age >= 55:
		t["caution"] = float(t["caution"]) + 0.1; t["thrift"] = float(t["thrift"]) + 0.06; t["boldness"] = float(t["boldness"]) - 0.06
	for k: String in t.keys():
		t[k] = snappedf(clampf(float(t[k]), 0.05, 0.95), 0.01)
	return t


static func _default_skills(rng: RandomNumberGenerator, class_id: String, occupation: String, age: int, temperament: Dictionary) -> Dictionary:
	var primary: String = skill_for_occupation(occupation, class_id)
	var base: float = clampf(float(age - 12) / 55.0, 0.05, 0.7)
	var skills: Dictionary = {}
	for key: String in SKILL_NAMES.keys():
		var v: float = 0.06 + rng.randf_range(0.0, 0.12)
		if key == primary:
			v = base + float(temperament.get("industry", 0.5)) * 0.22 + float(temperament.get("curiosity", 0.5)) * 0.08
		elif key == "learning":
			v = 0.08 + float(temperament.get("curiosity", 0.5)) * 0.16
		elif key == "faith":
			v = 0.1 + float(temperament.get("piety", 0.5)) * 0.25
		elif key == "leadership":
			v = 0.05 + float(temperament.get("ambition", 0.5)) * 0.14 + float(temperament.get("sociability", 0.5)) * 0.1
		elif key == "combat":
			v = 0.05 + float(temperament.get("boldness", 0.5)) * 0.16
		skills[key] = snappedf(clampf(v, 0.02, 0.95), 0.01)
	return skills


static func _default_education(rng: RandomNumberGenerator, c: Dictionary, s: Variant) -> Dictionary:
	var age: int = int(c.get("age", 0))
	var cls: String = str(c.get("class_id", "laborers"))
	var has_school: bool = s != null and (int(s.buildings.get("school", 0)) > 0 or int(s.buildings.get("library", 0)) > 0)
	var lit: float = 0.04 + rng.randf_range(0.0, 0.08)
	if cls == "scholars" or cls == "officials" or cls == "merchants":
		lit += 0.45
	elif cls == "artisans" or cls == "landowners":
		lit += 0.2
	if has_school and age >= 7:
		lit += 0.18
	if age < 7:
		lit = 0.0
	var years: int = 0
	if age >= 7 and has_school:
		years = clampi(age - 6, 0, 10)
	elif age >= 7 and (cls == "scholars" or cls == "officials" or cls == "merchants"):
		years = clampi(age - 6, 0, 8)
	var level: String = "None"
	if years > 0:
		level = "Basic lessons"
	if years >= 5 or lit >= 0.55:
		level = "Schooled"
	if cls == "scholars" or (lit >= 0.75 and age >= 22):
		level = "Advanced study"
	if age < 7:
		level = "Too young"
	return {
		"level": level, "literacy": snappedf(clampf(lit, 0.0, 1.0), 0.01), "years": years,
		"apprenticeship": "", "mentor_id": -1, "mentor_name": "", "schooled": has_school,
		"milestones": {},
	}


static func _default_preferences(rng: RandomNumberGenerator, c: Dictionary) -> Dictionary:
	var cls: String = str(c.get("class_id", "laborers"))
	var foods: Array = ["Barley bread", "Bean stew", "Oat porridge", "Root soup", "Cheese and bread", "Roast fowl", "Honey cakes", "River fish"]
	var pastimes: Array = ["Storytelling", "Music and song", "Board games", "Gardening", "Long walks", "Carving", "Reading", "Gossip at the well", "Prayer", "Wrestling"]
	var ideals: Array = ["Family", "Honour", "Wealth", "Learning", "Faith", "Freedom", "Order", "Craft", "Land", "Friendship"]
	var t: Dictionary = c.get("temperament", {})
	var pastime: String = str(_pick(rng, pastimes))
	if float(t.get("piety", 0.5)) > 0.65:
		pastime = "Prayer"
	elif float(t.get("curiosity", 0.5)) > 0.68:
		pastime = "Reading" if cls != "laborers" else "Storytelling"
	elif float(t.get("sociability", 0.5)) > 0.68:
		pastime = "Gossip at the well"
	elif float(t.get("industry", 0.5)) > 0.68:
		pastime = "Gardening" if cls == "farmers" else "Carving"
	var ideal: String = str(_pick(rng, ideals))
	match str(c.get("aspiration", "")):
		"faith": ideal = "Faith"
		"knowledge", "mastery": ideal = "Learning" if str(c.get("aspiration", "")) == "knowledge" else "Craft"
		"family": ideal = "Family"
		"wealth": ideal = "Wealth"
		"influence", "order": ideal = "Order"
		"land": ideal = "Land"
		"community": ideal = "Friendship"
	return {"favorite_food": str(_pick(rng, foods)), "pastime": pastime, "ideal": ideal}


static func _default_possessions(rng: RandomNumberGenerator, class_id: String, wealth: float) -> Array:
	var pool: Array = POSSESSION_POOL.get(class_id, POSSESSION_POOL["laborers"])
	var out: Array = []
	var count: int = 1 + (1 if wealth > 8.0 else 0) + (1 if wealth > 25.0 else 0)
	for i: int in range(mini(count, pool.size())):
		var item: Array = pool[i]
		out.append({"name": str(item[0]), "value": float(item[1])})
	return out


static func _possessions_value(possessions: Array) -> float:
	var total: float = 0.0
	for p: Variant in possessions:
		if typeof(p) == TYPE_DICTIONARY:
			total += float((p as Dictionary).get("value", 0.0))
	return total


static func _default_opinions(rng: RandomNumberGenerator, c: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: String in OPINION_NAMES.keys():
		out[k] = snappedf(clampf(0.5 + rng.randf_range(-0.08, 0.08), 0.05, 0.95), 0.01)
	return out


static func _default_needs(rng: RandomNumberGenerator) -> Dictionary:
	var out: Dictionary = {}
	for k: String in NEED_NAMES.keys():
		out[k] = snappedf(clampf(0.55 + rng.randf_range(-0.08, 0.08), 0.05, 0.95), 0.01)
	return out


static func _routine_act(activity: String, place: String, work: bool = false) -> Dictionary:
	return {"activity": activity, "place": place, "work": work}


static func _has_building(s: Variant, id: String) -> bool:
	return s != null and int(s.buildings.get(id, 0)) > 0


static func _work_place_for(c: Dictionary, s: Variant) -> String:
	var cls: String = str(c.get("class_id", "laborers"))
	var job: String = str(c.get("occupation", "")).to_lower()
	if cls == "farmers" or job.contains("farmer") or job.contains("herd") or job.contains("orchard") or job.contains("plough") or job.contains("grower"):
		return "field"
	if job.contains("mill") or job.contains("baker"):
		return "work"
	if job.contains("merchant") or job.contains("trader") or job.contains("shop") or job.contains("factor") or job.contains("caravan"):
		return "market" if _has_building(s, "market") else "plaza"
	if job.contains("scholar") or job.contains("scribe") or job.contains("teacher") or job.contains("astronomer"):
		if _has_building(s, "library"):
			return "library"
		if _has_building(s, "school"):
			return "school"
		return "home"
	if job.contains("physician") or job.contains("healer"):
		return "hospital" if _has_building(s, "hospital") else "home"
	if job.contains("clerk") or job.contains("tax") or job.contains("magistrate") or job.contains("steward") or job.contains("herald"):
		return "council" if _has_building(s, "council_hall") else "work"
	if cls == "landowners":
		return "field" if _has_building(s, "cropland") or _has_building(s, "pasture") else "home"
	if cls == "laborers":
		if job.contains("quarry") and _has_building(s, "quarry"):
			return "quarry"
		if job.contains("mill") and _has_building(s, "mill"):
			return "work"
		return "work"
	if cls == "artisans":
		if job.contains("smith") or job.contains("forge"):
			return "work"
		return "work"
	return "work"


static func _work_activity_for(c: Dictionary, s: Variant) -> String:
	var cls: String = str(c.get("class_id", "laborers"))
	var job: String = str(c.get("occupation", "")).to_lower()
	if job.contains("herd") or job.contains("shepherd"):
		return "Tend the herds"
	if job.contains("orchard") or job.contains("vine"):
		return "Tend the orchard and vines"
	if cls == "farmers" or job.contains("farmer") or job.contains("plough") or job.contains("grower"):
		return "Work the fields"
	if job.contains("smith") or job.contains("forge"):
		return "Forge iron at the anvil"
	if job.contains("carpenter"):
		return "Cut and join timber"
	if job.contains("mason"):
		return "Dress stone for building"
	if job.contains("weaver"):
		return "Weave cloth at the loom"
	if job.contains("baker"):
		return "Bake bread for the town"
	if job.contains("potter"):
		return "Shape clay into pots"
	if job.contains("tanner"):
		return "Cure hides for leather"
	if job.contains("merchant") or job.contains("trader") or job.contains("shop") or job.contains("factor"):
		return "Trade goods and keep accounts"
	if job.contains("caravan"):
		return "Load packs for the caravan"
	if job.contains("scholar") or job.contains("scribe"):
		return "Copy texts and keep records"
	if job.contains("teacher"):
		return "Teach letters to the young"
	if job.contains("physician") or job.contains("healer"):
		return "Treat the sick and hurt"
	if job.contains("astronomer"):
		return "Watch the sky and keep tables"
	if job.contains("clerk") or job.contains("tax") or job.contains("magistrate") or job.contains("steward") or job.contains("herald"):
		return "Keep the council's records"
	if cls == "landowners":
		return "Manage the estate and rents"
	if job.contains("quarry"):
		return "Cut stone in the quarry"
	if job.contains("water"):
		return "Carry water from the well"
	if job.contains("road"):
		return "Mend the roads"
	if job.contains("mill"):
		return "Work the mill"
	return "Haul stone, timber, and goods"


static func build_schedule(c: Dictionary, s: Variant) -> Dictionary:
	var age: int = int(c.get("age", 0))
	var stage: String = life_stage_for(age)
	var cls: String = str(c.get("class_id", "laborers"))
	var t: Dictionary = c.get("temperament", {})
	var work_place: String = _work_place_for(c, s)
	var work_act: String = _work_activity_for(c, s)
	var has_school: bool = _has_building(s, "school") or _has_building(s, "library")
	var routine: Dictionary = {}
	if stage == "Child":
		routine["dawn"] = _routine_act("Wake and eat with family", "home")
		routine["morning"] = _routine_act("Lessons and play" if has_school else "Chores and play", "school" if has_school else "home")
		routine["midday"] = _routine_act("Run errands for the household", "market" if _has_building(s, "market") else "plaza")
		routine["afternoon"] = _routine_act("Play with friends", "plaza")
		routine["evening"] = _routine_act("Family supper and stories", "home")
		routine["night"] = _routine_act("Sleep", "home")
	elif stage == "Youth":
		routine["dawn"] = _routine_act("Wake and help at home", "home")
		routine["morning"] = _routine_act("Learn letters" if has_school and float(t.get("curiosity", 0.5)) > 0.55 else "Learn a trade", "school" if has_school and float(t.get("curiosity", 0.5)) > 0.55 else work_place, true)
		routine["midday"] = _routine_act("Eat and rest", "home")
		routine["afternoon"] = _routine_act(work_act, work_place, true)
		routine["evening"] = _routine_act("Meet friends in the square", "plaza")
		routine["night"] = _routine_act("Sleep", "home")
	elif stage == "Elder":
		routine["dawn"] = _routine_act("Wake early and break bread", "home")
		routine["morning"] = _routine_act("Tend the garden and mend tools", "home")
		routine["midday"] = _routine_act("Advise neighbours and share news", "plaza")
		routine["afternoon"] = _routine_act("Rest in the shade" if float(t.get("industry", 0.5)) < 0.5 else "Mend nets and tools", "home")
		routine["evening"] = _routine_act("Tell stories to the young", "plaza")
		routine["night"] = _routine_act("Sleep", "home")
	else:
		routine["dawn"] = _routine_act("Break bread with the household", "home")
		routine["morning"] = _routine_act(work_act, work_place, true)
		routine["midday"] = _routine_act("Eat and rest", "home")
		routine["afternoon"] = _routine_act(work_act, work_place, true)
		var eve_place: String = "plaza"
		var eve_act: String = "Visit neighbours and share news"
		if float(t.get("sociability", 0.5)) < 0.35:
			eve_place = "home"
			eve_act = "Read or mend by the lamp"
		elif float(t.get("piety", 0.5)) > 0.68:
			eve_place = "plaza"
			eve_act = "Attend evening prayers"
		elif cls == "merchants" and float(t.get("thrift", 0.5)) > 0.6:
			eve_place = "home"
			eve_act = "Count coin and check the ledger"
		routine["evening"] = _routine_act(eve_act, eve_place)
		routine["night"] = _routine_act("Sleep", "home")
	return routine


static func _seasonal_activity(c: Dictionary, month: int) -> String:
	var cls: String = str(c.get("class_id", "laborers"))
	var job: String = str(c.get("occupation", "")).to_lower()
	var winter: bool = month == 11 or month <= 1
	var spring: bool = month >= 2 and month <= 4
	var summer: bool = month >= 5 and month <= 7
	if cls == "farmers" or job.contains("farmer") or job.contains("plough") or job.contains("grower"):
		if winter:
			return "Mending tools and feeding stock"
		if spring:
			return "Sowing and ploughing"
		if summer:
			return "Weeding and tending crops"
		return "Harvesting and storing grain"
	if job.contains("herd") or job.contains("shepherd"):
		return "Sheltering the herd" if winter else "Grazing the herd"
	if job.contains("orchard") or job.contains("vine"):
		return "Pruning and pressing" if month >= 8 and month <= 10 else ("Pruning vines" if winter else "Tending the orchard")
	if cls == "artisans" or cls == "laborers":
		return "Mending tools by the fire" if winter else _work_activity_for(c, null)
	if cls == "merchants":
		return "Planning spring caravans" if winter else "Trading at the market"
	if cls == "scholars":
		return "Reading by the lamp" if winter else "Teaching and copying texts"
	if cls == "officials" or cls == "landowners":
		return "Holding winter court" if winter else "Riding the bounds and hearing disputes"
	return _work_activity_for(c, null)


static func _faith_name(world: Variant, civ: Variant) -> String:
	if civ == null:
		return "Old Faith"
	var rel: Dictionary = ReligionSim.religion_by_id(world, int(civ.religion_id))
	var nm: String = str(rel.get("name", "")) if not rel.is_empty() else ""
	return nm if nm != "" else "Old Faith"


static func ensure_citizen_fields(world: Variant, civ: Variant, s: Variant, c: Dictionary) -> void:
	if c.is_empty():
		return
	var cid: int = int(c.get("id", 0))
	var age: int = int(c.get("age", 18))
	c["age"] = age
	c["life_stage"] = life_stage_for(age)
	if not c.has("birth_year"):
		c["birth_year"] = int(world.year) - age if world != null else -age
	if not c.has("personality") or typeof(c.get("personality")) != TYPE_ARRAY or (c.get("personality") as Array).is_empty():
		var trng: RandomNumberGenerator = _local_rng(world, "traits:%d" % cid)
		c["personality"] = _trait_list(trng)
	if not c.has("aspiration") or str(c.get("aspiration", "")) == "":
		var arng: RandomNumberGenerator = _local_rng(world, "asp:%d" % cid)
		var pool: Array = ASPIRATIONS_BY_CLASS.get(str(c.get("class_id", "farmers")), ["family", "community", "wealth"])
		c["aspiration"] = str(_pick(arng, pool))
	if not c.has("fear") or str(c.get("fear", "")) == "":
		c["fear"] = str(_pick(_local_rng(world, "fear:%d" % cid), FEARS))
	if not c.has("loyalty") or str(c.get("loyalty", "")) == "":
		c["loyalty"] = "loyal to family"
	if not c.has("beliefs") or typeof(c.get("beliefs")) != TYPE_ARRAY:
		c["beliefs"] = ["The old ways matter."]
	if not c.has("religion_name") or str(c.get("religion_name", "")) == "":
		c["religion_name"] = _faith_name(world, civ)
	if not c.has("religion_id"):
		c["religion_id"] = int(civ.religion_id) if civ != null else -1
	if not c.has("culture") or str(c.get("culture", "")) == "":
		c["culture"] = str(civ.culture_name) if civ != null else "Local"
	if not c.has("culture_identity"):
		c["culture_identity"] = str(c.get("culture", "Local"))
	if not c.has("heritage"):
		c["heritage"] = str(c.get("culture", "Local"))
	if not c.has("wealth"):
		c["wealth"] = 0.0
	if not c.has("temperament") or typeof(c.get("temperament")) != TYPE_DICTIONARY:
		var trng2: RandomNumberGenerator = _local_rng(world, "temp:%d" % cid)
		c["temperament"] = _initial_temperament(trng2, c.get("personality", []), str(c.get("class_id", "laborers")), age)
	if not c.has("occupation") or str(c.get("occupation", "")) == "":
		var orng: RandomNumberGenerator = _local_rng(world, "occ:%d" % cid)
		var opool: Array = OCCUPATIONS_BY_CLASS.get(str(c.get("class_id", "laborers")), ["Laborer"])
		c["occupation"] = str(_pick(orng, opool))
	if age < 13:
		c["occupation"] = "Child"
	elif age < 18 and not str(c.get("occupation", "")).to_lower().contains("apprentice") and str(c.get("occupation", "")) == "Child":
		c["occupation"] = "Apprentice"
	if not c.has("employment_status") or str(c.get("employment_status", "")) == "":
		if age < 13:
			c["employment_status"] = "Child"
		elif age < 18:
			c["employment_status"] = "Apprentice" if _has_building(s, "school") == false else "Student"
		elif age >= 60 and str(c.get("class_id", "")) in ["laborers", "farmers", "artisans"]:
			c["employment_status"] = "Retired"
		else:
			c["employment_status"] = "Working"
	if not c.has("workplace") or str(c.get("workplace", "")) == "":
		c["workplace"] = _work_place_for(c, s)
	if not c.has("workplace_name") or str(c.get("workplace_name", "")) == "":
		c["workplace_name"] = workplace_label(str(c.get("workplace", "work")), s)
	if not c.has("skills") or typeof(c.get("skills")) != TYPE_DICTIONARY:
		var srng: RandomNumberGenerator = _local_rng(world, "skills:%d" % cid)
		c["skills"] = _default_skills(srng, str(c.get("class_id", "laborers")), str(c.get("occupation", "")), age, c.get("temperament", {}))
	else:
		for k: String in SKILL_NAMES.keys():
			if not (c.get("skills") as Dictionary).has(k):
				(c.get("skills") as Dictionary)[k] = 0.1
	if not c.has("education") or typeof(c.get("education")) != TYPE_DICTIONARY:
		var erng: RandomNumberGenerator = _local_rng(world, "edu:%d" % cid)
		c["education"] = _default_education(erng, c, s)
	if not c.has("preferences") or typeof(c.get("preferences")) != TYPE_DICTIONARY:
		var prng: RandomNumberGenerator = _local_rng(world, "pref:%d" % cid)
		c["preferences"] = _default_preferences(prng, c)
	if not c.has("needs") or typeof(c.get("needs")) != TYPE_DICTIONARY:
		c["needs"] = _default_needs(_local_rng(world, "needs:%d" % cid))
	else:
		for k: String in NEED_NAMES.keys():
			if not (c.get("needs") as Dictionary).has(k):
				(c.get("needs") as Dictionary)[k] = 0.5
	if not c.has("mood"):
		var msum: float = 0.0
		for mk: String in NEED_NAMES.keys():
			msum += float((c.get("needs") as Dictionary).get(mk, 0.5))
		c["mood"] = snappedf(clampf(msum / float(NEED_NAMES.size()), 0.0, 1.0), 0.01)
	if not c.has("opinions") or typeof(c.get("opinions")) != TYPE_DICTIONARY:
		c["opinions"] = _default_opinions(_local_rng(world, "op:%d" % cid), c)
	else:
		for k: String in OPINION_NAMES.keys():
			if not (c.get("opinions") as Dictionary).has(k):
				(c.get("opinions") as Dictionary)[k] = 0.5
	if not c.has("possessions") or typeof(c.get("possessions")) != TYPE_ARRAY:
		c["possessions"] = _default_possessions(_local_rng(world, "poss:%d" % cid), str(c.get("class_id", "laborers")), float(c.get("wealth", 0.0)))
	if age < 13:
		c["possessions"] = []
	if not c.has("possessions_value") or age < 13:
		c["possessions_value"] = _possessions_value(c.get("possessions", []))
	if not c.has("home"):
		c["home"] = "Family house" if age < 18 else ("Rented room" if str(c.get("class_id", "")) == "laborers" else "House")
	if not c.has("home_quality"):
		var hrng: RandomNumberGenerator = _local_rng(world, "home:%d" % cid)
		c["home_quality"] = snappedf(clampf(float(CLASS_LIVING_BASE.get(str(c.get("class_id", "laborers")), 0.3)) + hrng.randf_range(-0.08, 0.08), 0.1, 0.95), 0.01)
	if not c.has("living_score"):
		update_living_standard(c)
	if not c.has("living_standard"):
		c["living_standard"] = living_standard_label(float(c.get("living_score", 0.4)))
	if not c.has("income"):
		var irng: RandomNumberGenerator = _local_rng(world, "inc:%d" % cid)
		var wage: float = maxf(1.0, float(s.avg_wage) * 12.0) if s != null else 12.0
		c["income"] = snappedf(wage * float(CLASS_INCOME_MULT.get(str(c.get("class_id", "laborers")), 0.8)) * (0.7 + float((c.get("skills") as Dictionary).get(skill_for_occupation(str(c.get("occupation", "")), str(c.get("class_id", ""))), 0.2)) * 0.5) * irng.randf_range(0.85, 1.15), 0.1)
	if age < 13:
		c["income"] = 0.0
	if not c.has("career_rank") or str(c.get("career_rank", "")) == "":
		c["career_rank"] = _rank_for(c)
	if not c.has("career_history") or typeof(c.get("career_history")) != TYPE_ARRAY:
		c["career_history"] = []
	if not c.has("work_years"):
		c["work_years"] = maxi(0, age - 16)
	if not c.has("experience"):
		c["experience"] = float(maxi(0, age - 16))
	if not c.has("routine") or typeof(c.get("routine")) != TYPE_DICTIONARY or (c.get("routine") as Dictionary).is_empty():
		c["routine"] = build_schedule(c, s)
	if not c.has("current_activity") or str(c.get("current_activity", "")) == "":
		c["current_activity"] = _seasonal_activity(c, int(world.month) if world != null else 0)
	if not c.has("spouse_id"):
		c["spouse_id"] = -1
	if not c.has("parents") or typeof(c.get("parents")) != TYPE_ARRAY:
		c["parents"] = []
	if not c.has("children") or typeof(c.get("children")) != TYPE_ARRAY:
		c["children"] = []
	if not c.has("siblings") or typeof(c.get("siblings")) != TYPE_ARRAY:
		c["siblings"] = []
	if not c.has("dependents") or typeof(c.get("dependents")) != TYPE_ARRAY:
		c["dependents"] = []
	if not c.has("household_id") or str(c.get("household_id", "")) == "":
		c["household_id"] = "House %d" % cid
	if not c.has("household_role") or str(c.get("household_role", "")) == "":
		c["household_role"] = "Child" if age < 18 else ("Elder" if age >= 60 else "Head")
	if not c.has("bonds") or typeof(c.get("bonds")) != TYPE_ARRAY:
		c["bonds"] = []
	if not c.has("relationships") or typeof(c.get("relationships")) != TYPE_ARRAY:
		c["relationships"] = []
	if not c.has("family") or typeof(c.get("family")) != TYPE_ARRAY:
		c["family"] = []
	if not c.has("neighborhood") or str(c.get("neighborhood", "")) == "":
		c["neighborhood"] = neighborhood_for_class(str(c.get("class_id", "laborers")))
	if not c.has("community") or typeof(c.get("community")) != TYPE_DICTIONARY:
		c["community"] = {"name": str(c.get("neighborhood", "Old Town")) + " folk", "standing": 0.35, "role": "Resident"}
	if not c.has("history") or typeof(c.get("history")) != TYPE_ARRAY:
		c["history"] = []
	if not c.has("decision_log") or typeof(c.get("decision_log")) != TYPE_ARRAY:
		c["decision_log"] = []
	if not c.has("last_decision") or typeof(c.get("last_decision")) != TYPE_DICTIONARY:
		c["last_decision"] = {}
	if not c.has("migrated_year"):
		c["migrated_year"] = -999
	if not c.has("last_life_year"):
		c["last_life_year"] = (int(world.year) - 1) if world != null else -1
	if not c.has("roster_tier"):
		c["roster_tier"] = "core"
	if not c.has("links_version"):
		c["links_version"] = 0
	if not c.has("schema_version"):
		c["schema_version"] = SCHEMA_VERSION
	c["schema_version"] = SCHEMA_VERSION


static func workplace_label(place: String, s: Variant) -> String:
	match place:
		"field": return "Fields and pastures"
		"work": return "Workshop and yards"
		"market": return "Market square" if _has_building(s, "market") else "Town square"
		"school": return "School"
		"library": return "Library"
		"hospital": return "Hospital"
		"council": return "Council hall"
		"quarry": return "Quarry"
		"plaza": return "Town square"
		"home": return "Home"
		_: return "Town"


static func _rank_for(c: Dictionary) -> String:
	var age: int = int(c.get("age", 0))
	if age < 13:
		return "Child"
	if age < 18:
		return "Apprentice"
	var cls: String = str(c.get("class_id", "laborers"))
	var primary: String = skill_for_occupation(str(c.get("occupation", "")), cls)
	var val: float = float((c.get("skills") as Dictionary).get(primary, 0.2))
	if val < 0.25:
		return "Novice"
	if val < 0.45:
		return "Journeyman"
	if val < 0.65:
		return "Skilled hand"
	if val < 0.82:
		return "Master"
	return "Grand master"


static func update_living_standard(c: Dictionary) -> void:
	var cls: String = str(c.get("class_id", "laborers"))
	var wealth: float = maxf(0.0, float(c.get("wealth", 0.0)))
	var base: float = float(CLASS_LIVING_BASE.get(cls, 0.3))
	var wealth_part: float = clampf(log(1.0 + wealth) / log(1.0 + 120.0), 0.0, 1.0)
	var score: float = base * 0.55 + wealth_part * 0.2 + float(c.get("home_quality", 0.4)) * 0.17 + clampf(float(c.get("possessions_value", 0.0)) / 120.0, 0.0, 1.0) * 0.08
	c["living_score"] = snappedf(clampf(score, 0.05, 0.98), 0.01)
	c["living_standard"] = living_standard_label(float(c["living_score"]))


static func _append_history(c: Dictionary, text: String, cap: int = 24) -> void:
	var hist: Array = c.get("history", [])
	hist.append(text)
	while hist.size() > cap:
		hist.pop_front()
	c["history"] = hist


static func _append_decision(c: Dictionary, year: int, action: String, reason: String) -> void:
	var log_arr: Array = c.get("decision_log", [])
	log_arr.append({"year": year, "age": int(c.get("age", 0)), "action": action, "reason": reason})
	while log_arr.size() > MAX_DECISIONS:
		log_arr.pop_front()
	c["decision_log"] = log_arr
	c["last_decision"] = {"year": year, "age": int(c.get("age", 0)), "action": action, "label": str(ACTION_LABELS.get(action, action)), "reason": reason}


static func ensure_neighborhoods(s: Variant) -> void:
	if s == null:
		return
	if typeof(s.neighborhoods) != TYPE_DICTIONARY:
		s.neighborhoods = {}
	for nb: String in NEIGHBORHOODS:
		if not s.neighborhoods.has(nb):
			s.neighborhoods[nb] = {
				"quality": float(NEIGHBORHOOD_BASE.get(nb, 0.4)), "projects": 0,
				"level": 1, "residents": 0, "history": [],
			}


static func _find_any(world: Variant, id: int) -> Dictionary:
	if world == null or id < 0:
		return {}
	for s: Variant in world.settlements:
		for cv: Variant in (s.citizens as Array) + (s.household_members as Array):
			if typeof(cv) == TYPE_DICTIONARY and int((cv as Dictionary).get("id", -1)) == id:
				return cv
		for av: Variant in s.citizen_archive:
			if typeof(av) == TYPE_DICTIONARY and int((av as Dictionary).get("id", -1)) == id:
				return av
	return {}


static func _name_for(world: Variant, s: Variant, id: int) -> String:
	if id < 0:
		return ""
	if s != null:
		for cv: Variant in _living_all(s):
			if typeof(cv) == TYPE_DICTIONARY and int((cv as Dictionary).get("id", -1)) == id:
				return str((cv as Dictionary).get("name", ""))
		for av: Variant in s.citizen_archive:
			if typeof(av) == TYPE_DICTIONARY and int((av as Dictionary).get("id", -1)) == id:
				return str((av as Dictionary).get("name", ""))
	var other: Dictionary = _find_any(world, id)
	return str(other.get("name", ""))


static func _add_bond(c: Dictionary, other_id: int, other_name: String, kind: String, strength: float) -> void:
	if other_id < 0 or other_id == int(c.get("id", -1)):
		return
	var bonds: Array = c.get("bonds", [])
	for bv: Variant in bonds:
		if typeof(bv) == TYPE_DICTIONARY and int((bv as Dictionary).get("id", -1)) == other_id:
			var b: Dictionary = bv
			if kind == "Spouse" or kind == "Parent" or kind == "Child" or kind == "Sibling" or kind == "Mentor" or kind == "Apprentice":
				b["kind"] = kind
			b["strength"] = snappedf(clampf(maxf(float(b.get("strength", 0.3)), strength), 0.05, 1.0), 0.01)
			b["name"] = other_name
			return
	if bonds.size() >= MAX_BONDS:
		return
	bonds.append({"id": other_id, "name": other_name, "kind": kind, "strength": snappedf(clampf(strength, 0.05, 1.0), 0.01)})
	c["bonds"] = bonds


static func _link_bond(a: Dictionary, b: Dictionary, kind_a: String, kind_b: String, strength: float) -> void:
	_add_bond(a, int(b.get("id", -1)), str(b.get("name", "")), kind_a, strength)
	_add_bond(b, int(a.get("id", -1)), str(a.get("name", "")), kind_b, strength)


static func link_spouses(a: Dictionary, b: Dictionary) -> void:
	if a.is_empty() or b.is_empty() or int(a.get("id", -1)) == int(b.get("id", -1)):
		return
	a["spouse_id"] = int(b.get("id", -1))
	b["spouse_id"] = int(a.get("id", -1))
	var hid: String = "House %d" % mini(int(a.get("id", 0)), int(b.get("id", 0)))
	a["household_id"] = hid
	b["household_id"] = hid
	a["household_role"] = "Elder" if int(a.get("age", 0)) >= 60 else "Head"
	b["household_role"] = "Elder" if int(b.get("age", 0)) >= 60 else "Spouse"
	_link_bond(a, b, "Spouse", "Spouse", 0.78)


static func link_parent_child(parent: Dictionary, child: Dictionary) -> void:
	if parent.is_empty() or child.is_empty():
		return
	var pid: int = int(parent.get("id", -1))
	var cid: int = int(child.get("id", -1))
	if pid < 0 or cid < 0 or pid == cid:
		return
	if (parent.get("parents", []) as Array).has(cid) or (child.get("children", []) as Array).has(pid):
		return
	if int(child.get("spouse_id", -1)) == pid or int(parent.get("spouse_id", -1)) == cid:
		return
	var ch: Array = parent.get("children", [])
	if not ch.has(cid):
		ch.append(cid)
	parent["children"] = ch
	var pa: Array = child.get("parents", [])
	if not pa.has(pid):
		pa.append(pid)
	child["parents"] = pa
	if int(child.get("age", 0)) < 18:
		child["household_id"] = str(parent.get("household_id", "House %d" % pid))
		child["household_role"] = "Child"
	_link_bond(parent, child, "Child", "Parent", 0.72)


static func _link_siblings(world: Variant, parent: Dictionary) -> void:
	var kids: Array = parent.get("children", [])
	for i: int in range(kids.size()):
		for j: int in range(i + 1, kids.size()):
			var a: Dictionary = _find_any(world, int(kids[i]))
			var b: Dictionary = _find_any(world, int(kids[j]))
			if a.is_empty() or b.is_empty():
				continue
			var aid: int = int(a.get("id", -1))
			var bid: int = int(b.get("id", -1))
			var sa: Array = a.get("siblings", [])
			if not sa.has(bid):
				sa.append(bid)
			a["siblings"] = sa
			var sb: Array = b.get("siblings", [])
			if not sb.has(aid):
				sb.append(aid)
			b["siblings"] = sb
			_link_bond(a, b, "Sibling", "Sibling", 0.6)


static func _bond_affinity(a: Dictionary, b: Dictionary) -> float:
	var ta: Dictionary = a.get("temperament", {})
	var tb: Dictionary = b.get("temperament", {})
	var score: float = 0.42
	score += 0.18 * (float(ta.get("sociability", 0.5)) + float(tb.get("sociability", 0.5))) * 0.5
	score += 0.14 * (float(ta.get("compassion", 0.5)) + float(tb.get("compassion", 0.5))) * 0.5
	score += 0.1 * (1.0 - absf(float(ta.get("loyalty", 0.5)) - float(tb.get("loyalty", 0.5))))
	score += 0.08 * (1.0 - absf(float(ta.get("piety", 0.5)) - float(tb.get("piety", 0.5))))
	score -= 0.12 * absf(float(ta.get("ambition", 0.5)) - float(tb.get("ambition", 0.5)))
	if str(a.get("class_id", "")) == str(b.get("class_id", "")):
		score += 0.08
	if str(a.get("neighborhood", "")) == str(b.get("neighborhood", "")):
		score += 0.06
	if str(a.get("aspiration", "")) == str(b.get("aspiration", "")):
		score += 0.05
	if str(a.get("religion_id", -1)) == str(b.get("religion_id", -2)):
		score += 0.04
	return clampf(score, 0.0, 1.0)


static func _refresh_community_role(c: Dictionary) -> void:
	var comm: Dictionary = c.get("community", {})
	var t: Dictionary = c.get("temperament", {})
	var role: String = "Resident"
	var current_role: String = str(comm.get("role", "Resident"))
	if current_role in ["Council member", "Quarter elder"]:
		role = current_role
	elif float(t.get("piety", 0.5)) > 0.72 and float((c.get("skills", {}) as Dictionary).get("faith", 0.0)) > 0.45:
		role = "Lay preacher"
	elif float((c.get("skills", {}) as Dictionary).get("leadership", 0.0)) > 0.5 and float(comm.get("standing", 0.3)) > 0.5:
		role = "Council member" if str(c.get("class_id", "")) in ["officials", "landowners", "merchants"] else "Quarter elder"
	elif str(c.get("class_id", "")) == "artisans" and float((c.get("skills", {}) as Dictionary).get("craft", 0.0)) > 0.5:
		role = "Guild member"
	elif int(c.get("age", 0)) >= 60:
		role = "Elder"
	elif int(c.get("age", 0)) < 18:
		role = "Youngster"
	comm["role"] = role
	comm["name"] = str(c.get("neighborhood", "Old Town")) + " folk"
	c["community"] = comm


static func refresh_family_text(world: Variant, s: Variant, c: Dictionary) -> void:
	var fam: Array = []
	var sid: int = int(c.get("spouse_id", -1))
	if sid >= 0:
		var sn: String = _name_for(world, s, sid)
		if sn != "":
			fam.append("Spouse: %s" % sn)
	for pv: Variant in c.get("parents", []):
		var pn: String = _name_for(world, s, int(pv))
		if pn != "":
			fam.append("Parent: %s" % pn)
	for cv: Variant in c.get("children", []):
		var cn: String = _name_for(world, s, int(cv))
		if cn != "":
			fam.append("Child: %s" % cn)
	for sv: Variant in c.get("siblings", []):
		var sbn: String = _name_for(world, s, int(sv))
		if sbn != "":
			fam.append("Sibling: %s" % sbn)
	if not fam.is_empty():
		if str(c.get("roster_tier", "core")) != "core" or not c.has("family"):
			c["family"] = fam
	elif not c.has("family"):
		c["family"] = []
	var rels: Array = []
	for bv: Variant in c.get("bonds", []):
		if typeof(bv) == TYPE_DICTIONARY:
			var b: Dictionary = bv
			rels.append("%s: %s" % [str(b.get("kind", "Friend")), str(b.get("name", ""))])
	if not rels.is_empty():
		c["relationships"] = rels


static func link_roster(world: Variant, civ: Variant, s: Variant) -> void:
	if s == null:
		return
	ensure_neighborhoods(s)
	var unlinked: Array = []
	for cv: Variant in _living_all(s):
		if typeof(cv) != TYPE_DICTIONARY:
			continue
		var c: Dictionary = cv
		if not bool(c.get("alive", true)):
			continue
		if int(c.get("schema_version", 0)) < SCHEMA_VERSION or int(c.get("links_version", 0)) < 1:
			ensure_citizen_fields(world, civ, s, c)
		if int(c.get("links_version", 0)) < 1:
			unlinked.append(c)
	if unlinked.is_empty():
		return
	unlinked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("age", 0)) != int(b.get("age", 0)):
			return int(a.get("age", 0)) > int(b.get("age", 0))
		return int(a.get("id", 0)) < int(b.get("id", 0)))
	var rng: RandomNumberGenerator = _local_rng(world, "link:%d:%d" % [int(s.id), int(world.year)])
	var paired: Dictionary = {}
	for cv3: Variant in unlinked:
		var c: Dictionary = cv3
		var cid: int = int(c.get("id", -1))
		if paired.has(cid) or int(c.get("spouse_id", -1)) >= 0:
			continue
		var age: int = int(c.get("age", 0))
		if age < 18 or age > 62:
			continue
		var best: Dictionary = {}
		var best_score: float = -1.0
		for ov: Variant in unlinked:
			var o: Dictionary = ov
			var oid: int = int(o.get("id", -1))
			if oid == cid or paired.has(oid) or int(o.get("spouse_id", -1)) >= 0:
				continue
			var oage: int = int(o.get("age", 0))
			if oage < 18 or oage > 62 or absi(age - oage) > 16:
				continue
			var sc: float = _bond_affinity(c, o) + rng.randf_range(0.0, 0.25)
			if sc > best_score:
				best_score = sc
				best = o
		if not best.is_empty() and rng.randf() < 0.86:
			link_spouses(c, best)
			paired[cid] = true
			paired[int(best.get("id", -1))] = true
	for cv4: Variant in unlinked:
		var c: Dictionary = cv4
		var cid: int = int(c.get("id", -1))
		if not paired.has(cid) and str(c.get("household_id", "")) == "House %d" % cid:
			c["household_role"] = "Elder" if int(c.get("age", 0)) >= 60 else "Head"
	# Link children to parents, and adults to older generations.
	for cv5: Variant in unlinked:
		var c: Dictionary = cv5
		if not (c.get("parents", []) as Array).is_empty() or int(c.get("spouse_id", -1)) >= 0:
			continue
		var age: int = int(c.get("age", 0))
		var best_p: Dictionary = {}
		var best_ps: float = -1.0
		for ov2: Variant in _living_all(s):
			if typeof(ov2) != TYPE_DICTIONARY:
				continue
			var p: Dictionary = ov2
			if not bool(p.get("alive", true)) or int(p.get("id", -1)) == int(c.get("id", -1)):
				continue
			var page: int = int(p.get("age", 0))
			if page < age + 16 or page > age + 46:
				continue
			if int(p.get("spouse_id", -1)) == int(c.get("id", -1)):
				continue
			if (p.get("parents", []) as Array).has(int(c.get("id", -1))):
				continue
			var sc2: float = rng.randf_range(0.0, 0.3)
			if str(p.get("class_id", "")) == str(c.get("class_id", "")):
				sc2 += 0.25
			if str(p.get("neighborhood", "")) == str(c.get("neighborhood", "")):
				sc2 += 0.15
			if str(p.get("occupation", "")) == str(c.get("occupation", "")):
				sc2 += 0.1
			if sc2 > best_ps:
				best_ps = sc2
				best_p = p
		var chance: float = 0.78 if age < 24 else 0.45
		if not best_p.is_empty() and rng.randf() < chance:
			link_parent_child(best_p, c)
	for cv6: Variant in _living_all(s):
		if typeof(cv6) == TYPE_DICTIONARY and not (cv6.get("children", []) as Array).is_empty():
			_link_siblings(world, cv6)
	# Social bonds: colleagues, neighbours, friends, rivals, mentors.
	for cv7: Variant in unlinked:
		var c: Dictionary = cv7
		var cid: int = int(c.get("id", -1))
		var added_colleague: int = 0
		var added_neighbour: int = 0
		var added_friend: int = 0
		var added_rival: int = 0
		var candidates: Array = []
		for ov3: Variant in _living_all(s):
			if typeof(ov3) == TYPE_DICTIONARY and bool((ov3 as Dictionary).get("alive", true)) and int((ov3 as Dictionary).get("id", -1)) != cid:
				candidates.append(ov3)
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("id", 0)) < int(b.get("id", 0)))
		for ov4: Variant in candidates:
			var o: Dictionary = ov4
			var aff: float = _bond_affinity(c, o) + rng.randf_range(-0.08, 0.12)
			if added_colleague < 2 and str(o.get("occupation", "")) == str(c.get("occupation", "")) and int(o.get("age", 0)) >= 16:
				_link_bond(c, o, "Colleague", "Colleague", 0.4 + rng.randf_range(0.0, 0.15))
				added_colleague += 1
			if added_neighbour < 2 and str(o.get("neighborhood", "")) == str(c.get("neighborhood", "")) and str(o.get("household_id", "")) != str(c.get("household_id", "")):
				_link_bond(c, o, "Neighbour", "Neighbour", 0.35 + rng.randf_range(0.0, 0.15))
				added_neighbour += 1
			if added_friend < 2 and int(o.get("age", 0)) >= 12:
				if aff > 0.62:
					_link_bond(c, o, "Friend", "Friend", 0.45 + (aff - 0.5) * 0.5)
					added_friend += 1
			if added_rival < 1 and int(o.get("age", 0)) >= 16:
				var ta: Dictionary = c.get("temperament", {})
				var tb: Dictionary = o.get("temperament", {})
				var clash: float = (float(ta.get("ambition", 0.5)) + float(tb.get("ambition", 0.5))) * 0.5 + (float(ta.get("boldness", 0.5)) - 0.5) * 0.5
				if aff < 0.4 and clash > 0.5 and rng.randf() < 0.5:
					_link_bond(c, o, "Rival", "Rival", 0.35 + rng.randf_range(0.0, 0.2))
					added_rival += 1
		# Mentor or apprentice.
		if int(c.get("age", 0)) < 26 or str(c.get("employment_status", "")) in ["Apprentice", "Student"]:
			var primary: String = skill_for_occupation(str(c.get("occupation", "")), str(c.get("class_id", "")))
			var best_m: Dictionary = {}
			var best_ms: float = -1.0
			for ov5: Variant in candidates:
				var m: Dictionary = ov5
				if int(m.get("age", 0)) < int(c.get("age", 0)) + 8:
					continue
				var mskill: float = float((m.get("skills", {}) as Dictionary).get(primary, 0.0))
				var cskill: float = float((c.get("skills", {}) as Dictionary).get(primary, 0.0))
				if mskill > cskill + 0.08 and mskill > best_ms:
					best_ms = mskill
					best_m = m
			if not best_m.is_empty():
				_link_bond(c, best_m, "Mentor", "Apprentice", 0.55)
				var edu: Dictionary = c.get("education", {})
				if str(edu.get("mentor_name", "")) == "":
					edu["mentor_id"] = int(best_m.get("id", -1))
					edu["mentor_name"] = str(best_m.get("name", ""))
					if str(edu.get("apprenticeship", "")) == "":
						edu["apprenticeship"] = str(c.get("occupation", ""))
				c["education"] = edu
		c["links_version"] = 1
	for cv8: Variant in _living_all(s):
		if typeof(cv8) == TYPE_DICTIONARY:
			var c2: Dictionary = cv8
			_refresh_community_role(c2)
			refresh_family_text(world, s, c2)
	update_neighborhood_residents(s)


static func update_neighborhood_residents(s: Variant) -> void:
	if s == null:
		return
	ensure_neighborhoods(s)
	for nb: String in NEIGHBORHOODS:
		(s.neighborhoods[nb] as Dictionary)["residents"] = 0
	for cv: Variant in _living_all(s):
		if typeof(cv) == TYPE_DICTIONARY and bool((cv as Dictionary).get("alive", true)):
			var nb2: String = str((cv as Dictionary).get("neighborhood", "Old Town"))
			if s.neighborhoods.has(nb2):
				var st: Dictionary = s.neighborhoods[nb2]
				st["residents"] = int(st.get("residents", 0)) + 1


static func update_neighborhood_quality(world: Variant, civ: Variant, s: Variant) -> void:
	if s == null:
		return
	ensure_neighborhoods(s)
	var infra: float = clampf(float(s.infrastructure) / 140.0, 0.0, 0.35)
	var services: float = 0.0
	for key: String in ["water", "health", "order", "education", "community"]:
		services += float(s.needs.get(key, 0.5)) * 0.06
	var sat: float = clampf(float(s.satisfaction), 0.0, 1.0)
	var res_counts: Dictionary = {}
	var living_sums: Dictionary = {}
	for cv: Variant in _living_all(s):
		if typeof(cv) == TYPE_DICTIONARY and bool((cv as Dictionary).get("alive", true)):
			var nb_key: String = str((cv as Dictionary).get("neighborhood", "Old Town"))
			res_counts[nb_key] = int(res_counts.get(nb_key, 0)) + 1
			living_sums[nb_key] = float(living_sums.get(nb_key, 0.0)) + float((cv as Dictionary).get("living_score", 0.4))
	for nb: String in NEIGHBORHOODS:
		var st: Dictionary = s.neighborhoods[nb]
		var res: int = int(res_counts.get(nb, 0))
		var avg_living: float = float(living_sums.get(nb, 0.0)) / float(res) if res > 0 else 0.35
		var projects: int = int(st.get("projects", 0))
		var target: float = clampf(0.18 + infra + services + sat * 0.16 + avg_living * 0.24 + float(projects) * 0.025 + float(NEIGHBORHOOD_BASE.get(nb, 0.4)) * 0.12, 0.08, 0.98)
		st["quality"] = snappedf(lerpf(float(st.get("quality", 0.4)), target, 0.22), 0.01)
		st["residents"] = res
		var new_level: int = clampi(1 + int(float(s.infrastructure) / 24.0) + projects / 2, 1, 5)
		if res == 0:
			new_level = clampi(1 + projects / 3, 1, 3)
		if new_level > int(st.get("level", 1)):
			st["level"] = new_level
			var hist: Array = st.get("history", [])
			hist.append("Year %d — %s improved to level %d." % [int(world.year) if world != null else 0, nb, new_level])
			while hist.size() > 8:
				hist.pop_front()
			st["history"] = hist
		else:
			st["level"] = maxi(int(st.get("level", 1)), new_level)


static func _avg_bond_strength(c: Dictionary) -> float:
	var bonds: Array = c.get("bonds", [])
	if bonds.is_empty():
		return 0.25
	var total: float = 0.0
	for bv: Variant in bonds:
		if typeof(bv) == TYPE_DICTIONARY:
			total += float((bv as Dictionary).get("strength", 0.3))
	return total / float(bonds.size())


static func monthly_update(world: Variant, civ: Variant, s: Variant, c: Dictionary) -> void:
	if c.is_empty() or not bool(c.get("alive", true)):
		return
	if int(c.get("schema_version", 0)) < SCHEMA_VERSION:
		ensure_citizen_fields(world, civ, s, c)
	var cls: String = str(c.get("class_id", "laborers"))
	var t: Dictionary = c.get("temperament", {})
	var class_sat: float = clampf(float(s.class_satisfaction.get(cls, s.satisfaction)), 0.0, 1.0)
	var food_ratio: float = clampf(float(s.last_food_ratio), 0.0, 1.0)
	var nb: Dictionary = s.neighborhoods.get(str(c.get("neighborhood", "Old Town")), {}) if typeof(s.neighborhoods) == TYPE_DICTIONARY else {}
	var nb_quality: float = float(nb.get("quality", 0.4))
	var wealth: float = maxf(0.0, float(c.get("wealth", 0.0)))
	var age: int = int(c.get("age", 18))
	var skills: Dictionary = c.get("skills", {})
	var top_skill: float = 0.0
	for k: String in skills.keys():
		top_skill = maxf(top_skill, float(skills[k]))
	var targets: Dictionary = {}
	targets["food"] = clampf(food_ratio * 0.62 + class_sat * 0.25 + clampf(wealth / 60.0, 0.0, 1.0) * 0.13, 0.0, 1.0)
	targets["shelter"] = clampf(float(s.needs.get("housing", 0.6)) * 0.5 + float(c.get("home_quality", 0.4)) * 0.35 + clampf(wealth / 80.0, 0.0, 1.0) * 0.15, 0.0, 1.0)
	targets["safety"] = clampf(float(s.needs.get("security", 0.6)) * 0.7 + (1.0 - clampf(float(s.unrest), 0.0, 1.0)) * 0.2 + nb_quality * 0.1, 0.0, 1.0)
	targets["belonging"] = clampf(float(s.needs.get("community", 0.6)) * 0.35 + _avg_bond_strength(c) * 0.35 + nb_quality * 0.15 + float(t.get("sociability", 0.5)) * 0.15, 0.0, 1.0)
	targets["esteem"] = clampf(class_sat * 0.3 + float((c.get("community", {}) as Dictionary).get("standing", 0.3)) * 0.3 + top_skill * 0.25 + clampf(wealth / 100.0, 0.0, 1.0) * 0.15, 0.0, 1.0)
	var employment: float = 0.0 if str(c.get("employment_status", "")) in ["Child", "Retired"] else 0.7
	targets["purpose"] = clampf(float(c.get("goal_progress", 0.0)) * 0.3 + employment * 0.25 + float(t.get("piety", 0.5)) * 0.15 + float((c.get("education", {}) as Dictionary).get("literacy", 0.0)) * 0.1 + (0.2 if age >= 18 and age < 60 else 0.1), 0.0, 1.0)
	targets["leisure"] = clampf(float(s.needs.get("comfort", 0.6)) * 0.45 + (1.0 - clampf(float(t.get("industry", 0.5)), 0.0, 1.0) * 0.4) * 0.25 + (0.2 if age < 18 or age >= 60 else 0.1) + nb_quality * 0.1, 0.0, 1.0)
	targets["faith"] = clampf(0.32 + float(t.get("piety", 0.5)) * 0.32 + float(s.needs.get("community", 0.6)) * 0.16 + (0.12 if str(c.get("religion_id", -1)) == str(civ.religion_id) else 0.0) + float(civ.religious_tolerance) * 0.08, 0.0, 1.0)
	var needs: Dictionary = c.get("needs", {})
	for k2: String in NEED_NAMES.keys():
		needs[k2] = snappedf(lerpf(float(needs.get(k2, 0.5)), float(targets[k2]), 0.25), 0.01)
	c["needs"] = needs
	var mood: float = float(needs.get("food", 0.5)) * 0.18 + float(needs.get("shelter", 0.5)) * 0.12 + float(needs.get("safety", 0.5)) * 0.12 + float(needs.get("belonging", 0.5)) * 0.14 + float(needs.get("esteem", 0.5)) * 0.12 + float(needs.get("purpose", 0.5)) * 0.12 + float(needs.get("leisure", 0.5)) * 0.1 + float(needs.get("faith", 0.5)) * 0.1
	mood += (float(t.get("ambition", 0.5)) - 0.5) * (0.12 if float(needs.get("esteem", 0.5)) < 0.45 else 0.02)
	c["mood"] = snappedf(clampf(mood, 0.0, 1.0), 0.01)
	var op: Dictionary = c.get("opinions", {})
	var stability: float = float(civ.stability)
	var legitimacy: float = float(civ.legitimacy)
	var tax_rate: float = clampf(float(civ.tax_rate), 0.0, 1.0)
	var war_ex: float = clampf(float(civ.war_exhaustion), 0.0, 1.0)
	var targets_op: Dictionary = {
		"government": 0.5 + (stability - 0.5) * 0.35 + (legitimacy - 0.5) * 0.3 + (class_sat - 0.5) * 0.25 + (float(t.get("loyalty", 0.5)) - 0.5) * 0.2 - clampf(float(civ.unrest), 0.0, 1.0) * 0.2,
		"ruler": 0.5 + (legitimacy - 0.5) * 0.4 + (float(civ.avg_satisfaction) - 0.5) * 0.2 + (float(t.get("loyalty", 0.5)) - 0.5) * 0.25,
		"taxes": 1.0 - clampf(tax_rate * 2.2, 0.0, 1.0) * 0.55 + (class_sat - 0.5) * 0.25 + (float(t.get("thrift", 0.5)) - 0.5) * 0.15,
		"faith": 0.45 + (float(civ.religious_tolerance) - 0.5) * 0.4 + (float(t.get("piety", 0.5)) - 0.5) * 0.3 + (0.08 if str(c.get("religion_id", -1)) == str(civ.religion_id) else -0.08),
		"community": float(needs.get("belonging", 0.5)) * 0.5 + clampf(float(s.satisfaction), 0.0, 1.0) * 0.25 + float((c.get("community", {}) as Dictionary).get("standing", 0.3)) * 0.25,
		"war": 0.62 - war_ex * 0.5 + (float(t.get("boldness", 0.5)) - 0.5) * 0.2,
		"laws": 0.5 + (legitimacy - 0.5) * 0.3 + (float(t.get("loyalty", 0.5)) - 0.5) * 0.3 + (float(t.get("caution", 0.5)) - 0.5) * 0.15 - clampf(float(civ.unrest), 0.0, 1.0) * 0.15,
	}
	for k3: String in OPINION_NAMES.keys():
		op[k3] = snappedf(lerpf(float(op.get(k3, 0.5)), clampf(float(targets_op[k3]), 0.02, 0.98), 0.3), 0.01)
	c["opinions"] = op
	var comm: Dictionary = c.get("community", {})
	var standing_target: float = clampf(0.2 + _avg_bond_strength(c) * 0.35 + float(skills.get("leadership", 0.0)) * 0.25 + (0.15 if str(comm.get("role", "Resident")) != "Resident" else 0.0) + float(op.get("community", 0.5)) * 0.1, 0.02, 0.98)
	comm["standing"] = snappedf(lerpf(float(comm.get("standing", 0.3)), standing_target, 0.2), 0.01)
	c["community"] = comm
	c["current_activity"] = _seasonal_activity(c, int(world.month) if world != null else 0)
	update_living_standard(c)


static func monthly_step(world: Variant) -> void:
	if world == null:
		return
	var month_index: int = int(world.year) * 12 + int(world.month)
	for sv: Variant in world.settlements:
		var s: SettlementState = sv
		if s.citizens.is_empty() and s.household_members.is_empty():
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		if civ == null:
			continue
		# Needs and opinions settle quarterly; neighborhoods follow the same beat.
		if month_index % 3 == 0:
			update_neighborhood_quality(world, civ, s)
		for cv: Variant in _living_all(s):
			if typeof(cv) != TYPE_DICTIONARY:
				continue
			var c: Dictionary = cv
			if not bool(c.get("alive", true)):
				continue
			if posmod(int(c.get("id", 0)) + month_index, 3) == 0:
				monthly_update(world, civ, s, c)


static func _roster_cap(s: Variant) -> int:
	if s == null:
		return 4
	if float(s.population) < 40.0:
		return 2
	if float(s.population) >= 2500.0:
		return 6
	if float(s.population) >= 900.0:
		return 5
	return 4


static func _weighted_class(classes: Dictionary, rng: RandomNumberGenerator) -> String:
	var total: float = 0.0
	for k: Variant in classes.keys():
		total += maxf(0.0, float(classes[k]))
	if total <= 0.0:
		return "laborers"
	var roll: float = rng.randf() * total
	for k2: Variant in classes.keys():
		roll -= maxf(0.0, float(classes[k2]))
		if roll <= 0.0:
			return str(k2)
	return "laborers"


static func make_newcomer(world: Variant, civ: Variant, s: Variant, age_lo: int, age_hi: int, class_override: String, rng: RandomNumberGenerator, surname: String = "") -> Dictionary:
	var cid: int = int(world.next_citizen_id)
	world.next_citizen_id = cid + 1
	var class_id: String = class_override if class_override != "" else _weighted_class(s.classes, rng)
	var age: int = rng.randi_range(age_lo, age_hi)
	var dynasty: String = surname
	if dynasty == "":
		if class_id == "landowners" or rng.randf() < 0.3:
			dynasty = NameGen.dynasty_name(civ.culture_id, rng)
	var full_name: String = NameGen.person_name(civ.culture_id, rng, dynasty).strip_edges()
	var ident: Dictionary = CultureSim.ensure_identity(civ)
	var traits: Array = []
	for _i: int in range(3):
		var tr: String = TRAITS[rng.randi_range(0, TRAITS.size() - 1)]
		if not traits.has(tr):
			traits.append(tr)
	var job: String = "Child"
	if age >= 18:
		var jp: Array = OCCUPATIONS_BY_CLASS.get(class_id, ["Villager"])
		job = str(jp[rng.randi_range(0, jp.size() - 1)])
	elif age >= 13:
		job = "Apprentice"
	var faith_id: int = int(civ.religion_id)
	var faith_name: String = _faith_name(world, civ)
	var asp_pool: Array = ASPIRATIONS_BY_CLASS.get(class_id, ["family", "community", "wealth"])
	var wealth: float = float(s.wealth / maxf(1.0, s.population)) * rng.randf_range(0.3, 1.2) * (1.6 if class_id in ["landowners", "merchants"] else 1.0)
	if age < 18:
		wealth = 0.0
	var c: Dictionary = {
		"id": cid, "name": full_name, "age": age, "class_id": class_id, "occupation": job,
		"aspiration": str(_pick(rng, asp_pool)), "personality": traits,
		"fear": str(_pick(rng, FEARS)), "loyalty": "loyal to family",
		"beliefs": ["Believes in the old ways."], "religion_id": faith_id, "religion_name": faith_name,
		"culture": str(ident.get("name", civ.culture_name)), "wealth": wealth, "family": [],
		"settlement_id": int(s.id), "civ_id": int(civ.id), "alive": true,
		"goal_progress": rng.randf_range(0.05, 0.25),
		"history": ["Born in %s in Year %d." % [str(s.name), maxi(1, int(world.year) - age)]],
		"look": rng.randi_range(1, 9999), "relationships": [], "last_life_year": int(world.year),
		"roster_tier": "household",
	}
	ensure_citizen_fields(world, civ, s, c)
	c["links_version"] = 0
	return c


static func _living_spouse(world: Variant, s: Variant, c: Dictionary) -> Dictionary:
	var sid: int = int(c.get("spouse_id", -1))
	if sid < 0:
		return {}
	var sp: Dictionary = _find_any(world, sid)
	if sp.is_empty() or not bool(sp.get("alive", true)):
		return {}
	return sp


static func _clear_dead_spouse_link(world: Variant, c: Dictionary) -> void:
	var sid: int = int(c.get("spouse_id", -1))
	if sid < 0:
		return
	var sp: Dictionary = _find_any(world, sid)
	if not sp.is_empty() and not bool(sp.get("alive", true)):
		sp["spouse_id"] = -1


static func _eligible_actions(world: Variant, civ: Variant, s: Variant, c: Dictionary) -> Array:
	var age: int = int(c.get("age", 0))
	var status: String = str(c.get("employment_status", "Working"))
	var actions: Array = []
	if age < 13:
		actions = ["study", "socialize", "leisure", "pray"]
		return actions
	if age < 18:
		actions = ["work", "study", "socialize", "leisure", "pray"]
		return actions
	if status != "Retired":
		actions.append("work")
	if age <= 50:
		actions.append("study")
	actions.append_array(["socialize", "leisure", "pray", "community_project"])
	var has_living_spouse: bool = not _living_spouse(world, s, c).is_empty()
	if not has_living_spouse and age <= 55:
		actions.append("courtship")
	if has_living_spouse and age >= 20 and age <= 46 and (c.get("children", []) as Array).size() < 3:
		actions.append("start_family")
	var skills: Dictionary = c.get("skills", {})
	var comm: Dictionary = c.get("community", {})
	if float(skills.get("leadership", 0.0)) >= 0.38 and float(comm.get("standing", 0.0)) >= 0.32 and not str(comm.get("role", "Resident")) in ["Council member", "Quarter elder"]:
		actions.append("seek_office")
	if age >= 18 and age <= 52 and status != "Retired":
		actions.append("change_craft")
	if float(c.get("wealth", 0.0)) >= 6.0:
		actions.append("improve_home")
	if str(c.get("roster_tier", "core")) != "core" and age >= 18 and age <= 50 and int(c.get("migrated_year", -999)) < int(world.year) - 5 and _destination_for(world, s) != null:
		actions.append("migrate")
	return actions


static func _destination_for(world: Variant, s: Variant) -> SettlementState:
	if world == null:
		return null
	var best: SettlementState = null
	var best_score: float = -1.0
	var here_sat: float = float(s.satisfaction)
	var here_food: float = float(s.last_food_ratio)
	for sv: Variant in world.settlements:
		var d: SettlementState = sv
		if d.id == s.id or d.civ_id != s.civ_id or d.population < 20.0 or d.household_members.size() >= MAX_HOUSEHOLD_MEMBERS:
			continue
		var gain: float = (float(d.satisfaction) - here_sat) * 0.7 + (float(d.last_food_ratio) - here_food) * 0.5
		if gain < 0.06:
			continue
		var score: float = gain + float(d.satisfaction) * 0.2 - float(d.id) * 0.0001
		if score > best_score:
			best_score = score
			best = d
	return best


static func _hardship(s: Variant) -> bool:
	return float(s.last_food_ratio) < 0.65 or float(s.satisfaction) < 0.4 or float(s.unrest) > 0.45


static func _action_utility(action: String, world: Variant, civ: Variant, s: Variant, c: Dictionary, needs: Dictionary, dest: SettlementState) -> float:
	var t: Dictionary = c.get("temperament", {})
	var asp: String = str(c.get("aspiration", "community"))
	var age: int = int(c.get("age", 18))
	var cls: String = str(c.get("class_id", "laborers"))
	var skills: Dictionary = c.get("skills", {})
	var edu: Dictionary = c.get("education", {})
	var comm: Dictionary = c.get("community", {})
	var nb: Dictionary = s.neighborhoods.get(str(c.get("neighborhood", "Old Town")), {}) if typeof(s.neighborhoods) == TYPE_DICTIONARY else {}
	var nb_q: float = float(nb.get("quality", 0.4))
	var hardship: bool = _hardship(s)
	var has_school: bool = _has_building(s, "school") or _has_building(s, "library")
	var u: float = 0.0
	match action:
		"work":
			u = 0.25 + 0.35 * float(t.get("industry", 0.5)) + 0.2 * (1.0 - float(needs.get("food", 0.5))) + 0.15 * (1.0 - float(needs.get("esteem", 0.5)))
			if asp in ["wealth", "land", "mastery"]:
				u += 0.12
			if float(needs.get("leisure", 0.5)) < 0.3 and float(t.get("industry", 0.5)) < 0.6:
				u -= 0.22
			if age < 18:
				u -= 0.1
		"study":
			u = 0.15 + 0.4 * float(t.get("curiosity", 0.5)) + 0.15 * float(t.get("ambition", 0.5)) + 0.3 * (1.0 - float(edu.get("literacy", 0.0)))
			if asp in ["knowledge", "mastery"]:
				u += 0.22
			if has_school:
				u += 0.15
			if age < 25:
				u += 0.12
			elif age > 45:
				u -= 0.2
			if age < 13:
				u += 0.2
		"socialize":
			u = 0.2 + 0.45 * float(t.get("sociability", 0.5)) + 0.3 * (1.0 - float(needs.get("belonging", 0.5)))
			if asp in ["family", "community", "influence"]:
				u += 0.15
			if float(t.get("caution", 0.5)) > 0.7 and float(s.unrest) > 0.4:
				u -= 0.15
		"leisure":
			u = 0.15 + 0.3 * (1.0 - float(needs.get("leisure", 0.5))) + 0.15 * (1.0 - float(t.get("industry", 0.5)))
			if age < 18 or age >= 60:
				u += 0.15
			if nb_q > 0.6:
				u += 0.1
		"pray":
			u = 0.1 + 0.45 * float(t.get("piety", 0.5)) + 0.3 * (1.0 - float(needs.get("faith", 0.5)))
			if asp == "faith":
				u += 0.25
			if str(c.get("religion_id", -1)) == str(civ.religion_id):
				u += 0.1
		"courtship":
			u = 0.15 + 0.3 * float(t.get("compassion", 0.5)) + 0.25 * (1.0 - float(needs.get("belonging", 0.5)))
			if asp == "family":
				u += 0.35
			if age >= 24:
				u += 0.15
			if float(needs.get("food", 0.5)) > 0.75:
				u += 0.15
			if hardship:
				u -= 0.25
			if not _best_partner(world, s, c).is_empty():
				u += 0.15
			else:
				u += 0.08
		"start_family":
			u = 0.2 + 0.35 * float(t.get("compassion", 0.5))
			if asp == "family":
				u += 0.4
			if float(needs.get("food", 0.5)) > 0.8 and float(needs.get("safety", 0.5)) > 0.5:
				u += 0.2
			if float(c.get("living_score", 0.4)) > 0.45:
				u += 0.15
			if hardship:
				u -= 0.3
		"community_project":
			u = 0.1 + 0.3 * float(t.get("compassion", 0.5)) + 0.25 * float(t.get("loyalty", 0.5)) + 0.3 * (1.0 - nb_q)
			if asp in ["community", "influence", "order"]:
				u += 0.22
			if float(skills.get("leadership", 0.0)) > 0.4:
				u += 0.1
			if float(needs.get("food", 0.5)) < 0.5:
				u -= 0.15
		"seek_office":
			u = 0.1 + 0.4 * float(t.get("ambition", 0.5)) + 0.25 * float(skills.get("leadership", 0.0))
			if asp in ["influence", "order"]:
				u += 0.3
			if float(edu.get("literacy", 0.0)) > 0.5:
				u += 0.15
			u -= 0.2 * float(t.get("caution", 0.5))
		"change_craft":
			u = 0.05 + 0.2 * float(t.get("curiosity", 0.5)) + 0.15 * float(t.get("ambition", 0.5)) + 0.25 * (1.0 - float(needs.get("purpose", 0.5)))
			if asp in ["wealth", "mastery", "community"]:
				u += 0.2
			if float(s.infrastructure) > 40.0:
				u += 0.12
			u -= 0.3 * float(t.get("caution", 0.5))
			if age > 45:
				u -= 0.15
		"improve_home":
			u = 0.05 + 0.2 * float(t.get("thrift", 0.5)) + 0.2 * float(t.get("industry", 0.5)) + 0.3 * (1.0 - float(needs.get("shelter", 0.5)))
			if float(c.get("living_score", 0.4)) < 0.55:
				u += 0.15
			if float(c.get("wealth", 0.0)) > 20.0:
				u += 0.1
			if float(c.get("wealth", 0.0)) < 8.0:
				u -= 0.2
		"migrate":
			if dest == null:
				return -1.0
			u = 0.05 + 0.25 * float(t.get("boldness", 0.5)) - 0.35 * float(t.get("caution", 0.5)) + 0.35 * (1.0 - float(needs.get("safety", 0.5))) + 0.3 * (1.0 - float(needs.get("food", 0.5))) + 0.2 * (1.0 - clampf(float(s.satisfaction), 0.0, 1.0))
			if asp in ["wealth", "land"]:
				u += 0.2
			if age > 40 or not (c.get("children", []) as Array).is_empty():
				u -= 0.25
			u += (float(dest.satisfaction) - float(s.satisfaction)) * 0.6 + (float(dest.last_food_ratio) - float(s.last_food_ratio)) * 0.4
	return u


static func _action_reason(action: String, world: Variant, civ: Variant, s: Variant, c: Dictionary, needs: Dictionary, dest: SettlementState) -> String:
	var t: Dictionary = c.get("temperament", {})
	var asp: String = str(c.get("aspiration", "community"))
	var age: int = int(c.get("age", 18))
	var edu: Dictionary = c.get("education", {})
	var nb: Dictionary = s.neighborhoods.get(str(c.get("neighborhood", "Old Town")), {}) if typeof(s.neighborhoods) == TYPE_DICTIONARY else {}
	var nb_q: float = float(nb.get("quality", 0.4))
	var head: String = ""
	var tail: String = ""
	match action:
		"work":
			if float(needs.get("food", 0.5)) < 0.55:
				head = "Short of food and needs income"
			elif float(t.get("industry", 0.5)) > 0.65:
				head = "Hard-working and steady"
			elif asp in ["wealth", "land"]:
				head = "Driven to build wealth"
			else:
				head = "Needs to earn a living"
			tail = "work is steady in %s" % str(s.name)
		"study":
			if float(t.get("curiosity", 0.5)) > 0.65:
				head = "Curious by nature"
			elif float(edu.get("literacy", 0.0)) < 0.4:
				head = "Wants to learn letters"
			elif asp == "knowledge":
				head = "Aims to master knowledge"
			else:
				head = "Seeks a better trade"
			tail = "a school is near" if (_has_building(s, "school") or _has_building(s, "library")) else "learns by practice"
		"socialize":
			if float(needs.get("belonging", 0.5)) < 0.45:
				head = "Feels lonely"
			elif float(t.get("sociability", 0.5)) > 0.65:
				head = "Loves company"
			elif asp in ["family", "community"]:
				head = "Values community ties"
			else:
				head = "Enjoys the square"
			tail = "neighbours gather in %s" % str(c.get("neighborhood", "Old Town"))
		"leisure":
			if float(needs.get("leisure", 0.5)) < 0.4:
				head = "Tired from work"
			elif age < 18:
				head = "Young and playful"
			elif age >= 60:
				head = "Takes life at an easy pace"
			else:
				head = "Needs rest"
			tail = "comfort is %s" % ("good" if float(s.needs.get("comfort", 0.5)) > 0.55 else "thin")
		"pray":
			if float(needs.get("faith", 0.5)) < 0.45:
				head = "Spiritual need is unmet"
			elif float(t.get("piety", 0.5)) > 0.65:
				head = "Deeply devout"
			else:
				head = "Seeks comfort in faith"
			tail = "faith is %s in %s" % ["strong" if float(civ.religious_tolerance) > 0.45 else "tense", str(civ.name)]
		"courtship":
			if not _best_partner(world, s, c).is_empty():
				head = "Hopes to find a partner"
			elif asp == "family":
				head = "Wants a family of their own"
			else:
				head = "Drawn to a possible match"
			tail = "times are calm enough for courtship" if not _hardship(s) else "hardship makes courtship hard"
		"start_family":
			if asp == "family":
				head = "Dreams of children"
			elif float(t.get("compassion", 0.5)) > 0.6:
				head = "Warm-hearted and ready to raise a child"
			else:
				head = "Wants to grow the household"
			tail = "food and shelter are secure" if not _hardship(s) else "times are hard"
		"community_project":
			if nb_q < 0.45:
				head = "Neighbourhood needs work"
			elif float(t.get("compassion", 0.5)) > 0.6:
				head = "Cares for neighbours"
			elif asp in ["community", "influence"]:
				head = "Wants to improve the town"
			else:
				head = "Proud of the quarter"
			tail = "neighbours are ready to help"
		"seek_office":
			if float(t.get("ambition", 0.5)) > 0.65:
				head = "Ambitious for influence"
			elif asp in ["influence", "order"]:
				head = "Wants a voice in rule"
			else:
				head = "Believes they can serve"
			tail = "standing in the community is %s" % ("high" if float((c.get("community", {}) as Dictionary).get("standing", 0.3)) > 0.5 else "growing")
		"change_craft":
			if float(needs.get("purpose", 0.5)) < 0.45:
				head = "Feels stuck in old work"
			elif float(t.get("curiosity", 0.5)) > 0.6:
				head = "Wants to try a new trade"
			else:
				head = "Sees a better opening"
			tail = "the town has room for another trade"
		"improve_home":
			if float(needs.get("shelter", 0.5)) < 0.5:
				head = "Home is cramped and worn"
			elif float(t.get("thrift", 0.5)) > 0.6:
				head = "Saves carefully for comfort"
			else:
				head = "Wants a finer household"
			tail = "savings allow it" if float(c.get("wealth", 0.0)) > 12.0 else "savings are thin"
		"migrate":
			if float(s.last_food_ratio) < 0.55:
				head = "Food is short here"
			elif float(needs.get("safety", 0.5)) < 0.45:
				head = "Life here feels unsafe"
			elif float(s.satisfaction) < 0.4:
				head = "Unhappy with life here"
			else:
				head = "Hears of better prospects"
			tail = "word from %s promises more" % (str(dest.name) if dest != null else "another town")
	return "%s; %s." % [head, tail]


static func _best_partner(world: Variant, s: Variant, c: Dictionary) -> Dictionary:
	var cid: int = int(c.get("id", -1))
	var best: Dictionary = {}
	var best_score: float = -1.0
	for ov: Variant in _living_all(s):
		if typeof(ov) != TYPE_DICTIONARY:
			continue
		var o: Dictionary = ov
		if not bool(o.get("alive", true)) or int(o.get("id", -1)) == cid:
			continue
		if not _living_spouse(world, s, o).is_empty():
			continue
		var oage: int = int(o.get("age", 0))
		if oage < 18 or oage > 55:
			continue
		if (c.get("parents", []) as Array).has(int(o.get("id", -1))) or (c.get("children", []) as Array).has(int(o.get("id", -1))):
			continue
		if (c.get("siblings", []) as Array).has(int(o.get("id", -1))):
			continue
		var sc: float = _bond_affinity(c, o)
		if sc > best_score:
			best_score = sc
			best = o
	return best


static func choose_action(world: Variant, civ: Variant, s: Variant, c: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var needs: Dictionary = c.get("needs", {})
	var actions: Array = _eligible_actions(world, civ, s, c)
	var dest: SettlementState = _destination_for(world, s)
	var best_action: String = str(actions[0]) if not actions.is_empty() else "leisure"
	var best_u: float = -999.0
	for av: Variant in actions:
		var action: String = str(av)
		var u: float = _action_utility(action, world, civ, s, c, needs, dest) + rng.randf_range(-0.05, 0.05)
		if u > best_u:
			best_u = u
			best_action = action
	var reason: String = _action_reason(best_action, world, civ, s, c, needs, dest)
	return {"action": best_action, "reason": reason, "utility": snappedf(best_u, 0.01)}


static func _try_courtship(world: Variant, civ: Variant, s: Variant, c: Dictionary, pending: Array, rng: RandomNumberGenerator) -> Dictionary:
	if not _living_spouse(world, s, c).is_empty():
		return {}
	var partner: Dictionary = _best_partner(world, s, c)
	if partner.is_empty():
		for pv: Variant in pending:
			if typeof(pv) != TYPE_DICTIONARY:
				continue
			var p: Dictionary = pv
			if not _living_spouse(world, s, p).is_empty():
				continue
			var page: int = int(p.get("age", 0))
			if page < 18 or page > 55:
				continue
			partner = p
			break
	if not partner.is_empty():
		var aff: float = _bond_affinity(c, partner)
		if rng.randf() < 0.62 + aff * 0.25:
			_clear_dead_spouse_link(world, c)
			_clear_dead_spouse_link(world, partner)
			link_spouses(c, partner)
			_append_history(c, "Year %d — Married %s in %s." % [int(world.year), str(partner.get("name", "a partner")), str(s.name)])
			_append_history(partner, "Year %d — Married %s in %s." % [int(world.year), str(c.get("name", "a partner")), str(s.name)])
			refresh_family_text(world, s, c)
			return partner
		return {}
	if s.household_members.size() + _pending_count(pending) >= MAX_HOUSEHOLD_MEMBERS:
		return {}
	var surname: String = _surname_of(str(c.get("name", "")))
	var lo: int = clampi(int(c.get("age", 24)) - 6, 18, 46)
	var hi: int = clampi(int(c.get("age", 24)) + 6, 18, 50)
	var spouse: Dictionary = make_newcomer(world, civ, s, lo, hi, str(c.get("class_id", "farmers")), rng, surname)
	spouse["neighborhood"] = str(c.get("neighborhood", neighborhood_for_class(str(c.get("class_id", "farmers")))))
	spouse["home_quality"] = float(c.get("home_quality", 0.4))
	spouse["wealth"] = snappedf(float(c.get("wealth", 0.0)) * 0.35, 0.1)
	update_living_standard(spouse)
	link_spouses(c, spouse)
	var hist: Array = spouse.get("history", [])
	hist.append("Year %d — Came to %s and married %s." % [int(world.year), str(s.name), str(c.get("name", "a local"))])
	while hist.size() > 24:
		hist.pop_front()
	spouse["history"] = hist
	_append_history(c, "Year %d — Married %s in %s." % [int(world.year), str(spouse.get("name", "a partner")), str(s.name)])
	pending.append(spouse)
	return spouse


static func _try_have_child(world: Variant, civ: Variant, s: Variant, c: Dictionary, pending: Array, rng: RandomNumberGenerator) -> String:
	var sid: int = int(c.get("spouse_id", -1))
	if sid < 0:
		return ""
	var spouse: Dictionary = {}
	for ov: Variant in _living_all(s):
		if typeof(ov) == TYPE_DICTIONARY and int((ov as Dictionary).get("id", -1)) == sid:
			spouse = ov
			break
	if spouse.is_empty():
		for pv: Variant in pending:
			if typeof(pv) == TYPE_DICTIONARY and int((pv as Dictionary).get("id", -1)) == sid:
				spouse = pv
				break
	if spouse.is_empty() or not bool(spouse.get("alive", true)):
		return ""
	var kid_count: int = (c.get("children", []) as Array).size() + (c.get("dependents", []) as Array).size()
	if kid_count >= 3:
		return ""
	var kid_name: String = ""
	if s.household_members.size() + _pending_count(pending) < MAX_HOUSEHOLD_MEMBERS:
		var surname: String = _surname_of(str(c.get("name", "")))
		var child: Dictionary = make_newcomer(world, civ, s, 0, 0, str(c.get("class_id", "farmers")), rng, surname)
		kid_name = str(child.get("name", "a child"))
		child["household_id"] = str(c.get("household_id", "House %d" % int(c.get("id", 0))))
		child["household_role"] = "Child"
		child["neighborhood"] = str(c.get("neighborhood", neighborhood_for_class(str(c.get("class_id", "farmers")))))
		child["home_quality"] = float(c.get("home_quality", 0.4))
		child["community"] = {"name": str(child["neighborhood"]) + " folk", "standing": 0.2, "role": "Youngster"}
		child["routine"] = build_schedule(child, s)
		update_living_standard(child)
		child["links_version"] = 0
		var born: String = "Year %d — Born in %s to %s and %s." % [int(world.year), str(s.name), str(c.get("name", "a parent")), str(spouse.get("name", "a parent"))]
		child["history"] = [born]
		link_parent_child(c, child)
		link_parent_child(spouse, child)
		pending.append(child)
		_append_history(c, "Year %d — Welcomed %s into the family." % [int(world.year), kid_name])
		_append_history(spouse, "Year %d — Welcomed %s into the family." % [int(world.year), kid_name])
		return kid_name
	var dep_rng: RandomNumberGenerator = _local_rng(world, "dep:%d:%d" % [int(c.get("id", 0)), int(world.year)])
	kid_name = NameGen.person_name(civ.culture_id, dep_rng, "").strip_edges()
	var dep: Dictionary = {"name": kid_name, "relation": "Child", "born_year": int(world.year), "note": "Raised at home"}
	var deps: Array = c.get("dependents", [])
	deps.append(dep)
	c["dependents"] = deps
	var sdeps: Array = spouse.get("dependents", [])
	sdeps.append(dep.duplicate(true))
	spouse["dependents"] = sdeps
	_append_history(c, "Year %d — Welcomed %s into the household." % [int(world.year), kid_name])
	_append_history(spouse, "Year %d — Welcomed %s into the household." % [int(world.year), kid_name])
	return kid_name


static func _community_project(world: Variant, civ: Variant, s: Variant, c: Dictionary, rng: RandomNumberGenerator) -> String:
	ensure_neighborhoods(s)
	var nb_name: String = str(c.get("neighborhood", "Old Town"))
	if not s.neighborhoods.has(nb_name):
		nb_name = "Old Town"
	var st: Dictionary = s.neighborhoods[nb_name]
	var project: String = "street repairs"
	if float(s.needs.get("water", 0.6)) < 0.6:
		project = "a new well and water steps"
	elif float(s.needs.get("health", 0.6)) < 0.6:
		project = "a clean sick-house"
	elif float(s.needs.get("education", 0.6)) < 0.6:
		project = "a room for lessons"
	else:
		match nb_name:
			"Market Quarter": project = "new market stalls and awnings"
			"Artisan Row": project = "a shared workshop and kiln"
			"Fieldside Quarter": project = "an irrigation ditch and footbridge"
			"Riverside Quarter": project = "river steps and a flood wall"
			"Temple Hill": project = str(_pick(rng, ["shrine repairs", "a bell tower", "a garden for quiet rest"]))
			"Citadel Quarter": project = "a paved square and lamps"
			_: project = "street repairs and lamps"
	st["projects"] = int(st.get("projects", 0)) + 1
	st["quality"] = snappedf(clampf(float(st.get("quality", 0.4)) + 0.02, 0.05, 0.98), 0.01)
	var hist: Array = st.get("history", [])
	hist.append("Year %d — Residents built %s." % [int(world.year), project])
	while hist.size() > 10:
		hist.pop_front()
	st["history"] = hist
	s.neighborhoods[nb_name] = st
	var comm: Dictionary = c.get("community", {})
	comm["standing"] = snappedf(clampf(float(comm.get("standing", 0.3)) + 0.05, 0.02, 0.98), 0.01)
	c["community"] = comm
	_append_history(c, "Year %d — Helped neighbours build %s in %s." % [int(world.year), project, nb_name])
	return project


static func _change_craft(world: Variant, civ: Variant, s: Variant, c: Dictionary, rng: RandomNumberGenerator) -> String:
	var pool: Array = OCCUPATIONS_BY_CLASS.get(str(c.get("class_id", "laborers")), ["Laborer"])
	var options: Array = []
	for ov: Variant in pool:
		if str(ov) != str(c.get("occupation", "")):
			options.append(str(ov))
	if options.is_empty():
		return ""
	var new_job: String = str(_pick(rng, options))
	c["occupation"] = new_job
	c["workplace"] = _work_place_for(c, s)
	c["workplace_name"] = workplace_label(str(c["workplace"]), s)
	c["routine"] = build_schedule(c, s)
	var primary: String = skill_for_occupation(new_job, str(c.get("class_id", "laborers")))
	var new_rank: String = _rank_for(c)
	if float((c.get("skills", {}) as Dictionary).get(primary, 0.2)) < 0.35:
		new_rank = "Novice"
	else:
		new_rank = "Journeyman"
	c["career_rank"] = new_rank
	var ch: Array = c.get("career_history", [])
	ch.append({"year": int(world.year), "rank": new_rank, "occupation": new_job, "note": "Changed craft"})
	while ch.size() > 10:
		ch.pop_front()
	c["career_history"] = ch
	_append_history(c, "Year %d — Changed craft and became a %s (%s)." % [int(world.year), new_job, new_rank])
	return new_job


static func _seek_office(world: Variant, civ: Variant, s: Variant, c: Dictionary) -> String:
	var comm: Dictionary = c.get("community", {})
	if str(comm.get("role", "Resident")) in ["Council member", "Quarter elder"]:
		return ""
	var cls: String = str(c.get("class_id", "laborers"))
	var skills: Dictionary = c.get("skills", {})
	var role: String = "Council member" if (cls in ["officials", "landowners", "merchants"] or float(skills.get("leadership", 0.0)) > 0.65) else "Quarter elder"
	comm["role"] = role
	comm["standing"] = snappedf(clampf(float(comm.get("standing", 0.3)) + 0.12, 0.02, 0.98), 0.01)
	c["community"] = comm
	_append_history(c, "Year %d — Took office as a %s in %s." % [int(world.year), role.to_lower(), str(s.name)])
	return role


static func _improve_home(world: Variant, civ: Variant, s: Variant, c: Dictionary, rng: RandomNumberGenerator) -> String:
	var pool: Array = POSSESSION_POOL.get(str(c.get("class_id", "laborers")), POSSESSION_POOL["laborers"])
	var owned: Array = []
	for pv: Variant in c.get("possessions", []):
		if typeof(pv) == TYPE_DICTIONARY:
			owned.append(str((pv as Dictionary).get("name", "")))
	var options: Array = []
	for iv: Variant in pool:
		if not owned.has(str((iv as Array)[0])):
			options.append(iv)
	if options.is_empty():
		options = pool
	var item: Array = options[rng.randi_range(0, options.size() - 1)]
	var cost: float = maxf(3.0, roundf(float(item[1]) * 0.6))
	if float(c.get("wealth", 0.0)) < cost:
		return ""
	c["wealth"] = snappedf(float(c.get("wealth", 0.0)) - cost, 0.1)
	var poss: Array = c.get("possessions", [])
	if not owned.has(str(item[0])):
		poss.append({"name": str(item[0]), "value": float(item[1])})
		c["possessions"] = poss
	c["possessions_value"] = _possessions_value(poss)
	c["home_quality"] = snappedf(clampf(float(c.get("home_quality", 0.4)) + 0.05, 0.05, 0.98), 0.01)
	update_living_standard(c)
	_append_history(c, "Year %d — Improved the home with %s." % [int(world.year), str(item[0]).to_lower()])
	return str(item[0])


static func apply_action(world: Variant, civ: Variant, s: Variant, c: Dictionary, action: String, pending: Array, rng: RandomNumberGenerator) -> String:
	var year: int = int(world.year)
	var needs: Dictionary = c.get("needs", {})
	var t: Dictionary = c.get("temperament", {})
	var skills: Dictionary = c.get("skills", {})
	var primary: String = skill_for_occupation(str(c.get("occupation", "")), str(c.get("class_id", "laborers")))
	var result: String = ""
	match action:
		"work":
			skills[primary] = snappedf(clampf(float(skills.get(primary, 0.1)) + 0.015 + float(t.get("industry", 0.5)) * 0.01, 0.02, 0.99), 0.01)
			c["skills"] = skills
			needs["esteem"] = snappedf(clampf(float(needs.get("esteem", 0.5)) + 0.03, 0.01, 0.99), 0.01)
			needs["purpose"] = snappedf(clampf(float(needs.get("purpose", 0.5)) + 0.03, 0.01, 0.99), 0.01)
			c["needs"] = needs
			c["wealth"] = snappedf(maxf(0.0, float(c.get("wealth", 0.0)) + float(c.get("income", 0.0)) * 0.03), 0.1)
		"study":
			skills["learning"] = snappedf(clampf(float(skills.get("learning", 0.1)) + 0.035 + float(t.get("curiosity", 0.5)) * 0.02, 0.02, 0.99), 0.01)
			c["skills"] = skills
			var edu: Dictionary = c.get("education", {})
			edu["literacy"] = snappedf(clampf(float(edu.get("literacy", 0.0)) + 0.03, 0.0, 1.0), 0.01)
			if int(c.get("age", 0)) < 35:
				edu["years"] = int(edu.get("years", 0)) + 1
			if int(c.get("age", 0)) >= 14 and str(edu.get("apprenticeship", "")) == "":
				edu["apprenticeship"] = str(c.get("occupation", "trade"))
			c["education"] = edu
			needs["purpose"] = snappedf(clampf(float(needs.get("purpose", 0.5)) + 0.03, 0.01, 0.99), 0.01)
			c["needs"] = needs
		"socialize":
			var bonds: Array = c.get("bonds", [])
			var boosted: String = ""
			for bv: Variant in bonds:
				if typeof(bv) == TYPE_DICTIONARY and str((bv as Dictionary).get("kind", "")) in ["Friend", "Spouse", "Sibling", "Child", "Neighbour", "Colleague", "Parent"]:
					var b: Dictionary = bv
					b["strength"] = snappedf(clampf(float(b.get("strength", 0.4)) + 0.04, 0.05, 1.0), 0.01)
					boosted = str(b.get("name", ""))
					break
			if boosted == "" and _living_all(s).size() > 1:
				for ov: Variant in _living_all(s):
					if typeof(ov) == TYPE_DICTIONARY and int((ov as Dictionary).get("id", -1)) != int(c.get("id", -1)) and bool((ov as Dictionary).get("alive", true)):
						var o: Dictionary = ov
						_link_bond(c, o, "Friend", "Friend", 0.5)
						boosted = str(o.get("name", ""))
						break
			needs["belonging"] = snappedf(clampf(float(needs.get("belonging", 0.5)) + 0.06, 0.01, 0.99), 0.01)
			needs["leisure"] = snappedf(clampf(float(needs.get("leisure", 0.5)) + 0.03, 0.01, 0.99), 0.01)
			c["needs"] = needs
			if boosted != "" and rng.randf() < 0.08:
				_append_history(c, "Year %d — Shared a warm evening with %s." % [year, boosted])
		"leisure":
			needs["leisure"] = snappedf(clampf(float(needs.get("leisure", 0.5)) + 0.08, 0.01, 0.99), 0.01)
			c["needs"] = needs
			c["mood"] = snappedf(clampf(float(c.get("mood", 0.5)) + 0.02, 0.0, 1.0), 0.01)
		"pray":
			skills["faith"] = snappedf(clampf(float(skills.get("faith", 0.1)) + 0.02, 0.02, 0.99), 0.01)
			c["skills"] = skills
			needs["faith"] = snappedf(clampf(float(needs.get("faith", 0.5)) + 0.08, 0.01, 0.99), 0.01)
			c["needs"] = needs
		"courtship":
			var spouse: Dictionary = _try_courtship(world, civ, s, c, pending, rng)
			if not spouse.is_empty():
				result = str(spouse.get("name", ""))
				needs["belonging"] = snappedf(clampf(float(needs.get("belonging", 0.5)) + 0.08, 0.01, 0.99), 0.01)
				c["needs"] = needs
		"start_family":
			var kid: String = _try_have_child(world, civ, s, c, pending, rng)
			if kid != "":
				result = kid
				needs["purpose"] = snappedf(clampf(float(needs.get("purpose", 0.5)) + 0.05, 0.01, 0.99), 0.01)
				c["needs"] = needs
		"community_project":
			result = _community_project(world, civ, s, c, rng)
			needs["belonging"] = snappedf(clampf(float(needs.get("belonging", 0.5)) + 0.05, 0.01, 0.99), 0.01)
			needs["esteem"] = snappedf(clampf(float(needs.get("esteem", 0.5)) + 0.04, 0.01, 0.99), 0.01)
			c["needs"] = needs
		"seek_office":
			result = _seek_office(world, civ, s, c)
			if result != "":
				needs["esteem"] = snappedf(clampf(float(needs.get("esteem", 0.5)) + 0.08, 0.01, 0.99), 0.01)
				c["needs"] = needs
		"change_craft":
			result = _change_craft(world, civ, s, c, rng)
			if result != "":
				needs["purpose"] = snappedf(clampf(float(needs.get("purpose", 0.5)) + 0.06, 0.01, 0.99), 0.01)
				c["needs"] = needs
		"improve_home":
			result = _improve_home(world, civ, s, c, rng)
			if result != "":
				needs["shelter"] = snappedf(clampf(float(needs.get("shelter", 0.5)) + 0.08, 0.01, 0.99), 0.01)
				c["needs"] = needs
		"migrate":
			var dest: SettlementState = _destination_for(world, s)
			if dest != null:
				c["pending_move_to"] = dest.id
				result = dest.name
	return result


static func annual_update(world: Variant, civ: Variant, s: Variant, c: Dictionary, pending: Array, rng: RandomNumberGenerator) -> void:
	if c.is_empty() or not bool(c.get("alive", true)):
		return
	if int(c.get("schema_version", 0)) < SCHEMA_VERSION:
		ensure_citizen_fields(world, civ, s, c)
	var year: int = int(world.year)
	if int(c.get("last_life_year", -999999)) == year:
		return
	var age: int = int(c.get("age", 0))
	var old_stage: String = str(c.get("life_stage", life_stage_for(age)))
	var stage: String = life_stage_for(age)
	c["life_stage"] = stage
	var cls: String = str(c.get("class_id", "laborers"))
	var t: Dictionary = c.get("temperament", {})
	var skills: Dictionary = c.get("skills", {})
	var edu: Dictionary = c.get("education", {})
	var has_school: bool = _has_building(s, "school") or _has_building(s, "library")
	var rebuild: bool = stage != old_stage
	if age == 6:
		_append_history(c, "Year %d — Began %s." % [year, "lessons at the school" if has_school else "helping with household chores"])
	if age == 13:
		_append_history(c, "Year %d — Came of age as a youth and began learning adult work." % year)
		if str(c.get("employment_status", "")) == "Child":
			c["employment_status"] = "Student" if has_school else "Apprentice"
		if str(c.get("occupation", "")) == "Child":
			c["occupation"] = "Apprentice"
		c["career_rank"] = "Apprentice"
		rebuild = true
	if age == 18:
		if str(c.get("occupation", "")) in ["Child", "Apprentice", "Student"]:
			var jp: Array = OCCUPATIONS_BY_CLASS.get(cls, ["Laborer"])
			c["occupation"] = str(jp[rng.randi_range(0, jp.size() - 1)])
		c["employment_status"] = "Working"
		c["career_rank"] = _rank_for(c)
		_append_history(c, "Year %d — Came of age and took up work as a %s." % [year, str(c.get("occupation", "worker")).to_lower()])
		rebuild = true
	if age == 60:
		if cls in ["laborers", "farmers", "artisans"] and str(c.get("employment_status", "")) != "Retired":
			c["employment_status"] = "Retired"
			_append_history(c, "Year %d — Retired from daily labour after years as a %s." % [year, str(c.get("occupation", "worker")).to_lower()])
			rebuild = true
	if stage != old_stage and age not in [13, 18, 60]:
		_append_history(c, "Year %d — Entered the %s stage of life." % [year, stage.to_lower()])
	if not rebuild and stage == "Adult" and str(c.get("routine", {}).get("morning", {}).get("place", "")) != _work_place_for(c, s):
		rebuild = true
	if rebuild:
		c["workplace"] = _work_place_for(c, s)
		c["workplace_name"] = workplace_label(str(c["workplace"]), s)
		c["routine"] = build_schedule(c, s)
	# Skills and education grow with practice, teaching, and temperament.
	var primary: String = skill_for_occupation(str(c.get("occupation", "")), cls)
	var literacy: float = float(edu.get("literacy", 0.0))
	if age < 13:
		if has_school and age >= 6:
			skills["learning"] = float(skills.get("learning", 0.1)) + 0.025 + float(t.get("curiosity", 0.5)) * 0.02
			literacy += 0.025
			edu["years"] = int(edu.get("years", 0)) + 1
		else:
			skills[primary] = float(skills.get(primary, 0.1)) + 0.015
	elif age < 18:
		if has_school and float(t.get("curiosity", 0.5)) > 0.45:
			skills["learning"] = float(skills.get("learning", 0.1)) + 0.03 + float(t.get("curiosity", 0.5)) * 0.02
			literacy += 0.03
			edu["years"] = int(edu.get("years", 0)) + 1
		skills[primary] = float(skills.get(primary, 0.1)) + 0.025 + float(t.get("industry", 0.5)) * 0.02
		if str(edu.get("mentor_name", "")) != "":
			skills[primary] = float(skills[primary]) + 0.015
	elif age < 60 and str(c.get("employment_status", "")) != "Retired":
		skills[primary] = float(skills.get(primary, 0.1)) + 0.012 + float(t.get("industry", 0.5)) * 0.018 + float(t.get("curiosity", 0.5)) * 0.006
		if str(edu.get("mentor_name", "")) != "" and age < 26:
			skills[primary] = float(skills[primary]) + 0.015
		if str(c.get("aspiration", "")) in ["mastery", "knowledge"]:
			skills[primary] = float(skills[primary]) + 0.008
		skills["faith"] = float(skills.get("faith", 0.1)) + float(t.get("piety", 0.5)) * 0.008
		if str((c.get("community", {}) as Dictionary).get("role", "Resident")) != "Resident":
			skills["leadership"] = float(skills.get("leadership", 0.1)) + 0.008 + float(t.get("ambition", 0.5)) * 0.006
		if literacy > 0.2:
			literacy += 0.003
	else:
		skills[primary] = float(skills.get(primary, 0.1)) + 0.004
		skills["faith"] = float(skills.get("faith", 0.1)) + float(t.get("piety", 0.5)) * 0.006
	for k: String in SKILL_NAMES.keys():
		if not skills.has(k):
			skills[k] = 0.08
		skills[k] = snappedf(clampf(float(skills[k]), 0.02, 0.99), 0.01)
	c["skills"] = skills
	edu["literacy"] = snappedf(clampf(literacy, 0.0, 1.0), 0.01)
	if int(edu.get("years", 0)) >= 5 or float(edu["literacy"]) >= 0.55:
		if str(edu.get("level", "")) in ["None", "Too young", "Basic lessons"]:
			edu["level"] = "Schooled"
	if cls == "scholars" and age >= 22:
		edu["level"] = "Advanced study"
	c["education"] = edu
	var milestone_logged: bool = false
	var ms: Dictionary = edu.get("milestones", {})
	var last_ms: float = float(ms.get(primary, 0.0))
	for th: float in [0.35, 0.55, 0.75, 0.9]:
		if float(skills[primary]) >= th and last_ms < th:
			ms[primary] = th
			last_ms = th
			milestone_logged = true
			var rank_now: String = _rank_for(c)
			_append_history(c, "Year %d — Reached %s in %s (%d%%)." % [year, rank_now, str(SKILL_NAMES.get(primary, primary)), int(float(skills[primary]) * 100.0)])
			var ch: Array = c.get("career_history", [])
			ch.append({"year": year, "rank": rank_now, "occupation": str(c.get("occupation", "")), "note": "Skill milestone"})
			while ch.size() > 10:
				ch.pop_front()
			c["career_history"] = ch
	edu["milestones"] = ms
	c["education"] = edu
	var new_rank: String = _rank_for(c)
	if age >= 18 and new_rank != str(c.get("career_rank", "")):
		c["career_rank"] = new_rank
		if not milestone_logged:
			_append_history(c, "Year %d — Became a %s %s." % [year, new_rank.to_lower(), str(c.get("occupation", "worker")).to_lower()])
		var ch2: Array = c.get("career_history", [])
		ch2.append({"year": year, "rank": new_rank, "occupation": str(c.get("occupation", "")), "note": "Promotion"})
		while ch2.size() > 10:
			ch2.pop_front()
		c["career_history"] = ch2
	# Income, expenses, savings, and possessions.
	var wage: float = maxf(1.0, float(s.avg_wage) * 12.0)
	var mult: float = float(CLASS_INCOME_MULT.get(cls, 0.8))
	var rank_bonus: float = {"Novice": 0.0, "Journeyman": 0.1, "Skilled hand": 0.2, "Master": 0.35, "Grand master": 0.5, "Apprentice": -0.2, "Child": -0.5}.get(str(c.get("career_rank", "Novice")), 0.0)
	var income: float = wage * mult * (0.7 + float(skills[primary]) * 0.6 + rank_bonus)
	if age < 13:
		income = 0.0
	elif age < 18:
		income *= 0.25
	elif str(c.get("employment_status", "")) == "Retired":
		income *= 0.45
	income = snappedf(maxf(0.0, income), 0.1)
	c["income"] = income
	var dependents: int = (c.get("dependents", []) as Array).size()
	var expenses: float = income * 0.55 + 2.0 + float(dependents) * 1.2 + (1.5 if _hardship(s) else 0.0)
	var net: float = income - expenses
	c["wealth"] = snappedf(clampf(float(c.get("wealth", 0.0)) + net, 0.0, 9999.0), 0.1)
	if age >= 18 and rng.randf() < 0.16 and float(c["wealth"]) > 8.0:
		var pool: Array = POSSESSION_POOL.get(cls, POSSESSION_POOL["laborers"])
		var owned: Array = []
		for pv: Variant in c.get("possessions", []):
			if typeof(pv) == TYPE_DICTIONARY:
				owned.append(str((pv as Dictionary).get("name", "")))
		for iv: Variant in pool:
			var item: Array = iv
			var cost: float = float(item[1])
			if not owned.has(str(item[0])) and cost <= float(c["wealth"]) * 0.5:
				var poss: Array = c.get("possessions", [])
				poss.append({"name": str(item[0]), "value": cost})
				c["possessions"] = poss
				c["possessions_value"] = _possessions_value(poss)
				c["wealth"] = snappedf(maxf(0.0, float(c["wealth"]) - cost), 0.1)
			_append_history(c, "Year %d — Bought a %s." % [year, str(item[0]).to_lower()])
			break
	update_living_standard(c)
	# Personal decision based on needs, temperament, and local conditions.
	var choice: Dictionary = choose_action(world, civ, s, c, rng)
	var action: String = str(choice.get("action", "leisure"))
	var reason: String = str(choice.get("reason", ""))
	apply_action(world, civ, s, c, action, pending, rng)
	_append_decision(c, year, action, reason)
	_refresh_community_role(c)
	c["current_activity"] = _seasonal_activity(c, int(world.month))
	c["last_life_year"] = year


static func inherit_estate(world: Variant, s: Variant, c: Dictionary, year: int) -> void:
	if s == null or c.is_empty():
		return
	var cid: int = int(c.get("id", -1))
	var heirs: Array = []
	var sid: int = int(c.get("spouse_id", -1))
	for cv: Variant in _living_all(s):
		if typeof(cv) != TYPE_DICTIONARY:
			continue
		var h: Dictionary = cv
		if int(h.get("id", -1)) == cid or not bool(h.get("alive", true)):
			continue
		if int(h.get("id", -1)) == sid or (c.get("children", []) as Array).has(int(h.get("id", -1))):
			heirs.append(h)
	if heirs.is_empty():
		return
	var estate: float = float(c.get("wealth", 0.0))
	var share: float = estate / float(heirs.size())
	for hv: Variant in heirs:
		var h2: Dictionary = hv
		if share > 0.1:
			h2["wealth"] = snappedf(clampf(float(h2.get("wealth", 0.0)) + share, 0.0, 9999.0), 0.1)
			update_living_standard(h2)
			_append_history(h2, "Year %d — Inherited %.1f gold from %s." % [year, share, str(c.get("name", "a relative"))])
		if int(h2.get("id", -1)) == sid:
			h2["home"] = str(c.get("home", h2.get("home", "House")))
			h2["home_quality"] = snappedf(maxf(float(h2.get("home_quality", 0.4)), float(c.get("home_quality", 0.4))), 0.01)
			update_living_standard(h2)


static func archive_citizen(world: Variant, s: Variant, c: Dictionary, reason: String, year: int, remove_from_roster: bool = true) -> void:
	if s == null or c.is_empty():
		return
	if reason.begins_with("Died"):
		inherit_estate(world, s, c, year)
	c["alive"] = false
	c["death_year"] = year
	c["archive_reason"] = reason
	_append_history(c, "Year %d — %s" % [year, reason])
	var arch: Array = s.citizen_archive
	if remove_from_roster:
		for i: int in range(s.citizens.size() - 1, -1, -1):
			if typeof(s.citizens[i]) == TYPE_DICTIONARY and int((s.citizens[i] as Dictionary).get("id", -1)) == int(c.get("id", -2)):
				s.citizens.remove_at(i)
		for j: int in range(s.household_members.size() - 1, -1, -1):
			if typeof(s.household_members[j]) == TYPE_DICTIONARY and int((s.household_members[j] as Dictionary).get("id", -1)) == int(c.get("id", -2)):
				s.household_members.remove_at(j)
	arch.append(c)
	while arch.size() > MAX_ARCHIVE:
		arch.pop_front()
	s.citizen_archive = arch
	refresh_all_family(world, s)


static func refresh_all_family(world: Variant, s: Variant) -> void:
	if s == null:
		return
	for cv: Variant in _living_all(s):
		if typeof(cv) == TYPE_DICTIONARY and bool((cv as Dictionary).get("alive", true)):
			refresh_family_text(world, s, cv)


static func _queued_for(moves: Array, sid: int) -> int:
	var n: int = 0
	for mv: Variant in moves:
		if typeof(mv) == TYPE_DICTIONARY and int((mv as Dictionary).get("to_sid", -1)) == sid:
			n += 1
	return n


static func collect_moves(world: Variant, s: Variant, keep: Array, moves: Array) -> Array:
	var out: Array = keep.duplicate()
	for cv: Variant in keep:
		if typeof(cv) != TYPE_DICTIONARY:
			continue
		var c: Dictionary = cv
		if not bool(c.get("alive", true)) or int(c.get("pending_move_to", -1)) < 0:
			continue
		var to_sid: int = int(c.get("pending_move_to", -1))
		c["pending_move_to"] = -1
		if str(c.get("roster_tier", "household")) == "core":
			continue
		var dest: SettlementState = world.settlement(to_sid)
		if dest == null or dest.civ_id != s.civ_id or dest.id == s.id:
			continue
		var free: int = MAX_HOUSEHOLD_MEMBERS - (dest.household_members.size() + _queued_for(moves, to_sid))
		if free < 1:
			continue
		var members: Array = [c]
		var sid: int = int(c.get("spouse_id", -1))
		var spouse: Dictionary = {}
		if sid >= 0 and free >= 2:
			for kv: Variant in keep:
				if typeof(kv) == TYPE_DICTIONARY and int((kv as Dictionary).get("id", -1)) == sid and bool((kv as Dictionary).get("alive", true)):
					spouse = kv
					break
			if not spouse.is_empty() and int(spouse.get("age", 0)) >= 18 and str(spouse.get("roster_tier", "household")) != "core":
				members.append(spouse)
		if not spouse.is_empty() and free > members.size():
			for kv2: Variant in keep:
				if typeof(kv2) != TYPE_DICTIONARY:
					continue
				var kid: Dictionary = kv2
				if int(kid.get("age", 99)) < 18 and bool(kid.get("alive", true)) and str(kid.get("roster_tier", "household")) != "core" and ((kid.get("parents", []) as Array).has(int(c.get("id", -1))) or (kid.get("parents", []) as Array).has(sid)):
					if members.size() < free:
						members.append(kid)
		for mv: Variant in members:
			var m: Dictionary = mv
			m["pending_move_to"] = -1
			out.erase(m)
			moves.append({"from_sid": int(s.id), "to_sid": to_sid, "citizen": m})
	return out


static func _integrate_migrant(world: Variant, dest: SettlementState, c: Dictionary) -> void:
	var added: int = 0
	for ov: Variant in _living_all(dest):
		if typeof(ov) != TYPE_DICTIONARY or added >= 2:
			continue
		var o: Dictionary = ov
		if not bool(o.get("alive", true)) or int(o.get("id", -1)) == int(c.get("id", -1)):
			continue
		if str(o.get("neighborhood", "")) == str(c.get("neighborhood", "")) or str(o.get("class_id", "")) == str(c.get("class_id", "")):
			var kind: String = "Neighbour" if str(o.get("neighborhood", "")) == str(c.get("neighborhood", "")) else "Colleague"
			_link_bond(c, o, kind, kind, 0.35)
			added += 1


static func apply_migrations(world: Variant, moves: Array) -> void:
	if moves.is_empty():
		return
	var touched: Array = []
	for mv: Variant in moves:
		if typeof(mv) != TYPE_DICTIONARY:
			continue
		var m: Dictionary = mv
		var c: Dictionary = m.get("citizen", {})
		if c.is_empty() or not bool(c.get("alive", true)):
			continue
		var dest: SettlementState = world.settlement(int(m.get("to_sid", -1)))
		var src: SettlementState = world.settlement(int(m.get("from_sid", -1)))
		if dest == null or dest.household_members.size() >= MAX_HOUSEHOLD_MEMBERS:
			if src != null and src.household_members.size() < MAX_HOUSEHOLD_MEMBERS:
				src.household_members.append(c)
				if not touched.has(src):
					touched.append(src)
			continue
		var year: int = int(world.year)
		c["roster_tier"] = "household"
		c["settlement_id"] = int(dest.id)
		c["civ_id"] = int(dest.civ_id)
		c["neighborhood"] = neighborhood_for_class(str(c.get("class_id", "laborers")))
		var comm: Dictionary = c.get("community", {})
		comm["name"] = str(c["neighborhood"]) + " folk"
		comm["standing"] = snappedf(clampf(float(comm.get("standing", 0.3)) * 0.7, 0.02, 0.98), 0.01)
		c["community"] = comm
		c["workplace"] = _work_place_for(c, dest)
		c["workplace_name"] = workplace_label(str(c["workplace"]), dest)
		c["routine"] = build_schedule(c, dest)
		c["migrated_year"] = year
		c["links_version"] = 1
		_append_history(c, "Year %d — Left %s and settled in %s." % [year, str(src.name) if src != null else "the old town", str(dest.name)])
		var arrived_text: String = "Year %d — %s arrived from %s." % [year, str(c.get("name", "A newcomer")), str(src.name) if src != null else "another town"]
		dest.add_history(arrived_text)
		dest.history.append({"year": year, "newcomer": str(c.get("name", "A newcomer")), "from": str(src.name) if src != null else "another town"})
		while dest.history.size() > 24:
			dest.history.pop_front()
		dest.household_members.append(c)
		_integrate_migrant(world, dest, c)
		refresh_family_text(world, dest, c)
		if not touched.has(dest):
			touched.append(dest)
		if src != null and not touched.has(src):
			touched.append(src)
	for sv: Variant in touched:
		var s: SettlementState = sv
		update_neighborhood_residents(s)
		refresh_all_family(world, s)


static func annual_settlement_pass(world: Variant, civ: Variant, s: Variant, moves: Array) -> void:
	if s == null or world == null:
		return
	var year: int = int(world.year)
	# Household members age and face mortality using local deterministic rolls.
	var surviving: Array = []
	for mv: Variant in s.household_members:
		if typeof(mv) != TYPE_DICTIONARY:
			continue
		var m: Dictionary = mv
		if not bool(m.get("alive", true)):
			continue
		if int(m.get("last_life_year", -1)) != year:
			var new_age: int = int(m.get("age", 0)) + 1
			m["age"] = new_age
			m["life_stage"] = life_stage_for(new_age)
			var rngm: RandomNumberGenerator = rng_for(world, m, "mortality")
			var dc: float = 0.0
			if new_age >= 55:
				dc = clampf((float(new_age) - 52.0) * 0.012, 0.0, 0.55)
			if int(s.epidemic_months) > 0:
				dc += 0.05
			if _hardship(s):
				dc += 0.02
			if rngm.randf() < dc:
				archive_citizen(world, s, m, "Died at age %d in %s." % [new_age, str(s.name)], year, false)
				continue
		surviving.append(m)
	s.household_members = surviving
	var pending: Array = []
	for cv: Variant in s.citizens:
		if typeof(cv) == TYPE_DICTIONARY and bool((cv as Dictionary).get("alive", true)):
			annual_update(world, civ, s, cv, pending, rng_for(world, cv, "annual"))
	for mv2: Variant in s.household_members:
		if typeof(mv2) == TYPE_DICTIONARY and bool((mv2 as Dictionary).get("alive", true)):
			annual_update(world, civ, s, mv2, pending, rng_for(world, mv2, "annual"))
	for pv: Variant in pending:
		if typeof(pv) == TYPE_DICTIONARY and s.household_members.size() < MAX_HOUSEHOLD_MEMBERS:
			s.household_members.append(pv)
	s.household_members = collect_moves(world, s, s.household_members, moves)
	link_roster(world, civ, s)


static func needs_summary(c: Dictionary) -> String:
	var needs: Dictionary = c.get("needs", {})
	var pairs: Array = []
	for k: String in NEED_NAMES.keys():
		pairs.append([float(needs.get(k, 0.5)), str(NEED_NAMES[k])])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var parts: Array = []
	for i: int in range(mini(2, pairs.size())):
		parts.append("%s %d%%" % [str(pairs[i][1]), int(round(float(pairs[i][0]) * 100.0))])
	return ", ".join(parts)


static func routine_lines(c: Dictionary, s: Variant = null) -> Array:
	var out: Array = []
	var routine: Dictionary = c.get("routine", {})
	for p: String in PERIODS:
		if typeof(routine.get(p)) == TYPE_DICTIONARY:
			var entry: Dictionary = routine[p]
			out.append("%s: %s (%s)" % [str(PERIOD_NAMES.get(p, p)), str(entry.get("activity", "")), workplace_label(str(entry.get("place", "home")), s)])
	return out


static func describe_life(c: Dictionary) -> String:
	var stage: String = str(c.get("life_stage", life_stage_for(int(c.get("age", 0)))))
	var cls: String = str(c.get("class_id", "laborers")).capitalize()
	var job: String = str(c.get("occupation", "Villager"))
	var nb: String = str(c.get("neighborhood", "Old Town"))
	return "%s %s · %s · %s" % [stage, job, cls, nb]



