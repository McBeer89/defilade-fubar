extends RefCounted
## The men on FUBAR's flags stay there when GAMBIT's opening is over. fubarfor.gd, beside this file, runs it every second of
## the match, inside his own turn. What it remembers is in seat.stay.
##
## GAMBIT reckons each round how many flags are to have men of their own. Until 4:00 that is every one, from then on often
## four of seven. The flags to be taken come first, so the men on those he holds are called away, and join the next squad.
## In the lab's nine matches of the night to 27 December 2026 FUBAR lost ten flags. Four of them had been left like that.
##
## So nobody is called away for the number alone: fubarfor_takers.gd is GAMBIT's rule with that on top. GAMBIT's plan for a
## side has one object for it, and for his seat this puts his own in its place. The real GAMBIT keeps his. A saved match has
## the plan in it, and the game may not load one with a script it doesn't know. It saves only while it is paused. So his
## object goes out when the game stops, and comes back when it goes on.

## Built on a script of the game's, so it is only loaded in a match, when the game has that already.
const OWN := "user://mods/fubar/fubarfor_takers.gd"
const RULE := "res://scripts/logistics/gambit_takers.gd"
const CALLED := {"hands": 2, "wants": 5}
## What the rule remembers.
const BOOK := ["left", "counted", "posts", "open_n", "guarded", "bought", "guards", "kept", "_relief"]
## To load a save, the game first makes the match anew and then writes the save into it. It isn't to find his object there.
const SETTLED_S := 5.0

var _seats := {}


func run(seat: Dictionary, now: float) -> bool:
	var his: Dictionary = seat.get_or_add("stay", {"since": now, "plan": null, "game": null, "own": null, "off": false, "said": false})
	if his.off or now < his.since + SETTLED_S:
		return true
	var plan: Variant = seat.cmd.war._gambit_of(seat.team) if seat.cmd.war.has_method("_gambit_of") else null
	if plan == null:
		return true
	if his.own != null and is_same(plan, his.plan):
		if his.own.rounds > 0 and not his.said:
			his.said = true
			print("[fubarfor] %d:%02d side %d: nobody is called away from his flags: GAMBIT's rule would have men for %d now, he has men for %d" % (
				[int(now) / 60, int(now) % 60, seat.team] + his.own.last))
		return true
	if not _fits(seat, plan):
		his.off = true
		print("[fubarfor] an update changed how GAMBIT counts the flags that get men: who stays on them is left to him")
		return true
	his.plan = plan
	his.game = plan.takers
	his.own = load(OWN).new()
	his.own.team = seat.team
	_seats[seat.key] = his
	_swap(his, true)
	return true


func paused(stopped: bool) -> void:
	for his: Dictionary in _seats.values():
		if is_instance_valid(his.plan):
			_swap(his, not stopped)


func give_back(seat: Dictionary) -> void:
	var his: Dictionary = seat.get("stay", {})
	if not his.is_empty() and his.own != null and is_instance_valid(his.plan):
		_swap(his, false)
	_seats.erase(seat.key)
	seat.erase("stay")


func line(seat: Dictionary) -> String:
	var own: Variant = seat.get("stay", {}).get("own")
	return "" if own == null else "rounds in which GAMBIT's rule would have called men away from his flags for the number alone: %d" % own.rounds


## Each takes over what the other remembers.
static func _swap(his: Dictionary, to_own: bool) -> void:
	var to: Object = his.own if to_own else his.game
	var from: Object = his.plan.takers
	if is_same(from, to):
		return
	for what: String in BOOK:
		to.set(what, from.get(what))
	his.plan.takers = to


static func _fits(seat: Dictionary, plan: Object) -> bool:
	if not "takers" in plan or plan.takers == null or plan.takers.get_script().resource_path != RULE or not seat.cmd.war.get("_pickets") is Dictionary:
		return false
	var methods := {}
	for method: Dictionary in plan.takers.get_script().get_script_method_list():
		methods[method.name] = method.args.size()
	return CALLED.keys().all(func(method: String) -> bool: return methods.get(method, -1) == CALLED[method]) \
		and BOOK.all(func(what: String) -> bool: return what in plan.takers)
