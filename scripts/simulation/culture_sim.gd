class_name CultureSim
extends RefCounted
## Deep cultural simulation. Every civilization carries a living culture
## profile (language, customs, food, art, music, norms, family, education and
## historical identity) that evolves over generations and borrows from other
## cultures through trade, diplomacy, borders, migration and conquest.

const CATEGORIES: Array[String] = ["traditions", "customs", "foods", "art", "music", "norms", "holidays", "practices"]
const CATEGORY_LABELS: Dictionary = {
	"traditions": "tradition", "customs": "custom", "foods": "dish",
	"art": "art form", "music": "musical style", "norms": "social norm",
	"holidays": "holiday", "practices": "cultural practice"
}
const CULTURE_EXTRAS: Dictionary = {
	"aurelan": {
		"clothing": "Ochre linen wraps with bronze clasps", "foods": ["Barley flatbread", "River-fish stew", "Fig and honey cakes"],
		"customs": ["Elders greet the dawn at the river", "Names are recorded on clay tablets", "Bread and salt seal every oath"],
		"norms": ["Hospitality to travellers", "Respect for learned elders", "Debts are paid before the harvest feast"],
		"family": "Extended households under a senior couple", "education": "Temple schools teach letters, sums and law",
		"art": "Painted pottery and carved story friezes", "music": "Reed flutes and measured frame drums",
		"historical_identity": "Keepers of the first river cities and their star calendars"
	},
	"kaldran": {
		"clothing": "Wool cloaks, iron brooches and clan tartans", "foods": ["Smoked mutton", "Oat porridge", "Sour dark bread"],
		"customs": ["Oaths sworn on ancestor stones", "Winter moots settle disputes", "Guests receive the seat nearest the fire"],
		"norms": ["Kinship before comfort", "Never break a sworn oath", "Standing together in hardship"],
		"family": "Clan compounds with strong bonds of fosterage", "education": "Fosterage and apprenticeship in a lord's hall",
		"art": "Interlaced stone carving and dyed wool", "music": "War horns, harps and deep-voiced ballads",
		"historical_identity": "Highland clans who remember every oath and feud"
	},
	"saphiri": {
		"clothing": "Bright sashes, loose linen shirts and brass earrings", "foods": ["Grilled reef fish", "Coconut rice", "Salt-dried fruit"],
		"customs": ["Tide charts are read at every wedding", "Harbour festival on the first calm swell", "A stranger is offered water before questions"],
		"norms": ["Contracts are sacred", "Boasting is forgiven only when true", "Every crew shares the catch"],
		"family": "Seafaring households that trace descent through both parents", "education": "Navigator guilds teach charts, stars and account books",
		"art": "Shell inlay, sail painting and carved mastheads", "music": "Call-and-response work songs and stringed lutes",
		"historical_identity": "Harbour founders whose ships linked distant shores"
	},
	"veyari": {
		"clothing": "Layered felt coats, sun veils and silver torques", "foods": ["Milk curds", "Fire-roasted roots", "Honeyed dried meat"],
		"customs": ["Every tent keeps an open hearth", "Riders exchange cups before speaking", "The young prove themselves in the Sun Trials"],
		"norms": ["Generosity is the mark of rank", "Move before the grass is spent", "A guest's word is as binding as a host's"],
		"family": "Large herding bands joined by marriage and blood-brotherhood", "education": "Mentorship in riding, weather-lore and clan law",
		"art": "Felt applique, dyed saddle cloths and sun-bright tapestries", "music": "Throat singing, frame drums and riding flutes",
		"historical_identity": "Riders of the open grass who carry their homes with them"
	},
	"thal_miri": {
		"clothing": "Moss-green woven mantles and wooden pendants", "foods": ["Mushroom broth", "Chestnut bread", "Berry and seed cakes"],
		"customs": ["A sapling is planted at every birth", "Seasonal seed feasts are shared by whole groves", "Moon tales are told only after dusk"],
		"norms": ["Take no more than the grove can give", "Remember the names of the dead", "Craft is a form of prayer"],
		"family": "Grove-kin villages where child-rearing is shared", "education": "Grove schools teach herbal lore, letters and carving",
		"art": "Living-wood sculpture and moss mosaics", "music": "Leaf-pipes, low bells and whispered round-songs",
		"historical_identity": "Woodland stewards who measure history in rings of old trees"
	},
	"solari": {
		"clothing": "Sand-coloured robes, indigo headwraps and bronze amulets", "foods": ["Date porridge", "Spiced chickpeas", "Sesame flatbread"],
		"customs": ["Dawn prayers face the eastern terrace", "Water courts meet at the cistern", "Scribes copy one old text each year"],
		"norms": ["Order is the root of mercy", "Water is never wasted", "Records outlive rulers"],
		"family": "Shaded courtyard households with strong paternal duty", "education": "Archive houses teach reading, astronomy and water law",
		"art": "Glazed tiles, geometric plaster and illuminated scrolls", "music": "Oud-like lutes, reeds and modal devotional songs",
		"historical_identity": "Builders of arches, cisterns and archive houses in the dry lands"
	},
	"nordvel": {
		"clothing": "Oiled sea-coats, fur-lined hoods and whalebone pins", "foods": ["Salted cod", "Rye hardtack", "Root and mutton stew"],
		"customs": ["Fire halls host law-speakers each winter", "Whale songs are sung before a long voyage", "The eldest keel is kept as a hearth-beam"],
		"norms": ["Community survives the long winter", "Keep faith with shipmates", "Explore beyond the charted coast"],
		"family": "Longhouse households of several related families", "education": "Rune masters and shipmasters train the young",
		"art": "Tarred wood carving, whalebone scrimshaw and woven sails", "music": "Droning fiddles, bone flutes and rowing chants",
		"historical_identity": "Fjord explorers who name every cape and storm"
	},
	"qethi": {
		"clothing": "Leaf-fibre skirts, painted wraps and shell necklaces", "foods": ["Taro mash", "Palm-fruit salad", "Grilled river prawns"],
		"customs": ["Rain drums call the planting season", "Masks carry a family's stories at festivals", "Neighbours share a garden plot"],
		"norms": ["Joy is a duty to the living", "Kin and neighbours stand together", "Learn from every river and stranger"],
		"family": "Matrilineal house-clusters grouped around a kin garden", "education": "Story houses teach through mask-play, songs and counting sticks",
		"art": "Carved spirit masks, leaf weaving and bright murals", "music": "Rain drums, stamping dances and bamboo xylophones",
		"historical_identity": "Forest and river kin who turned every flood into a festival"
	}
}
const DEFAULT_VALUES: Array[String] = ["Kinship", "Courage", "Harmony", "Ingenuity", "Devotion"]
const DEFAULT_TRADITIONS: Array[String] = ["Hearth Feasts", "Seasonal Markets", "Story Nights"]


static func _str_array(src: Variant) -> Array:
	var out: Array = []
	if typeof(src) == TYPE_ARRAY:
		for v: Variant in src:
			out.append(str(v))
	return out


static func _pick_list(rng: RandomNumberGenerator, arr: Array, count: int) -> Array:
	var copy: Array = arr.duplicate()
	var out: Array = []
	while out.size() < count and not copy.is_empty():
		var idx: int = rng.randi_range(0, copy.size() - 1)
		out.append(copy[idx])
		copy.remove_at(idx)
	return out


static func make_identity(civ: CivilizationState, rng: RandomNumberGenerator) -> Dictionary:
	var def: Dictionary = GameData.cultures.get(civ.culture_id, {})
	var extras: Dictionary = CULTURE_EXTRAS.get(civ.culture_id, {})
	var cname: String = str(def.get("name", civ.culture_name if civ.culture_name != "" else "Folk"))
	var traditions: Array = _str_array(def.get("traditions", DEFAULT_TRADITIONS))
	var customs: Array = _str_array(extras.get("customs", ["Seasonal feasts mark the turning year", "Elders settle disputes in open assembly", "Neighbours exchange gifts at first harvest"]))
	var values: Array = _str_array(def.get("values", DEFAULT_VALUES))
	var foods: Array = _str_array(extras.get("foods", def.get("foods", ["Hearth bread", "River stew", "Seed porridge"])))
	var ident: Dictionary = {
		"name": cname,
		"language": str(def.get("language", extras.get("language", str(def.get("language_family", "Common tongue")) + " tongue"))),
		"language_family": str(def.get("language_family", "Unknown")),
		"traditions": traditions,
		"customs": customs,
		"architecture": str(def.get("architecture", civ.culture_architecture if civ.culture_architecture != "" else "Timber halls and thatched roofs")),
		"clothing": str(extras.get("clothing", "Woven cloaks with bright sashes")),
		"foods": foods,
		"norms": _str_array(extras.get("norms", ["Honour guests", "Share in hard seasons", "Respect the elders"])),
		"family": str(extras.get("family", "Extended households around a hearth")),
		"education": str(extras.get("education", "Households and guilds teach the young")),
		"art": str(extras.get("art", "Painted pottery and woven pattern-work")),
		"music": str(extras.get("music", "Flutes, hand drums and work songs")),
		"values": values,
		"historical_identity": str(extras.get("historical_identity", "A people shaped by the land and its seasons")),
		"openness": clampf(rng.randf_range(0.38, 0.72) + float(civ.personality.get("diplomatic", 0.5)) * 0.12, 0.2, 0.95),
		"generation": 1,
		"parent_cultures": [cname],
		"admixture": {cname: 1.0},
		"last_borrow_year": -99,
		"last_movement_year": -99,
		"last_generation_year": 1,
		"movements": [],
		"holidays": _str_array(def.get("holidays", ["Hearth Feast", "Seasonal Market", "Story Night"])),
		"practices": _str_array(def.get("practices", ["Shared seasonal meals", "Elders settle local disputes", "Craft taught by apprenticeship"])),
		"dialect": "",
		"script": "oral tradition",
		"loanwords": [],
		"shared_traditions": [],
		"art_motifs": [],
		"geo_tags": [],
		"clothing_palette": _str_array(def.get("palette", ["#B5653A", "#E0B25C", "#6B4F35"])),
		"architecture_style": "",
		"faith_name": "",
		"denomination_name": "",
		"faith_symbol": "",
		"faith_glyph": "",
		"faith_color": "",
		"era_name": "Founding Age",
		"identity_story": "",
		"last_identity_generation": 1,
		"sacred_architecture": "",
		"greeting": "",
		"cuisine": "",
		"dress_details": "",
		"temple_style": ""
	}
	IdentitySim.fill_defaults(civ, ident)
	return ident


static func ensure_identity(civ: CivilizationState, rng: RandomNumberGenerator = null) -> Dictionary:
	if civ == null:
		return {}
	if not civ.culture_identity.is_empty() and civ.culture_identity.has("name"):
		# Fill fields added in later versions without disturbing saved values.
		var fallback: Dictionary = CULTURE_EXTRAS.get(civ.culture_id, {})
		if not civ.culture_identity.has("admixture"):
			civ.culture_identity["admixture"] = {str(civ.culture_identity.get("name", civ.culture_name)): 1.0}
		if not civ.culture_identity.has("openness"):
			civ.culture_identity["openness"] = 0.5
		if not civ.culture_identity.has("generation"):
			civ.culture_identity["generation"] = 1
		if not civ.culture_identity.has("movements"):
			civ.culture_identity["movements"] = []
		if not civ.culture_identity.has("foods"):
			civ.culture_identity["foods"] = _str_array(fallback.get("foods", ["Hearth bread", "River stew", "Seed porridge"]))
		if not civ.culture_identity.has("customs"):
			civ.culture_identity["customs"] = _str_array(fallback.get("customs", ["Seasonal feasts", "Open assembly"]))
		if not civ.culture_identity.has("norms"):
			civ.culture_identity["norms"] = _str_array(fallback.get("norms", ["Honour guests", "Share in hard seasons"]))
		IdentitySim.fill_defaults(civ, civ.culture_identity)
		return civ.culture_identity
	var r: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.seed = hash("culture:" + civ.culture_id + ":" + str(civ.id))
	civ.culture_identity = make_identity(civ, r)
	return civ.culture_identity


static func initialize_world(world: WorldState) -> void:
	var rng: RandomNumberGenerator = world.rng("culture")
	for civ: CivilizationState in world.civs:
		if civ.alive:
			ensure_identity(civ, rng)
	# Keep legacy top-level culture fields aligned with the identity profile.
	for civ2: CivilizationState in world.civs:
		if not civ2.alive:
			continue
		var ident: Dictionary = civ2.culture_identity
		civ2.culture_name = str(ident.get("name", civ2.culture_name))
		civ2.culture_architecture = str(ident.get("architecture", civ2.culture_architecture))
		var trad: Array[String] = []
		for t: Variant in ident.get("traditions", []):
			trad.append(str(t))
		civ2.culture_traditions = trad
	for s: SettlementState in world.settlements:
		if s.culture_mix.is_empty():
			var sc: CivilizationState = world.civ(s.civ_id)
			if sc != null:
				var sid: Dictionary = ensure_identity(sc, rng)
				s.culture_mix = {str(sid.get("name", sc.culture_name)): 1.0}


static func ensure_world(world: WorldState) -> void:
	if world == null:
		return
	var rng: RandomNumberGenerator = world.rng("culture")
	for civ: CivilizationState in world.civs:
		if civ.alive and (civ.culture_identity.is_empty() or not civ.culture_identity.has("name")):
			ensure_identity(civ, rng)
	for s: SettlementState in world.settlements:
		if s.culture_mix.is_empty():
			var c: CivilizationState = world.civ(s.civ_id)
			if c != null:
				var ident: Dictionary = ensure_identity(c, rng)
				s.culture_mix = {str(ident.get("name", c.culture_name)): 1.0}


static func _route_exists(world: WorldState, a_id: int, b_id: int) -> bool:
	for rt: TradeRouteState in world.trade_routes:
		if rt.active:
			if (rt.a_civ == a_id and rt.b_civ == b_id) or (rt.a_civ == b_id and rt.b_civ == a_id):
				return true
	return false


static func contact_strength(world: WorldState, a: CivilizationState, b: CivilizationState, route_pairs: Variant = null, war_pairs: Variant = null) -> float:
	var ident_a: Dictionary = ensure_identity(a)
	var ident_b: Dictionary = ensure_identity(b)
	var strength: float = 0.0
	var pair_key: int = mini(a.id, b.id) * 1000 + maxi(a.id, b.id)
	if world.border_contact(a.id, b.id):
		strength += 0.012
	if route_pairs != null:
		if (route_pairs as Dictionary).has(pair_key):
			strength += 0.045
	elif _route_exists(world, a.id, b.id):
		strength += 0.045
	if a.treaty_with(b.id, "alliance"):
		strength += 0.030
	elif a.treaty_with(b.id, "trade"):
		strength += 0.020
	# Shared faith, shared language family and open societies quicken exchange.
	if a.religion_id == b.religion_id and a.religion_id >= 0:
		strength += 0.014
	if a.language_family != "" and a.language_family == b.language_family:
		strength += 0.010
	strength *= 0.55 + float(ident_a.get("openness", 0.5)) * 0.55 + float(ident_b.get("openness", 0.5)) * 0.35
	var at_war_now: bool = world.at_war(a.id, b.id) if war_pairs == null else (war_pairs as Dictionary).has(pair_key)
	if at_war_now:
		strength += 0.018
	return clampf(strength, 0.0, 0.16)


static func spread_step(world: WorldState) -> void:
	var alive: Array[CivilizationState] = world.alive_civs()
	if alive.size() < 2:
		return
	var route_pairs: Dictionary = {}
	for rt: TradeRouteState in world.trade_routes:
		if rt.active:
			route_pairs[mini(rt.a_civ, rt.b_civ) * 1000 + maxi(rt.a_civ, rt.b_civ)] = true
	var war_pairs: Dictionary = {}
	for w: WarState in world.wars:
		if w.active:
			war_pairs[mini(w.attacker, w.defender) * 1000 + maxi(w.attacker, w.defender)] = true
	var rng: RandomNumberGenerator = world.rng("culture")
	for i: int in range(alive.size()):
		for j: int in range(i + 1, alive.size()):
			var a: CivilizationState = alive[i]
			var b: CivilizationState = alive[j]
			var strength: float = contact_strength(world, a, b, route_pairs, war_pairs)
			if strength <= 0.005:
				continue
			_exchange(world, a, b, strength, rng)
			_exchange(world, b, a, strength, rng)


static func _exchange(world: WorldState, receiver: CivilizationState, giver: CivilizationState, strength: float, rng: RandomNumberGenerator) -> void:
	var rid: Dictionary = ensure_identity(receiver)
	var gid: Dictionary = ensure_identity(giver)
	var rname: String = str(rid.get("name", receiver.culture_name))
	var gname: String = str(gid.get("name", giver.culture_name))
	if rname == gname:
		return
	var admixture: Dictionary = rid.get("admixture", {})
	var gain: float = clampf(strength * 0.085, 0.0004, 0.010)
	admixture[gname] = clampf(float(admixture.get(gname, 0.0)) + gain, 0.0, 1.0)
	rid["admixture"] = admixture
	# Normalise so the native culture remains the anchor.
	var total: float = 0.0
	for k: Variant in admixture:
		total += float(admixture[k])
	if total > 1.0:
		for k2: Variant in admixture:
			admixture[k2] = float(admixture[k2]) / total
	# Slow drift of openness through sustained contact.
	rid["openness"] = clampf(float(rid.get("openness", 0.5)) + strength * 0.006, 0.15, 0.97)
	receiver.culture_influence = clampf(receiver.culture_influence + strength * 1.4, 0.0, 100.0)
	giver.culture_influence = clampf(giver.culture_influence + strength * 0.7, 0.0, 100.0)
	# Cultural borrowing: a concrete trait crosses over and changes daily life.
	var borrow_chance: float = strength * (0.50 + float(rid.get("openness", 0.5)) * 0.45)
	if rng.randf() < borrow_chance:
		_borrow(world, receiver, giver, rid, gid, rng)


static func _borrow(world: WorldState, receiver: CivilizationState, giver: CivilizationState, rid: Dictionary, gid: Dictionary, rng: RandomNumberGenerator) -> void:
	if int(rid.get("last_borrow_year", -99)) > world.year - 5:
		return
	var gname: String = str(gid.get("name", giver.culture_name))
	var rname: String = str(rid.get("name", receiver.culture_name))
	var options: Array[String] = []
	for cat: String in CATEGORIES:
		var src_v: Variant = gid.get(cat, [])
		var dst_v: Variant = rid.get(cat, [])
		if typeof(src_v) != TYPE_ARRAY or typeof(dst_v) != TYPE_ARRAY:
			continue
		var src: Array = src_v
		var dst: Array = dst_v
		if not src.is_empty() and dst.size() < 6:
			for item: Variant in src:
				if not dst.has(item):
					options.append(cat)
					break
	if options.is_empty():
		# Scalar arts, music and clothing can still be exchanged.
		for key: String in ["architecture", "clothing", "art", "music", "family", "education"]:
			if str(rid.get(key, "")) != str(gid.get(key, "")) and str(gid.get(key, "")) != "":
				options.append(key)
	if options.is_empty():
		return
	var key2: String = options[rng.randi_range(0, options.size() - 1)]
	var value_text: String = ""
	var gval_v: Variant = gid.get(key2, "")
	var rval_v: Variant = rid.get(key2, "")
	if typeof(gval_v) == TYPE_ARRAY and typeof(rval_v) == TYPE_ARRAY:
		var src2: Array = gval_v
		var dst2: Array = rval_v
		var candidates: Array = []
		for item2: Variant in src2:
			if not dst2.has(item2):
				candidates.append(item2)
		if candidates.is_empty():
			return
		var picked: String = str(candidates[rng.randi_range(0, candidates.size() - 1)])
		dst2.append(picked)
		rid[key2] = dst2
		value_text = picked
	else:
		var gval: String = str(gid.get(key2, ""))
		rid[key2] = gval
		value_text = gval
	rid["last_borrow_year"] = world.year
	IdentitySim.on_cultural_borrow(world, receiver, giver, rid, gid, key2, value_text)
	# Sync top-level fields used by the older UI and narrative.
	if key2 == "traditions":
		var tr: Array[String] = []
		for t: Variant in rid.get("traditions", []):
			tr.append(str(t))
		receiver.culture_traditions = tr
	if key2 == "architecture":
		receiver.culture_architecture = str(rid.get("architecture", receiver.culture_architecture))
	var label: String = str(CATEGORY_LABELS.get(key2, key2))
	var title: String = "%s adopts a %s from %s" % [receiver.name, str(label), giver.name]
	if key2 in ["architecture", "clothing", "art", "music", "family", "education"]:
		title = "%s reshapes its %s after %s" % [receiver.name, key2, giver.name]
	world.record_event("culture", title,
		"Generations of contact with the %s of %s leave a visible mark on %s. %s now takes part in its daily life: %s." % [gname, giver.name, rname, receiver.name, value_text],
		2, {
			"civ_ids": [receiver.id, giver.id], "settlement_id": receiver.capital_id,
			"causes": ["Trade, diplomacy, shared borders and open travel carried %s ideas into %s." % [gname, rname],
				"%s society is %d%% open to outside influence." % [rname, int(round(float(rid.get("openness", 0.5)) * 100.0))]],
			"immediate": "%s's %s grows and its culture becomes more distinct." % [rname, str(label)],
			"location": receiver.name, "icon": "culture"
		})
	receiver.add_history({"year": world.year, "culture_contact": 1.0, "openness": float(rid.get("openness", 0.5)), "admixture": total_admixture(rid)})


static func total_admixture(ident: Dictionary) -> float:
	return clampf(1.0 - float((ident.get("admixture", {}) as Dictionary).get(str(ident.get("name", "")), 0.0)), 0.0, 1.0)


static func annual_step(world: WorldState) -> void:
	var rng: RandomNumberGenerator = world.rng("culture")
	var ident_by_civ: Dictionary = {}
	var main_by_civ: Dictionary = {}
	var adm_by_civ: Dictionary = {}
	var mix_template_by_civ: Dictionary = {}
	for civ: CivilizationState in world.alive_civs():
		var ident: Dictionary = ensure_identity(civ)
		ident_by_civ[civ.id] = ident
		var main_name: String = str(ident.get("name", civ.culture_name))
		main_by_civ[civ.id] = main_name
		var adm: Dictionary = ident.get("admixture", {})
		adm_by_civ[civ.id] = adm
		var tmpl: Dictionary = {main_name: 0.80}
		for k2: Variant in adm:
			var ks: String = str(k2)
			if ks != main_name:
				tmpl[ks] = float(tmpl.get(ks, 0.0)) + clampf(float(adm[k2]), 0.0, 0.18)
		mix_template_by_civ[civ.id] = tmpl
		# Generations turn over every 25 years and slowly shift inherited identity.
		var last_gen: int = int(ident.get("last_generation_year", world.year))
		if world.year - last_gen >= 25:
			ident["generation"] = int(ident.get("generation", 1)) + 1
			ident["last_generation_year"] = world.year
			var shifts: Array = ident.get("values", []) as Array
			if not shifts.is_empty() and rng.randf() < 0.36:
				var def: Dictionary = GameData.cultures.get(civ.culture_id, {})
				var pool: Array = _str_array(def.get("values", DEFAULT_VALUES)) + _str_array((CULTURE_EXTRAS.get(civ.culture_id, {}) as Dictionary).get("norms", []))
				if not pool.is_empty():
					var fresh: String = str(pool[rng.randi_range(0, pool.size() - 1)])
					var replace_idx: int = rng.randi_range(0, shifts.size() - 1)
					if shifts[replace_idx] != fresh:
						shifts[replace_idx] = fresh
						ident["values"] = shifts
			# Historical identity remembers the age's great experiences.
			if world.year >= 25 and str(ident.get("historical_identity", "")).find("Generation") < 0:
				var place: String = "the river valleys" if civ.has_tech("irrigation") else "the hearthlands"
				ident["historical_identity"] = "%s. By generation %d, the %s remember their long story in %s." % [str(ident.get("historical_identity", "")), int(ident.get("generation", 1)), str(ident.get("name", civ.culture_name)), place]
			IdentitySim.on_generation_change(world, civ, ident)
		# Intermarriage and long contact produce a genuine cultural movement.
		var admix: float = total_admixture(ident)
		if admix > 0.14 and float(ident.get("openness", 0.5)) > 0.58 and int(ident.get("last_movement_year", -99)) <= world.year - 24:
			ident["last_movement_year"] = world.year
			var admixture_dict: Dictionary = ident.get("admixture", {})
			var source: String = ""
			var best_share: float = 0.0
			for k: Variant in admixture_dict:
				if str(k) != str(ident.get("name", "")) and float(admixture_dict[k]) > best_share:
					best_share = float(admixture_dict[k])
					source = str(k)
			if source != "":
				var movement_name: String = "%s Revival" % str(ident.get("name", "Folk"))
				var moves: Array = ident.get("movements", []) as Array
				if not moves.has(movement_name):
					moves.append(movement_name)
					ident["movements"] = moves
				var customs: Array = ident.get("customs", []) as Array
				if customs.size() < 6:
					customs.append("Festival of Many Threads, blending %s and %s ways" % [str(ident.get("name", "local")), source])
					ident["customs"] = customs
				civ.legitimacy = clampf(civ.legitimacy + 0.015, 0.0, 1.0)
				civ.stability = clampf(civ.stability + 0.01, 0.0, 1.0)
				world.record_event("culture", "A cultural movement spreads through %s" % civ.name,
					"A generation raised on %s and %s customs begins calling itself the %s. Its festivals, songs and dress now blend both inheritances." % [str(ident.get("name", "local")), source, movement_name],
					2, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
						"causes": ["One generation in five has grown up amid foreign trade, marriage and settlement.",
							"%s of the population now comes from a different cultural background." % ("%d%%" % int(round(admix * 100.0)))],
						"immediate": "Customs and festivals blend; cultural confidence rises.", "icon": "culture"})
				civ.add_history({"year": world.year, "movements": float(moves.size()), "generation": float(ident.get("generation", 1)), "openness": float(ident.get("openness", 0.5)), "admixture": admix})
		civ.culture_influence = clampf(civ.culture_influence + 0.15 + (0.25 if float(ident.get("openness", 0.5)) > 0.6 else 0.0), 0.0, 100.0)
	# Align local settlement culture profiles with the realm's living culture.
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ2: CivilizationState = world.civ(s.civ_id)
		if civ2 == null or not civ2.alive:
			continue
		var ident2: Dictionary = ident_by_civ.get(civ2.id, {})
		if ident2.is_empty():
			ident2 = ensure_identity(civ2)
			ident_by_civ[civ2.id] = ident2
			main_by_civ[civ2.id] = str(ident2.get("name", civ2.culture_name))
			adm_by_civ[civ2.id] = ident2.get("admixture", {})
		var main_name: String = str(main_by_civ[civ2.id])
		if civ2.culture_name != main_name:
			civ2.culture_name = main_name
		var old_mix: Dictionary = s.culture_mix
		var tmpl_v: Variant = mix_template_by_civ.get(civ2.id)
		var mix: Dictionary
		if typeof(tmpl_v) == TYPE_DICTIONARY:
			mix = (tmpl_v as Dictionary).duplicate(false)
		else:
			mix = {main_name: 0.80}
			var adm: Dictionary = adm_by_civ.get(civ2.id, {})
			for k2: Variant in adm:
				var ks: String = str(k2)
				if ks != main_name:
					mix[ks] = float(mix.get(ks, 0.0)) + clampf(float(adm[k2]), 0.0, 0.18)
		if old_mix.has("_local"):
			mix["_local"] = float(old_mix["_local"])
		# Preserve half of prior local variation to avoid abrupt identity swaps.
		if not old_mix.is_empty():
			for oldk: Variant in old_mix:
				var ok: String = str(oldk)
				if ok.begins_with("_"):
					continue
				mix[ok] = float(mix.get(ok, 0.0)) * 0.5 + float(old_mix[oldk]) * 0.5
		var total: float = 0.0
		for mk: Variant in mix:
			total += float(mix[mk])
		if total > 0.0:
			for mk2: Variant in mix:
				mix[mk2] = snappedf(float(mix[mk2]) / total, 0.001)
		s.culture_mix = mix


static func describe(civ: CivilizationState) -> String:
	if civ == null:
		return ""
	var ident: Dictionary = ensure_identity(civ)
	var vals_v: Variant = ident.get("values", [])
	var vals: Array = vals_v if typeof(vals_v) == TYPE_ARRAY else []
	var v_txt: String = ", ".join(_str_array(vals.slice(0, 3)))
	return "%s — %s. Values: %s." % [str(ident.get("name", civ.culture_name)), str(ident.get("historical_identity", "")), v_txt]


static func create_or_transform(world: WorldState, civ: CivilizationState, new_name: String, values: Array, architecture: String, language: String) -> Dictionary:
	if world == null or civ == null or not civ.alive:
		return {"ok": false, "message": "Select a living realm to shape its culture."}
	if new_name.strip_edges() == "":
		return {"ok": false, "message": "A culture needs a name."}
	var ident: Dictionary = ensure_identity(civ)
	var old_name: String = str(ident.get("name", civ.culture_name))
	ident["name"] = new_name.strip_edges()
	if not values.is_empty():
		ident["values"] = values.duplicate()
	if architecture.strip_edges() != "":
		ident["architecture"] = architecture.strip_edges()
		civ.culture_architecture = architecture.strip_edges()
	if language.strip_edges() != "":
		ident["language"] = language.strip_edges()
	if old_name != str(ident["name"]):
		var adm: Dictionary = ident.get("admixture", {})
		adm[str(ident["name"])] = maxf(0.55, float(adm.get(old_name, 0.6)))
		ident["admixture"] = adm
		var parents: Array = ident.get("parent_cultures", []) as Array
		if not parents.has(old_name):
			parents.append(old_name)
		ident["parent_cultures"] = parents
	ident["last_movement_year"] = world.year
	IdentitySim.fill_defaults(civ, ident)
	IdentitySim.sync_faith(world, civ, ident)
	# The reformer's chosen architecture and language stand at the front of the
	# new identity; faith still adds its sacred details around them.
	if architecture.strip_edges() != "":
		ident["architecture"] = architecture.strip_edges()
		ident["architecture_style"] = IdentitySim.style_for_text(architecture.strip_edges())
		civ.culture_architecture = architecture.strip_edges()
	if language.strip_edges() != "":
		ident["language"] = language.strip_edges()
	ident["identity_story"] = IdentitySim._compose_story(civ, ident)
	civ.culture_name = str(ident["name"])
	var tr: Array[String] = []
	for tv: Variant in ident.get("traditions", []):
		tr.append(str(tv))
	civ.culture_traditions = tr
	for s: SettlementState in world.settlements:
		if s.civ_id == civ.id:
			s.culture_mix = {str(ident["name"]): 0.86}
			for other: Variant in (ident.get("admixture", {}) as Dictionary):
				if str(other) != str(ident["name"]):
					s.culture_mix[str(other)] = 0.14 / maxf(1.0, float((ident.get("admixture", {}) as Dictionary).size() - 1))
	world.record_event("culture", "%s proclaims the %s way" % [civ.name, str(ident["name"])],
		"A deliberate cultural awakening reshapes %s. Its people now call themselves %s, honour %s, and build in the manner of %s." % [civ.name, str(ident["name"]), ", ".join(_str_array(ident.get("values", []))), str(ident.get("architecture", ""))],
		3, {"civ_ids": [civ.id], "settlement_id": civ.capital_id, "location": civ.name,
			"causes": ["A cultural movement among scholars, artists and rulers redefined the realm's identity."],
			"immediate": "The realm's culture, values and architecture change; older customs remain as heritage.", "icon": "culture"})
	return {"ok": true, "message": "%s now carries the %s culture." % [civ.name, str(ident["name"])]}
