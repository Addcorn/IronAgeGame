class_name Advice
extends RefCounted
## What an advisor may say, and the checking of what it did say. An advisor only
## picks aims from this list, naming things that are in the report it was given;
## it never moves a unit or changes a number. Whatever comes back that doesn't
## fit is dropped, so a confused or hostile reply can't break the game.

## kind -> [what "target" must name, what it means]
const KINDS := {
	"found_colony": ["site", "Plant a colony at one of the colony_sites"],
	"secure_material": ["material", "Get a supply of a raw material"],
	"build_food_reserve": ["none", "Store enough food to ride out bad harvests"],
	"open_trade": ["neighbour", "Set up trade with a neighbour"],
	"court_ally": ["neighbour", "Win a neighbour's friendship"],
	"make_vassal": ["neighbour", "Bring a neighbour under this city"],
	"guard_against": ["neighbour", "Prepare to defend against a neighbour"],
}
## Resources an advisor may ask a city to secure.
const MATERIALS := ["timber", "fish", "shellfish", "grapes", "stone", "marble", "iron",
	"copper", "tin", "silver", "gold", "salt"]
const MOST := 3  ## objectives at a time

## The shape of a reply, as a JSON schema.
static func schema() -> Dictionary:
	return {"type": "object", "additionalProperties": false, "required": ["assessment", "objectives"],
		"properties": {
			"assessment": {"type": "string"},
			"objectives": {"type": "array", "items": {
				"type": "object", "additionalProperties": false,
				"required": ["type", "target", "priority", "reason"],
				"properties": {
					"type": {"type": "string", "enum": KINDS.keys()},
					"target": {"type": "string"},
					"priority": {"type": "integer", "enum": [1, 2, 3]},
					"reason": {"type": "string"},
				}}},
		}}

## The JSON object inside some text, which may have chat around it. {} if none.
static func parse(text: String) -> Dictionary:
	var first := text.find("{")
	var last := text.rfind("}")
	if first < 0 or last < first:
		return {}
	var data: Variant = JSON.parse_string(text.substr(first, last - first + 1))
	return data if data is Dictionary else {}

## {"assessment", "objectives", "dropped": [why each bad one was refused]}
static func check(reply: Dictionary, report: Dictionary) -> Dictionary:
	var names := {"site": [], "neighbour": [], "material": MATERIALS, "none": [""]}
	for site: Dictionary in report.colony_sites:
		names.site.append(site.id)
	for other: Dictionary in report.neighbours:
		names.neighbour.append(other.name)
	var kept := []
	var dropped := PackedStringArray()
	var wanted: Variant = reply.get("objectives", [])
	for item: Variant in (wanted if wanted is Array else []):
		if not (item is Dictionary and item.get("type") is String and KINDS.has(item.type)):
			dropped.append("an objective of no known kind")
			continue
		var needs: String = KINDS[item.type][0]
		var target := str(item.get("target", "")) if needs != "none" else ""
		if target not in names[needs]:
			dropped.append('%s: there is no %s called "%s"' % [item.type, needs, target.left(40)])
		elif kept.any(func(k: Dictionary) -> bool: return k.type == item.type and k.target == target):
			dropped.append(item.type + " was given twice")
		else:
			var priority: Variant = item.get("priority", 2)
			kept.append({"type": item.type, "target": target,
				"priority": clampi(int(priority) if priority is float or priority is int else 2, 1, 3),
				"reason": str(item.get("reason", "")).left(300)})
	kept.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.priority < b.priority)
	return {"assessment": str(reply.get("assessment", "")).left(600),
		"objectives": kept.slice(0, MOST), "dropped": dropped}
