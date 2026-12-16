class_name WarState
extends RefCounted
## An abstract strategic conflict between two civilizations.

var id: int = 0
var attacker: int = -1
var defender: int = -1
var start_year: int = 1
var start_month: int = 0
var active: bool = true
var warscore: float = 0.0
var exhaustion_att: float = 0.0
var exhaustion_def: float = 0.0
var casualties_att: int = 0
var casualties_def: int = 0
var battles: int = 0
var last_year: int = 1
var cause: Array[String] = []
var cause_ids: Array[int] = []
var att_seized: int = 0
var def_seized: int = 0
var turning_points: Array[String] = []
var start_event_id: int = 0
var end_event_id: int = 0
var is_civil_war: bool = false
var revolt_id: int = -1


func display_name(world: WorldState) -> String:
	var a: CivilizationState = world.civ(attacker)
	var d: CivilizationState = world.civ(defender)
	return "%s–%s War" % [a.name if a != null else "Unknown", d.name if d != null else "Unknown"]


func attacker_name(world: WorldState) -> String:
	var c: CivilizationState = world.civ(attacker)
	return c.name if c != null else "Unknown"


func defender_name(world: WorldState) -> String:
	var c: CivilizationState = world.civ(defender)
	return c.name if c != null else "Unknown"


func to_dict() -> Dictionary:
	return {
		"id": id, "attacker": attacker, "defender": defender,
		"start_year": start_year, "start_month": start_month, "active": active,
		"warscore": warscore, "exhaustion_att": exhaustion_att,
		"exhaustion_def": exhaustion_def, "casualties_att": casualties_att,
		"casualties_def": casualties_def, "battles": battles, "last_year": last_year,
		"cause": cause.duplicate(), "cause_ids": cause_ids.duplicate(),
		"att_seized": att_seized, "def_seized": def_seized,
		"turning_points": turning_points.duplicate(), "start_event_id": start_event_id,
		"end_event_id": end_event_id, "is_civil_war": is_civil_war,
		"revolt_id": revolt_id
	}


static func from_dict(d: Dictionary) -> WarState:
	var w: WarState = WarState.new()
	w.id = int(d.get("id", 0))
	w.attacker = int(d.get("attacker", -1))
	w.defender = int(d.get("defender", -1))
	w.start_year = int(d.get("start_year", 1))
	w.start_month = int(d.get("start_month", 0))
	w.active = bool(d.get("active", true))
	w.warscore = float(d.get("warscore", 0.0))
	w.exhaustion_att = float(d.get("exhaustion_att", 0.0))
	w.exhaustion_def = float(d.get("exhaustion_def", 0.0))
	w.casualties_att = int(d.get("casualties_att", 0))
	w.casualties_def = int(d.get("casualties_def", 0))
	w.battles = int(d.get("battles", 0))
	w.last_year = int(d.get("last_year", 1))
	w.cause.clear()
	for c: Variant in d.get("cause", []):
		w.cause.append(str(c))
	w.cause_ids.clear()
	for c: Variant in d.get("cause_ids", []):
		w.cause_ids.append(int(c))
	w.att_seized = int(d.get("att_seized", 0))
	w.def_seized = int(d.get("def_seized", 0))
	w.turning_points.clear()
	for c: Variant in d.get("turning_points", []):
		w.turning_points.append(str(c))
	w.start_event_id = int(d.get("start_event_id", 0))
	w.end_event_id = int(d.get("end_event_id", 0))
	w.is_civil_war = bool(d.get("is_civil_war", false))
	w.revolt_id = int(d.get("revolt_id", -1))
	return w
