class_name Race
extends RefCounted
## One race, as read from its JSON file (see RACE_GUIDE.md). Anything a file
## leaves out keeps the value it has here, which is that of an ordinary human.

## The ways a race can live.
const KINDS := ["independent", "parasitic", "symbiotic"]
## Homeland kinds a race file may name.
const TERRAINS := ["plains", "hills", "coast", "forest", "island"]
## Skills a race file may rate.
const SKILLS := ["farming", "fishing", "mining", "crafting", "trading", "fighting", "sailing"]

## Race name.
var name := "Human"
## Name for more than one.
var plural := "Humans"
## Text shown about the race.
var description := ""
var folder := "res://races"  ## where the file was found
## Colour on the races map.
var colour := Color("d9a066")

## One of KINDS.
var kind := "independent"
## Extra text on how a dependent race lives.
var nature := ""
## True if it can only live alongside another race.
var needs_other_race := false
## Name of the race it can grow into, if any.
var rises_into := ""

## Sexes the race has.
var sexes: Array = ["male", "female"]
var slave_share: Array = []  ## [least, most] of a town that is enslaved; empty = as usual
var cavalry := "normal"      ## "always" (they are their own mounts), "never", or "normal"
var military_dimorphism := 0.0  ## per cent less effective a female fighter is than a male
## Years a healthy adult can expect to live.
var lifespan := 55.0
## Age of adulthood.
var adult_age := 16
## Births a year for each 1,000 people.
var births_per_1000 := 31.2
## Walking speed, next to a human.
var movement_speed := 1.0
## Food and drink each person gets through in a week.
var diet := {"Grain": 4.0, "Pulses": 0.3, "Olive oil": 0.25, "Wine": 1.5, "Meat and cheese": 0.25}
## Goods the race is known for.
var goods: Array = []
## Skill name to rating.
var skills := {}

## Terrain kinds where it founds its towns.
var homeland: Array = []
## Share of the world's realms it aims to hold.
var share_of_world := 0.0
## How often it turns up as merchants abroad.
var merchants := 1.0
## How often it turns up as slaves abroad.
var slaves := 1.0
## Chance that a foreign town holds a small community of them.
var enclave_chance := 0.0
## Share of that town's people they make up.
var enclave_share := 0.0

## Feeling towards other races, by name.
var relations := {}
## Names for men.
var male_names: Array = []
## Names for women.
var female_names: Array = []
## Names for families.
var houses: Array = []
## Description of the portrait sheet.
var portraits := {}
## The loaded portrait sheet.
var _sheet: Texture2D
## Set once loading the sheet has been tried.
var _sheet_tried := false

## Food eaten by one of them each week, in kg (wine isn't counted).
func food_kg() -> float:
	if _kg < 0.0:  # asked for every group of people every week
		_kg = 0.0
		for item in diet:
			if item != "Wine":
				_kg += diet[item]
	return _kg

## Worked out the first time food_kg() is asked for; -1 until then.
var _kg := -1.0

## Net growth a year, per 1000 people, when well fed.
func growth_per_1000() -> float:
	return births_per_1000 - 1000.0 / lifespan

## Whether the race can form families of its own.
func can_form_households() -> bool:
	return "male" in sexes and "female" in sexes and not needs_other_race

## The picture for someone of this sex and age, or null if there is no sheet.
## Sheets have a column for each age and, for each sex in turn, a row per look.
func portrait(female: bool, age: int, which: int) -> Texture2D:
	var sheet := _portrait_sheet()
	if sheet == null:
		return null
	var cell: Array = portraits.get("cell", [128, 128])
	var variants := maxi(int(portraits.get("variants", 1)), 1)
	var sex := maxi(sexes.find("female" if female else "male"), 0)
	var column := 0 if age < adult_age else (2 if age >= lifespan * 0.75 else 1)
	var row := sex * variants + posmod(which, variants)
	var piece := AtlasTexture.new()
	piece.atlas = sheet
	piece.region = Rect2(column * cell[0], row * cell[1], cell[0], cell[1])
	return piece

## Loads the portrait sheet the first time it is wanted.
func _portrait_sheet() -> Texture2D:
	if _sheet_tried or not portraits.has("sheet"):
		return _sheet
	_sheet_tried = true
	var path := folder.path_join(portraits.sheet)
	if path.begins_with("res://"):
		if ResourceLoader.exists(path):
			_sheet = load(path)
	elif FileAccess.file_exists(path):
		var image := Image.load_from_file(path)
		if image != null:
			_sheet = ImageTexture.create_from_image(image)
	return _sheet
