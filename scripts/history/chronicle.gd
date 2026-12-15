class_name Chronicle
extends RefCounted
## Persistent history: every meaningful event records where and when it happened,
## who was involved, why it happened, and what followed.

const MAX_EVENTS: int = 9000
const TYPE_LABELS: Dictionary = {
	"settlement": "Settlement", "civ": "Civilization", "tech": "Discovery",
	"environment": "Environment", "disaster": "Disaster", "diplomacy": "Diplomacy",
	"war": "Conflict", "politics": "Politics", "economy": "Economy",
	"culture": "Culture", "migration": "Migration", "misc": "World"
}
const TYPE_COLORS: Dictionary = {
	"settlement": "#E2BC76", "civ": "#D3A25D", "tech": "#7FC8D8",
	"environment": "#83BF8B", "disaster": "#E08B62", "diplomacy": "#C7A4E0",
	"war": "#E37979", "politics": "#E3B46A", "economy": "#D6C17D",
	"culture": "#DD93B6", "migration": "#9AB8DE", "misc": "#9FAAB5"
}


static func add_event(world: WorldState, ev_type: String, title: String, text: String, importance: int = 2, opts: Dictionary = {}) -> int:
	if world == null:
		return 0
	var id: int = world.events.size() + 1
	if id > MAX_EVENTS:
		# Compact the oldest low-importance entries once the archive is very large.
		_compact_history(world)
		id = world.events.size() + 1
	var e: Dictionary = {
		"id": id, "year": world.year, "month": world.month, "type": ev_type,
		"title": title, "text": text, "importance": clampi(importance, 1, 3),
		"region_id": int(opts.get("region_id", -1)),
		"settlement_id": int(opts.get("settlement_id", -1)),
		"civ_ids": _int_array(opts.get("civ_ids", [])),
		"causes": _string_array(opts.get("causes", [])),
		"cause_ids": _int_array(opts.get("cause_ids", [])),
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
	# Drop the oldest third of routine (importance 1) events and relink families.
	var drop_count: int = int(world.events.size() * 0.25)
	if drop_count < 1:
		drop_count = 1
	var kept: Array[Dictionary] = []
	var remap: Dictionary = {}
	for i: int in range(world.events.size()):
		var e: Dictionary = world.events[i]
		if i < drop_count and int(e.get("importance", 1)) <= 1:
			continue
		kept.append(e)
	for i: int in range(kept.size()):
		remap[int(kept[i]["id"])] = i + 1
	for i: int in range(kept.size()):
		var e: Dictionary = kept[i]
		var new_causes: Array[int] = []
		for cid: int in e.get("cause_ids", []):
			if remap.has(int(cid)):
				new_causes.append(int(remap[int(cid)]))
		e["cause_ids"] = new_causes
		var new_followed: Array[int] = []
		for fid: int in e.get("followed_by", []):
			if remap.has(int(fid)):
				new_followed.append(int(remap[int(fid)]))
		e["followed_by"] = new_followed
		e["id"] = i + 1
	world.events = kept
	for s: SettlementState in world.settlements:
		var ids: Array[int] = []
		for old_id: int in s.event_ids:
			if remap.has(old_id):
				ids.append(int(remap[old_id]))
		s.event_ids = ids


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
	if eid <= 0:
		return {}
	# Fast path when IDs are still sequential; otherwise scan.
	if eid <= world.events.size() and int(world.events[eid - 1].get("id", -1)) == eid:
		return world.events[eid - 1]
	for e: Dictionary in world.events:
		if int(e.get("id", -1)) == eid:
			return e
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
