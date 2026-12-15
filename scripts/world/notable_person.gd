class_name NotablePerson
extends RefCounted
## A named individual whose traits, skills, and choices affect the simulation.
## Roles: ruler, governor, scholar, merchant, magistrate.

var id: int = 0
var name: String = ""
var role: String = "ruler"
var age: int = 40
var traits: Array[String] = []
var skills: Dictionary = {"statecraft": 0.5, "martial": 0.5, "learning": 0.5, "charm": 0.5}
var background: String = ""
var history: Array[String] = []
var dynasty: String = ""
var alive: bool = true


func skill(key: String) -> float:
	return clampf(float(skills.get(key, 0.5)), 0.0, 1.0)


func trait_names() -> String:
	var out: Array[String] = []
	for t: String in traits:
		out.append(GameData.trait_name(t))
	return ", ".join(out)


func role_display() -> String:
	var names: Dictionary = {
		"ruler": "Ruler", "governor": "Governor", "scholar": "Court Scholar",
		"merchant": "Merchant Prince", "magistrate": "Magistrate"
	}
	return str(names.get(role, role.capitalize()))


func add_history(entry: String) -> void:
	history.append(entry)
	if history.size() > 12:
		history.pop_front()


func to_dict() -> Dictionary:
	return {
		"id": id, "name": name, "role": role, "age": age, "traits": traits.duplicate(),
		"skills": skills.duplicate(true), "background": background,
		"history": history.duplicate(), "dynasty": dynasty, "alive": alive
	}


static func from_dict(d: Dictionary) -> NotablePerson:
	var n: NotablePerson = NotablePerson.new()
	n.id = int(d.get("id", 0))
	n.name = str(d.get("name", "Unknown"))
	n.role = str(d.get("role", "ruler"))
	n.age = int(d.get("age", 40))
	n.traits.clear()
	for t: Variant in d.get("traits", []):
		n.traits.append(str(t))
	n.skills.clear()
	for k: Variant in d.get("skills", {}):
		n.skills[str(k)] = float(d["skills"][k])
	n.background = str(d.get("background", ""))
	n.history.clear()
	for h: Variant in d.get("history", []):
		n.history.append(str(h))
	n.dynasty = str(d.get("dynasty", ""))
	n.alive = bool(d.get("alive", true))
	return n
