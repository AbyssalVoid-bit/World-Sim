class_name AmbitionSim
extends RefCounted
## Crown ambitions: the defining aim each ruler brings to the throne.
## An ambition is chosen from the ruler's persona and the realm's situation,
## tracks visible progress against a target, and records its adoption and
## fulfillment in the chronicle. Ambitions are narrative arcs: they do not
## change realm stats or AI choices.

const AMBITIONS: Dictionary = {
	"plenty": {
		"name": "A land of plenty",
		"summary": "Grow the population and keep granaries full.",
		"done": "The realm's towns and villages are full of people and its granaries are stocked.",
		"icon": "grain"
	},
	"riches": {
		"name": "A full treasury",
		"summary": "Fill the treasury through trade and craft.",
		"done": "The treasury is full, and merchant houses and workshops prosper.",
		"icon": "coin"
	},
	"borders": {
		"name": "A wider realm",
		"summary": "Extend the realm's borders and settle new land.",
		"done": "New districts and settlements now answer to the crown.",
		"icon": "flag"
	},
	"learning": {
		"name": "A lamp of learning",
		"summary": "Advance science and schooling.",
		"done": "New sciences and schools have taken root across the realm.",
		"icon": "book"
	},
	"wonder": {
		"name": "A monument for the ages",
		"summary": "Raise a Great Work that will outlast the ruler.",
		"done": "A new Great Work rises in the capital, a monument for the ages.",
		"icon": "crown"
	},
	"glory": {
		"name": "A name for the age",
		"summary": "Win renown in war and beyond.",
		"done": "Victories and great deeds have raised the realm's renown in the eyes of the world.",
		"icon": "star"
	}
}

const ORDER: Array[String] = ["plenty", "riches", "borders", "learning", "wonder", "glory"]


static func initialize_world(world: WorldState) -> void:
	# Founding rulers receive their ambition quietly; later rulers announce theirs.
	for civ: CivilizationState in world.alive_civs():
		if civ.ruler == null:
			continue
		begin(world, civ, choose_id(world, civ), false)


static func monthly_step(world: WorldState) -> void:
	for civ: CivilizationState in world.civs:
		if not civ.alive or civ.ruler == null:
			continue
		if civ.ambition_id == "" or not AMBITIONS.has(civ.ambition_id):
			# Legacy save backfill: the reigning ruler gains an aim without a succession claim.
			begin(world, civ, choose_id(world, civ), true, false)
		elif civ.ambition_ruler_id != civ.ruler.id:
			# A new ruler takes the throne: succession, election, coup or decree.
			adopt(world, civ)


static func annual_step(world: WorldState, civ: CivilizationState) -> void:
	if civ == null or not civ.alive or civ.ambition_id == "" or civ.ruler == null:
		return
	if civ.ambition_ruler_id != civ.ruler.id:
		adopt(world, civ)
	if civ.ambition_done:
		return
	var prog: float = progress_fraction(world, civ)
	civ.ambition_progress = prog
	if prog >= 1.0:
		_complete(world, civ)


static func adopt(world: WorldState, civ: CivilizationState) -> void:
	if civ == null or civ.ruler == null:
		return
	begin(world, civ, choose_id(world, civ), true)


static func begin(world: WorldState, civ: CivilizationState, id: String, announce: bool = true, new_ruler: bool = true) -> void:
	if civ == null or not AMBITIONS.has(id):
		return
	var amb: Dictionary = AMBITIONS[id]
	civ.ambition_id = id
	civ.ambition_ruler_id = civ.ruler.id if civ.ruler != null else -1
	civ.ambition_start_year = world.year
	civ.ambition_start_value = metric_value(world, civ)
	civ.ambition_target_value = target_value(world, civ)
	civ.ambition_progress = 0.0
	civ.ambition_done = false
	civ.ambition_done_year = 0
	civ.ambition_event_id = 0
	civ.ambition_done_event_id = 0
	if civ.ruler == null:
		return
	if not announce:
		return
	civ.ruler.add_history("Year %d — Took up the crown ambition: %s." % [world.year, str(amb["name"])])
	var text: String = "%s takes power in %s with a clear aim: %s %s" % [civ.ruler.name, civ.name, str(amb["name"]), str(amb["summary"])]
	var cause: String = "A new ruler brings a new aim to the throne."
	if not new_ruler:
		text = "%s of %s sets a crown ambition: %s %s" % [civ.ruler.name, civ.name, str(amb["name"]), str(amb["summary"])]
		cause = "The realm's court gives its ruling monarch a defining aim."
	civ.ambition_event_id = world.record_event("politics", "%s sets a crown ambition for %s" % [civ.ruler.name, civ.name],
		text, 2, {
			"civ_ids": [civ.id], "settlement_id": civ.capital_id,
			"causes": [cause, "The aim reflects %s's own aspirations and the realm's needs." % civ.ruler.name],
			"immediate": "The aim is written into the realm's chronicle and the ruler's history.",
			"location": civ.name, "icon": str(amb["icon"])
		})


static func choose_id(world: WorldState, civ: CivilizationState) -> String:
	var ruler: NotablePerson = civ.ruler
	if ruler == null:
		return "plenty"
	var asp: String = ruler.aspiration
	var scholarly: float = float(civ.personality.get("scholarly", 0.5))
	var martial: float = float(civ.personality.get("martial", 0.5))
	var expansive: float = float(civ.personality.get("expansive", 0.5))
	var fully_learned: bool = TechnologySim.is_fully_learned(civ)
	# A land of plenty.
	var w_plenty: float = 0.7
	if asp in ["community", "land", "faith"]:
		w_plenty += 0.9
	if civ.food_security < 0.92:
		w_plenty += 1.0
	if ruler.traits.has("compassionate") or ruler.traits.has("just"):
		w_plenty += 0.35
	# A full treasury.
	var w_riches: float = 0.7
	if asp in ["wealth", "explore"]:
		w_riches += 1.1
	if ruler.traits.has("greedy") or ruler.traits.has("shrewd"):
		w_riches += 0.5
	if float(ruler.personality.get("ambition", 0.5)) > 0.6:
		w_riches += 0.2
	# A wider realm.
	var w_borders: float = 0.55 + expansive * 0.7
	if asp in ["land", "leader", "military", "influence"]:
		w_borders += 0.9
	if world.region_count(civ.id) <= 9:
		w_borders += 0.35
	# A lamp of learning.
	var w_learning: float = 0.55 + scholarly * 0.6
	if asp in ["scholar", "influence"]:
		w_learning += 1.0
	if ruler.traits.has("scholarly") or ruler.traits.has("curious"):
		w_learning += 0.5
	if fully_learned:
		w_learning = 0.0
	# A monument for the ages.
	var w_wonder: float = 0.35 + scholarly * 0.5
	if asp in ["scholar", "faith", "community", "influence"]:
		w_wonder += 0.7
	if ruler.traits.has("pious") or ruler.traits.has("scholarly") or ruler.traits.has("proud"):
		w_wonder += 0.35
	if fully_learned:
		if ProgressSim.has_unfinished_accessible_work(civ):
			w_wonder += 1.2 + 0.6
		else:
			w_wonder = 0.0
	else:
		w_wonder *= 0.35
	# A name for the age.
	var w_glory: float = 0.5 + martial * 0.8
	if asp in ["military", "leader", "influence"]:
		w_glory += 0.8
	if ruler.traits.has("martial") or ruler.traits.has("reckless") or ruler.traits.has("proud"):
		w_glory += 0.45
	if ConflictSim.civ_at_war(world, civ.id):
		w_glory += 0.8
	if ConflictSim.recent_own_wars(world, civ.id, 12) > 0:
		w_glory *= 0.6
	var weights: Dictionary = {
		"plenty": maxf(0.08, w_plenty), "riches": maxf(0.08, w_riches),
		"borders": maxf(0.08, w_borders), "learning": maxf(0.0, w_learning),
		"wonder": maxf(0.0, w_wonder), "glory": maxf(0.08, w_glory)
	}
	var total: float = 0.0
	for id: String in ORDER:
		total += float(weights[id])
	if total <= 0.0:
		return "plenty"
	var rng: RandomNumberGenerator = world.rng("ambition")
	var roll: float = rng.randf() * total
	for id: String in ORDER:
		var w: float = float(weights[id])
		if w <= 0.0:
			continue
		roll -= w
		if roll <= 0.0:
			return id
	return "plenty"


static func metric_value(world: WorldState, civ: CivilizationState) -> float:
	match civ.ambition_id:
		"plenty":
			var total: float = 0.0
			for s: SettlementState in world.civ_settlements(civ.id):
				total += s.population
			return total
		"riches":
			return maxf(0.0, civ.treasury)
		"borders":
			return float(world.region_count(civ.id))
		"learning":
			var mastered: int = 0
			for tid: String in civ.techs:
				if bool(civ.techs[tid]):
					mastered += 1
			return float(mastered)
		"wonder":
			var works: float = 0.0
			for wid: String in civ.great_works:
				if bool(civ.great_works[wid]):
					works += 1.0
			return works
		"glory":
			return maxf(0.0, civ.prestige)
	return 0.0


static func target_value(world: WorldState, civ: CivilizationState) -> float:
	var start: float = civ.ambition_start_value
	match civ.ambition_id:
		"plenty":
			return start + maxf(160.0, start * 0.35)
		"riches":
			return maxf(start + 220.0, 380.0)
		"borders":
			return start + 4.0
		"learning":
			var remaining: float = maxf(0.0, float(GameData.technologies.size()) - start)
			return start + clampf(remaining, 1.0, 3.0)
		"wonder":
			return start + 1.0
		"glory":
			return start + 12.0
	return start + 1.0


static func progress_fraction(world: WorldState, civ: CivilizationState) -> float:
	if civ == null or civ.ambition_id == "":
		return 0.0
	if civ.ambition_done:
		return 1.0
	var span: float = civ.ambition_target_value - civ.ambition_start_value
	if span <= 0.0:
		return 1.0
	var current: float = metric_value(world, civ)
	if civ.ambition_id == "wonder":
		if current >= civ.ambition_target_value:
			return 1.0
		if civ.active_great_work != "":
			var effort: float = maxf(1.0, float(GameData.great_works.get(civ.active_great_work, {}).get("effort", 500.0)))
			current += clampf(civ.great_work_progress / effort, 0.0, 1.0)
	return clampf((current - civ.ambition_start_value) / span, 0.0, 1.0)


static func progress_label(world: WorldState, civ: CivilizationState) -> String:
	if civ == null or civ.ambition_id == "":
		return ""
	var cur: float = civ.ambition_target_value if civ.ambition_done else metric_value(world, civ)
	var tgt: float = civ.ambition_target_value
	match civ.ambition_id:
		"plenty":
			return "%s of %s people" % [_fmt_int(int(round(cur))), _fmt_int(int(round(tgt)))]
		"riches":
			return "%s of %s gold" % [_fmt_int(int(round(cur))), _fmt_int(int(round(tgt)))]
		"borders":
			return "%d of %d districts" % [int(round(cur)), int(round(tgt))]
		"learning":
			return "%d of %d technologies" % [int(round(cur)), int(round(tgt))]
		"wonder":
			var done_count: int = 0
			for wid: String in civ.great_works:
				if bool(civ.great_works[wid]):
					done_count += 1
			var total: int = maxi(done_count, int(round(tgt)))
			if civ.ambition_done or civ.active_great_work == "":
				return "%d of %d Great Works" % [done_count, total]
			var effort: float = maxf(1.0, float(GameData.great_works.get(civ.active_great_work, {}).get("effort", 500.0)))
			return "%d of %d Great Works · next %d%% built" % [done_count, total, int(round(clampf(civ.great_work_progress / effort, 0.0, 1.0) * 100.0))]
		"glory":
			return "%d of %d prestige" % [int(round(cur)), int(round(tgt))]
	return ""


static func goal_text(civ: CivilizationState) -> String:
	if civ == null or civ.ambition_id == "" or civ.ambition_done or not AMBITIONS.has(civ.ambition_id):
		return ""
	return "Crown ambition: %s" % str(AMBITIONS[civ.ambition_id].get("name", "Legacy"))


static func _complete(world: WorldState, civ: CivilizationState) -> void:
	if not AMBITIONS.has(civ.ambition_id):
		return
	var amb: Dictionary = AMBITIONS[civ.ambition_id]
	civ.ambition_progress = 1.0
	civ.ambition_done = true
	civ.ambition_done_year = world.year
	var ruler_name: String = civ.ruler.name if civ.ruler != null else "The ruler"
	var causes: Array[String] = [str(amb["summary"]), "Crown ambition set in Year %d." % civ.ambition_start_year]
	var cause_ids: Array[int] = []
	if civ.ambition_event_id > 0:
		cause_ids.append(civ.ambition_event_id)
	var summary: String = progress_label(world, civ)
	civ.ambition_done_event_id = world.record_event("politics", "Crown ambition fulfilled in %s: %s" % [civ.name, str(amb["name"])],
		"%s of %s has fulfilled the crown ambition taken up in Year %d. %s %s" % [ruler_name, civ.name, civ.ambition_start_year, str(amb["done"]), summary],
		3, {
			"civ_ids": [civ.id], "settlement_id": civ.capital_id, "causes": causes, "cause_ids": cause_ids,
			"immediate": "The court celebrates the fulfilled aim and the achievement is written into the realm's chronicle.",
			"location": civ.name, "icon": str(amb["icon"])
		})
	if civ.ruler != null:
		civ.ruler.add_history("Year %d — Fulfilled the crown ambition: %s." % [world.year, str(amb["name"])])
	civ.log_decision("Fulfilled the crown ambition: %s" % str(amb["name"]), world.year)


static func _fmt_int(n: int) -> String:
	var s: String = str(absi(n))
	var sign: String = "-" if n < 0 else ""
	var out: String = ""
	var count: int = 0
	for i: int in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return sign + out
