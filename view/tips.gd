class_name Tips
extends RefCounted
## Hover text for the entries of menus and action lists, found by how the entry
## begins. An entry's own reason for being unavailable is shown instead of this.

## [start of the entry's words, what it does]
const ACTIONS := [
	["Arrange a marriage", "Marriages tie houses together and give your family heirs."],
	["Hold a public feast", "Costs coin; lifts the city's mood and your standing. Once every 8 weeks."],
	["Hold a banquet", "Costs coin; that house thinks better of you. Once every 4 weeks."],
	["Sponsor a festival", "Costs coin; pleases the city, its gods and your standing. Once every 26 weeks."],
	["Stand for office", "Offices pay a stipend and give you a say in what the city does."],
	["Stand for its priesthood", "A priest's gifts to the temple count for more."],
	["Raise an army", "Choose men, a commander, a muster point and an aim."],
	["Send a gift", "Warms a ruler towards you."],
	["Seek a marriage", "Look for a match among the families here."],
	["Offer an alliance", "An envoy rides there and back with their answer."],
	["Break the alliance", "Ends it at once. They will remember."],
	["Demand they expel", "They give way, or you gain grounds to act against them."],
	["Leave the war", "Your city stops fighting. Others will think less of you."],
	["Leave the league", "Your city quits the leagues it does not lead."],
	["Go over to", "Break from your lord and join the other side."],
	["Give ", "A gift to the temple raises that god's favour, which buys boons."],
	["Raise a temple", "A lasting house for a god: much favour and some standing."],
	["Sacrifice", "Spends favour with this god for the boon named."],
	["Pay for their feast", "Raises their regard and they owe you one."],
	["Find work for their people", "A large gain in regard, and they owe you two."],
	["Speak for one of theirs", "Free, but the court may not be moved."],
	["Call in what they owe", "Only a client that owes you two will answer."],
	["March to", "Move there without attacking."],
	["March here", "Move to this spot."],
	["Assault", "Fight for the town. Walls need a long siege first."],
	["Pillage", "Loot and burn the countryside; the walls are left alone."],
	["Storm", "Attack from ships."],
	["Raid", "Land, loot and leave."],
	["Defend", "Stand at that town and fight for it."],
	["Halt", "Stop and wait where they are."],
	["Return home", "March back; loot is shared on arrival."],
	["About this army", "Its men, supplies, loot and history."],
	["Let the army go", "Stop having this army selected."],
	["Disband", "The men go home; carried goods may be lost."],
	["Hunt down", "Chase that army and bring it to battle."],
	["Have the city issue arms", "From the city's stores, the rest bought on the market. Better armed men raise readiness."],
	["Battle plan", "Set what each wing does, and whether to keep a reserve."],
	["Hire mercenaries", "Foreign bands for a season, paid every week."],
	["Answer the", "What the city is asking of your house."],
	["Lay in arms", "Buy arms now for your house's store. Gifts of arms to the city come from it first."],
	["Change how they are armed", "Make your retainers light, medium or heavy. Only when they are all home."],
	["Lay in a year's grain", "Fills your family's own store, which feeds you through a siege."],
	["Shut the gates against sickness", "Keeps plague out, at a cost to trade and mood while shut."],
	["Open the gates", "Lets trade and travellers in again."],
	["Raise towers", "Takes more attackers to storm the walls."],
	["Raise a ditch and outworks", "Keeps attackers off the walls and makes an assault dearer."],
	["Raise a citadel", "A last refuge; the strongest of the defences."],
	["Free ", "Helots who serve become free men. Fewer to work the land."],
	["Stop calling up helots", "No more helots are asked to serve."],
	["Call up helots", "Helots may be asked to serve as soldiers."],
	["Propose arming helots", "Puts it to the city: more light troops, at the risk of arming them."],
	["Lobby or propose a motion", "Put a change to the city's rulers, or win votes for one."],
	["Build ", "The city pays. It takes the days shown."],
	["Build here", "Choose what your house or the city should build in this town."],
	["Buy goods from here", "Send a factor to buy and bring goods home."],
	["Declare war", "A herald carries the declaration; war begins when it arrives."],
	["Raise 25 retainers", "Men who serve your house, and cost their keep each week."],
	["Invite them to a banquet", "Costs coin; they think better of your house. Once every 4 weeks."],
	["Send them a gift", "Warms that house towards yours."],
	["Spread stories about them", "Lowers their standing. They may learn who paid."],
	["Buy votes against them", "Weakens their say in the city. They may learn who paid."],
	["Details", "Open the full account of this army."],
	["Select, to give orders", "Then right-click the map or a town to send it."],
	["Call others to join it", "Ask allies and vassals to send men to meet it."],
	["Open full page", "Everything known about this."],
]

## [exact words of a button, what it does], for the rest of the interface.
const BUTTONS := {
	"Close": "Close this (Escape).", "X": "Close this window.",
	"Info (click to pin)": "Facts about the tile and town under the mouse. Click to keep it open.",
	"All peoples...": "Show or hide each people on the map.",
	"Objectives  ▾": "What your city and your family are working towards, and the rewards.",
	"Stand": "Put this family member forward. The vote comes after the campaign.",
	"Rules of the league...": "How the league shares costs and decides, and your vote on it.",
	"Send": "A messenger carries the order; you are asked to confirm first.",
	"Pause when a report comes in": "Stop the clock when a report arrives. Tick below which kinds.",
	"Fog of war": "Hide what your city cannot see.",
	"Houses": "The houses of your city side by side.",
	"Cities": "Your city beside its allies, leagues, vassals and enemies.",
	"Justifications": "The excuses you hold for hard deeds, and how to get more.",
	"Gods": "Your favour god by god, and the boons it buys.",
	"How it works": "What raises and lowers honour, and what has happened lately.",
}

## The hover text for any button by its words, or "".
static func for_button(text: String) -> String:
	var bare := text.trim_prefix(Ours.STAR).strip_edges()
	if BUTTONS.has(bare):
		return BUTTONS[bare]
	if bare.begins_with("Show ") and bare.ends_with(" on the map"):
		return "Move the map there."
	if bare.begins_with("Worships "):
		return "Open this god's page."
	return for_action(bare)

## Gives a button that has no hover text one, if its words are known.
static func fill(node: Node) -> void:
	if is_instance_valid(node) and node is Button and node.tooltip_text == "":
		node.tooltip_text = for_button(node.text)

## The hover text for an entry, or "".
static func for_action(text: String) -> String:
	for pair: Array in ACTIONS:
		if text.begins_with(pair[0]):
			return pair[1]
	return ""
