class_name Chronicle
extends RefCounted
## Persistent history: every meaningful event records where and when it happened,
## who was involved, why it happened, and what followed.

const MAX_EVENTS: int = 9000
const TYPE_LABELS: Dictionary = {
	"settlement": "Settlement", "civ": "Civilization", "tech": "Discovery",
	"environment": "Environment", "disaster": "Disaster", "diplomacy": "Diplomacy",
	"war": "Conflict", "politics": "Politics", "economy": "Economy",
	"culture": "Culture", "migration": "Migration", "work": "Great Works", "misc": "World",
	"religion": "Religion", "society": "Society"
}
const TYPE_COLORS: Dictionary = {
	"settlement": "#E2BC76", "civ": "#D3A25D", "tech": "#7FC8D8",
	"environment": "#83BF8B", "disaster": "#E08B62", "diplomacy": "#C7A4E0",
	"war": "#E37979", "politics": "#E3B46A", "economy": "#D6C17D",
	"culture": "#DD93B6", "migration": "#9AB8DE", "work": "#E8B86D", "misc": "#9FAAB5",
	"religion": "#E7CE8A", "society": "#9CC7B5"
}


static func add_event(world: WorldState, ev_type: String, title: String, text: String, importance: int = 2, opts: Dictionary = {}) -> int:
	if world == null:
		return 0
	if world.events.size() >= MAX_EVENTS:
		# Compact the oldest low-importance entries once the archive is very large.
		_compact_history(world)
	var id: int = 1
	if not world.events.is_empty():
		id = int(world.events[world.events.size() - 1].get("id", world.events.size())) + 1
	# References to entries that compaction removed cannot remain as links.
	var cause_ids: Array[int] = []
	for cid_v: int in _int_array(opts.get("cause_ids", [])):
		if cid_v > 0 and cid_v < id and not event_by_id(world, cid_v).is_empty():
			cause_ids.append(cid_v)
	var e: Dictionary = {
		"id": id, "year": world.year, "month": world.month, "type": ev_type,
		"title": title, "text": text, "importance": clampi(importance, 1, 3),
		"region_id": int(opts.get("region_id", -1)),
		"settlement_id": int(opts.get("settlement_id", -1)),
		"civ_ids": _int_array(opts.get("civ_ids", [])),
		"causes": _string_array(opts.get("causes", [])),
		"cause_ids": cause_ids,
		"followed_by": [], "immediate": str(opts.get("immediate", "")),
		"location": str(opts.get("location", "")), "icon": str(opts.get("icon", "dot"))
	}
	world.events.append(e)
	for cause_id: int in e["cause_ids"]:
		var parent: Dictionary = event_by_id(world, cause_id)
		if not parent.is_empty() and not parent["followed_by"].has(id):
			parent["followed_by"].append(id)
	var sid: int = e["settlement_id"]
	if sid >= 0:
		var s: SettlementState = world.settlement(sid)
		if s != null:
			s.event_ids.append(id)
			if s.event_ids.size() > 16:
				s.event_ids.pop_front()
	return id


static func _compact_history(world: WorldState) -> void:
	# Drop about a quarter of the oldest entries, preferring routine ones over
	# momentous events, and remove links that pointed at dropped entries. IDs are
	# never renumbered: every stored reference (wars, anomalies, settlements)
	# keeps pointing at the same event for the whole campaign.
	var total: int = world.events.size()
	if total <= 1:
		return
	var drop_count: int = maxi(1, total / 4)
	# Never drop the newest quarter of the archive, so recent causes still resolve.
	var old_limit: int = maxi(1, total - drop_count - 1)
	var dropped: Dictionary = {}
	var passes: Array = [[0, mini(total / 2, old_limit), 1], [0, old_limit, 1], [0, old_limit, 2], [0, old_limit, 3]]
	for spec: Array in passes:
		if dropped.size() >= drop_count:
			break
		for i: int in range(int(spec[0]), int(spec[1])):
			if dropped.size() >= drop_count:
				break
			if dropped.has(i):
				continue
			if int(world.events[i].get("importance", 1)) <= int(spec[2]):
				dropped[i] = true
	for i: int in range(old_limit):
		if dropped.size() >= drop_count:
			break
		dropped[i] = true
	var kept: Array[Dictionary] = []
	var alive_ids: Dictionary = {}
	for i: int in range(total):
		if dropped.has(i):
			continue
		kept.append(world.events[i])
		alive_ids[int(world.events[i].get("id", 0))] = true
	for e: Dictionary in kept:
		var new_causes: Array[int] = []
		for cid: int in e.get("cause_ids", []):
			if alive_ids.has(int(cid)):
				new_causes.append(int(cid))
		e["cause_ids"] = new_causes
		var new_followed: Array[int] = []
		for fid: int in e.get("followed_by", []):
			if alive_ids.has(int(fid)):
				new_followed.append(int(fid))
		e["followed_by"] = new_followed
	world.events = kept
	# Clear stored pointers to removed entries across the world model.
	for s: SettlementState in world.settlements:
		var ids: Array[int] = []
		for old_id: int in s.event_ids:
			if alive_ids.has(old_id):
				ids.append(old_id)
		s.event_ids = ids
		if not alive_ids.has(s.epidemic_event):
			s.epidemic_event = 0
		if not alive_ids.has(s.last_food_crisis_event):
			s.last_food_crisis_event = 0
	for r: RegionState in world.regions:
		if not alive_ids.has(r.anomaly_event):
			r.anomaly_event = 0
	for w: WarState in world.wars:
		if not alive_ids.has(w.start_event_id):
			w.start_event_id = 0
		if not alive_ids.has(w.end_event_id):
			w.end_event_id = 0
		var kept_causes: Array[int] = []
		for cid: int in w.cause_ids:
			if alive_ids.has(cid):
				kept_causes.append(cid)
		w.cause_ids = kept_causes
	for c: CivilizationState in world.civs:
		if not alive_ids.has(c.mastery_event_id):
			c.mastery_event_id = 0
		if not alive_ids.has(c.great_work_start_event):
			c.great_work_start_event = 0
		if not alive_ids.has(c.last_great_work_event):
			c.last_great_work_event = 0


static func _int_array(src: Variant) -> Array[int]:
	var out: Array[int] = []
	if typeof(src) != TYPE_ARRAY:
		return out
	for v: Variant in src:
		out.append(int(v))
	return out


static func _string_array(src: Variant) -> Array[String]:
	var out: Array[String] = []
	if typeof(src) != TYPE_ARRAY:
		return out
	for v: Variant in src:
		out.append(str(v))
	return out


static func event_by_id(world: WorldState, eid: int) -> Dictionary:
	if eid <= 0 or world.events.is_empty():
		return {}
	# Event IDs increase strictly with archive order, so binary search is safe
	# even after old entries have been compacted away.
	var lo: int = 0
	var hi: int = world.events.size() - 1
	while lo <= hi:
		var mid: int = (lo + hi) / 2
		var mid_id: int = int(world.events[mid].get("id", 0))
		if mid_id == eid:
			return world.events[mid]
		if mid_id < eid:
			lo = mid + 1
		else:
			hi = mid - 1
	return {}


static func latest(world: WorldState, count: int = 3, min_importance: int = 1) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(world.events.size() - 1, -1, -1):
		var e: Dictionary = world.events[i]
		if int(e.get("importance", 1)) >= min_importance:
			out.append(e)
			if out.size() >= count:
				break
	return out


static func filtered(world: WorldState, filter_type: String = "all", filter_civ: int = -1, min_importance: int = 1, limit: int = 400) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(world.events.size() - 1, -1, -1):
		var e: Dictionary = world.events[i]
		if int(e.get("importance", 1)) < min_importance:
			continue
		if filter_type != "all" and str(e.get("type", "")) != filter_type:
			continue
		if filter_civ >= 0 and not e.get("civ_ids", []).has(filter_civ):
			continue
		out.append(e)
		if out.size() >= limit:
			break
	return out


static func events_for_settlement(world: WorldState, sid: int, limit: int = 40) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(world.events.size() - 1, -1, -1):
		var e: Dictionary = world.events[i]
		if int(e.get("settlement_id", -1)) == sid or int(e.get("region_id", -1)) == (world.settlement(sid).region_id if world.settlement(sid) != null else -1):
			out.append(e)
			if out.size() >= limit:
				break
	return out


static func events_for_civ(world: WorldState, cid: int, limit: int = 60) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(world.events.size() - 1, -1, -1):
		var e: Dictionary = world.events[i]
		if e.get("civ_ids", []).has(cid):
			out.append(e)
			if out.size() >= limit:
				break
	return out


static func month_name(m: int) -> String:
	return WorldState.MONTH_NAMES[clampi(m, 0, 11)]


static func format_date(world: WorldState, e: Dictionary) -> String:
	return "%s %d, Year %d" % [month_name(int(e.get("month", 0))), 15, int(e.get("year", 1))]


static func type_label(t: String) -> String:
	return str(TYPE_LABELS.get(t, t.capitalize()))


static func type_color(t: String) -> Color:
	return Color(str(TYPE_COLORS.get(t, "#9FAAB5")))
