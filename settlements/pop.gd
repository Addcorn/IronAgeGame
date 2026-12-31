class_name Pop
extends RefCounted
## A group of people in a settlement who share a class, culture, race and
## religion. Change them through SettlementManager so the screen hears about it.

## Social standing.
enum SocialClass { HIGH, MIDDLE, LOW, SLAVE, REFUGEE }
## Names of the classes, in the same order.
const CLASS_NAMES := ["High", "Middle", "Low", "Slave", "Refugee"]

## Add to these lists as the world grows.
const CULTURES := ["Hellenic", "Roman", "Etruscan", "Thracian", "Phoenician",
	"Celtic", "Illyrian", "Egyptian", "Germanic", "Nuragic", "Corsican", "Persian"]

## Their social class.
var social_class: SocialClass
var culture: String       ## one of CULTURES
var race: String          ## a race name (see races/)
var origin := ""          ## the city they came from, or empty if born here
var order := ""           ## a named group within the class (see ClassSystems)
var religion: String      ## a cult name from Religion.TREE
var number: int           ## people in this group
var satisfaction: float   ## 0 (ready to revolt) to 100 (content)

## Makes a group of people.
func _init(p_class := SocialClass.LOW, p_culture := "Hellenic", p_race := "Human",
		p_religion := "Zeus Olympios", p_number := 0, p_satisfaction := 50.0, p_origin := "") -> void:
	social_class = p_class
	culture = p_culture
	race = p_race
	religion = p_religion
	number = p_number
	satisfaction = clampf(p_satisfaction, 0.0, 100.0)
	origin = p_origin

## Name of their class.
func class_title() -> String:
	return CLASS_NAMES[social_class]

## True if the two groups differ only in size and mood, so can be merged.
func same_kind(other: Pop) -> bool:
	return social_class == other.social_class and culture == other.culture \
		and race == other.race and religion == other.religion and origin == other.origin and order == other.order
