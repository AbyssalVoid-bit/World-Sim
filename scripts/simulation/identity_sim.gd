class_name IdentitySim
extends RefCounted
## Living civilization identity. Shapes each realm's language, holidays,
## practices, cuisine, clothing, architecture, art and values from its land,
## resources, technology, faith, society and history. Works beside CultureSim
## and ReligionSim and never consumes their random streams.

const BIOME_CULTURE: Dictionary = {
	"desert": {
		"value": "Order", "dish": "Spiced date flatbread", "practice": "Water is poured before any greeting",
		"holiday": "Cistern Blessing", "architecture": "Sun-baked brick courtyards and shade arcades",
		"style": "adobe", "motif": "sun and water", "greeting": "Shade and water to your house"
	},
	"savanna": {
		"value": "Resolve", "dish": "Millet and bean stew", "practice": "Cattle and kin are greeted at dawn",
		"holiday": "First Rain Dance", "architecture": "Low thatched halls around open yards",
		"style": "timber", "motif": "grass and rain", "greeting": "May the rains find you well"
	},
	"tropical_rainforest": {
		"value": "Harmony", "dish": "Roasted root and fruit bowl", "practice": "Neighbours share garden plots",
		"holiday": "Rain Drum Planting", "architecture": "Raised timber houses under broad eaves",
		"style": "timber", "motif": "leaf and rain", "greeting": "Green shade upon you"
	},
	"temperate_forest": {
		"value": "Stewardship", "dish": "Mushroom and barley soup", "practice": "A tree is planted at every birth",
		"holiday": "Seed Feast", "architecture": "Timber halls with mossy shingle roofs",
		"style": "timber", "motif": "branch and ring", "greeting": "Walk softly under the boughs"
	},
	"taiga": {
		"value": "Endurance", "dish": "Smoked fish and rye porridge", "practice": "A fire is kept for every traveller",
		"holiday": "Long Night Fire", "architecture": "Tarred timber longhouses against the snow",
		"style": "timber", "motif": "pine and ember", "greeting": "Warm your hands by our fire"
	},
	"tundra": {
		"value": "Courage", "dish": "Dried meat and berry cakes", "practice": "Hunters share the first catch",
		"holiday": "First Light Festival", "architecture": "Low turf-roofed lodges and wind walls",
		"style": "stone", "motif": "ice and low sun", "greeting": "May your hearth burn bright"
	},
	"grassland": {
		"value": "Courage", "dish": "Milk curds and flatbread", "practice": "Riders exchange cups before council",
		"holiday": "Grass Moon Gathering", "architecture": "Painted felt tents and timber posts",
		"style": "cloth", "motif": "horse and wind", "greeting": "May the grass be kind to your herd"
	},
	"mediterranean": {
		"value": "Enterprise", "dish": "Olive, fish and barley plate", "practice": "Wine and bread welcome every trader",
		"holiday": "Harbour Lantern Night", "architecture": "Pale stone houses with shaded arcades",
		"style": "stucco", "motif": "vine and tide", "greeting": "Bread and salt to you"
	},
	"wetland": {
		"value": "Harmony", "dish": "Grilled river prawns and rice", "practice": "Boat owners share the channel catch",
		"holiday": "First Flood Festival", "architecture": "Stilted timber houses and reed roofs",
		"style": "timber", "motif": "reed and heron", "greeting": "May your boat ride high"
	},
	"mountains": {
		"value": "Endurance", "dish": "Cheese, root stew and hard bread", "practice": "Oaths are sworn on ancestor stones",
		"holiday": "Ancestor Stone Day", "architecture": "Terraced stone keeps and slate roofs",
		"style": "stone", "motif": "peak and knot", "greeting": "Stand firm with us"
	}
}
const COAST_DETAILS: Dictionary = {
	"value": "Enterprise", "dish": "Grilled reef fish", "practice": "Tide charts are read at weddings",
	"holiday": "First Calm Swell", "motif": "sail and shell"
}
const RIVER_DETAILS: Dictionary = {
	"value": "Stewardship", "dish": "River-fish stew", "practice": "Elders greet the dawn at the river",
	"holiday": "River Blessing", "motif": "river wave"
}
const RESOURCE_CULTURE: Dictionary = {
	"iron_ore": {"value": "Craft", "practice": "Smiths are honoured at the forge feast", "motif": "hammer and anvil"},
	"copper_ore": {"value": "Craft", "practice": "Metalworkers mark the first pouring", "motif": "bronze spiral"},
	"gold_ore": {"value": "Craft", "practice": "Goldsmiths show their finest work at the harvest fair", "motif": "gold sun"},
	"stone": {"value": "Order", "practice": "Quarry crews raise a stone cairn each spring", "motif": "cut stone"},
	"timber": {"value": "Stewardship", "practice": "Woodcutters leave a standing tree for every felled one", "motif": "tree ring"},
	"fish": {"value": "Enterprise", "practice": "The first catch is shared at the shore", "motif": "leaping fish"},
	"grain": {"value": "Stewardship", "practice": "The harvest loaf is blessed in every doorway", "motif": "sheaf and sickle"},
	"livestock": {"value": "Endurance", "practice": "Herds are counted aloud at the new year", "motif": "horn and bell"},
	"herbs": {"value": "Learning", "practice": "Healers gather the first spring herbs together", "motif": "leaf and mortar"},
	"cotton": {"value": "Craft", "practice": "Weavers display new cloth at the seasonal market", "motif": "loom and thread"},
	"spices": {"value": "Enterprise", "practice": "Spice growers bargain at the first clear dawn", "motif": "seed and flame"},
	"clay": {"value": "Craft", "practice": "Potters mark every kiln opening", "motif": "clay spiral"},
	"coal": {"value": "Craft", "practice": "Colliers keep a bright fire on the longest night", "motif": "ember and pick"},
	"stone_blocks": {"value": "Order", "practice": "Masons set a date stone over each new hall", "motif": "chiselled arch"}
}
const STYLE_BY_ARCH: Array = [
	["terracotta", "stucco"], ["arcade", "stucco"], ["limestone", "stucco"],
	["thatch", "timber"], ["timber", "timber"], ["longhouse", "timber"], ["log", "timber"], ["forest", "timber"],
	["adobe", "adobe"], ["mud", "adobe"], ["clay", "adobe"], ["brick", "adobe"], ["ochre", "adobe"], ["desert", "adobe"],
	["tile", "stone"], ["pagoda", "stone"], ["slate", "stone"], ["granite", "stone"], ["marble", "stone"], ["stone", "stone"], ["highland", "stone"], ["mountain", "stone"],
	["felt", "cloth"], ["yurt", "cloth"], ["tent", "cloth"], ["nomad", "cloth"], ["steppe", "cloth"],
	["saffron", "painted"], ["painted", "painted"], ["mosaic", "painted"], ["river", "painted"], ["lotus", "painted"]
]
const FAITH_DRESS: Dictionary = {
	"high": "Modest layered robes and a sacred %s amulet mark the faithful.",
	"normal": "A %s pin or embroidered %s band shows devotion in public.",
	"low": "Only a small %s charm hints at the faith."
}
const LAW_KEYWORDS: Array = [
	["poor", "charity"], ["stranger", "hospitality"], ["mercy", "mercy"], ["bread", "hospitality"],
	["work", "work"], ["written", "learning"], ["read", "learning"], ["stars", "calendar"],
	["consent", "counsel"], ["peace", "counsel"], ["fire", "hearth"], ["water", "water"]
]


static func _def(civ: CivilizationState) -> Dictionary:
	var src: Dictionary = GameData.cultures.get(civ.culture_id, {})
	var out: Dictionary = src.duplicate(true)
	if out.is_empty():
		out = CultureSim.CULTURE_EXTRAS.get(civ.culture_id, {}).duplicate(true)
	return out


static func local_rng(world: WorldState, key: String) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var base: int = world.seed_value if world != null else 4242
	rng.seed = RngStreams.seed_for(base, key)
	return rng


static func _strs(src: Variant) -> Array:
	var out: Array = []
	if typeof(src) == TYPE_ARRAY:
		for v: Variant in src:
			if str(v) != "":
				out.append(str(v))
	return out


static func _add_unique(arr: Array, value: String, limit: int = 8) -> bool:
	if value.strip_edges() == "":
		return false
	for v: Variant in arr:
		if str(v) == value:
			return false
	if arr.size() >= limit:
		return false
	arr.append(value)
	return true


static func _has_any(text: String, keys: Array) -> bool:
	var low: String = text.to_lower()
	for k: Variant in keys:
		if low.contains(str(k)):
			return true
	return false


static func style_for_text(arch: String) -> String:
	for pair: Array in STYLE_BY_ARCH:
		if arch.to_lower().contains(str(pair[0])):
			return str(pair[1])
	var h: int = absi(arch.hash()) % 4
	return ["stucco", "timber", "stone", "adobe"][h]


static func make_dialect(civ: CivilizationState, def: Dictionary, rng: RandomNumberGenerator, generation: int = 1) -> String:
	var syl: Dictionary = def.get("syllables", {}) if typeof(def.get("syllables")) == TYPE_DICTIONARY else {}
	var starts: Array = _strs(syl.get("start", []))
	var mids: Array = _strs(syl.get("mid", []))
	if starts.is_empty():
		starts = ["Al", "Vel", "Kor", "Thal", "Mor", "Sev", "Iri", "Dun"]
	if mids.is_empty():
		mids = ["a", "e", "i", "o", "u", "an", "or", "eth"]
	var root: String = str(starts[rng.randi_range(0, starts.size() - 1)]) + str(mids[rng.randi_range(0, mids.size() - 1)])
	if generation > 1:
		root += str(mids[rng.randi_range(0, mids.size() - 1)])
	var suffix: String = ["ic", "an", "ish", "ese", "ar", "en"][rng.randi_range(0, 5)]
	return (root + suffix).capitalize()


static func fill_defaults(civ: CivilizationState, ident: Dictionary) -> void:
	if civ == null or ident.is_empty():
		return
	var def: Dictionary = _def(civ)
	var extras: Dictionary = CultureSim.CULTURE_EXTRAS.get(civ.culture_id, {})
	if not ident.has("language") or str(ident.get("language", "")) == "":
		ident["language"] = str(def.get("language", extras.get("language", str(def.get("language_family", civ.language_family + " tongue")))))
	if not ident.has("language_family") or str(ident.get("language_family", "")) == "":
		ident["language_family"] = str(def.get("language_family", civ.language_family))
	if not ident.has("dialect") or str(ident.get("dialect", "")) == "":
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash("dialect:%s:%d" % [civ.culture_id, civ.id])
		ident["dialect"] = make_dialect(civ, def, rng)
	if not ident.has("script"):
		ident["script"] = "written script" if civ.has_tech("writing") else "oral tradition"
	for key: String in ["holidays", "practices", "loanwords", "shared_traditions", "art_motifs", "geo_tags"]:
		if not ident.has(key) or typeof(ident.get(key)) != TYPE_ARRAY:
			ident[key] = []
	if not ident.has("clothing_palette") or typeof(ident.get("clothing_palette")) != TYPE_ARRAY or (ident["clothing_palette"] as Array).is_empty():
		var pal: Array = _strs(def.get("palette", []))
		if pal.is_empty():
			pal = [str(def.get("color", "#B5653A")), "#E0B25C", "#6B4F35"]
		ident["clothing_palette"] = pal
	if not ident.has("architecture_style"):
		ident["architecture_style"] = style_for_text(str(ident.get("architecture", def.get("architecture", ""))))
	if not ident.has("faith_name"):
		ident["faith_name"] = ""
	if not ident.has("denomination_name"):
		ident["denomination_name"] = ""
	if not ident.has("faith_symbol"):
		ident["faith_symbol"] = ""
	if not ident.has("faith_glyph"):
		ident["faith_glyph"] = ""
	if not ident.has("faith_color"):
		ident["faith_color"] = ""
	if not ident.has("era_name"):
		ident["era_name"] = "Founding Age"
	if not ident.has("identity_story"):
		ident["identity_story"] = ""
	if not ident.has("last_identity_generation"):
		ident["last_identity_generation"] = int(ident.get("generation", 1))
	if not ident.has("sacred_architecture"):
		ident["sacred_architecture"] = ""
	if not ident.has("greeting") or str(ident.get("greeting", "")) == "":
		ident["greeting"] = "Well met, traveller"
	if not ident.has("cuisine"):
		ident["cuisine"] = ", ".join(_strs(ident.get("foods", [])))
	if not ident.has("dress_details"):
		ident["dress_details"] = ""
	if not ident.has("temple_style"):
		ident["temple_style"] = ""
	if not ident.has("values") or typeof(ident.get("values")) != TYPE_ARRAY:
		ident["values"] = _strs(def.get("values", CultureSim.DEFAULT_VALUES))
	if not ident.has("holidays") or (ident["holidays"] as Array).is_empty():
		ident["holidays"] = _strs(def.get("holidays", ["Hearth Feast", "Seasonal Market", "Story Night"]))
	if not ident.has("practices") or (ident["practices"] as Array).is_empty():
		ident["practices"] = _strs(def.get("practices", ["Shared seasonal meals", "Elders settle local disputes", "Craft taught by apprenticeship"]))
	if not ident.has("art_motifs") or (ident["art_motifs"] as Array).is_empty():
		var motif: String = str(def.get("symbol", "local motif")).to_lower()
		ident["art_motifs"] = [motif]


static func _capital_geo(world: WorldState, civ: CivilizationState) -> Dictionary:
	var out: Dictionary = {"tags": [], "biome": "", "coastal": false, "river": false, "deposits": [], "temp": 12.0, "forest": 0.0, "fertility": 0.5}
	if world == null:
		return out
	var cap: SettlementState = world.settlement(civ.capital_id)
	if cap == null:
		for sid: int in civ.settlement_ids:
			cap = world.settlement(sid)
			if cap != null:
				break
	if cap == null:
		return out
	out["place"] = cap.name
	var r: RegionState = world.region(cap.region_id)
	if r == null:
		return out
	var tags: Array = []
	out["biome"] = r.biome
	out["temp"] = r.temperature
	out["forest"] = r.forest
	out["fertility"] = r.fertility
	if r.biome != "":
		tags.append(r.biome_display().to_lower())
	var coastal: bool = world.is_coastal(r.id)
	if coastal:
		out["coastal"] = true
		tags.append("coast")
	if r.river:
		out["river"] = true
		tags.append("river")
	if r.lake:
		tags.append("lake")
	var deps: Array = []
	var keys: Array = r.deposits.keys()
	keys.sort()
	for k: Variant in keys:
		var ks: String = str(k)
		if float(r.deposits[k]) >= 0.05:
			deps.append(ks)
	out["deposits"] = deps
	if deps.size() > 0:
		tags.append("resource-rich")
	out["tags"] = tags
	out["cap_id"] = cap.id
	return out


static func enrich(world: WorldState, civ: CivilizationState, ident: Dictionary, fresh: bool = false) -> void:
	if civ == null or ident.is_empty():
		return
	fill_defaults(civ, ident)
	var def: Dictionary = _def(civ)
	var rng: RandomNumberGenerator = local_rng(world, "enrich:%d:%s" % [civ.id, str(ident.get("name", "folk"))])
	var trad: Array = ident.get("traditions", []) as Array
	var customs: Array = ident.get("customs", []) as Array
	var foods: Array = ident.get("foods", []) as Array
	var values: Array = ident.get("values", []) as Array
	var art_motifs: Array = ident.get("art_motifs", []) as Array
	var holidays: Array = ident.get("holidays", []) as Array
	var practices: Array = ident.get("practices", []) as Array
	var geo: Dictionary = _capital_geo(world, civ)
	if geo.get("tags", []).size() > 0:
		ident["geo_tags"] = (geo["tags"] as Array).duplicate()
	var biome: String = str(geo.get("biome", ""))
	var local: Dictionary = BIOME_CULTURE.get(biome, {}) if biome != "" else {}
	var choices: Array = []
	if not local.is_empty():
		choices.append(local)
	if bool(geo.get("coastal", false)):
		choices.append(COAST_DETAILS)
	if bool(geo.get("river", false)):
		choices.append(RIVER_DETAILS)
	for dep_v: Variant in geo.get("deposits", []):
		var rc: Dictionary = RESOURCE_CULTURE.get(str(dep_v), {})
		if not rc.is_empty():
			choices.append(rc)
	if local.is_empty() and choices.is_empty():
		# Always add one land-flavoured feature, even without a mapped region.
		var seedv: int = rng.randi_range(0, BIOME_CULTURE.size() - 1)
		local = BIOME_CULTURE[BIOME_CULTURE.keys()[seedv]]
		choices = [local]
	# Pick context details deterministically for this realm and geography.
	var pick_i: int = rng.randi_range(0, maxi(0, choices.size() - 1))
	var primary: Dictionary = choices[pick_i] if not choices.is_empty() else local
	var local_dish: String = str(primary.get("dish", "Hearth stew"))
	var local_practice: String = str(primary.get("practice", "Neighbours share a seasonal meal"))
	var local_holiday: String = str(primary.get("holiday", "Hearth Feast"))
	var local_arch: String = str(primary.get("architecture", ""))
	var local_style: String = str(primary.get("style", ""))
	var local_motif: String = str(primary.get("motif", ""))
	var local_value: String = str(primary.get("value", ""))
	_add_unique(foods, local_dish, 7)
	if bool(geo.get("coastal", false)):
		_add_unique(foods, str(COAST_DETAILS["dish"]), 7)
	if bool(geo.get("river", false)):
		_add_unique(foods, str(RIVER_DETAILS["dish"]), 7)
	_add_unique(customs, local_practice, 7)
	_add_unique(practices, local_practice, 7)
	_add_unique(holidays, local_holiday, 8)
	var home_word: String = str(geo.get("place", "")).split(" ")[0] if str(geo.get("place", "")) != "" else civ.culture_name
	var place_tradition: String = "%s %s" % [home_word, local_holiday]
	_add_unique(trad, place_tradition, 7)
	if fresh:
		_add_unique(trad, "%s %s" % [civ.culture_name, local_holiday], 7)
	if local_value != "":
		_add_unique(values, local_value, 5)
	if local_motif != "":
		_add_unique(art_motifs, local_motif, 6)
	if not local_arch.is_empty() and not str(ident.get("architecture", "")).contains(local_arch):
		ident["architecture"] = (str(ident.get("architecture", "")) + "; " + local_arch) if str(ident.get("architecture", "")) != "" else local_arch
	if ident.get("architecture_style", "") == "" or fresh:
		var base_style: String = style_for_text(str(def.get("architecture", ident.get("architecture", ""))))
		ident["architecture_style"] = local_style if local_style != "" else base_style
	if local_motif != "":
		ident["temple_style"] = "%s with %s carved above the door" % [str(primary.get("architecture", "Sacred hall")), local_motif]
	if str(primary.get("greeting", "")) != "":
		ident["greeting"] = str(primary.get("greeting", ""))
	ident["cuisine"] = ", ".join(_strs(foods))
	# Top-level synchronization.
	var tr: Array[String] = []
	for tv: Variant in trad:
		tr.append(str(tv))
	civ.culture_traditions = tr
	civ.culture_architecture = str(ident.get("architecture", civ.culture_architecture))
	civ.culture_name = str(ident.get("name", civ.culture_name))
	ident["traditions"] = trad
	ident["customs"] = customs
	ident["foods"] = foods
	ident["values"] = values
	ident["art_motifs"] = art_motifs
	ident["holidays"] = holidays
	ident["practices"] = practices
	_update_script(civ, ident)
	ident["era_name"] = _era_name(civ, ident)
	ident["identity_story"] = _compose_story(civ, ident)


static func _update_script(civ: CivilizationState, ident: Dictionary) -> void:
	var written: bool = civ.has_tech("writing") or civ.has_tech("printing_press") or civ.has_tech("literacy")
	if written:
		ident["script"] = "written script"
	else:
		ident["script"] = "oral tradition"


static func _era_name(civ: CivilizationState, ident: Dictionary) -> String:
	var gen: int = int(ident.get("generation", 1))
	var techs: int = 0
	for k: Variant in civ.techs:
		if bool(civ.techs[k]):
			techs += 1
	if techs >= 28:
		return "High Age"
	if techs >= 18:
		return "Imperial Age"
	if techs >= 10:
		return "Iron Age"
	if techs >= 4:
		return "Bronze Age"
	if gen >= 3:
		return "Classical Age"
	return "Founding Age"


static func _compose_story(civ: CivilizationState, ident: Dictionary) -> String:
	var holidays: Array = _strs(ident.get("holidays", []))
	var vals: Array = _strs(ident.get("values", []))
	var faith_name: String = str(ident.get("faith_name", ""))
	var faith_part: String = (" Faith in %s shapes its art, dress and calendar." % faith_name) if faith_name != "" else ""
	var hol: String = str(holidays[0]) if not holidays.is_empty() else "seasonal feasts"
	var term: String = (" in the %s style" % str(ident.get("architecture_style", ""))) if str(ident.get("architecture_style", "")) != "" else ""
	return "The %s people speak %s (%s) and keep the %s. They gather for the %s, wear %s, and build%s. Values of %s guide public life.%s" % [
		str(ident.get("name", civ.culture_name)),
		str(ident.get("language", civ.language_family)),
		str(ident.get("dialect", "local speech")),
		"written records" if str(ident.get("script", "")) == "written script" else "oral memory",
		hol,
		str(ident.get("clothing", "woven garments")),
		term,
		", ".join(vals.slice(0, 3)),
		faith_part
	]


static func _religion_for(world: WorldState, civ: CivilizationState) -> Dictionary:
	if world == null or civ == null:
		return {}
	var maj: int = ReligionSim.majority_id(civ)
	var rel: Dictionary = ReligionSim.religion_by_id(world, maj)
	if rel.is_empty() and civ.religion_id >= 0:
		rel = ReligionSim.religion_by_id(world, civ.religion_id)
	return rel


static func sync_faith(world: WorldState, civ: CivilizationState, ident: Dictionary) -> void:
	if world == null or civ == null or ident.is_empty():
		return
	var rel: Dictionary = _religion_for(world, civ)
	if rel.is_empty():
		return
	fill_defaults(civ, ident)
	var rel_name: String = str(rel.get("name", ""))
	ident["faith_name"] = rel_name
	var symbol: String = str(rel.get("symbol", "sacred sign"))
	ident["faith_symbol"] = symbol
	ident["faith_glyph"] = str(rel.get("symbol_glyph", ""))
	ident["faith_color"] = str(rel.get("symbol_color", rel.get("color", "")))
	ident["denomination_name"] = ReligionSim.denomination_name(world, int(rel.get("id", -1)), civ.denomination_id)
	var holidays: Array = ident.get("holidays", []) as Array
	var customs: Array = ident.get("customs", []) as Array
	var traditions: Array = ident.get("traditions", []) as Array
	var practices: Array = ident.get("practices", []) as Array
	var art_motifs: Array = ident.get("art_motifs", []) as Array
	var values: Array = ident.get("values", []) as Array
	var festivals: Array = _strs(rel.get("festivals", []))
	if not festivals.is_empty():
		_add_unique(holidays, str(festivals[0]), 8)
		_add_unique(traditions, "Yearly " + str(festivals[0]), 8)
	var denoms: Array = rel.get("denominations", []) as Array
	for d: Variant in denoms:
		if typeof(d) == TYPE_DICTIONARY and int((d as Dictionary).get("id", -1)) == civ.denomination_id:
			var dd: Dictionary = d
			var dfest: String = str(dd.get("festival", ""))
			if dfest != "":
				_add_unique(holidays, dfest, 9)
			var dtrad: String = str(dd.get("tradition", ""))
			if dtrad != "":
				_add_unique(traditions, dtrad, 9)
			break
	var ceremonies: Array = _strs(rel.get("ceremonies", []))
	if not ceremonies.is_empty():
		_add_unique(customs, str(ceremonies[0]), 8)
	var rituals: Array = _strs(rel.get("rituals", []))
	if not rituals.is_empty():
		_add_unique(customs, str(rituals[0]), 8)
		_add_unique(practices, str(rituals[0]), 8)
	var faith_trad: Array = _strs(rel.get("traditions", []))
	if not faith_trad.is_empty():
		_add_unique(traditions, str(faith_trad[0]), 8)
		_add_unique(practices, str(faith_trad[0]), 8)
	# Faith values from doctrines.
	var docs: Array = _strs(rel.get("doctrines", []))
	var doc_text: String = " ".join(docs).to_lower()
	if doc_text.contains("poor") or doc_text.contains("stranger") or doc_text.contains("mercy") or doc_text.contains("peace"):
		_add_unique(values, "Harmony", 6)
	if doc_text.contains("star") or doc_text.contains("written") or doc_text.contains("read"):
		_add_unique(values, "Learning", 6)
	if doc_text.contains("oath") or doc_text.contains("law") or doc_text.contains("kings"):
		_add_unique(values, "Order", 6)
	_add_unique(values, "Devotion", 6)
	if symbol != "":
		_add_unique(art_motifs, str(symbol).to_lower() + " motif", 6)
		_add_unique(customs, "Honour %s at the %s" % [symbol, festivals[0] if not festivals.is_empty() else "high festival"], 8)
	# Architecture, dress and music carry the faith's mark.
	var sacred_arch: String = "%s with %s over the doorways and %s carved in the eaves" % [
		str(rel.get("clergy_title", "temple")), symbol, str(rel.get("symbol_glyph", ""))
	]
	ident["sacred_architecture"] = sacred_arch
	if not str(ident.get("architecture", "")).contains("with %s over the doorways" % symbol):
		ident["architecture"] = str(ident.get("architecture", "")) + "; sacred halls " + sacred_arch
	var dress: String = str(rel.get("dress_code", ""))
	if dress == "":
		var zeal: float = float(rel.get("zeal", 0.5))
		if zeal > 0.68:
			dress = str(rel.get("symbol_glyph", "")) + " worn on modest long robes"
		else:
			dress = "a small " + str(rel.get("symbol_glyph", "faith")) + " charm on daily dress"
	ident["dress_details"] = dress
	if not str(ident.get("clothing", "")).contains("sacred " + symbol):
		ident["clothing"] = str(ident.get("clothing", "")) + "; sacred %s marked by %s" % [symbol, dress]
	var music_add: String = "devotional songs to %s" % str(rel.get("deity", "the divine"))
	if not str(ident.get("music", "")).contains(music_add):
		ident["music"] = str(ident.get("music", "")) + " and " + music_add
	var vals: Array = _strs(values)
	ident["holidays"] = holidays
	ident["customs"] = customs
	ident["traditions"] = traditions
	ident["practices"] = practices
	ident["art_motifs"] = art_motifs
	ident["values"] = vals
	var tr: Array[String] = []
	for tv: Variant in traditions:
		tr.append(str(tv))
	civ.culture_traditions = tr
	ident["identity_story"] = _compose_story(civ, ident)


static func on_cultural_borrow(world: WorldState, receiver: CivilizationState, giver: CivilizationState, rid: Dictionary, gid: Dictionary, key: String, value_text: String) -> void:
	fill_defaults(receiver, rid)
	fill_defaults(giver, gid)
	var gname: String = str(gid.get("name", giver.culture_name))
	var shared: Array = rid.get("shared_traditions", []) as Array
	var entry: String = "%s — %s" % [value_text, gname]
	if value_text != "":
		_add_unique(shared, entry, 8)
	rid["shared_traditions"] = shared
	var topic: String = str(CultureSim.CATEGORY_LABELS.get(key, key))
	var loan: String = "%s word for %s" % [str(gid.get("language", giver.language_family)), topic]
	var loans: Array = rid.get("loanwords", []) as Array
	_add_unique(loans, loan, 6)
	rid["loanwords"] = loans
	var motifs: Array = rid.get("art_motifs", []) as Array
	var giver_motif: String = str(gid.get("dialect", gid.get("language", "foreign"))).to_lower() + " pattern"
	if key in ["art", "music", "clothing", "architecture"]:
		_add_unique(motifs, giver_motif, 6)
	rid["art_motifs"] = motifs
	rid["cuisine"] = ", ".join(_strs(rid.get("foods", [])))
	rid["identity_story"] = _compose_story(receiver, rid)
	if world != null:
		receiver.add_history({"year": world.year, "borrowed_from": giver.id, "exchange_key": key, "admixture": CultureSim.total_admixture(rid)})


static func on_generation_change(world: WorldState, civ: CivilizationState, ident: Dictionary) -> void:
	if ident.is_empty():
		return
	fill_defaults(civ, ident)
	var gen: int = int(ident.get("generation", 1))
	ident["last_identity_generation"] = gen
	var def: Dictionary = _def(civ)
	var rng: RandomNumberGenerator = local_rng(world, "generation:%d:%d" % [civ.id, gen])
	var geo: Dictionary = _capital_geo(world, civ)
	var biome: String = str(geo.get("biome", ""))
	var local: Dictionary = BIOME_CULTURE.get(biome, {})
	var holidays: Array = ident.get("holidays", []) as Array
	var practices: Array = ident.get("practices", []) as Array
	var traditions: Array = ident.get("traditions", []) as Array
	var customs: Array = ident.get("customs", []) as Array
	var values: Array = ident.get("values", []) as Array
	var def_trads: Array = _strs(def.get("traditions", []))
	if not def_trads.is_empty() and rng.randf() < 0.45:
		_add_unique(traditions, str(def_trads[rng.randi_range(0, def_trads.size() - 1)]), 9)
	var def_customs: Array = _strs(def.get("customs", []))
	if not def_customs.is_empty() and rng.randf() < 0.45:
		_add_unique(customs, str(def_customs[rng.randi_range(0, def_customs.size() - 1)]), 9)
	if not local.is_empty():
		var new_practice: String = "%s (generation %d custom)" % [str(local.get("practice", "seasonal gathering")), gen]
		if holidays.size() < 9 and rng.randf() < 0.4:
			_add_unique(holidays, "%s of Generation %d" % [str(local.get("holiday", "Harvest Feast")), gen], 9)
		elif practices.size() < 8:
			_add_unique(practices, new_practice, 8)
	# Context reshapes values across generations.
	var wars_fought: int = 0
	if world != null:
		for w: WarState in world.wars:
			if w.attacker == civ.id or w.defender == civ.id:
				wars_fought += 1
	if wars_fought > 0 or civ.unrest > 0.35:
		_add_unique(values, "Resolve", 5)
	if civ.society_type == "merchant_republic" or civ.society_type == "city_state" or bool(geo.get("coastal", false)):
		_add_unique(values, "Enterprise", 5)
	if civ.society_type == "confederation" or civ.society_type == "republic":
		_add_unique(values, "Harmony", 5)
	if civ.clergy_power > 0.45:
		_add_unique(values, "Devotion", 5)
	# Dialect drifts every other generation.
	if gen >= 2 and gen % 2 == 0:
		ident["dialect"] = make_dialect(civ, def, rng, gen)
	# History enters the identity story.
	var hist_parts: Array = []
	if wars_fought > 0:
		hist_parts.append("the wars of the age")
	if civ.society_type != "":
		hist_parts.append(SocietySim.society_name(civ.society_type).to_lower())
	if civ.religion_id >= 0:
		hist_parts.append("the keeping of " + str(ident.get("faith_name", "the faith")))
	var remember: String = ("Remembered through %s." % ", ".join(hist_parts)) if not hist_parts.is_empty() else "Shaped by the turning seasons."
	ident["era_name"] = _era_name(civ, ident)
	ident["historical_identity"] = "%s By generation %d the %s have entered their %s. %s" % [
		str(ident.get("historical_identity", "")).split(" By generation ")[0],
		gen, str(ident.get("name", civ.culture_name)), str(ident.get("era_name", "current age")), remember
	]
	ident["holidays"] = holidays
	ident["practices"] = practices
	ident["traditions"] = traditions
	ident["customs"] = customs
	ident["values"] = values
	var tr: Array[String] = []
	for tv: Variant in traditions:
		tr.append(str(tv))
	civ.culture_traditions = tr
	_civ_traditions_sync(civ, ident)
	ident["identity_story"] = _compose_story(civ, ident)
	if world != null:
		civ.add_history({"year": world.year, "generation": gen, "era": str(ident.get("era_name", "")), "values": ", ".join(_strs(values)), "openness": float(ident.get("openness", 0.5))})


static func _civ_traditions_sync(civ: CivilizationState, ident: Dictionary) -> void:
	var tr: Array[String] = []
	for tv: Variant in ident.get("traditions", []):
		tr.append(str(tv))
	civ.culture_traditions = tr
	civ.culture_name = str(ident.get("name", civ.culture_name))
	civ.culture_architecture = str(ident.get("architecture", civ.culture_architecture))


static func _ensure_clergy(world: WorldState, civ: CivilizationState, rel: Dictionary) -> void:
	if world == null or civ == null or rel.is_empty():
		return
	for n: NotablePerson in civ.notables:
		if n.alive and n.role == "clergy":
			return
	var rng: RandomNumberGenerator = local_rng(world, "clergy:%d:%d" % [civ.id, int(rel.get("id", -1))])
	var c: NotablePerson = NotableFactory.courtier(world, civ, rng, "clergy")
	c.religion_id = int(rel.get("id", civ.religion_id))
	c.name = "%s, %s" % [c.name, str(rel.get("clergy_title", "Priest"))]
	c.background = "Leads the faithful of %s in %s." % [str(rel.get("name", "the faith")), civ.name]
	civ.notables.append(c)


static func _update_religion(world: WorldState, rel: Dictionary) -> void:
	var rid: int = int(rel.get("id", -1))
	if rid < 0:
		return
	var rng: RandomNumberGenerator = local_rng(world, "religion:%d" % rid)
	ReligionSim.ensure_religion_fields(world, rel, rng)
	var temples: int = 0
	var temple_sites: Array = []
	var communities: Array = []
	for c: CivilizationState in world.alive_civs():
		var share: float = float(c.religion_mix.get(str(rid), 0.0))
		if share < 0.05:
			continue
		var civ_temples: int = 0
		var civ_pop: float = 0.0
		for sid: int in c.settlement_ids:
			var s: SettlementState = world.settlement(sid)
			if s == null or s.civ_id != c.id:
				continue
			civ_pop += s.population
			if float(s.faith_mix.get(str(rid), 0.0)) >= 0.15 and int(s.buildings.get("temple", 0)) > 0:
				civ_temples += int(s.buildings.get("temple", 0))
				temples += int(s.buildings.get("temple", 0))
				if not temple_sites.has(s.id):
					temple_sites.append(s.id)
		if share >= 0.15:
			communities.append({"civ_id": c.id, "name": c.name, "share": share, "population": civ_pop, "temples": civ_temples})
		if share >= 0.25:
			_ensure_clergy(world, c, rel)
	communities.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["share"]) * maxf(1.0, float(a["population"])) > float(b["share"]) * maxf(1.0, float(b["population"])))
	rel["communities"] = communities
	rel["community_count"] = communities.size()
	rel["places_of_worship"] = temples
	rel["temple_settlements"] = temple_sites.size()
	var sites: Array = rel.get("holy_sites", []) as Array
	for ts: Variant in temple_sites:
		if not sites.has(int(ts)) and sites.size() < 6:
			sites.append(int(ts))
			rel["holy_sites"] = sites
	# Oral traditions become written scripture with learning and presses.
	var written: bool = str(rel.get("text_mode", "")) == "written scripture"
	if not written:
		for c2: CivilizationState in world.alive_civs():
			if float(c2.religion_mix.get(str(rid), 0.0)) >= 0.25 and (c2.has_tech("writing") or c2.has_tech("printing_press")):
				written = true
				break
	if written and str(rel.get("text_mode", "")) != "written scripture":
		rel["text_mode"] = "written scripture"
		rel["scripture_year"] = world.year
		var hist: Array = rel.get("history", []) as Array
		hist.append("Year %d — The oral teaching was set down as written scripture." % world.year)
		rel["history"] = hist
		var host_civ_id: int = int(communities[0]["civ_id"]) if not communities.is_empty() else -1
		var host_name: String = str(communities[0]["name"]) if not communities.is_empty() else "the faithful"
		world.record_event("religion", "The %s is set in writing" % str(rel.get("text", "sacred teaching")),
			"Believers of %s in %s complete a written canon. Its oral traditions are gathered into %s, and scribes begin copying it for every temple." % [str(rel.get("name", "the faith")), host_name, str(rel.get("text", "the holy book"))],
			1, {"civ_ids": [host_civ_id] if host_civ_id >= 0 else [], "settlement_id": int(sites[0]) if not sites.is_empty() else -1, "location": host_name,
				"causes": ["Writing and learning among the faithful turned spoken teaching into fixed scripture."],
				"immediate": "The faith gains a written scripture and firmer doctrine.", "icon": "faith"})
	# Institutions grow with the faith's wealth and learning.
	var insts: Array = rel.get("institutions", []) as Array
	if temples > 0:
		_add_unique(insts, "Temple Estates", 6)
	if float(rel.get("influence", 0.0)) >= 38.0:
		_add_unique(insts, "Missionary Order of %s" % str(rel.get("symbol", "the Light")), 6)
	for c3: CivilizationState in world.alive_civs():
		if float(c3.religion_mix.get(str(rid), 0.0)) >= 0.25 and c3.has_tech("writing"):
			_add_unique(insts, "Seminary of %s" % str(rel.get("name", "the Faith")), 6)
			break
	rel["institutions"] = insts
	rel["institution_summary"] = ", ".join(_strs(insts))
	# A new leader takes office when the old one passes after a long tenure.
	var leader_since: int = int(rel.get("leader_since", int(rel.get("founded_year", 1))))
	if world.year - leader_since >= 34 and not communities.is_empty():
		var top: Dictionary = communities[0]
		var top_civ: CivilizationState = world.civ(int(top.get("civ_id", -1)))
		if top_civ != null:
			var new_name: String = NameGen.person_name(top_civ.culture_id, rng) + ", " + str(rel.get("clergy_title", "Priest"))
			var leaders: Array = rel.get("leaders", []) as Array
			leaders.append({"name": str(rel.get("leader_name", rel.get("prophet", "the founder"))), "title": str(rel.get("clergy_title", "Leader")), "since": leader_since, "until": world.year})
			while leaders.size() > 8:
				leaders.pop_front()
			leaders.append({"name": new_name, "title": str(rel.get("clergy_title", "Leader")), "since": world.year, "until": -1})
			rel["leaders"] = leaders
			rel["leader_name"] = new_name
			rel["leader_since"] = world.year
			var hist2: Array = rel.get("history", []) as Array
			hist2.append("Year %d — %s becomes %s." % [world.year, new_name, str(rel.get("clergy_title", "leader"))])
			rel["history"] = hist2


static func on_breakaway(world: WorldState, rebel: CivilizationState) -> void:
	if world == null or rebel == null:
		return
	# The rebel inherits the parent's full culture; it only diverges in speech and story.
	var ident: Dictionary = CultureSim.ensure_identity(rebel)
	fill_defaults(rebel, ident)
	var drng: RandomNumberGenerator = local_rng(world, "dialect_diverge:%d:%d" % [rebel.id, world.year])
	ident["dialect"] = make_dialect(rebel, _def(rebel), drng, 2)
	ident["identity_story"] = _compose_story(rebel, ident)
	_civ_traditions_sync(rebel, ident)


static func prepare_civ(world: WorldState, civ: CivilizationState) -> void:
	if world == null or civ == null:
		return
	var ident: Dictionary = CultureSim.ensure_identity(civ)
	enrich(world, civ, ident, true)
	sync_faith(world, civ, ident)
	var rel: Dictionary = ReligionSim.religion_by_id(world, civ.religion_id)
	if not rel.is_empty():
		_update_religion(world, rel)
	ident["identity_story"] = _compose_story(civ, ident)
	_civ_traditions_sync(civ, ident)


static func annual_step(world: WorldState) -> void:
	if world == null:
		return
	for civ: CivilizationState in world.alive_civs():
		var ident: Dictionary = CultureSim.ensure_identity(civ)
		fill_defaults(civ, ident)
		if str(ident.get("identity_story", "")) == "" or str(ident.get("temple_style", "")) == "" or (ident.get("geo_tags", []) as Array).is_empty():
			# Realms founded mid-campaign get their full local identity here too.
			enrich(world, civ, ident, false)
		_update_script(civ, ident)
		var geo: Dictionary = _capital_geo(world, civ)
		var old_tags: Array = _strs(ident.get("geo_tags", []))
		var new_tags: Array = geo.get("tags", []) as Array
		if new_tags.size() > 0 and old_tags.is_empty():
			ident["geo_tags"] = new_tags.duplicate()
		sync_faith(world, civ, ident)
		var gen: int = int(ident.get("generation", 1))
		if int(ident.get("last_identity_generation", 1)) < gen:
			on_generation_change(world, civ, ident)
		_civ_traditions_sync(civ, ident)
		if str(ident.get("identity_story", "")) == "":
			ident["identity_story"] = _compose_story(civ, ident)
	for rel: Dictionary in world.religions:
		_update_religion(world, rel)
	for civ2: CivilizationState in world.alive_civs():
		var ident2: Dictionary = civ2.culture_identity
		ident2["identity_story"] = _compose_story(civ2, ident2)
		Effects.refresh(civ2)


static func initialize_world(world: WorldState) -> void:
	if world == null:
		return
	for civ: CivilizationState in world.alive_civs():
		var ident: Dictionary = CultureSim.ensure_identity(civ)
		enrich(world, civ, ident, true)
		sync_faith(world, civ, ident)
		ident["identity_story"] = _compose_story(civ, ident)
		_civ_traditions_sync(civ, ident)
	for rel: Dictionary in world.religions:
		_update_religion(world, rel)
	for civ2: CivilizationState in world.alive_civs():
		var ident2: Dictionary = civ2.culture_identity
		ident2["identity_story"] = _compose_story(civ2, ident2)
		_civ_traditions_sync(civ2, ident2)
		Effects.refresh(civ2)


static func ensure_world(world: WorldState) -> void:
	if world == null:
		return
	for civ: CivilizationState in world.alive_civs():
		var ident: Dictionary = CultureSim.ensure_identity(civ)
		var fresh: bool = str(ident.get("identity_story", "")) == "" or str(ident.get("dialect", "")) == "" or (ident.get("geo_tags", []) as Array).is_empty()
		if fresh:
			# Legacy save backfill only; current saves load unchanged.
			fill_defaults(civ, ident)
			enrich(world, civ, ident, true)
			sync_faith(world, civ, ident)
			ident["identity_story"] = _compose_story(civ, ident)
			_civ_traditions_sync(civ, ident)
	for rel: Dictionary in world.religions:
		var legacy_rel: bool = not rel.has("symbol") or not rel.has("institutions") or typeof(rel.get("communities")) != TYPE_ARRAY or (rel.get("communities") as Array).is_empty()
		if legacy_rel:
			ReligionSim.ensure_religion_fields(world, rel, null)
			_update_religion(world, rel)
