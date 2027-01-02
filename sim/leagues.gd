class_name Leagues
extends RefCounted
## Leagues and pacts: groups of cities bound together, over and above the
## one-to-one friendships in Alliances. Each entry of "list" is
##   {id, name, kind, leader, members, policy, treasury, colour}
## where leader and members are settlement numbers. A "league" has a head, rules
## its members can change and a common treasury. A "defensive" pact only calls
## its members when one is attacked; a "full" alliance calls them to any war.
## The wars being fought are kept here too: {attackers, defenders, since}.

## The kinds of tie: [name, what it asks of its members].
const KINDS := {
	"league": ["League", "One city leads. Members follow as the league's rules say, and may pay into a common treasury."],
	"defensive": ["Defensive pact", "Each comes to the other's aid if it is attacked, and owes nothing more."],
	"full": ["Full alliance", "Each joins the other's wars, whether it is attacking or defending."],
}

## The rules of a league: key -> [question, [[value, words]...]].
const POLICIES := {
	"wars": ["Wars of attack", [["bound", "Allies must follow the leader"],
		["choice", "Allies choose whether to join"], ["vote", "The league votes before allies must join"]]],
	"changes": ["Changing the rules", [["leader", "The leader alone"],
		["council", "The leader, if most members agree"], ["members", "Any member may propose; the league votes"]]],
	"ties": ["Ties among allies", [["free", "Allies and vassals may ally each other"],
		["leader", "They may ally only the leader"]]],
	"dues": ["Yearly dues", [["none", "Nothing is paid"], ["light", "Light: a twentieth of each member's coin"],
		["heavy", "Heavy: an eighth of each member's coin"]]],
	"treasury": ["Treasury kept at", [["delos", "The temple of Apollo on Delos"], ["leader", "The leader's own city"]]],
}

## Share of a member's coin taken each year.
const DUES := {"none": 0.0, "light": 0.05, "heavy": 0.125}
## What members think of the leader each year, by the dues asked.
const DUES_FEELING := {"none": 2.0, "light": 0.0, "heavy": -4.0}
## Furthest a member will send help to another, in real kilometres.
const HELP_KM := 150.0
## Most league contingents that answer one attack.
const MOST_HELPERS := 3

## Every league and pact.
var list: Array = []
## Every war being fought.
var wars: Array = []
## Changes whenever membership or war does, so pictures know to redraw.
var version := 0
## The world.
var _game: TerrainGame
## Settlement -> its number, for those already looked up.
var _numbers := {}
## A signer's number -> the member lists it is on (see _signers).
var _signed := {}
var _signed_version := -1
var _signed_count := -1

## Starts with no leagues and no wars.
func _init(game: TerrainGame) -> void:
	_game = game

## A settlement's number. Remembered once found: this is asked so often that
## searching the whole list each time was a large share of every frame.
func _index(s: Settlement) -> int:
	var known: int = _numbers.get(s, -1)
	if known >= 0 and known < _game.settlements.size() and _game.settlements[known] == s:
		return known
	known = _game.settlements.find(s)
	if known >= 0:
		_numbers[s] = known
	return known

## The settlement with a number.
func town(i: Variant) -> Settlement:
	return _game.settlements[int(i)]

## Who has signed what. Worked out again only when a league changes: looking
## through every member list for every question was slow.
func _signers() -> Dictionary:
	if version != _signed_version or list.size() != _signed_count:
		_signed_version = version
		_signed_count = list.size()
		_signed.clear()
		for e: Dictionary in list:
			for i: int in e.members:
				if not _signed.has(i):
					_signed[i] = []
				_signed[i].append(e.members)
	return _signed

## Whom a place counts as for leagues and wars: itself if it signed, else the
## city whose land it is, else its overlord by vassalage.
func nation(s: Settlement) -> Settlement:
	var i := _index(s)
	if _signers().has(i) or _in_war(i):
		return s
	if s.overlord != null:
		return nation(s.overlord)
	if s.suzerain != null:
		return nation(s.suzerain)
	return s

## The leagues and pacts a settlement has signed itself.
func entries_of(s: Settlement) -> Array:
	var i := _index(s)
	return list.filter(func(e: Dictionary) -> bool: return i in e.members)

## The league a place belongs to (its first pact if it is in no league), or {}.
func of(s: Settlement) -> Dictionary:
	var found := entries_of(nation(s))
	for entry: Dictionary in found:
		if entry.kind == "league":
			return entry
	return {} if found.is_empty() else found[0]

## The living members of a league or pact.
func members(entry: Dictionary) -> Array[Settlement]:
	var found: Array[Settlement] = []
	for i: int in entry.members:
		var s := town(i)
		if not s.gone:
			found.append(s)
	return found

## Whether two places have signed the same league or pact.
func bound(a: Settlement, b: Settlement) -> bool:
	var x := _index(nation(a))
	var ties: Variant = _signers().get(x)
	if ties == null:
		return false
	var y := _index(nation(b))
	if x == y:
		return false
	for members_of: Array in ties:
		if y in members_of:
			return true
	return false

## Signs a new league or pact. The first member leads.
func found_one(title: String, kind: String, signers: Array, colour: String, policy := {}) -> Dictionary:
	var rules := {"wars": "bound", "changes": "leader", "ties": "free", "dues": "none", "treasury": "leader"}
	rules.merge(policy, true)
	var numbers: Array = []
	for s: Settlement in signers:
		if _index(s) not in numbers:
			numbers.append(_index(s))
	var entry := {"id": list.size() + 1 + version, "name": title, "kind": kind, "leader": numbers[0],
		"members": numbers, "policy": rules, "coin": 0.0, "colour": colour}
	list.append(entry)
	version += 1
	return entry

## Breaks up a league or pact.
func dissolve(entry: Dictionary) -> void:
	list.erase(entry)
	version += 1

## Takes one member out; a league or pact of one is no league at all.
func depart(entry: Dictionary, s: Settlement) -> void:
	entry.members.erase(_index(s))
	version += 1
	if entry.members.size() < 2 or int(entry.leader) == _index(s):
		list.erase(entry)

# ---------- Rules ----------

## The words for the value of a rule.
static func policy_words(key: String, value: String) -> String:
	for pair: Array in POLICIES[key][1]:
		if pair[0] == value:
			return pair[1]
	return value

## Why your city can't change a league's rules, or "".
func change_problem(entry: Dictionary) -> String:
	if _game.family == null or not _game.household.commands_city():
		return "Only the leader or general of a member city has a say."
	var home := _index(_game.family.home)
	if home not in entry.members:
		return "Your city does not belong to it."
	if int(entry.leader) != home and entry.policy.changes != "members":
		return "Only %s, its head, may change the rules." % town(entry.leader).title
	return ""

## Whether the members would agree to something their fellow "proposer" asks.
func vote(entry: Dictionary, proposer: Settlement, rng: RandomNumberGenerator) -> Array:
	var ayes := 0
	var noes := 0
	for s in members(entry):
		if s == proposer:
			continue
		var liking: float = _game.opinions.of(s, proposer)
		if Cheats.yes_man or rng.randf() < clampf(0.55 + liking / 200.0, 0.05, 0.95):
			ayes += 1
		else:
			noes += 1
	return [ayes, noes]

## Your city asks for a rule to change. Returns what happened, in words.
func propose(entry: Dictionary, key: String, value: String) -> String:
	if change_problem(entry) != "" or entry.policy.get(key, "") == value:
		return ""
	if entry.get("locked", {}).has(key):
		return "A treaty holds that rule in place."
	var home := _game.family.home
	var said := "%s: %s." % [POLICIES[key][0], policy_words(key, value)]
	if entry.policy.changes != "leader":
		var count := vote(entry, home, _game.war._rng)
		if count[0] <= count[1]:
			return "The %s votes it down, %d to %d." % [entry.name, count[1], count[0]]
		said = "The %s agrees, %d to %d. %s" % [entry.name, count[0], count[1], said]
	entry.policy[key] = value
	version += 1
	_game.chronicle.add("diplomacy", "The %s changes its rules. %s" % [entry.name, said], town(entry.leader))
	return said

## Why a league's rules forbid two places a tie of their own, or "".
func tie_problem(a: Settlement, b: Settlement) -> String:
	if hostile(a, b):
		return "You are at war."
	for entry: Dictionary in list:
		if entry.kind != "league" or entry.policy.ties != "leader":
			continue
		var head := town(entry.leader)
		if a != head and b != head and _under(a, entry, head) and _under(b, entry, head):
			return "The %s lets its allies tie themselves only to %s." % [entry.name, head.title]
	return ""

## Whether a place is a member of a league or a vassal of its head.
func _under(s: Settlement, entry: Dictionary, head: Settlement) -> bool:
	return _index(s) in entry.members or s.suzerain == head

# ---------- The treasury ----------

## Where a league's money lies, in words.
func treasury_site(entry: Dictionary) -> String:
	return "the temple of Apollo on Delos" if entry.policy.treasury == "delos" \
		else town(entry.leader).title

## Once a year the members pay their dues.
func week(week_number: int) -> void:
	var _p := Profiler.fn("Leagues.week")
	if week_number % 52 != 0:
		return
	for entry: Dictionary in list:
		if entry.kind != "league":
			continue
		var head := town(entry.leader)
		var rate: float = DUES[entry.policy.dues]
		var paid := 0.0
		for s in members(entry):
			if s == head:
				continue
			var due := floorf(s.goods.get(Goods.MONEY, 0.0) * rate)
			s.goods[Goods.MONEY] = s.goods.get(Goods.MONEY, 0.0) - due
			paid += due
			_game.opinions.change(s, head, DUES_FEELING[entry.policy.dues])
		entry.coin = float(entry.coin) + paid
		if paid > 0.0 and _game.family != null and _index(_game.family.home) in entry.members:
			_game.household.note("%s drachmae in dues reach the treasury of the %s at %s." % [
				Settlement.commas(int(paid)), entry.name, treasury_site(entry)], false, "city")

# ---------- War ----------

## Whether a settlement number is named in any war.
func _in_war(i: int) -> bool:
	for w: Dictionary in wars:
		if i in w.attackers or i in w.defenders:
			return true
	return false

## Everyone at war with a place.
func enemies(s: Settlement) -> Array[Settlement]:
	return _side_of(s, false)

## Everyone fighting on the same side as a place, itself left out.
func comrades(s: Settlement) -> Array[Settlement]:
	return _side_of(s, true)

## The other members of each war a place is in: its own side or the far one.
func _side_of(s: Settlement, own: bool) -> Array[Settlement]:
	var me := nation(s)
	var i := _index(me)
	var found: Array[Settlement] = []
	for war: Dictionary in wars:
		var mine: String = "attackers" if i in war.attackers else ("defenders" if i in war.defenders else "")
		if mine == "":
			continue
		var wanted := mine if own else ("defenders" if mine == "attackers" else "attackers")
		for n: int in war[wanted]:
			var o := town(n)
			if o != me and not o.gone and o not in found:
				found.append(o)
	return found

## Whether two places are on opposite sides of a war.
## Asked for every pair of fleets and armies every frame, so no list of enemies
## is built: doing that took most of a frame once whole leagues were at war.
func hostile(a: Settlement, b: Settlement) -> bool:
	if wars.is_empty():
		return false
	var them := nation(b)
	var me := nation(a)
	if them == me or them.gone:
		return false
	var i := _index(me)
	var j := _index(them)
	for war: Dictionary in wars:
		if i in war.attackers:
			if j in war.defenders:
				return true
		elif i in war.defenders and j in war.attackers:
			return true
	return false

## Records a war between two sides, and returns it.
func open_war(attackers: Array, defenders: Array, day: float) -> Dictionary:
	var war := {"attackers": attackers.map(func(s: Settlement) -> int: return _index(s)),
		"defenders": defenders.map(func(s: Settlement) -> int: return _index(s)), "since": day}
	wars.append(war)
	version += 1
	return war

## Brings a place into a war already being fought, on one side.
func enlist(war: Dictionary, side: String, s: Settlement) -> void:
	var i := _index(s)
	if i not in war.attackers and i not in war.defenders:
		war[side].append(i)
		version += 1

## Peace between two places: the smaller party leaves the war they share.
func end_between(a: Settlement, b: Settlement) -> void:
	var x := _index(nation(a))
	var y := _index(nation(b))
	for war: Dictionary in wars.duplicate():
		for pair: Array in [[x, y], [y, x]]:
			if pair[0] in war.attackers and pair[1] in war.defenders:
				# A head of a side makes peace for it; anyone else only leaves.
				if (war.attackers[0] == pair[0] and war.defenders[0] == pair[1]) \
						or war.attackers.size() + war.defenders.size() <= 2:
					wars.erase(war)
				elif war.attackers[0] == pair[0]:
					war.defenders.erase(pair[1])
				else:
					war.attackers.erase(pair[0])
				if war.attackers.is_empty() or war.defenders.is_empty():
					wars.erase(war)
				version += 1

# ---------- Map colours ----------

## The league, pact, overlordship or friendship a place shows as on the map:
## [name, colour], or [] if it stands alone.
func bloc(s: Settlement) -> Array:
	var me := nation(s)
	var entry := of(me)
	if not entry.is_empty():
		return [entry.name, Color(entry.colour)]
	var lord: Settlement = me.suzerain
	if lord == null and not _game.diplomacy.vassals_of(me).is_empty():
		lord = me
	if lord != null:
		return ["%s and her vassals" % lord.title, _hue(_index(lord))]
	var friends := Alliances.of(_game, me)
	if friends.is_empty():
		return []
	var first := me
	for friend in friends:
		if _index(friend) < _index(first):
			first = friend
	return ["Allies of " + first.title, _hue(_index(first) + 7)]

## A colour for the n-th bloc without one of its own.
static func _hue(n: int) -> Color:
	return Color.from_hsv(fmod(n * 0.381966, 1.0), 0.55, 0.85)

## Whether "other" stands with "focus" through any tie.
func _with(focus: Settlement, other: Settlement) -> bool:
	return other == focus or bound(focus, other) or other.suzerain == focus or focus.suzerain == other \
		or other in Alliances.of(_game, focus)

## The colour of every settlement's country on the leagues map. With a focus,
## only that nation, those tied to it and its enemies are coloured.
func alliance_colours(focus: Settlement) -> PackedColorArray:
	var found := PackedColorArray()
	var me: Settlement = null if focus == null else nation(focus)
	var foes: Array[Settlement] = []
	if me != null:
		foes = enemies(me)
	var own: Array = [] if me == null else bloc(me)
	for s in _game.settlements:
		var theirs := nation(s)
		var colour := Color(0, 0, 0, 0)
		if me == null:
			var shown := bloc(s)
			if not shown.is_empty():
				colour = shown[1]
		elif theirs == me:
			colour = Color("ffd75a")
		elif _with(me, theirs):
			colour = own[1] if not own.is_empty() else Color("5fbf5f")
		elif theirs in foes:
			colour = Color("d8382c")
		found.append(colour)
	return found

## The colour of every settlement's country on the war map, seen by "focus".
func war_colours(focus: Settlement) -> PackedColorArray:
	var me := nation(focus)
	var foes := enemies(me)
	var friends := comrades(me)
	var found := PackedColorArray()
	for s in _game.settlements:
		var theirs := nation(s)
		var colour := Color(0, 0, 0, 0)
		if theirs == me:
			colour = Color("ffd75a")
		elif theirs in foes:
			colour = Color("d8382c")
		elif theirs in friends:
			colour = Color("4fae4f")
		elif _with(me, theirs):
			colour = Color("6f93b8")  # tied to them, but not in the fight
		found.append(colour)
	return found

# ---------- Saving ----------

## Everything to be saved.
func to_data() -> Dictionary:
	return {"list": list, "wars": wars}

## Restores saved leagues; JSON gives numbers back as fractions.
func from_data(data: Dictionary) -> void:
	list = data.get("list", [])
	wars = data.get("wars", [])
	var whole := func(n: Variant) -> int: return int(n)
	for entry: Dictionary in list:
		entry.leader = int(entry.leader)
		entry.members = entry.members.map(whole)
	for war: Dictionary in wars:
		war.attackers = war.attackers.map(whole)
		war.defenders = war.defenders.map(whole)
	version += 1
