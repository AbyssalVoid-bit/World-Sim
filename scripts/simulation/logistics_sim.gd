class_name LogisticsSim
extends RefCounted
## Physical trade logistics: freight capacity, route costs, in-transit shipments,
## trade pacts, local market prices and shortages. Goods move through real
## settlement inventories and arrive after a travel month.

const FREIGHT: Dictionary = {
	"base_capacity": 16.0, "infra_capacity": 0.45, "market_capacity": 12.0,
	"warehouse_capacity": 16.0, "trade_capacity_mod": 22.0, "tier_bonus": 6.0,
	"base_cost": 0.018, "distance_cost": 0.0045, "infra_discount": 0.00012,
	"min_cost": 0.008, "max_cost": 0.35,
	"route_capacity_distance": 0.025, "route_capacity_min": 0.35,
	"shipment_months": 1, "disruption_delay": 1,
	"pact_tariff_base": 0.06, "pact_tariff_min": 0.02, "pact_tariff_max": 0.10,
	"pact_quota_base": 80.0, "pact_quota_trade_cap": 60.0, "pact_quota_relation": 0.4,
	"pact_quota_min": 40.0, "pact_quota_max": 400.0,
	"disruption_storm": 0.35, "disruption_flood": 0.4, "disruption_drought": 0.15,
	"disruption_low_infra": 0.15, "disruption_trade_shock": 0.5,
	"local_price_floor": 0.75, "local_price_ceil": 1.5,
	"shortage_threshold": 0.55, "surplus_threshold": 1.6,
}
const FOOD_WEIGHTS: Dictionary = {"grain": 0.4, "vegetables": 0.2, "fruit": 0.08, "livestock": 0.17, "bread": 0.15}


static func freight_capacity_for(s: SettlementState, civ: CivilizationState = null) -> float:
	var f: Dictionary = FREIGHT
	var cap: float = float(f["base_capacity"]) + s.infrastructure * float(f["infra_capacity"])
	cap += float(s.buildings.get("market", 0)) * float(f["market_capacity"])
	cap += float(s.buildings.get("warehouse", 0)) * float(f["warehouse_capacity"])
	if s.tier in ["Town", "City", "Metropolis"]:
		cap += float(f["tier_bonus"])
	if civ != null:
		cap *= 1.0 + clampf(civ.modifier("trade_capacity"), -0.2, 1.0)
	return maxf(6.0, cap)


static func route_distance(world: WorldState, a: SettlementState, b: SettlementState) -> float:
	if a == null or b == null:
		return 0.0
	if a.region_id == b.region_id:
		return 0.5
	return float(world.hex_distance(a.region_id, b.region_id))


static func route_disruption(world: WorldState, a: SettlementState, b: SettlementState) -> float:
	if a == null or b == null:
		return 1.0
	if a.civ_id != b.civ_id:
		var ca: CivilizationState = world.civ(a.civ_id)
		var cb: CivilizationState = world.civ(b.civ_id)
		if ca == null or cb == null or not ca.alive or not cb.alive:
			return 1.0
		if world.at_war(ca.id, cb.id) or ca.embargoes.has(cb.id) or cb.embargoes.has(ca.id):
			return 1.0
	var f: Dictionary = FREIGHT
	var risk: float = 0.0
	for s: SettlementState in [a, b]:
		var r: RegionState = world.region(s.region_id)
		if r != null:
			if r.anomaly == "storm":
				risk = maxf(risk, float(f["disruption_storm"]) * r.anomaly_severity)
			elif r.anomaly == "flood":
				risk = maxf(risk, float(f["disruption_flood"]) * r.anomaly_severity)
			elif r.anomaly == "drought":
				risk = maxf(risk, float(f["disruption_drought"]) * r.anomaly_severity)
		if s.disruptions.has("trade"):
			var td: Dictionary = s.disruptions["trade"] if typeof(s.disruptions["trade"]) == TYPE_DICTIONARY else {}
			risk = maxf(risk, float(td.get("severity", 0.0)))
		if s.infrastructure < 20.0:
			risk = maxf(risk, float(f["disruption_low_infra"]))
	return clampf(risk, 0.0, 1.0)


static func route_capacity_for(world: WorldState, a: SettlementState, b: SettlementState) -> float:
	if a == null or b == null:
		return 0.0
	var ca: CivilizationState = world.civ(a.civ_id)
	var cb: CivilizationState = world.civ(b.civ_id)
	var cap_a: float = freight_capacity_for(a, ca)
	var cap_b: float = freight_capacity_for(b, cb)
	var dist: float = route_distance(world, a, b)
	var f: Dictionary = FREIGHT
	var dist_factor: float = clampf(1.25 - dist * float(f["route_capacity_distance"]), float(f["route_capacity_min"]), 1.0)
	var risk: float = route_disruption(world, a, b)
	return minf(cap_a, cap_b) * dist_factor * (1.0 - risk * 0.5)


static func freight_cost_for(world: WorldState, a: SettlementState, b: SettlementState) -> float:
	if a == null or b == null:
		return float(FREIGHT["max_cost"])
	var f: Dictionary = FREIGHT
	var dist: float = route_distance(world, a, b)
	var avg_infra: float = (a.infrastructure + b.infrastructure) * 0.5
	var cost: float = float(f["base_cost"]) + dist * float(f["distance_cost"]) - avg_infra * float(f["infra_discount"])
	cost = clampf(cost, float(f["min_cost"]), float(f["max_cost"]))
	return cost * (1.0 + route_disruption(world, a, b) * 0.8)


static func pact_key(a_civ: int, b_civ: int) -> String:
	return "%d:%d" % [mini(a_civ, b_civ), maxi(a_civ, b_civ)]


static func ensure_pact(world: WorldState, ca: CivilizationState, cb: CivilizationState) -> Dictionary:
	if ca == null or cb == null or ca.id == cb.id:
		return {}
	var key: String = pact_key(ca.id, cb.id)
	if world.trade_pacts.has(key):
		var existing: Variant = world.trade_pacts[key]
		if typeof(existing) == TYPE_DICTIONARY:
			return existing
	var f: Dictionary = FREIGHT
	var relation: float = (ca.relation_with(cb.id) + cb.relation_with(ca.id)) * 0.5
	var tariff: float = clampf(float(f["pact_tariff_base"]) - relation * 0.0004, float(f["pact_tariff_min"]), float(f["pact_tariff_max"]))
	var avg_tc: float = (ca.modifier("trade_capacity") + cb.modifier("trade_capacity")) * 0.5
	var quota: float = clampf(float(f["pact_quota_base"]) + avg_tc * float(f["pact_quota_trade_cap"]) + relation * float(f["pact_quota_relation"]), float(f["pact_quota_min"]), float(f["pact_quota_max"]))
	var pact: Dictionary = {
		"a": mini(ca.id, cb.id), "b": maxi(ca.id, cb.id),
		"tariff": snappedf(tariff, 0.001), "quota": snappedf(quota, 1.0),
		"signed_year": world.year, "active": true,
		"month_volume": 0.0, "month_value": 0.0,
		"total_volume": 0.0, "total_value": 0.0, "goods": {},
	}
	world.trade_pacts[key] = pact
	return pact


static func pact_for(world: WorldState, ca: CivilizationState, cb: CivilizationState) -> Dictionary:
	if ca == null or cb == null or ca.id == cb.id:
		return {}
	var key: String = pact_key(ca.id, cb.id)
	if world.trade_pacts.has(key) and typeof(world.trade_pacts[key]) == TYPE_DICTIONARY:
		return world.trade_pacts[key]
	return {}


static func refresh_pacts(world: WorldState) -> void:
	for key_var: Variant in world.trade_pacts:
		var pact: Variant = world.trade_pacts[key_var]
		if typeof(pact) != TYPE_DICTIONARY:
			continue
		var pd: Dictionary = pact
		var ca: CivilizationState = world.civ(int(pd.get("a", -1)))
		var cb: CivilizationState = world.civ(int(pd.get("b", -1)))
		var active: bool = ca != null and cb != null and ca.alive and cb.alive
		if active:
			active = ca.treaty_with(cb.id, "trade") and cb.treaty_with(ca.id, "trade")
			active = active and not ca.embargoes.has(cb.id) and not cb.embargoes.has(ca.id)
			active = active and not world.at_war(ca.id, cb.id)
		pd["active"] = active
		pd["month_volume"] = 0.0
		pd["month_value"] = 0.0


static func record_pact_trade(pact: Dictionary, good: String, qty: float, value: float) -> void:
	if pact.is_empty():
		return
	pact["month_volume"] = float(pact.get("month_volume", 0.0)) + qty
	pact["month_value"] = float(pact.get("month_value", 0.0)) + value
	pact["total_volume"] = float(pact.get("total_volume", 0.0)) + qty
	pact["total_value"] = float(pact.get("total_value", 0.0)) + value
	var goods: Dictionary = pact.get("goods", {}) if typeof(pact.get("goods")) == TYPE_DICTIONARY else {}
	goods[good] = float(goods.get(good, 0.0)) + qty
	pact["goods"] = goods


static func prepare_month(world: WorldState) -> void:
	process_shipments(world)
	# Pacts are created when a trade treaty is signed or inherited. Also close
	# any gap here so every live trade treaty has a pact before trade runs.
	for c: CivilizationState in world.civs:
		if not c.alive:
			continue
		for other_var: Variant in c.treaties.keys():
			var other_id: int = int(other_var)
			if other_id <= c.id or not c.treaty_with(other_id, "trade"):
				continue
			var other: CivilizationState = world.civ(other_id)
			if other != null and other.alive and other.treaty_with(c.id, "trade"):
				ensure_pact(world, c, other)
	refresh_pacts(world)
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var civ: CivilizationState = world.civ(s.civ_id)
		s.freight_capacity = freight_capacity_for(s, civ)
		s.freight_used = 0.0
		s.export_value = 0.0
		s.import_value = 0.0
		s.trade_volume = 0.0
		s.tariff_paid = 0.0
		s.tariff_income = 0.0
		s.freight_cost = 0.0
		s.exports_by_good.clear()
		s.imports_by_good.clear()
		s.trade_partners.clear()
		s.input_shortage_loss = 0.0


static func process_shipments(world: WorldState) -> void:
	if world.shipments.is_empty():
		return
	var kept: Array[Dictionary] = []
	for sh: Dictionary in world.shipments:
		sh["months_left"] = int(sh.get("months_left", 1)) - 1
		if int(sh["months_left"]) > 0:
			kept.append(sh)
			continue
		var buyer: SettlementState = world.settlement(int(sh.get("to", -1)))
		var good: String = str(sh.get("good", ""))
		var qty: float = float(sh.get("qty", 0.0))
		var buyer_civ: CivilizationState = world.civ(buyer.civ_id) if buyer != null else null
		var buyer_alive: bool = buyer != null and buyer.population >= 1.0 and buyer_civ != null and buyer_civ.alive
		if buyer != null and good != "":
			if buyer_alive and qty > 0.0:
				buyer.inventory[good] = float(buyer.inventory.get(good, 0.0)) + qty
			buyer.incoming[good] = maxf(0.0, float(buyer.incoming.get(good, 0.0)) - qty)
			if float(buyer.incoming[good]) <= 0.0001:
				buyer.incoming.erase(good)
		# If the buyer vanished while the shipment was in transit, the cargo is lost.
	world.shipments = kept


static func dispatch_shipment(world: WorldState, buyer: SettlementState, seller: SettlementState, good: String, qty: float, unit_price: float, tariff_rate: float, freight_cost: float, months: int) -> float:
	if buyer == null or seller == null or qty <= 0.0 or good == "":
		return 0.0
	var b_civ: CivilizationState = world.civ(buyer.civ_id)
	var s_civ: CivilizationState = world.civ(seller.civ_id)
	if b_civ == null or s_civ == null or not b_civ.alive or not s_civ.alive:
		return 0.0
	if buyer.population < 1.0 or seller.population < 1.0:
		return 0.0
	var cross: bool = buyer.civ_id != seller.civ_id
	var pact: Dictionary = {}
	var use_tariff: float = 0.0
	if cross:
		if b_civ.embargoes.has(s_civ.id) or s_civ.embargoes.has(b_civ.id) or world.at_war(b_civ.id, s_civ.id):
			return 0.0
		if not b_civ.treaty_with(s_civ.id, "trade") or not s_civ.treaty_with(b_civ.id, "trade"):
			return 0.0
		pact = pact_for(world, b_civ, s_civ)
		if pact.is_empty() or not bool(pact.get("active", false)):
			return 0.0
		var quota_left: float = float(pact.get("quota", 0.0)) - float(pact.get("month_volume", 0.0))
		if qty > quota_left + 0.02:
			return 0.0
		use_tariff = float(pact.get("tariff", tariff_rate))
	var cap_b: float = buyer.freight_capacity if buyer.freight_capacity > 0.01 else freight_capacity_for(buyer, b_civ)
	var cap_s: float = seller.freight_capacity if seller.freight_capacity > 0.01 else freight_capacity_for(seller, s_civ)
	if qty > minf(cap_b - buyer.freight_used, cap_s - seller.freight_used) + 0.02:
		return 0.0
	var have: float = float(seller.inventory.get(good, 0.0))
	if qty > have + 0.0001:
		return 0.0
	var cost: float = qty * unit_price
	var freight: float = qty * freight_cost
	var tariff: float = cost * use_tariff if cross else 0.0
	var total: float = cost + freight + tariff
	# If the buyer lacks gold, the seller accepts a credit sale for the gap.
	# No new money is created: buyer payment equals seller receipts plus tariff.
	var paid: float = minf(total, maxf(0.0, buyer.wealth))
	var shortfall: float = total - paid
	if shortfall > 0.001:
		tariff = minf(tariff, paid)
		seller.inventory[good] = maxf(0.0, have - qty)
		buyer.wealth = 0.0
	else:
		seller.inventory[good] = maxf(0.0, have - qty)
		buyer.wealth = maxf(0.0, buyer.wealth - total)
	seller.wealth += maxf(0.0, paid - tariff)
	buyer.import_value += total
	seller.export_value += cost
	buyer.trade_volume += qty
	seller.trade_volume += qty
	buyer.freight_used += qty
	seller.freight_used += qty
	buyer.freight_cost += freight
	buyer.tariff_paid += tariff
	buyer.imports_by_good[good] = float(buyer.imports_by_good.get(good, 0.0)) + qty
	seller.exports_by_good[good] = float(seller.exports_by_good.get(good, 0.0)) + qty
	var bstat: Dictionary = buyer.trade_partners.get(seller.id, {"volume": 0.0, "value": 0.0}) if typeof(buyer.trade_partners.get(seller.id)) == TYPE_DICTIONARY else {"volume": 0.0, "value": 0.0}
	bstat["volume"] = float(bstat.get("volume", 0.0)) + qty
	bstat["value"] = float(bstat.get("value", 0.0)) + total
	buyer.trade_partners[seller.id] = bstat
	var sstat: Dictionary = seller.trade_partners.get(buyer.id, {"volume": 0.0, "value": 0.0}) if typeof(seller.trade_partners.get(buyer.id)) == TYPE_DICTIONARY else {"volume": 0.0, "value": 0.0}
	sstat["volume"] = float(sstat.get("volume", 0.0)) + qty
	sstat["value"] = float(sstat.get("value", 0.0)) + cost + freight
	seller.trade_partners[buyer.id] = sstat
	buyer.incoming[good] = float(buyer.incoming.get(good, 0.0)) + qty
	if cross and tariff > 0.0:
		var bc: CivilizationState = b_civ
		var sc: CivilizationState = s_civ
		var bshare: float = tariff * 0.5
		var sshare: float = tariff - bshare
		if bc != null:
			bc.treasury += bshare
			bc.last_tariff_income += bshare
		if sc != null:
			sc.treasury += sshare
			sc.last_tariff_income += sshare
		buyer.tariff_income += bshare
		seller.tariff_income += sshare
	var shipment: Dictionary = {
		"id": world.next_shipment_id, "from": seller.id, "to": buyer.id,
		"good": good, "qty": qty, "value": cost, "freight": freight,
		"tariff": tariff, "months_left": maxi(1, months),
	}
	world.next_shipment_id += 1
	world.shipments.append(shipment)
	return total


static func update_local_prices(world: WorldState) -> void:
	var f: Dictionary = FREIGHT
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		var total_cost: float = 0.0
		var base_cost: float = 0.0
		for rid: String in GameData.resources:
			var base: float = float(GameData.resources[rid].get("base_price", 1.0))
			var global_p: float = float(world.prices.get(rid, base))
			var stock: float = float(s.inventory.get(rid, 0.0)) + float(s.incoming.get(rid, 0.0))
			var desired: float = maxf(1.0, s.population * 0.02)
			var coverage: float = stock / desired
			var factor: float = clampf(1.25 - 0.35 * coverage, float(f["local_price_floor"]), float(f["local_price_ceil"]))
			s.local_prices[rid] = snappedf(global_p * factor, 0.01)
			if FOOD_WEIGHTS.has(rid):
				var w: float = float(FOOD_WEIGHTS[rid])
				total_cost += float(s.local_prices[rid]) * w
				base_cost += base * w
		s.cost_of_living = clampf(total_cost / maxf(base_cost, 0.01), 0.5, 2.0)
		s.real_wage = clampf(s.avg_wage / maxf(s.cost_of_living * 0.5, 0.25), 0.0, 2.0)


static func update_market_signals(world: WorldState, targets_by_sid: Dictionary) -> void:
	var f: Dictionary = FREIGHT
	for s: SettlementState in world.settlements:
		if s.population < 1.0:
			continue
		s.market_shortages.clear()
		s.market_surpluses.clear()
		var tgt: Dictionary = targets_by_sid.get(s.id, {}) if typeof(targets_by_sid.get(s.id)) == TYPE_DICTIONARY else {}
		for rid: String in GameData.resources:
			var target: float = float(tgt.get(rid, 0.0))
			if target <= 0.05:
				continue
			var stock: float = float(s.inventory.get(rid, 0.0)) + float(s.incoming.get(rid, 0.0))
			var coverage: float = stock / target
			if coverage < float(f["shortage_threshold"]):
				s.market_shortages[rid] = clampf(1.0 - coverage / float(f["shortage_threshold"]), 0.0, 1.0)
			elif coverage > float(f["surplus_threshold"]):
				s.market_surpluses[rid] = clampf((coverage - float(f["surplus_threshold"])) / 1.4, 0.0, 1.0)
