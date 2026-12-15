class_name NotableFactory
extends RefCounted
## Creates rulers, governors, and court notables with traits and skills that
## feed directly into simulation modifiers and AI priorities.

const TRAIT_IDS: Array[String] = ["ambitious", "scholarly", "diplomatic", "martial", "just", "greedy", "pious", "cautious", "reckless", "charismatic", "ailing", "pragmatic"]


static func _next_id(world: WorldState) -> int:
	var nid: int = world.next_notable_id
	world.next_notable_id += 1
	return nid


static func ruler(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator, inherited: bool = false, predecessor: NotablePerson = null, role: String = "ruler") -> NotablePerson:
	var n: NotablePerson = NotablePerson.new()
	n.id = _next_id(world)
	n.role = role
	n.dynasty = predecessor.dynasty if (inherited and predecessor != null) else NameGen.dynasty_name(civ.culture_id, rng)
	n.age = rng.randi_range(22, 50) if not inherited else rng.randi_range(24, 40)
	n.name = NameGen.person_name(civ.culture_id, rng, n.dynasty)
	if inherited and rng.randf() < 0.5:
		# Keep the family name recognizable by reusing the first name of a parent.
		var first: String = predecessor.name.split(" ")[0]
		n.name = first + " " + n.dynasty
	# Traits: pick distinct traits, at most 3.
	var pool: Array[String] = TRAIT_IDS.duplicate()
	RngStreams.shuffle(rng, pool)
	var trait_count: int = 3 if rng.randf() < 0.55 else 2
	for i: int in range(trait_count):
		n.traits.append(pool[i])
	if rng.randf() < 0.15 and not n.traits.has("ailing"):
		n.traits.append("ailing")
	if n.age > 58 and not n.traits.has("ailing") and rng.randf() < 0.4:
		n.traits.append("ailing")
	# Skills with role tendencies.
	n.skills = {
		"statecraft": clampf(rng.randf_range(0.25, 0.9), 0.05, 0.98),
		"martial": clampf(rng.randf_range(0.2, 0.9), 0.05, 0.98),
		"learning": clampf(rng.randf_range(0.2, 0.9), 0.05, 0.98),
		"charm": clampf(rng.randf_range(0.2, 0.9), 0.05, 0.98)
	}
	if n.traits.has("martial"):
		n.skills["martial"] = minf(0.98, float(n.skills["martial"]) + 0.15)
	if n.traits.has("scholarly"):
		n.skills["learning"] = minf(0.98, float(n.skills["learning"]) + 0.15)
	if n.traits.has("diplomatic") or n.traits.has("charismatic"):
		n.skills["charm"] = minf(0.98, float(n.skills["charm"]) + 0.12)
	if n.traits.has("pragmatic") or n.traits.has("ambitious"):
		n.skills["statecraft"] = minf(0.98, float(n.skills["statecraft"]) + 0.1)
	n.background = str(GameData.backgrounds[rng.randi_range(0, maxi(GameData.backgrounds.size() - 1, 0))]) if not GameData.backgrounds.is_empty() else "Came to power in a time of change."
	n.history.append("Year %d — Took office as %s." % [world.year, civ.ruler_title() if role == "ruler" else role.capitalize()])
	return n


static func governor(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator) -> NotablePerson:
	var n: NotablePerson = NotablePerson.new()
	n.id = _next_id(world)
	n.role = "governor"
	n.dynasty = NameGen.dynasty_name(civ.culture_id, rng)
	n.age = rng.randi_range(28, 56)
	n.name = NameGen.person_name(civ.culture_id, rng, n.dynasty)
	var pool: Array[String] = ["pragmatic", "just", "greedy", "ambitious", "cautious", "charismatic", "scholarly", "diplomatic"]
	RngStreams.shuffle(rng, pool)
	n.traits.append(pool[0])
	if rng.randf() < 0.5:
		n.traits.append(pool[1])
	n.skills = {
		"statecraft": clampf(rng.randf_range(0.35, 0.92), 0.1, 0.98),
		"martial": rng.randf_range(0.15, 0.6),
		"learning": rng.randf_range(0.2, 0.75),
		"charm": rng.randf_range(0.25, 0.8)
	}
	n.background = "Appointed to keep order, collect dues, and speak for the settlement."
	return n


static func courtier(world: WorldState, civ: CivilizationState, rng: RandomNumberGenerator, role: String) -> NotablePerson:
	var n: NotablePerson = NotablePerson.new()
	n.id = _next_id(world)
	n.role = role
	n.dynasty = NameGen.dynasty_name(civ.culture_id, rng)
	n.age = rng.randi_range(25, 62)
	n.name = NameGen.person_name(civ.culture_id, rng, "")
	var pool: Array[String] = []
	if role == "scholar":
		pool = ["scholarly", "pious", "pragmatic", "cautious", "diplomatic", "charismatic"]
		n.skills = {"statecraft": rng.randf_range(0.2, 0.65), "martial": rng.randf_range(0.05, 0.35), "learning": clampf(rng.randf_range(0.55, 0.96), 0.1, 0.99), "charm": rng.randf_range(0.2, 0.7)}
	elif role == "merchant":
		pool = ["greedy", "diplomatic", "pragmatic", "ambitious", "cautious", "charismatic"]
		n.skills = {"statecraft": clampf(rng.randf_range(0.5, 0.94), 0.1, 0.99), "martial": rng.randf_range(0.05, 0.4), "learning": rng.randf_range(0.25, 0.7), "charm": rng.randf_range(0.35, 0.85)}
	else:
		pool = ["just", "pragmatic", "ambitious", "cautious", "greedy"]
		n.skills = {"statecraft": clampf(rng.randf_range(0.45, 0.9), 0.1, 0.99), "martial": rng.randf_range(0.15, 0.55), "learning": rng.randf_range(0.3, 0.75), "charm": rng.randf_range(0.25, 0.75)}
	RngStreams.shuffle(rng, pool)
	n.traits.append(pool[0])
	if rng.randf() < 0.45:
		n.traits.append(pool[1])
	n.background = {
		"scholar": "Keeper of chronicles and patient reader of old charts.",
		"merchant": "Runs trading houses in three towns and knows the price of everything.",
		"magistrate": "Hears disputes and remembers who paid whom."
	}.get(role, "")
	return n
