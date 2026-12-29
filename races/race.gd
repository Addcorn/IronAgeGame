class_name Race
extends RefCounted
# One race, as read from its JSON file (see RACE_GUIDE.md). Anything a file
# leaves out keeps the value it has here, which is that of an ordinary human.

const KINDS := ["independent", "parasitic", "symbiotic"]
const TERRAINS := ["plains", "hills", "coast", "forest", "island"]
const SKILLS := ["farming", "fishing", "mining", "crafting", "trading", "fighting", "sailing"]

var name := "Human"
var plural := "Humans"
var description := ""
var folder := "res://races"  # where the file was found
var colour := Color("d9a066")

var kind := "independent"
var nature := ""
var needs_other_race := false
var rises_into := ""

var sexes: Array = ["male", "female"]
var slave_share: Array = []  # [least, most] of a town that is enslaved; empty = as usual
var cavalry := "normal"      # "always" (they are their own mounts), "never", or "normal"
var military_dimorphism := 0.0  # per cent less effective a female fighter is than a male
var lifespan := 55.0
var adult_age := 16
var births_per_1000 := 31.2
var movement_speed := 1.0
var diet := {"Grain": 4.0, "Pulses": 0.3, "Olive oil": 0.25, "Wine": 1.5, "Meat and cheese": 0.25}
var goods: Array = []
var skills := {}

var homeland: Array = []
var share_of_world := 0.0
var merchants := 1.0
var slaves := 1.0
var enclave_chance := 0.0
var enclave_share := 0.0

var relations := {}
var male_names: Array = []
var female_names: Array = []
var houses: Array = []
var portraits := {}
var _sheet: Texture2D
var _sheet_tried := false

# Food eaten by one of them each week, in kg (wine isn't counted).
func food_kg() -> float:
	var kg := 0.0
	for item in diet:
		if item != "Wine":
			kg += diet[item]
	return kg

# Net growth a year, per 1000 people, when well fed.
func growth_per_1000() -> float:
	return births_per_1000 - 1000.0 / lifespan

func can_form_households() -> bool:
	return "male" in sexes and "female" in sexes and not needs_other_race

# The picture for someone of this sex and age, or null if there is no sheet.
# Sheets have a column for each age and, for each sex in turn, a row per look.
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
