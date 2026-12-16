class_name ArmyState
extends RefCounted
## A recruited, mobile army led by a named commander. Soldiers are drawn from
## the owning realm's population and are tracked here until they die, desert,
## or return home when the army is disbanded.

var id: int = 0
var civ_id: int = -1
var name: String = ""
var commander_id: int = -1
var region_id: int = -1
var home_region_id: int = -1
var target_region_id: int = -1
var target_settlement_id: int = -1
var path: Array[int] = []
var path_index: int = 0
var strength: float = 0.0
var morale: float = 0.82
var supply: float = 1.0
var status: String = "idle"
var battle_id: int = -1
var besieging_settlement_id: int = -1
var siege_progress: float = 0.0
var siege_started_year: int = -1
var siege_started_month: int = 0
var manual_order: bool = false
var active: bool = true
var raised_year: int = 1
var raised_month: int = 0
var attrition_total: int = 0
var losses_total: int = 0
var kills_total: int = 0
var battles_fought: int = 0
var no_fight_until: int = 0
var move_progress: float = 0.0


func upkeep_monthly() -> float:
	return strength * 0.0045


func display_name() -> String:
	if name != "":
		return name
	return "Army #%d" % id


func status_label() -> String:
	match status:
		"march":
			return "On the march"
		"retreating":
			return "Retreating"
		"siege":
			return "Besieging"
		"fighting":
			return "In battle"
		"disbanded":
			return "Disbanded"
		"destroyed":
			return "Destroyed"
		_:
			return "In quarters"


func to_dict() -> Dictionary:
	return {
		"id": id, "civ_id": civ_id, "name": name, "commander_id": commander_id,
		"region_id": region_id, "home_region_id": home_region_id,
		"target_region_id": target_region_id, "target_settlement_id": target_settlement_id,
		"path": path.duplicate(), "path_index": path_index, "strength": strength,
		"morale": morale, "supply": supply, "status": status, "battle_id": battle_id,
		"besieging_settlement_id": besieging_settlement_id, "siege_progress": siege_progress,
		"siege_started_year": siege_started_year, "siege_started_month": siege_started_month,
		"manual_order": manual_order, "active": active, "raised_year": raised_year,
		"raised_month": raised_month, "attrition_total": attrition_total,
		"losses_total": losses_total, "kills_total": kills_total,
		"battles_fought": battles_fought, "no_fight_until": no_fight_until,
		"move_progress": move_progress
	}


static func from_dict(d: Dictionary) -> ArmyState:
	var a: ArmyState = ArmyState.new()
	a.id = int(d.get("id", 0))
	a.civ_id = int(d.get("civ_id", -1))
	a.name = str(d.get("name", ""))
	a.commander_id = int(d.get("commander_id", -1))
	a.region_id = int(d.get("region_id", -1))
	a.home_region_id = int(d.get("home_region_id", a.region_id))
	a.target_region_id = int(d.get("target_region_id", -1))
	a.target_settlement_id = int(d.get("target_settlement_id", -1))
	a.path.clear()
	for p: Variant in d.get("path", []):
		a.path.append(int(p))
	a.path_index = int(d.get("path_index", 0))
	a.strength = float(d.get("strength", 0.0))
	a.morale = float(d.get("morale", 0.82))
	a.supply = float(d.get("supply", 1.0))
	a.status = str(d.get("status", "idle"))
	a.battle_id = int(d.get("battle_id", -1))
	a.besieging_settlement_id = int(d.get("besieging_settlement_id", -1))
	a.siege_progress = float(d.get("siege_progress", 0.0))
	a.siege_started_year = int(d.get("siege_started_year", -1))
	a.siege_started_month = int(d.get("siege_started_month", 0))
	a.manual_order = bool(d.get("manual_order", false))
	a.active = bool(d.get("active", true))
	a.raised_year = int(d.get("raised_year", 1))
	a.raised_month = int(d.get("raised_month", 0))
	a.attrition_total = int(d.get("attrition_total", 0))
	a.losses_total = int(d.get("losses_total", 0))
	a.kills_total = int(d.get("kills_total", 0))
	a.battles_fought = int(d.get("battles_fought", 0))
	a.no_fight_until = int(d.get("no_fight_until", 0))
	a.move_progress = float(d.get("move_progress", 0.0))
	return a
