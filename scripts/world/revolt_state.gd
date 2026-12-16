class_name RevoltState
extends RefCounted
## A real internal conflict: a breakaway rebel realm with territory, a capital,
## an army and a civil war against its parent government.

var id: int = 0
var parent_civ: int = -1
var rebel_civ: int = -1
var war_id: int = 0
var cause: String = "autonomy"
var cause_label: String = ""
var trigger: String = ""
var leader_id: int = -1
var region_ids: Array[int] = []
var seed_settlement_id: int = -1
var capital_settlement_id: int = -1
var parent_capital_id: int = -1
var start_year: int = 1
var start_month: int = 0
var end_year: int = 0
var end_month: int = 0
var status: String = "active"
var outcome: String = ""
var outcome_text: String = ""
var risk_at_start: float = 0.0
var start_event_id: int = 0
var end_event_id: int = 0


func is_active() -> bool:
	return status == "active"


func cause_text() -> String:
	if cause_label != "":
		return cause_label
	return cause.capitalize()


func outcome_label() -> String:
	match outcome:
		"independent":
			return "Independence won"
		"autonomy":
			return "Autonomy granted"
		"reform":
			return "Reforms enacted"
		"crushed":
			return "Revolt crushed"
		_:
			return "Ongoing civil war"


func to_dict() -> Dictionary:
	return {
		"id": id, "parent_civ": parent_civ, "rebel_civ": rebel_civ, "war_id": war_id,
		"cause": cause, "cause_label": cause_label, "trigger": trigger,
		"leader_id": leader_id, "region_ids": region_ids.duplicate(),
		"seed_settlement_id": seed_settlement_id,
		"capital_settlement_id": capital_settlement_id,
		"parent_capital_id": parent_capital_id,
		"start_year": start_year, "start_month": start_month,
		"end_year": end_year, "end_month": end_month, "status": status,
		"outcome": outcome, "outcome_text": outcome_text,
		"risk_at_start": risk_at_start, "start_event_id": start_event_id,
		"end_event_id": end_event_id
	}


static func from_dict(d: Dictionary) -> RevoltState:
	var r: RevoltState = RevoltState.new()
	r.id = int(d.get("id", 0))
	r.parent_civ = int(d.get("parent_civ", -1))
	r.rebel_civ = int(d.get("rebel_civ", -1))
	r.war_id = int(d.get("war_id", 0))
	r.cause = str(d.get("cause", "autonomy"))
	r.cause_label = str(d.get("cause_label", ""))
	r.trigger = str(d.get("trigger", ""))
	r.leader_id = int(d.get("leader_id", -1))
	r.region_ids.clear()
	for rid: Variant in d.get("region_ids", []):
		r.region_ids.append(int(rid))
	r.seed_settlement_id = int(d.get("seed_settlement_id", -1))
	r.capital_settlement_id = int(d.get("capital_settlement_id", -1))
	r.parent_capital_id = int(d.get("parent_capital_id", -1))
	r.start_year = int(d.get("start_year", 1))
	r.start_month = int(d.get("start_month", 0))
	r.end_year = int(d.get("end_year", 0))
	r.end_month = int(d.get("end_month", 0))
	r.status = str(d.get("status", "active"))
	r.outcome = str(d.get("outcome", ""))
	r.outcome_text = str(d.get("outcome_text", ""))
	r.risk_at_start = float(d.get("risk_at_start", 0.0))
	r.start_event_id = int(d.get("start_event_id", 0))
	r.end_event_id = int(d.get("end_event_id", 0))
	return r
