class_name BattleState
extends RefCounted
## An on-map battle between two armies. Multi-round battles stay active for a
## few months so the clash can be watched, then resolve with a winner and losses.

var id: int = 0
var war_id: int = 0
var region_id: int = -1
var attacker_civ: int = -1
var defender_civ: int = -1
var attacker_army: int = -1
var defender_army: int = -1
var is_civil_war: bool = false
var terrain: String = ""
var fort_bonus: float = 0.0
var start_year: int = 1
var start_month: int = 0
var end_year: int = 0
var end_month: int = 0
var rounds: int = 0
var status: String = "active"
var winner_civ: int = -1
var loser_civ: int = -1
var attacker_start: float = 0.0
var defender_start: float = 0.0
var losses_att: int = 0
var losses_def: int = 0
var attacker_morale: float = 0.8
var defender_morale: float = 0.8
var summary: String = ""
var start_event_id: int = 0
var end_event_id: int = 0


func is_active() -> bool:
	return status == "active"


func place_name(world: WorldState) -> String:
	var r: RegionState = world.region(region_id)
	if r == null:
		return "the frontier"
	if r.settlement_id >= 0:
		var s: SettlementState = world.settlement(r.settlement_id)
		if s != null:
			return s.name
	return "%s District %d,%d" % [r.biome_display(), r.x + 1, r.y + 1]


func title(world: WorldState) -> String:
	return "Battle of %s" % place_name(world)


func to_dict() -> Dictionary:
	return {
		"id": id, "war_id": war_id, "region_id": region_id,
		"attacker_civ": attacker_civ, "defender_civ": defender_civ,
		"attacker_army": attacker_army, "defender_army": defender_army,
		"is_civil_war": is_civil_war, "terrain": terrain, "fort_bonus": fort_bonus,
		"start_year": start_year, "start_month": start_month,
		"end_year": end_year, "end_month": end_month, "rounds": rounds,
		"status": status, "winner_civ": winner_civ, "loser_civ": loser_civ,
		"attacker_start": attacker_start, "defender_start": defender_start,
		"losses_att": losses_att, "losses_def": losses_def,
		"attacker_morale": attacker_morale, "defender_morale": defender_morale,
		"summary": summary, "start_event_id": start_event_id, "end_event_id": end_event_id
	}


static func from_dict(d: Dictionary) -> BattleState:
	var b: BattleState = BattleState.new()
	b.id = int(d.get("id", 0))
	b.war_id = int(d.get("war_id", 0))
	b.region_id = int(d.get("region_id", -1))
	b.attacker_civ = int(d.get("attacker_civ", -1))
	b.defender_civ = int(d.get("defender_civ", -1))
	b.attacker_army = int(d.get("attacker_army", -1))
	b.defender_army = int(d.get("defender_army", -1))
	b.is_civil_war = bool(d.get("is_civil_war", false))
	b.terrain = str(d.get("terrain", ""))
	b.fort_bonus = float(d.get("fort_bonus", 0.0))
	b.start_year = int(d.get("start_year", 1))
	b.start_month = int(d.get("start_month", 0))
	b.end_year = int(d.get("end_year", 0))
	b.end_month = int(d.get("end_month", 0))
	b.rounds = int(d.get("rounds", 0))
	b.status = str(d.get("status", "active"))
	b.winner_civ = int(d.get("winner_civ", -1))
	b.loser_civ = int(d.get("loser_civ", -1))
	b.attacker_start = float(d.get("attacker_start", 0.0))
	b.defender_start = float(d.get("defender_start", 0.0))
	b.losses_att = int(d.get("losses_att", 0))
	b.losses_def = int(d.get("losses_def", 0))
	b.attacker_morale = float(d.get("attacker_morale", 0.8))
	b.defender_morale = float(d.get("defender_morale", 0.8))
	b.summary = str(d.get("summary", ""))
	b.start_event_id = int(d.get("start_event_id", 0))
	b.end_event_id = int(d.get("end_event_id", 0))
	return b
