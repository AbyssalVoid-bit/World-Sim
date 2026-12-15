class_name TradeRouteState
extends RefCounted
## A recurring exchange of goods between two settlements. Routes are rebuilt
## from actual monthly trade flows, so they appear and vanish with real trade.

var id: int = 0
var a_settlement: int = 0
var b_settlement: int = 0
var a_civ: int = -1
var b_civ: int = -1
var volume: float = 0.0
var value: float = 0.0
var goods: Dictionary = {}
var active: bool = true
var created_year: int = 1
var last_year: int = 1


func display_pair(world: WorldState) -> String:
	var a: SettlementState = world.settlement(a_settlement)
	var b: SettlementState = world.settlement(b_settlement)
	var an: String = a.name if a != null else "Lost settlement"
	var bn: String = b.name if b != null else "Lost settlement"
	return "%s ↔ %s" % [an, bn]


func to_dict() -> Dictionary:
	return {
		"id": id, "a_settlement": a_settlement, "b_settlement": b_settlement,
		"a_civ": a_civ, "b_civ": b_civ, "volume": volume, "value": value,
		"goods": goods.duplicate(true), "active": active,
		"created_year": created_year, "last_year": last_year
	}


static func from_dict(d: Dictionary) -> TradeRouteState:
	var r: TradeRouteState = TradeRouteState.new()
	r.id = int(d.get("id", 0))
	r.a_settlement = int(d.get("a_settlement", 0))
	r.b_settlement = int(d.get("b_settlement", 0))
	r.a_civ = int(d.get("a_civ", -1))
	r.b_civ = int(d.get("b_civ", -1))
	r.volume = float(d.get("volume", 0.0))
	r.value = float(d.get("value", 0.0))
	for k: Variant in d.get("goods", {}):
		r.goods[str(k)] = float(d["goods"][k])
	r.active = bool(d.get("active", true))
	r.created_year = int(d.get("created_year", 1))
	r.last_year = int(d.get("last_year", 1))
	return r
