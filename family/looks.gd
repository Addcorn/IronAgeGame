class_name Looks
extends RefCounted
## How a person looks, as a sprite code for their race (see races/sprites).
## Body and features stay with them for life; clothes follow their role and age.

## Features a child can take after a parent.
const INHERITED := ["skin", "hair_colour", "eyes", "coat", "fur", "fins", "horn_colour",
	"ears", "crest", "ear_fins", "horns", "markings"]

## What people of each race wear, by role. Roles not listed dress as "everyday".
const CLOTHES := {
	"Human": {"male": ["Tunic", "Toga"], "female": ["Long robe", "Toga", "Tunic"],
		"ruler": ["Toga"], "ruler_female": ["Long robe"], "soldier": ["Bronze cuirass", "Linen armour"]},
	"Goblin": {"male": ["Rags", "Patched tunic", "Leather jerkin", "Fur vest"],
		"female": ["Patched tunic", "Rags", "Leather jerkin"], "ruler": ["Hooded cloak", "Fur vest"],
		"soldier": ["Leather jerkin"]},
	"Triton": {"male": ["Kelp wrap", "Scale kilt", "Tunic"], "female": ["Tunic", "Kelp wrap"],
		"ruler": ["Finned cloak"], "soldier": ["Scale armour"]},
	"Centaur": {"male": ["Baldric", "Tunic", "Fur vest"], "female": ["Tunic", "Fur vest"],
		"ruler": ["Cloak"], "soldier": ["Bronze cuirass"]},
	"Minotaur": {"male": ["Loincloth", "Chiton"], "female": ["Chiton"],
		"ruler": ["Cloak"], "soldier": ["Bronze cuirass", "War skirt"]},
}
## Other things worn: trait -> everyday, ruler, priest and soldier choices.
const EXTRAS := {
	"headwear": {"everyday": ["None", "None", "None", "Headband"], "ruler": ["Laurel", "Feathered band"],
		"priest": ["Laurel", "Headband", "Feathered band"], "soldier": ["Crested helmet", "Pot helmet"]},
	"gear": {"everyday": ["None", "None", "Satchel", "Coin pouches"], "ruler": ["None"],
		"soldier": ["Round shield", "Oval shield", "Turtle shield", "Scrap armour"]},
	"jewellery": {"everyday": ["None", "None", "Ear hoops", "Pearl necklace"], "ruler": ["Circlet", "Nose ring"],
		"soldier": ["None"]},
	"armour": {"everyday": ["None"], "ruler": ["Gold bands"], "soldier": ["Bronze plate"]},
	"barding": {"everyday": ["None", "None", "Blanket", "Saddlebags"], "ruler": ["Blanket"],
		"soldier": ["Bronze barding"]},
}

## The code a person was born with.
static func code(person: Person) -> String:
	if person.look != "":
		return person.look
	if not RaceSprites.has(person.race):
		return ""
	var seed_of := hash([person.name, person.born])
	var out := RaceSprites.code_for(person.race, seed_of, person.female)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_of
	# Nobody is born grey-haired; age brings that.
	return _choose(person.race, out, "hair_colour", ["Umber", "Jet", "Rust", "Straw"], rng)

## Gives a child their parents' colouring and features.
static func inherit(child: Person, parents: Array) -> void:
	if not RaceSprites.has(child.race):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([child.name, child.born, "family"])
	var own := code(child)
	var traits := RaceSprites.traits(child.race)
	var like := parents.filter(func(p: Variant) -> bool: return p != null and p.race == child.race)
	for i in traits.size():
		if traits[i].name in INHERITED and not like.is_empty():
			own[i] = code(like[rng.randi() % like.size()])[i]
	child.look = own

## Whether their house's offices change how they dress.
static func role_of(person: Person, house: Family, game: TerrainGame) -> String:
	if game.household == null or house != game.family:
		return ""
	var found := ""
	for office: String in game.household.posts:
		if game.household.posts[office].person == person.name:
			if office == Offices.HEAD:
				return "ruler"
			if office == Offices.PRIEST:
				found = "priest"
			elif office == "Strategos":
				return "soldier"
	return found

## The sprite to show: {"texture", "scale"}, or nothing for a race without one.
## "role" is "", "ruler", "priest" or "soldier".
static func picture(person: Person, age: int, role := "") -> Dictionary:
	if not RaceSprites.has(person.race):
		return {}
	var race := Races.named(person.race)
	var child := age < race.adult_age
	if child:
		role = ""
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person.name, person.born, "dress", role])
	var out := code(person)

	var clothes: Dictionary = CLOTHES.get(person.race, {})
	var sex := "female" if person.female else "male"
	var wear: Array = clothes.get(sex, [])
	if role == "soldier":
		wear = clothes.get("soldier", wear)
	elif role in ["ruler", "priest"]:
		wear = clothes.get("ruler_female", clothes.get("ruler", wear)) if person.female else clothes.get("ruler", wear)
	out = _choose(person.race, out, "clothing", wear, rng)
	for extra: String in EXTRAS:
		var choices: Dictionary = EXTRAS[extra]
		out = _choose(person.race, out, extra, ["None"] if child else choices.get(role, choices.everyday), rng)
	if child:
		out = _choose(person.race, out, "beard", ["None"], rng)
	elif age < race.adult_age + 6:
		out = _choose(person.race, out, "beard", ["None", "Stubble"], rng)
	if age >= race.lifespan * GREY_AT:
		out = _choose(person.race, out, "hair_colour", ["Ash"], rng)

	var share := float(age) / maxf(race.adult_age, 1.0)
	return {"texture": RaceSprites.texture(person.race, out, role != "soldier"),
		"scale": 1.0 if not child else (0.75 if share >= 0.4 else 0.5)}

## Picks one of the named options the race has for a trait, if it has the trait.
static func _choose(race: String, own: String, trait_name: String, wanted: Array,
		rng: RandomNumberGenerator) -> String:
	for t: Dictionary in RaceSprites.traits(race):
		if t.name != trait_name:
			continue
		var found := []
		for i in t.options.size():
			var option: Variant = t.options[i]
			var name: String = option if option is String else option.name
			for n in wanted.count(name):
				found.append(i)
		if not found.is_empty():
			return RaceSprites.with_trait(race, own, trait_name, found[rng.randi() % found.size()])
	return own

## Everyday words for the sprite sheets' hair colour names.
const HAIR_WORDS := {"Umber": "dark brown", "Jet": "black", "Rust": "auburn", "Straw": "fair", "Ash": "grey"}
## Everyday words for eye colour names.
const EYE_WORDS := {"pearl": "pale", "ember": "ember-red", "ice": "ice-blue", "venom": "yellow-green",
	"blind white": "white, sightless"}
## Everyday words for skin colour names.
const SKIN_WORDS := {"Moss": "moss-green", "Forest": "dark green", "Slate": "slate-grey", "Pale foam": "pale"}
const GREY_AT := 0.8  ## share of a lifespan

## The name of the option a person has for a trait, or "" if their race lacks it.
static func named(person: Person, trait_name: String) -> String:
	var own := code(person)
	var traits := RaceSprites.traits(person.race) if own != "" else []
	for i in traits.size():
		if traits[i].name == trait_name:
			var option: Variant = traits[i].options["0123456789abcdefghijklmnopqrstuvwxyz".find(own[i])]
			return option if option is String else option.name
	return ""

## Words for a description that agree with the picture: hair colour, eye colour
## and anything else worth saying. Empty where the sprite has no say.
static func words(person: Person, age: int) -> Dictionary:
	var hair: String = HAIR_WORDS.get(named(person, "hair_colour"), "")
	if hair != "" and age >= Races.named(person.race).lifespan * GREY_AT:
		hair = "grey"
	if named(person, "hair") == "Bald":
		hair = "no"
	var also := ""
	match person.race:
		"Centaur": also = "a %s coat" % named(person, "coat").to_lower()
		"Minotaur": also = "%s fur" % named(person, "fur").to_lower()
		"Goblin", "Triton": also = "%s skin" % SKIN_WORDS.get(named(person, "skin"), named(person, "skin").to_lower())
	return {"hair": hair, "eyes": EYE_WORDS.get(named(person, "eyes").to_lower(), named(person, "eyes").to_lower()), "also": also if named(person, "eyes") != "" else ""}
