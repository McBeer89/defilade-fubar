extends RefCounted
## Where FUBAR's men dig, and his bunkers. fubarfor.gd, beside this file, runs it every second of the match,
## inside his own turn. What it remembers is in seat.works.
##
## The game digs at one base at a time, always in the same order: a trench round it, gun posts, wire, mines and
## tank traps, a second trench, and bunkers last of all. It begins with his headquarters, because he has no other
## base yet. In a saved match of 45 minutes both sides had dug all 31 sections round their headquarters, in the far
## corner of the map, and none of the 19 marked at their bases in front. In all matches he has counted, no side ever
## had a bunker or a tank trap.
##
## So he digs nothing at his bases in the rear, unless one is hit or it is his last, and a shorter trench at
## those in front. And he orders a bunker himself at each flag and each base in front, as soon as there is a trench
## it fits on. Every flag but the middle one has two or three from the start, 6 to 10 m from it, which belong to nobody.
## At a flag the gun posts of fubarfor_guns.gd come first, and both are paid from what is spare. As for those, the
## log says how much each one sees, and `least_view` there holds for bunkers too.
##
## The game also stays with the base it has begun until the trench, gun posts and wire there are done, even if nobody
## comes to dig. Of 43 new bases of his, 28 had no trench after five minutes, and at 21 of those another base got some.
## In one match a base with enemies within 100 m all the time kept all others waiting. So the turn goes to another one.
##
## And it draws a base's trench anew when the front there turns by 30 degrees, but forgets what is still marked from the
## old drawing. Nobody takes that back, and it counts towards the eight spots that may be open on a side. That fits a match
## of 25 December: eight spots at a base where nobody stood outlasted two call-offs, and two bases that had their turn
## after it never got a section, though men stood at one of them. So he takes them back.
##
## The game puts up to three men from within 30 m into each bunker of his side. It takes them from any squad, and they
## stay when that one moves on. So they become a squad of their own, which his general leaves alone. It also hires them
## to dig, and when one of them leaves his place for that it sends the next man in. So they dig nothing but the trench
## beside them, and their places stay theirs.

const SETTINGS := "res://scripts/core/rts_settings.gd"
const TOOLS := "res://scripts/ui/command.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const DIGGERS := "res://scripts/logistics/rts_digger.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const SQUAD := "res://scripts/ai/squad.gd"
const BUNKER := "res://scripts/world/bunker.gd"
const ESTIMATOR := "res://scripts/logistics/rts_estimator.gd"
const GUNS := "user://mods/fubar/fubarfor_guns.gd"
const ASSAULT := "user://mods/fubar/fubarfor_assault.gd"

## The game's general gives no orders to a squad with the first mark. The second says that it is a bunker's crew, and
## what he paid for the bunker.
const HELD := &"stage_hold"
const CREW := &"fubar_crew"

## How much of the full circle he digs round a base. DEM digs 0.65, which is 113 m, and this is 52 m. The game's own
## bunkers and towers would come after everything else, and each takes three men for good.
const DIGS := {"belt_arc": 0.3, "bunkers": 0, "towers": 0}
## For so long the game leaves a base alone each time. That is renewed at every look.
const REST_S := 60.0
## When nobody digs at a base for two minutes, it is called off, the game rests there for 75 s and begins again. After that rest
## all others that can have a turn go first for so long, which makes five minutes in all.
const OTHERS_FIRST_S := 225.0

## At most so many bunkers at a time, his allies' at the same places included. Each keeps three men.
const MOST := 5
## So many of his men must be near the place, and no enemy he knows of within the other distance.
const MEN := 4
const QUIET_M := 100.0
## The game lets a man in a building dig up to 26 m from his place, and one of the crew as far as this and 4 m.
const STAYS_M := 1.0
## A bunker of his side this near a flag or a base is the one there.
const FLAG_NEAR_M := 20.0
const BASE_NEAR_M := 32.0
## The gun posts he wants near a flag first, or the most he can get.
const POSTS := 2

## Where one may go at a flag: metres from it, and radians to one side of the way to the enemy, the best first. The
## game looks for a trench within 2.5 m of each. It has to face the enemy, more or less.
const OUT: Array[float] = [7.5, 10.0, 12.5]
const ANGLES: Array[float] = [0.0, 0.2, -0.2, 0.4, -0.4, 0.6, -0.6, 0.8, -0.8, 1.0, -1.0, 1.2, -1.2]
const FACES := 0.5
## So many places in one look, and how long until the next look. At each he asks the game which of his bases are in
## front, and that takes long: 2.4 ms in a trial run. Twice a second it was half of his whole turn.
const PLACES := 8
const LOOK_S := 3.0
## All that the game digs round a base lies within this.
const ROUND_BASE := 60.0
## Further from the bunker than this it is another place.
const OTHER_M := 2.0
## After a round without a place, or a bunker that came to nothing, he waits this long. So many of those, and he
## gives up there.
const AGAIN_S := 120.0
const TRIES := 3
## So long without anybody building it, and the order is called off.
const CALL_OFF_S := 180.0
## Later than any time of the game's clock, in milliseconds.
const NEVER := 1 << 60
## What the game counts at each base that it digs round.
const COUNTED: Array[String] = ["nest", "tower", "trap", "pit", "mine", "dump"]


func run(seat: Dictionary, now: float) -> bool:
	if seat.cmd.game.trench == null:
		return true
	var first := not seat.has("works")
	if first:
		seat.works = {"sites": {}, "front": false, "ordered": 0, "built": 0, "dropped": 0, "lost": 0, "next": 0.0, "why": "",
			"no_fort": [], "rested": {}, "turns": 0, "idle": {}, "others": {}, "forgotten": 0}
	_dig_by(seat, DIGS)
	var looks: bool = now >= seat.works.next
	var dug: Array = seat.cmd.engineer.fortified(seat.team) if looks else []
	if looks:
		seat.works.next = now + LOOK_S
		_no_fort(seat, dug)
		_spare_the_rear(seat, dug)
		_take_back_forgotten(seat, now)
		_call_off_idle(seat, now)
		_pass_the_turn(seat, dug.filter(func(base: Variant) -> bool: return _owns(seat, base)), now)
	for site: Dictionary in seat.works.sites.values():
		_follow_up(seat, site, now)
	if looks:
		_rate_others(seat, now)
		_next_bunker(seat, dug, now)
	if first:
		_find_crews(seat, now)
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("works", {})
	if his.is_empty():
		return ""
	var said := []
	var up: Array = his.sites.values().filter(func(site: Dictionary) -> bool: return site.id != 0)
	if his.ordered > 0 or not up.is_empty():
		said.append("bunkers: %d ordered, %d built, %d called off, %d lost" % [his.ordered, his.built, his.dropped, his.lost]
			+ "".join(up.map(func(site: Dictionary) -> String:
				return ", %s %s" % [site.name, "%d of %d men in it" % [site.inside, site.men] if site.stands else "going up"])))
	if his.why != "":
		said.append("no bunker now: " + his.why)
	var works: Variant = seat.cmd.engineer
	for base: Variant in works.fortified(seat.team):
		var plan: Dictionary = works._positions.get(seat.team, {}).get(base.get_instance_id(), {})
		if not plan.is_empty() and not plan.has("spared"):
			said.append("digging at %s: %s%s, %s" % [_at(base.global_position), works.Part.keys()[plan.part].to_lower(),
				" (its turn)" if works._current.get(seat.team) == base else "", _open_at(seat, base.global_position)])
	if his.turns > 0:
		said.append("turns to dig passed on: %d" % his.turns)
	if his.forgotten > 0:
		said.append("forgotten sections taken back: %d" % his.forgotten)
	return ", ".join(said)


## The trench marked at a base and not dug yet, and how many of his men are near enough to be called to it.
func _open_at(seat: Dictionary, at: Vector3) -> String:
	var ground: Variant = seat.cmd.game.trench
	var open := []
	for cell: Variant in ground.works:
		var job: Dictionary = ground.works[cell]
		if job.get("team", -1) == seat.team and job.get("meta", {}).has("stroke") and _off(ground.centre_of(cell), at) <= ROUND_BASE:
			open.append(ground.centre_of(cell))
	if open.is_empty():
		return "no trench open"
	var men := 0
	for sq: Variant in seat.cmd._my_squads(seat.team):
		men += sq.alive().filter(func(man: Variant) -> bool:
			return open.any(func(spot: Vector3) -> bool: return _off(man.body.global_position, spot) < ground.DIG_CALL)).size()
	return "%d sections open, %d men in reach" % [open.size(), men]


## DEM digs as he always did.
func give_back(seat: Dictionary) -> void:
	if not seat.has("works"):
		return
	for site: Dictionary in seat.works.sites.values():
		_let_go(_object(site.crew), _object(site.id))
	for plan: Dictionary in seat.cmd.engineer._positions.get(seat.team, {}).values():
		_hand_back(seat, plan)
	for base: int in seat.works.no_fort:
		seat.cmd.engineer._sited[seat.team][base].erase("fort")
	_dig_by(seat, seat.entry_was.fields)
	seat.erase("works")


# --- Where the game digs ---

## In his own settings and in the copy that the game plays by, which it makes in his first second.
func _dig_by(seat: Dictionary, fields: Dictionary) -> void:
	for settings: Variant in [seat.cmd.generals[seat.team], seat.cmd.effective(seat.team)]:
		for what: String in DIGS:
			settings.set(what, fields[what])


## While his bases in the rear are all he has, the game rests there and digs nowhere. Later on they count as
## finished, so that it goes on to the one in front. `dug` are the bases where it digs.
func _spare_the_rear(seat: Dictionary, dug: Array) -> void:
	var cmd: Variant = seat.cmd
	var works: Variant = cmd.engineer
	var rear := _rear(seat)
	var alone: bool = dug.all(func(base: Variant) -> bool: return rear.has(base.get_instance_id()))
	seat.works.front = seat.works.front or not alone
	var picture: Variant = works.pictures.get(seat.team)
	for base: Variant in cmd.net.fobs:
		if not _owns(seat, base) or not rear.has(base.get_instance_id()):
			continue
		var plan: Dictionary = works._position(seat.team, base, cmd._forward_bearing(seat.team))
		if (picture != null and picture.hit_bearing(base) != Vector3.INF) or (alone and seat.works.front):
			_hand_back(seat, plan)
			continue
		if not plan.has("spared"):
			works._call_off_position(seat.team, base, plan)
			# The game begins there again with what it had marked, if it ever gets the base back.
			plan.merge({"spared": true, "freed": true}, true)
		if alone:
			plan.rest = works._now() + REST_S
		else:
			plan.part = works.Part.DONE


## The sections that he marked for a trench which is in none of the game's drawings any more. One with a digger at it is
## left alone until he goes, and so is all that an ally or you have marked. What is dug stays.
func _take_back_forgotten(seat: Dictionary, now: float) -> void:
	var works: Variant = seat.cmd.engineer
	var ground: Variant = seat.cmd.game.trench
	var drawn := {}
	for drawing: Dictionary in works._designs.get(seat.team, {}).values():
		# With a job it is wire or the like, and those are numbered on their own.
		if drawing.has("lines") and not drawing.has("job"):
			for stroke: int in drawing.ids:
				drawn[stroke] = true
	var gone := {}
	var busy := {}
	for cell: Variant in ground.works:
		var job: Dictionary = ground.works[cell]
		var stroke: int = job.get("meta", {}).get("stroke", 0)
		if stroke == 0 or job.team != seat.team or drawn.has(stroke) or not works._strokes.get(seat.team, []).has(stroke):
			continue
		gone.get_or_add(stroke, ground.centre_of(cell))
		if not job.crew.is_empty():
			busy[stroke] = true
	for stroke: int in gone:
		if busy.has(stroke):
			continue
		var back: int = ground.unplan_stroke(stroke)
		seat.cmd.net.credit(seat.team, back * load(SETTINGS).cost(load(TOOLS).Tool.TRENCH))
		seat.works.forgotten += back
		_say(seat, now, "%d sections at %s, marked for a trench the game no longer plans, taken back" % [back, _at(gone[stroke])])


## The game calls off the base in turn when nobody digs there for two minutes. But it only looks while fewer than eight
## spots are open on his side. In 14 matches since 23 December eight or more were open for 70% of the time, and one
## base kept its turn for 10 minutes without a new section. So then he looks himself, by the game's own measure,
## and does what the game would do.
func _call_off_idle(seat: Dictionary, now: float) -> void:
	var works: Variant = seat.cmd.engineer
	var base: Variant = works._current.get(seat.team)
	var plan := {}
	if is_instance_valid(base) and _owns(seat, base):
		plan = works._positions.get(seat.team, {}).get(base.get_instance_id(), {})
	if plan.is_empty() or plan.has("spared") or works._now() < plan.get("rest", 0.0):
		seat.works.idle = {}
		return
	# With fewer spots open the game looks for itself.
	if _stands_still(seat, base, plan) > works.PART_STALL and works._open_works(seat.team) >= works.STAKE_AHEAD:
		works._call_off_position(seat.team, base, plan)
		# The game reads these three: he may begin there again, but not before.
		var again: float = works._now() + works.PART_REST
		plan.rest = again
		plan.t = again
		plan.freed = true
		_say(seat, now, "nobody has dug at his base at %s for %d s, called off" % [_at(base.global_position), works.PART_STALL])


## For how many seconds nobody has dug there: the same base, the same part of its trenches, and as much of it done.
func _stands_still(seat: Dictionary, base: Variant, plan: Dictionary) -> float:
	var works: Variant = seat.cmd.engineer
	var done: float = works._progress_near(seat.team, base.global_position, works.OBST_FAR + 12.0)
	var last: Dictionary = seat.works.idle
	var is_as_before: bool = last.get("base") == base.get_instance_id() and last.part == plan.part
	if not is_as_before or absf(done - last.done) > 0.01:
		last = {"base": base.get_instance_id(), "part": plan.part, "done": done, "since": works._now()}
		seat.works.idle = last
	return works._now() - last.since


## A base that has been called off passes its turn to the first other one in front that isn't as far as wire yet, wasn't
## called off lately itself, and has no enemy he knows of near. If there is none, it keeps its turn. The squad that the game
## sends to dig goes along: it is sent to the base whose turn it is. Only for his own bases, an ally's turn is left alone.
func _pass_the_turn(seat: Dictionary, dug: Array, now: float) -> void:
	var works: Variant = seat.cmd.engineer
	var clock: float = works._now()
	var plans: Dictionary = works._positions.get(seat.team, {})
	var rested: Dictionary = seat.works.rested
	for base: Variant in dug:
		var plan: Dictionary = plans.get(base.get_instance_id(), {})
		if plan.get("rest", 0.0) > clock and not plan.has("spared"):
			rested[base.get_instance_id()] = plan.rest
	var from: Variant = works._current.get(seat.team)
	if not is_instance_valid(from) or clock >= rested.get(from.get_instance_id(), -INF) + OTHERS_FIRST_S:
		return
	for base: Variant in dug:
		var id: int = base.get_instance_id()
		var plan: Dictionary = plans.get(id, {})
		if plan.has("spared") or plan.get("part", 0) >= works.Part.OBSTACLES or clock < rested.get(id, -INF) + OTHERS_FIRST_S \
				or seat.cmd.threat_at(seat.cmd.intel(seat.team), base.global_position, QUIET_M) > 0.0:
			continue
		# It may have begun again after its rest, and what is marked there would count against the next one.
		var left: Dictionary = plans.get(from.get_instance_id(), {})
		if not left.is_empty() and left.get("rest", 0.0) <= clock:
			works._call_off_position(seat.team, from, left)
			left.freed = true
		works._current[seat.team] = base
		# The game calls a base off by this clock, and it may have begun long ago.
		works._position(seat.team, base, seat.cmd._forward_bearing(seat.team)).t = clock
		seat.works.turns += 1
		_say(seat, now, "nobody digs at his base at %s, so the one at %s has its turn" % [_at(from.global_position), _at(base.global_position)])
		return


func _hand_back(seat: Dictionary, plan: Dictionary) -> void:
	if plan.erase("spared"):
		plan.merge({"part": seat.cmd.engineer.Part.FIRE, "rest": 0.0}, true)


## After the last trench the game also buys a fort for 480 at each base, once he has three times as much in hand. That is
## what he saves for a helicopter.
func _no_fort(seat: Dictionary, dug: Array) -> void:
	var there: Dictionary = seat.cmd.engineer._sited.get_or_add(seat.team, {})
	for base: Variant in dug:
		var id: int = base.get_instance_id()
		var built: Dictionary = there.get_or_add(id, {})
		# The game needs a number for each of these.
		for kind: String in COUNTED:
			built.get_or_add(kind, 0)
		if not built.has("fort"):
			built.fort = 1
			seat.works.no_fort.append(id)


## The bases he started with, and the one on rich ground beside them.
func _rear(seat: Dictionary) -> Array:
	var economy: Dictionary = seat.get("economy", {})
	return economy.get("start", []) + [economy.get("rear", {}).get("base", 0)]


# --- The next bunker ---

## One at a time, at the first place that has none and can have it now.
func _next_bunker(seat: Dictionary, dug: Array, now: float) -> void:
	var his: Dictionary = seat.works
	his.why = ""
	var open := _in_front(seat, dug, now).filter(func(site: Dictionary) -> bool:
		return site.id == 0 and site.tries > 0 and now >= site.next and not _has_one(seat, site, now))
	var up: Array = his.sites.values().filter(func(site: Dictionary) -> bool: return site.id != 0)
	if open.is_empty() or up.size() >= MOST or up.any(func(site: Dictionary) -> bool: return not site.stands and site.paid > 0.0):
		return
	var price: float = load(SETTINGS).cost(load(TOOLS).Tool.BUNKER)
	his.why = load(GUNS)._must_wait(seat, price)
	if his.why != "":
		return
	for site: Dictionary in open:
		var why := _waits(seat, site)
		if why != "":
			his.why = "%s at %s" % [why, site.name] if his.why == "" else his.why
			continue
		var fit := _place(seat, site, now)
		if not fit.is_empty():
			_order(seat, site, fit, price, now)
			return


## His flags in front, the one where most enemies have come first, and then his bases there.
func _in_front(seat: Dictionary, dug: Array, now: float) -> Array:
	var cmd: Variant = seat.cmd
	var flags: Dictionary = seat.get("guns", {}).get("flags", {})
	var held: Array = [] if cmd.net.points == null else cmd.net.points.points.filter(func(flag: Variant) -> bool:
		return flags.get(flag.index, {}).get("front", false))
	held.sort_custom(func(a: Variant, b: Variant) -> bool: return flags[a.index].enemies > flags[b.index].enemies)
	var out := []
	for flag: Variant in held:
		out.append(_flag_site(seat, flag, now))
	var rear := _rear(seat)
	for base: Variant in dug:
		if not rear.has(base.get_instance_id()):
			out.append(_site(seat, base.get_instance_id(), "his base at " + _at(base.global_position), base.global_position, now, base))
	return out


func _flag_site(seat: Dictionary, flag: Variant, now: float) -> Dictionary:
	return _site(seat, flag.index, "flag " + flag.letter, flag.at, now)


## What he knows of a place. A flag's key is its number, and a base's its id.
func _site(seat: Dictionary, key: int, name: String, at: Vector3, now: float, base: Variant = null) -> Dictionary:
	var sites: Dictionary = seat.works.sites
	if not sites.has(key):
		sites[key] = {"name": name, "at": at, "flag": key if base == null else -1, "base": 0 if base == null else key,
			"id": 0, "view": 1.0, "blind": 0, "whys": {}, "stands": false, "paid": 0.0, "crew": 0, "men": 0, "inside": 0, "tries": TRIES, "look": 0, "next": now, "ordered": now,
			"dug": now}
	return sites[key]


## One that is there already, from a saved match or from an ally, is as good as his own.
func _has_one(seat: Dictionary, site: Dictionary, now: float) -> bool:
	var near := BASE_NEAR_M if site.base != 0 else FLAG_NEAR_M
	for bunker: Variant in seat.cmd.game.bunkers:
		if is_instance_valid(bunker) and bunker.team == seat.team and not bunker.fallen and _off(bunker.centre, site.at) <= near \
				and not seat.works.sites.values().any(func(other: Dictionary) -> bool: return other.id == bunker.get_instance_id()):
			site.merge({"id": bunker.get_instance_id(), "stands": bunker.built, "paid": 0.0, "dug": now}, true)
			return true
	return false


## Why there is none for this place now, or "".
func _waits(seat: Dictionary, site: Dictionary) -> String:
	var cmd: Variant = seat.cmd
	if site.flag >= 0:
		var his: Dictionary = seat.guns.flags[site.flag]
		var posts: int = cmd.game.nests.filter(func(gun: Variant) -> bool:
			return is_instance_valid(gun) and gun.team == seat.team and _off(gun.global_position, site.at) <= FLAG_NEAR_M).size()
		if not his.cells.is_empty() or (posts < POSTS and his.tries > 0):
			return "the gun posts come first"
	if load(GUNS)._men_near(seat, site.at) < MEN:
		return "fewer than %d men" % MEN
	return "" if _quiet(seat, site.at) else "enemies"


func _quiet(seat: Dictionary, at: Vector3) -> bool:
	return seat.cmd.threat_at(seat.cmd.intel(seat.team), at, QUIET_M) == 0.0


## Where it fits, as the game says it, or {}. At a base that is the trench in front.
func _place(seat: Dictionary, site: Dictionary, now: float) -> Dictionary:
	var cmd: Variant = seat.cmd
	if site.base != 0:
		var base: Variant = instance_from_id(site.base)
		var toward: Vector3 = cmd._forward_bearing(seat.team)
		var there: Dictionary = cmd.engineer._bunker_fit(seat.team, base, cmd.engineer._position(seat.team, base, toward))
		if there.is_empty() or _sees(seat, site, there, toward):
			return there
		seat.works.why = "no view at " + site.name if seat.works.why == "" else seat.works.why
		return {}
	var ahead: Vector3 = load(GUNS)._to_enemy(seat, seat.guns.flags[site.flag], site.at)
	for i in PLACES:
		var fit := _fit(seat, site.at, ahead, site.look, site.whys)
		if not fit.is_empty():
			if _sees(seat, site, fit, ahead):
				return fit
			site.blind += 1
		site.look += 1
		if site.look == ANGLES.size() * OUT.size():
			site.look = 0
			var whys: Array = site.whys.keys()
			whys.sort_custom(func(a: String, b: String) -> bool: return site.whys[a] > site.whys[b])
			_one_less(seat, site, now, "no trench%s for a bunker at %s (%s)" % [" with a view" if site.blind > 0 else "", site.name,
				", ".join(whys.map(func(why: String) -> String: return "%d %s" % [site.whys[why], why]))])
			site.blind = 0
			site.whys = {}
			break
	return {}


## What fits at one of the places round a flag, or {} and one more for the reason in `whys`. The men there dig nothing
## further from it.
func _fit(seat: Dictionary, at: Vector3, ahead: Vector3, look: int, whys := {}) -> Dictionary:
	var spot: Vector3 = at + ahead.rotated(Vector3.UP, ANGLES[look / OUT.size()]) * OUT[look % OUT.size()]
	var fit: Dictionary = load(BUNKER).fit(seat.cmd.game, spot, seat.team)
	var why: String = fit.why.to_lower() if not fit.ok else "facing elsewhere" if fit.front.dot(ahead) < FACES \
		else "too far from the flag" if _off(fit.centre, at) > load(GUNS).REACH else ""
	if why == "":
		return fit
	whys[why] = whys.get(why, 0) + 1
	return {}


## After an order at a flag: what the other places there would see, a few at a time. Only for the log.
func _rate_others(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.works.others
	if his.is_empty():
		return
	for i in PLACES:
		var fit := _fit(seat, his.at, his.ahead, his.look)
		if not fit.is_empty() and _off(fit.centre, his.centre) > OTHER_M:
			his.best = maxf(his.best, load(GUNS)._view(seat, fit.centre, his.ahead))
		his.look += 1
		if his.look == ANGLES.size() * OUT.size():
			_say(seat, now, "the bunker at %s: view %.0f%%, %s" % [his.name, 100.0 * his.view,
				"no other place" if his.best < 0.0 else "the best other place %.0f%%" % (100.0 * his.best)])
			seat.works.others = {}
			return


## Whether a gun sees enough from there. How much that is goes into the log with the order.
func _sees(seat: Dictionary, site: Dictionary, fit: Dictionary, ahead: Vector3) -> bool:
	site.view = load(GUNS)._view(seat, fit.centre, ahead)
	return site.view >= load(GUNS).least_view


func _order(seat: Dictionary, site: Dictionary, fit: Dictionary, price: float, now: float) -> void:
	var cmd: Variant = seat.cmd
	if not cmd.net.spend(seat.team, price):
		return
	var bunker: Variant = cmd.game.build_bunker(fit, seat.team)
	if bunker == null:
		cmd.net.credit(seat.team, price)
		_one_less(seat, site, now, "the game refused a bunker at %s" % site.name)
		return
	cmd.war.took(seat.team, "works", price)
	site.merge({"id": bunker.get_instance_id(), "stands": false, "paid": price, "ordered": now, "dug": now}, true)
	seat.works.ordered += 1
	# At a base the game names one place only.
	_say(seat, now, "a bunker for %d men ordered at %s, %.0f m from it at %s, view %.0f%%" % [fit.n, site.name,
		_off(fit.centre, site.at), _at(fit.centre), 100.0 * site.view])
	if site.base == 0:
		seat.works.others = {"name": site.name, "at": site.at, "ahead": load(GUNS)._to_enemy(seat, seat.guns.flags[site.flag], site.at),
			"centre": fit.centre, "view": site.view, "look": 0, "best": -1.0}


# --- What becomes of it ---

func _follow_up(seat: Dictionary, site: Dictionary, now: float) -> void:
	if site.id == 0:
		return
	var bunker: Variant = _object(site.id)
	if bunker == null or bunker.fallen:
		_gone(seat, site, now)
		return
	if bunker.built:
		if not site.stands:
			site.stands = true
			if site.paid > 0.0:
				seat.works.built += 1
				_say(seat, now, "the bunker at %s stands, %.0f s after the order" % [site.name, now - site.ordered])
		if site.flag >= 0 and not seat.guns.flags[site.flag].held:
			if site.crew != 0:
				# The flag is lost, and they would go back there one by one.
				_let_go(_object(site.crew), bunker)
				site.merge({"crew": 0, "men": 0, "inside": 0}, true)
		elif site.flag < 0 and not _has_base(seat, site) and site.paid > 0.0 and _quiet(seat, site.at):
			# Without the base it isn't worth three men. While it stands the game would send them back in.
			_let_go(_object(site.crew), bunker)
			_take_down(seat, bunker)
			seat.works.sites.erase(site.base)
			_say(seat, now, "%s is gone, and he gives up its bunker" % site.name)
		else:
			_keep_crew(seat, site, bunker, now)
		return
	var ground: Variant = seat.cmd.game.trench
	var job: Dictionary = ground.works.get(bunker.site_cell, {})
	# By men or by a digger.
	if not job.get("crew", []).is_empty() or ground.machine_on(bunker.site_cell):
		site.dug = now
	elif site.paid > 0.0 and now - site.dug >= CALL_OFF_S:
		_call_off(seat, site, bunker, job.get("done", 0.0), now)
	elif site.flag >= 0:
		# A digger takes the job otherwise, and those flags lie in front (see fubarfor_guns.gd).
		for digger: Variant in load(DIGGERS).own_diggers(seat.cmd, seat.team):
			if is_instance_valid(digger) and digger.digger != null:
				digger.digger._refused[bunker.site_cell] = NEVER


## One that the enemy has captured is still there, but on their side.
func _has_base(seat: Dictionary, site: Dictionary) -> bool:
	var base: Variant = _object(site.base)
	return base != null and base.team == seat.team


func _gone(seat: Dictionary, site: Dictionary, now: float) -> void:
	_let_go(_object(site.crew), null)
	var what := "the bunker at %s is destroyed" % site.name if site.stands else "the site of the bunker at %s is gone" % site.name
	if site.stands:
		seat.works.lost += 1
	elif site.paid > 0.0:
		seat.works.dropped += 1
	site.merge({"id": 0, "crew": 0}, true)
	if site.paid > 0.0:
		_one_less(seat, site, now, what)
	else:
		_say(seat, now, what)


## The way the game takes down a player's.
func _take_down(seat: Dictionary, bunker: Variant) -> void:
	bunker.demolish()
	seat.cmd.game.bunkers.erase(bunker)
	bunker.queue_free()


func _call_off(seat: Dictionary, site: Dictionary, bunker: Variant, done: float, now: float) -> void:
	_take_down(seat, bunker)
	seat.cmd.net.credit(seat.team, site.paid * (1.0 - done))
	seat.works.dropped += 1
	site.id = 0
	_one_less(seat, site, now, "nobody built the bunker at %s for %.0f s, called off with %.0f%% of it done" % [site.name,
		CALL_OFF_S, 100.0 * done])


func _one_less(seat: Dictionary, site: Dictionary, now: float, what: String) -> void:
	site.tries -= 1
	site.next = now + AGAIN_S
	_say(seat, now, what + (", and he tries no more" if site.tries <= 0 else ""))


# --- Its crew ---

## In a saved match the crews have their marks, but what this part knew is gone. Whoever holds a bunker at a flag of his
## or at a base in front stays, and the others are free.
func _find_crews(seat: Dictionary, now: float) -> void:
	var points: Variant = seat.cmd.net.points
	for sq: Variant in seat.cmd.game.squads:
		if not _owns(seat, sq) or not sq.has_meta(CREW):
			continue
		# Flags that aren't in front any more keep theirs.
		for flag: Variant in [] if points == null else points.points:
			if flag.holder == seat.team and _off(flag.at, sq.cmd_at) <= FLAG_NEAR_M and _flag_site(seat, flag, now).id == 0:
				_has_one(seat, _flag_site(seat, flag, now), now)
		var held: Array = seat.works.sites.values().filter(func(site: Dictionary) -> bool:
			return site.stands and _off(_object(site.id).centre, sq.cmd_at) < 1.0)
		if held.is_empty():
			_let_go(sq, null)
		else:
			held[0].merge({"crew": sq.get_instance_id(), "paid": sq.get_meta(CREW)}, true)


## The men whom the game has sent in become a squad of their own. One who has lost his place gets one again.
func _keep_crew(seat: Dictionary, site: Dictionary, bunker: Variant, now: float) -> void:
	var cmd: Variant = seat.cmd
	var crew: Variant = _object(site.crew)
	var slots: Array = bunker.embrasures()
	var kinds: Dictionary = load(SOLDIER).Kind
	var open: int = slots.size() - (0 if crew == null else crew.alive().size())
	var came := []
	for slot: Variant in slots:
		var body: Variant = slot.reserved_by
		var man: Variant = body.brain if _owns(seat, body) else null
		# Anybody may also take cover in there for a moment.
		if man == null or not is_same(man.order_house, bunker) or is_same(man.squad, crew):
			continue
		if body.cls.kind == kinds.MANPADS:
			# Under a roof he can't fire at aircraft. The game takes nobody who leads his squad.
			_send_off(man, bunker)
			man.squad.make_leader(man)
		elif came.size() >= open or body.cls.kind == kinds.PORTER:
			# One of the crew was only away for a moment. And a porter goes on with his rounds between an outpost and here.
			_send_off(man, bunker)
		else:
			came.append(man)
	if crew == null and not came.is_empty():
		crew = cmd.war.party_of(seat.team, [], bunker.centre, "%d men hold the bunker at %s" % [came.size(), site.name])
		crew.set_meta(HELD, true)
		crew.set_meta(CREW, site.paid)
		crew.cmd = load(SQUAD).Cmd.HOLD
		crew.cmd_at = bunker.centre
		site.crew = crew.get_instance_id()
		_say(seat, now, "%d men hold the bunker at %s" % [came.size(), site.name])
	for man: Variant in came:
		_join(seat, man, crew)
	var men: Array = [] if crew == null else crew.alive()
	site.merge({"men": men.size(), "inside": 0}, true)
	for man: Variant in men:
		var free: Array = bunker.roof_slots([])
		if not free.is_empty() and man.order_house == null and not man.suspended and not load(ASSAULT).is_busy(man):
			man.hold_building(bunker, free[0].position, free[0])
		elif not free.is_empty() and is_same(man.order_house, bunker) \
				and not slots.any(func(slot: Variant) -> bool: return is_same(slot.reserved_by, man.body)):
			# He fetches rounds, say. The game would send another man in.
			free[0].reserved_by = man.body
			man.order_at = free[0].position
		if is_same(man.order_house, bunker):
			man.order_radius = STAYS_M
		site.inside += int(bunker.contains(man.body.global_position))


## An attack that his squad is in would count him as fallen otherwise, and after three in ten it breaks off.
func _join(seat: Dictionary, man: Variant, crew: Variant) -> void:
	var odds: Script = load(ESTIMATOR)
	var from: Variant = man.squad
	var whole: float = odds.men_equiv(odds.mix_of([from], []))
	seat.cmd.game.transfer_man(man, crew)
	seat.cmd.war.force.men_called_off(seat.team, from, 1, whole - odds.men_equiv(odds.mix_of([from], [])))


func _let_go(crew: Variant, bunker: Variant) -> void:
	if crew == null:
		return
	crew.remove_meta(HELD)
	crew.remove_meta(CREW)
	for man: Variant in crew.alive():
		_send_off(man, bunker)


## The game frees the place of a man who is in there, once he leaves. One who is still on his way would go in without
## an order too, and one that was kept for him while he was elsewhere would stay his.
func _send_off(man: Variant, bunker: Variant) -> void:
	man.clear_order()
	if bunker == null or bunker.contains(man.body.global_position):
		return
	for slot: Variant in bunker.embrasures():
		if is_same(slot.reserved_by, man.body):
			slot.reserved_by = null
		if is_same(man.cp, slot):
			man.cp = null


# --- Small things ---

func _object(id: int) -> Variant:
	return instance_from_id(id) if is_instance_id_valid(id) else null


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team \
		and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)


func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _at(where: Vector3) -> String:
	return "(%.0f, %.0f)" % [where.x, where.z]


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
