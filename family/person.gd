class_name Person
extends RefCounted
## One named person.

## Body builds used in descriptions.
const BUILDS := ["Tall and lean", "Short and sturdy", "Broad-shouldered", "Slight", "Of middling height",
	"Long-limbed", "Heavy-set", "Wiry"]
## Hair colours used in descriptions.
const HAIR := ["black", "dark brown", "chestnut", "auburn", "fair", "dark, curling"]
## Eye colours used in descriptions.
const EYES := ["brown", "hazel", "grey", "green", "blue", "dark"]
## The feature that marks each non-human race in a description.
const RACE_LOOK := {"Centaur": "a bay coat", "Goblin": "sallow green skin", "Minotaur": "curving horns",
	"Triton": "a faint sheen of scales"}

## Given name.
var name: String
## True for women and girls.
var female := false
var born := 0  ## week of birth on the game clock; negative for before the start
## Race name.
var race := "Human"
## Character traits, from Traits.ALL.
var traits: Array[String] = []
var parents: Array = []   ## their names, where known
var spouse: Person        ## a grown child's husband or wife, living with the house
var look := ""            ## sprite code, where inherited; see Looks

## Makes a person with a name, sex and birth week.
func _init(p_name := "", p_female := false, p_born := 0) -> void:
	name = p_name
	female = p_female
	born = p_born

## Age in whole years.
func age(week: int) -> int:
	return floori((week - born) / 52.0)

## Whether they have this trait.
func has_trait(tag: String) -> bool:
	return tag in traits

## Gives a new person their character; the same person always gets the same.
func give_traits(salt: Variant, week: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([salt, name, born, "traits"])
	traits = Traits.pick(rng, 1 if age(week) < Races.named(race).adult_age else rng.randi_range(2, 3))

## A few plain words about how they look and what they are like.
func description(week: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([name, born, "looks"])
	var hair: String = HAIR[rng.randi() % HAIR.size()]
	if age(week) > Races.named(race).lifespan * 0.9:
		hair = "white"
	var eyes: String = EYES[rng.randi() % EYES.size()]
	var build: String = BUILDS[rng.randi() % BUILDS.size()]
	var extra: String = RACE_LOOK.get(race, "")
	var seen := Looks.words(self, age(week))  # agree with their picture
	if seen.hair != "":
		hair = seen.hair
	if seen.eyes != "":
		eyes = seen.eyes
		extra = seen.also
	var head := "%s hair, " % hair if Looks.named(self, "hair_colour") != "" or code_free() else ""
	var text := "%s, with %s%s eyes%s." % [build, head, eyes, ", and " + extra if extra != "" else ""]
	if age(week) < Races.named(race).adult_age:
		text = "A child with %s%s eyes." % [head.replace(", ", " and "), eyes]
	if not traits.is_empty():
		var said := PackedStringArray(traits.map(func(t: String) -> String: return t.to_lower()))
		var last := said[said.size() - 1]
		said.remove_at(said.size() - 1)
		text += " Known as %s." % (last if said.is_empty() else ", ".join(said) + " and " + last)
	return text

## True for a race without sprites, whose looks are only words.
func code_free() -> bool:
	return not RaceSprites.has(race)

## The person as plain data for saving.
func to_data() -> Array:
	return [name, female, born, race, traits, parents, spouse.to_data() if spouse != null else null, look]

## Rebuilds a person from saved data.
static func from_data(data: Array) -> Person:
	var person := Person.new(data[0], data[1], int(data[2]))
	if data.size() > 3:  # older saves have no races
		person.race = data[3]
	if data.size() > 4:
		person.traits.assign(data[4])
		person.parents = data[5]
		if data[6] != null:
			person.spouse = Person.from_data(data[6])
		if data.size() > 7:
			person.look = data[7]
	else:
		person.give_traits("old", Config.START_WEEK)
	return person
