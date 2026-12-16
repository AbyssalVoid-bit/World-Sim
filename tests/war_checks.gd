extends RefCounted
## Test-only helpers for checking that war causes describe pro-war motives.
## These live outside the simulation so production code never carries review
## scaffolding.

const WAR_CAUSE_BANNED: Array[String] = [
	"unpopular at home", "war weariness", "weighs on the realm", "recent wars with",
]


static func penalty_cause_fragments(causes: Array) -> Array[String]:
	var found: Array[String] = []
	for raw: Variant in causes:
		var text: String = str(raw).to_lower()
		for phrase: String in WAR_CAUSE_BANNED:
			if text.contains(phrase) and not found.has(phrase):
				found.append(phrase)
	return found
