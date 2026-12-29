class_name Traits
extends RefCounted
## The common list of character traits, in opposite pairs. A person never has
## both of a pair. Mechanics can test for a tag with person.has_trait().

## name -> [opposite, what it means]
const ALL := {
	"Kind": ["Cruel", "Feels for others and acts on it."],
	"Cruel": ["Kind", "Takes no notice of suffering, or enjoys causing it."],
	"Generous": ["Greedy", "Gives freely of money and time."],
	"Greedy": ["Generous", "Always wants more, and remembers what is owed."],
	"Intelligent": ["Dull", "Quick to understand and to plan."],
	"Dull": ["Intelligent", "Slow to grasp new things."],
	"Brave": ["Cowardly", "Stands firm in danger."],
	"Cowardly": ["Brave", "Looks for the way out first."],
	"Honest": ["Deceitful", "Says what is so, even at a cost."],
	"Deceitful": ["Honest", "Lies easily and well."],
	"Ambitious": ["Content", "Means to rise, whoever stands in the way."],
	"Content": ["Ambitious", "Happy with what they have."],
	"Patient": ["Wrathful", "Waits for the right moment."],
	"Wrathful": ["Patient", "Quick to anger and slow to forgive."],
	"Pious": ["Sceptical", "Keeps every rite and reads every sign."],
	"Sceptical": ["Pious", "Doubts what priests and omens say."],
	"Diligent": ["Lazy", "Works until the thing is done."],
	"Lazy": ["Diligent", "Leaves to others whatever can be left."],
	"Charming": ["Blunt", "Wins people over without seeming to try."],
	"Blunt": ["Charming", "Speaks without softening anything."],
	"Cautious": ["Reckless", "Weighs every risk."],
	"Reckless": ["Cautious", "Acts first and counts the cost later."],
	"Humble": ["Proud", "Claims little for themselves."],
	"Proud": ["Humble", "Will not bend, or forget a slight."],
}

## Picks some traits at random, never both of an opposite pair.
static func pick(rng: RandomNumberGenerator, count: int) -> Array[String]:
	var found: Array[String] = []
	var names := ALL.keys()
	while found.size() < count:
		var name: String = names[rng.randi() % names.size()]
		if name not in found and ALL[name][0] not in found:
			found.append(name)
	return found

## What a trait means, or "" if unknown.
static func meaning(name: String) -> String:
	return ALL.get(name, ["", ""])[1]
