extends RefCounted
## FUBAR has somebody in each of his forward bases. fubarfor.gd, beside this file, runs it every second of the match,
## inside his own turn. What it remembers is in seat.bases.
##
## In a player's match of 26 December 2026, 22:04, he lost two forward bases with nobody in them, one to four men and one to
## a single man. Each time his tickets fell by nearly 30. A base sees about 60 m: he knew of them some 40 s before it was
## gone, and his nearest men were 272 and 333 m off. So to call somebody then is too late.
##
## GAMBIT has a rule for it. It puts a squad into two bases at most, and only where the enemy is near, and calls help from
## up to 420 m. He had five bases. fubarfor_home.gd is that rule with more on top: every forward base with nobody in it gets
## a small squad that is free, and help comes from up to 700 m, with a carrier or tank (fubarfor_hulls.gd).
##
## GAMBIT's plan for a side has one object for the rule. For his seat this puts his own in its place, with the same book.
## The real GAMBIT keeps his. A saved match has the plan in it, and the game may not load one with a script it doesn't know.
## It saves only while it is paused. So his object goes out when the game stops, and comes back when it goes on.

## Built on a script of the game's, so it is only loaded in a match, when the game has that already.
const HOME := "user://mods/fubar/fubarfor_home.gd"
const RULE := "res://scripts/logistics/gambit_home.gd"
const GUARD := "res://scripts/logistics/gambit_guard.gd"
const OPEN := "res://scripts/logistics/gambit_open_flag.gd"
const OPEN_BASE := "res://scripts/logistics/gambit_open_base.gd"
const ASSAULT := "res://scripts/logistics/gambit_assault.gd"
const ORDERS := "res://scripts/logistics/gambit_orders.gd"
const GO_IN := "user://mods/fubar/fubarfor_go_in.gd"
const HUNTER := "res://scripts/logistics/gambit_hunter.gd"
const OWN_START := "res://scripts/logistics/gambit_own_start.gd"
const PLAY := "res://scripts/ai/assault_play.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
## The functions of the game's that it calls or takes the place of, with how many arguments they take.
const CALLED := {RULE: {"keep": 4, "_alarm": 7, "_watch": 6, "_small": 5, "_pick": 5, "_go_in": 4, "_let": 2, "inside": 2,
	"ungrouped": 2, "needed": 3, "_squad": 1}, GUARD: {"unlist": 3, "_digs": 2}, OPEN: {"_d": 2, "reach": 2},
	OPEN_BASE: {"theirs": 5, "_places": 3, "_order": 3, "_on_foot": 1, "_send": 3, "_tell": 2, "_clear": 1}, ASSAULT: {"_walk": 2, "_halt": 1},
	BRAIN: {"take_order": 5, "clear_order": 1, "has_order": 0}, "res://scripts/logistics/rts_seat.gd": {"mine": 1}}
## The same for the vehicles. If those have changed, only squads come.
const FOR_HULLS := {ORDERS: {"order": 3, "hull_tag": 1, "holds_hull": 1}, HUNTER: {"tanks": 6, "missiles": 5}}
## If this has changed, nobody goes out to the last enemies round a base.
const LAST_MEN := {"res://scripts/logistics/gambit_last_men.gd": {"out": 6, "_back": 2}}
## And for his headquarters. If that has changed, it is left to GAMBIT's own rule.
const FOR_SIEGE := {OWN_START: {"squads": 1, "known": 3, "_end": 4, "_drop": 5}}
## If this has changed, nobody leaves an attack for it.
const FROM_ATTACKS := {OWN_START: {"_may": 5}, PLAY: {"_end": 2}}
const NUMBERS := ["NEAR_R", "SQUADS", "FROM_S", "WATCH_MEN", "EMPTY_S", "RELIEVED", "RELIEVED_S", "LONE_R", "CALM_S", "WALK_IN"]
## To load a save, the game first makes the match anew and then writes the save into it. It isn't to find his object there.
const SETTLED_S := 5.0

var _seats := {}


func run(seat: Dictionary, now: float) -> bool:
	var his: Dictionary = seat.get_or_add("bases", {"since": now, "plan": null, "game": null, "own": null, "off": ""})
	if his.off != "" or now < his.since + SETTLED_S:
		return true
	var plan: Variant = seat.cmd.war._gambit_of(seat.team) if seat.cmd.war.has_method("_gambit_of") else null
	if plan == null:
		return true
	if his.own == null or not is_same(plan, his.plan):
		if not _fits(seat, plan):
			his.off = "an update changed GAMBIT's rule for them"
			print("[fubarfor] an update changed how GAMBIT keeps his bases: who stands in them is left to him")
			return true
		if his.own != null:
			his.own.marks(false)
			his.own.hulls.all_free(his.plan)
		his.plan = plan
		his.game = plan.home
		his.own = load(HOME).new()
		his.own.homes = plan.home.homes
		his.own.hulls.on = _hulls_fit(seat, plan)
		if not his.own.hulls.on:
			print("[fubarfor] an update changed GAMBIT's errands for vehicles: only squads come to his bases")
		his.own.last_men = _are_there(LAST_MEN)
		his.own.goes_in_as_squads = load(GO_IN).fits()
		if not his.own.goes_in_as_squads:
			print("[fubarfor] an update changed how GAMBIT's squads attack: his men run into a lost base by orders of their own")
		if not his.own.last_men:
			print("[fubarfor] an update changed GAMBIT's rule for the last men round a base: whoever takes one back stays in it")
		his.own.front.with_digger = his.own.front.fits(seat.cmd.war)
		if not his.own.front.with_digger:
			print("[fubarfor] an update changed GAMBIT's book of his digger: nobody goes with it, a base in front gets its guard when it is founded")
		his.own.siege.on = _are_there(FOR_SIEGE) and seat.cmd.has_method("_my_squads")
		if not his.own.siege.on:
			print("[fubarfor] an update changed GAMBIT's rule for the headquarters: his is left to that")
		his.own.siege.from_attacks = _are_there(FROM_ATTACKS) and ["holds_section", "drop_section"].all(seat.cmd.war.force.has_method)
		if not his.own.siege.from_attacks:
			print("[fubarfor] an update changed GAMBIT's attacks: nobody leaves one to take back the headquarters")
		plan.home = his.own
		_seats[seat.key] = his
	his.own.attack = seat.get("first_attack", {})
	his.own.waiting = seat.get("lift", {}).get("fresh", [])
	for word: String in his.own.words:
		_say(seat, now, word)
	his.own.words.clear()
	return true


func paused(stopped: bool) -> void:
	for his: Dictionary in _seats.values():
		if is_instance_valid(his.plan):
			his.plan.home = his.game if stopped else his.own
			his.own.marks(not stopped)
			his.own.hulls.all_free(his.plan)


func give_back(seat: Dictionary) -> void:
	var his: Dictionary = seat.get("bases", {})
	if not his.is_empty() and his.own != null:
		his.own.marks(false)
		if is_instance_valid(his.plan):
			his.own.hulls.all_free(his.plan)
		if is_instance_valid(his.plan) and is_same(his.plan.home, his.own):
			his.plan.home = his.game
	_seats.erase(seat.key)
	seat.erase("bases")


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("bases", {})
	if his.is_empty() or his.own == null:
		return "nobody of his own for his bases: " + his.off if his.get("off", "") != "" else ""
	var counts: Array = his.own.counts()
	return "his squads that are to stay in a base: %d, in it: %d, bases with nobody and nobody free for them: %d, bases taken from him: %d, squads on their way back to one: %d, left to an attack: %d, vehicles sent to a base: %d, times the enemy was in his headquarters: %d, times his men went in there: %d" % counts


## Whether the game's rule still has the shape that his is built on.
static func _fits(seat: Dictionary, plan: Object) -> bool:
	if not "home" in plan or plan.home == null or plan.home.get_script().resource_path != RULE or not plan.home.homes is Dictionary:
		return false
	if not _are_there(CALLED):
		return false
	var numbers: Dictionary = load(RULE).get_script_constant_map()
	return numbers.has_all(NUMBERS) and ["is_picket", "_loose"].all(seat.cmd.war.has_method) \
		and ["_men", "_gate_of", "_now", "_pic", "_assign"].all(seat.cmd.has_method) and seat.cmd.net.has_method("is_main_fob") \
		and seat.cmd.get("_plan") is Dictionary and seat.cmd.war.get("force") != null and seat.cmd.war.force.has_method("_free") \
		and load(BRAIN).get("OrderKind") is Dictionary and load(BRAIN).OrderKind.has("MOVE") \
		and load(COMMANDER).get("Task") is Dictionary and load(COMMANDER).Task.has("GARRISON")


static func _hulls_fit(seat: Dictionary, plan: Object) -> bool:
	return "orders" in plan and plan.orders != null and plan.orders.get("hull_posts") is Dictionary and _are_there(FOR_HULLS) \
		and seat.cmd.war.force.has_method("_hull_free")


static func _are_there(called: Dictionary) -> bool:
	for path: String in called:
		if not ResourceLoader.exists(path):
			return false
		var there: Array = load(path).get_script_method_list()
		for wanted: String in called[path]:
			if not there.any(func(m: Dictionary) -> bool: return m.name == wanted and m.args.size() == called[path][wanted]):
				return false
	return true


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
