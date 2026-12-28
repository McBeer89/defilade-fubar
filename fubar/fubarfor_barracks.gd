extends RefCounted
## FUBAR's digger builds his first barracks, factory and research before it does anything else. fubarfor.gd, beside this
## file, runs it every second of the match, inside his own turn. What it remembers is in seat.barracks.
##
## A bot's digger looks for work by itself, and takes any of its side, an ally's too. In a 2v2 on 26 December 2026 his
## barracks were laid out at 3:05, 28 m from his new base and his digger. It drove off to the ally's base all the same,
## and only when it was back, at 6:03, did they get done. The ally's stood within 17 s.
##
## So as soon as they are laid out, his nearest digger is called there, and again if it turns to something else, five
## times at most. It gets the order that a player's click gives, but the order doesn't stand: one that stands sends it back
## to a tank it has just run from, and keeps it waiting at a site where it can't get to work. It isn't called from the
## site of a base of his own or of another of the three, nor where GAMBIT himself lets no digger go. The log says how long they took, how often it was
## called, and how often it couldn't get to work there.
##
## His first factory and research are what his first carrier and tank wait for. In a player's match of 26 December 2026,
## 18:14, his digger was 51 m from his research when that was laid out, with no enemy within 290 m. It drove off twice,
## and research took 155 s. The two men that GAMBIT sends take 40 to 60 s for one, a digger at the site 15. So it is called
## to those two as well, from less far off, and from close by only if men dig there already. Not while it is on its way to a
## new base: called back from there it had the factory up 40 s sooner, but the base came a minute later, and so did the
## money for his first carrier.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const DIGGERS := "res://scripts/logistics/rts_digger.gd"
const SPADE := "res://scripts/logistics/gambit_spade.gd"
const PLAN := "res://scripts/logistics/gambit_plan.gd"
const TRENCH := "res://scripts/world/trench.gd"
const CLOCK := "res://scripts/core/sim_clock.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const AHEAD := "res://scripts/logistics/gambit_digger.gd"

## Farther off than this its way takes as long as men with spades.
const FAR_M := {"BARRACKS": 500.0, "FACTORY": 100.0, "RESEARCH": 100.0}
const MEN_THERE_M := 60.0
## What the log calls each, and what it says of one that is done.
const WORDS := {"BARRACKS": ["his first barracks", "stand, %.0f s after they were laid out"],
	"FACTORY": ["his first factory", "stands, %.0f s after it was laid out"],
	"RESEARCH": ["his first research", "stands, %.0f s after it was laid out"]}
const MOST_CALLS := 5
## As often as GAMBIT himself lets it give a site up before he counts on men instead.
const MOST_FAILS := 2


func run(seat: Dictionary, now: float) -> bool:
	var all: Dictionary = seat.get_or_add("barracks", {})
	for kind: String in WORDS:
		all.get_or_add(kind, {"done": false, "since": -1.0, "calls": 0, "kept": 0, "fails": 0, "now": ""})
	var busy := false
	for kind: String in WORDS:
		var his: Dictionary = all[kind]
		# One after the other.
		if not his.done and not busy:
			busy = _build(seat, kind, his, now)
	return true


## Whether his digger is on its way there or at it.
func _build(seat: Dictionary, kind: String, his: Dictionary, now: float) -> bool:
	var what: String = WORDS[kind][0]
	var shed: Variant = _first(seat, kind)
	if shed == null:
		his.now = "none laid out yet" if kind == "BARRACKS" else ""
		return false
	if shed.built:
		his.done = true
		his.now = "stood already" if his.since < 0.0 else ""
		if his.since >= 0.0:
			_say(seat, now, what + " " + WORDS[kind][1] % (now - his.since) \
				+ ". His digger was called %d times, kept away for %d s, and couldn't get to work there %d times" % [his.calls, his.kept, his.fails])
		return false
	if his.since < 0.0:
		his.since = now
	if kind != "BARRACKS" and _goes_to_a_base(seat):
		his.now = "his digger goes to a new base first"
		return false
	var far: float = FAR_M[kind]
	if kind != "BARRACKS" and not seat.cmd.game.trench.works.get(shed.site_cell, {}).get("crew", []).is_empty():
		far = MEN_THERE_M
	var digger: Variant = _nearest(seat, shed.global_position, far)
	if digger == null:
		his.now = "no digger within %.0f m" % far
		return false
	if not _fits(digger.digger, shed):
		for each: Dictionary in seat.barracks.values():
			each.done = true
			each.now = ""
		print("[fubarfor] an update changed how a digger takes orders. GAMBIT's rules build his first barracks, factory and research")
		return false
	var work: Object = digger.digger
	var cell: Vector2i = shed.site_cell
	his.fails = maxi(his.fails, work._refused_n.get(cell, 0))
	his.now = "his digger is at work" if work.key == cell else "left to GAMBIT"
	if work.key == cell or his.calls >= MOST_CALLS or his.fails >= MOST_FAILS or not work.can_take(cell) \
			or work._refused.get(cell, 0) > load(CLOCK).ms() or _at_a_base(seat, work) or _at_another(seat, work, kind):
		return work.key == cell
	if work._shy_t > 0.0 or _in_danger(seat, shed.global_position):
		his.kept += 1
		his.now = "too dangerous for his digger"
		return false
	his.calls += 1
	his.now = "his digger is on its way"
	_say(seat, now, "his digger is called to %s at (%.0f, %.0f), %.0f m off%s" % [what, shed.global_position.x,
		shed.global_position.z, _off(digger, shed.global_position), ", from its way to his next base" if _goes_ahead(seat, digger) else ""])
	work.order_work(cell)
	work.order_key = load(TRENCH).NONE
	return true


func give_back(seat: Dictionary) -> void:
	seat.erase("barracks")


## Until they stand. The log has the rest when it happens.
func line(seat: Dictionary) -> String:
	var out := PackedStringArray()
	var sheds: Dictionary = seat.get("barracks", {})
	for kind: String in sheds:
		if sheds[kind].now != "":
			out.append(WORDS[kind][0] + ": " + sheds[kind].now)
	return ", ".join(out)


## One of his that stands, or else the first that is laid out, or null.
func _first(seat: Dictionary, name: String) -> Variant:
	var kind: int = load(FACILITY).Kind[name]
	var his: Array = seat.cmd.net.facilities.filter(func(shed: Variant) -> bool:
		return is_instance_valid(shed) and _is_his(seat, shed) and shed.kind == kind and shed.hp > 0.0)
	for shed: Variant in his:
		if shed.built:
			return shed
	return his[0] if not his.is_empty() else null


func _nearest(seat: Dictionary, at: Vector3, far: float) -> Variant:
	var best: Variant = null
	for one: Variant in load(DIGGERS).own_diggers(seat.cmd, seat.team):
		if one.digger != null and _off(one, at) <= far and (best == null or _off(one, at) < _off(best, at)):
			best = one
	return best


## With men who are on their way to found one, or by itself to a rich place (fubarfor_rich.gd).
static func _goes_to_a_base(seat: Dictionary) -> bool:
	return not seat.get("rich", {}).get("claim", []).is_empty() or seat.cmd.has_method("staking_party") and seat.cmd.staking_party(seat.team)


## GAMBIT also sends it ahead by itself to where his next base will be. It is called back from there: the log says so.
static func _goes_ahead(seat: Dictionary, digger: Object) -> bool:
	var book: Variant = load(AHEAD).get("_st") if ResourceLoader.exists(AHEAD) else null
	return book is Dictionary and book.get(seat.team, {}).get("id", 0) == digger.get_instance_id()


## At another of the three, which it finishes first: it would only drive to and fro between them.
func _at_another(seat: Dictionary, work: Object, kind: String) -> bool:
	for other: String in WORDS:
		var shed: Variant = _first(seat, other) if other != kind else null
		if shed != null and not shed.built and shed.site_cell == work.key:
			return true
	return false


## Digging out a base of his own, which comes first. An ally's doesn't.
func _at_a_base(seat: Dictionary, work: Object) -> bool:
	var id: int = seat.cmd.game.trench.works.get(work.key, {}).get("meta", {}).get("fob", 0)
	return is_instance_id_valid(id) and _is_his(seat, instance_from_id(id))


static func _is_his(seat: Dictionary, what: Object) -> bool:
	return what.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(what) == seat.force)


## GAMBIT's own two rules for his diggers: one for a match of one against one, one for all others.
func _in_danger(seat: Dictionary, at: Vector3) -> bool:
	return load(SPADE).near(seat.cmd.game, seat.team, at) or load(PLAN).digger_unsafe(seat.cmd.game, seat.team, at)


static func _fits(work: Object, shed: Object) -> bool:
	for member: String in ["key", "order_key", "_shy_t", "_refused", "_refused_n"]:
		if not member in work:
			return false
	return work.has_method("order_work") and work.has_method("can_take") and "site_cell" in shed \
		and ResourceLoader.exists(SPADE) and ResourceLoader.exists(PLAN)


static func _off(what: Variant, at: Vector3) -> float:
	return Vector2(what.global_position.x - at.x, what.global_position.z - at.z).length()


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
