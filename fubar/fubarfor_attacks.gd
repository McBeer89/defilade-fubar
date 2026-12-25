extends RefCounted
## FUBAR's attacks. fubarfor.gd, beside this file, runs it every second of the match, inside
## his own turn. What it remembers is in seat.attacks.
##
## A squad on the march stops for any enemy it knows of, however far away. In the recordings his
## raids stood still for 9 of their 30 minutes with no enemy within 90 m, and one of them for two
## minutes with the nearest 534 m away.
##
## The game has a mark for this: enemies too far away to stop for. It gives it to squads on their
## way to a flag. For attacks it has the same, switched off in this version. So this asks for the
## mark every second, for his attacks. The game still decides who gets it: no squad with a known
## enemy within 90 m of it or 60 m of where it is going, and none under heavy fire.
##
## A squad has to stop somewhere to fight for its target, but not when nobody is there. In one match 24
## of his men stood 53 to 150 m from an empty flag for five minutes, held by a base 160 m away. In 30
## logs, all bots together, attacks knew of nobody at a flag 24 times, and took it once.
##
## A squad that knows of any enemy isn't taken into an attack either, and one that was taken stops for
## it on its way to where the attack gathers. So this asks for the mark there too, unless he leads. A lead
## he holds as the game would, and for the game more flags alone are none: it takes LEAD tickets more as well. In
## the real matches of 22 to 24 December he was ahead on flags for 235 minutes, and in 61 of them behind on tickets.
## When he has just taken something, he presses on all the same.
##
## The game sizes his attacks by the enemies he knows of, and by those he reckons with unseen: as many
## as he has bought himself, less those he has seen die. Late in a match that came to nobody at all,
## so he went to a flag he couldn't see with three men. With enough men free to go, he now reckons
## with UNSEEN. Without them he would only stop attacking, so then it is left to the game.
##
## It also counts his looks at the enemy, for the log. The game says "looked at point A" as soon as
## the squad meets an enemy anywhere on its way, and gives it 150 s for the whole walk. In one match
## that was so four times out of four, some 500 m short.
##
## And it counts why his squads stay out of an attack that is short of them. In one match no squad
## came to 38 of his 69 attacks, on both sides together, and 24 of those wanted only one.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const FORCE := "res://scripts/logistics/rts_force.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const ROSTER := "res://scripts/logistics/general_roster.gd"
const ODDS := "res://scripts/logistics/rts_estimator.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const FACILITY := "res://scripts/logistics/facility.gd"

## Marked again within this many seconds, it is still the same enemies he is walking past.
const SAME_WALK_S := 10.0
## How much further than he can see a man knows a place, as the game counts it for a look.
const SEEN_PAD := 6.0
## For this long after he has taken something, he presses on.
const MOMENTUM_S := 120.0
const LEAD := 8.0

## The enemies he reckons with besides those he knows of, on the whole map. The game expects a fifth
## of them at a flag, a third at a forward base and half at the last base. In the recordings 4 to 8
## men stood at most quiet flags, and 9 to 21 at half of the quiet forward bases. Attackers who were
## outnumbered at a flag took 1 of 43, and 16 of 25 when they weren't. The game never has him reckon
## with more than 90% of his own men, so a small army stays as bold as it was.
const UNSEEN := 50.0
## Men free to attack, or gathering for one, that it takes to do that: as many as an attack of the
## whole army takes (ATTACK_FLOOR in rts_army_goes.gd).
const FREE_MEN := 15
## The game's setting for that: (this many + what he has bought) x PRIOR - those he saw die - those he
## knows of.
const PRIOR := "ai_prior_scale"
const PRIOR_START := 8.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("attacks"):
		seat.attacks = {"squads": {}, "at": now, "passed": 0, "far_s": 0.0, "far_down": 0,
			"other_s": 0.0, "other_down": 0, "onto": 0, "looks": [], "saw": 0, "looking": {},
			"out": {}, "took_at": -INF, "presses": false, "short": [], "free": [], "men": 0}
	_count(seat, now)
	_count_looks(seat)
	seat.attacks.men = _gather(seat, now)
	_reckon(seat, seat.attacks.men)
	var before: Dictionary = seat.attacks.squads
	seat.attacks.squads = {}
	var force: Variant = seat.cmd.war.force
	var kinds: Script = load(FORCE)
	for g: Dictionary in force._groups.get(force._k(seat.team), []):
		# Not a look at the enemy, and not an answer to one of theirs: that one is there to fight.
		if g.phase not in [kinds.Phase.MOVE, kinds.Phase.ATTACK] or g.plan == kinds.Plan.PROBE \
				or g.has("answer"):
			continue
		for sq: Variant in g.get("secs", []):
			if not _owns(seat, sq) or sq.alive().is_empty():
				continue
			var id: int = sq.get_instance_id()
			var far_at: float = before.get(id, {}).get("far_at", -INF)
			var onto_at: float = before.get(id, {}).get("onto_at", -INF)
			var far := _mark(seat, force, g, sq)
			if far:
				seat.attacks.passed += int(now - far_at > SAME_WALK_S)
				far_at = now
				if _is_empty(g):
					seat.attacks.onto += int(now - onto_at > SAME_WALK_S)
					onto_at = now
			seat.attacks.squads[id] = {"men": sq.alive(), "far": far, "far_at": far_at, "onto_at": onto_at}
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("attacks", {})
	var out: Array[String] = []
	if his.get("far_s", 0.0) + his.get("other_s", 0.0) > 0.0:
		out.append("attacks: %d times past far enemies (%d men down in %.1f squad-minutes, %d in the other %.1f)" % [
			his.passed, his.far_down, his.far_s / 60.0, his.other_down, his.other_s / 60.0])
	if his.get("onto", 0) > 0:
		out.append("%d squads walked right onto a target with nobody there" % his.onto)
	if his.get("looks", []) != []:
		out.append("looks: %d of %d saw their target (men in each: %s)" % [his.saw, his.looks.size(),
			" ".join(his.looks)])
	var stay: Dictionary = his.get("out", {})
	if not stay.is_empty():
		var sum: int = stay.values().reduce(func(n: int, s: int) -> int: return n + s, 0)
		var whys := stay.keys()
		whys.sort_custom(func(a: String, b: String) -> bool: return stay[a] > stay[b])
		out.append("stayed out of attacks short of squads: %s (of %.1f squad-minutes)" % [", ".join(whys.map(
			func(why: String) -> String: return "%s %d%%" % [why, roundi(100.0 * stay[why] / sum)])), sum / 60.0])
	var small := _small(seat)
	if small != "":
		out.append(small)
	var ahead: Dictionary = his.get("ahead", {})
	if not ahead.is_empty():
		out.append("ahead on flags: %.1f min behind on tickets, %.1f less than %d ahead, %.1f in the lead" % [
			ahead.behind / 60.0, ahead.close / 60.0, LEAD, ahead.leads / 60.0])
	return ", ".join(out)


## What his squads are that are too small for an attack, at this moment. Of what is left of larger
## ones, also how many have no job, and how far the middle one is from where the game refills it.
func _small(seat: Dictionary) -> String:
	var cmd: Variant = seat.cmd
	var count := {}
	var idle := 0
	var ways := []
	for sq: Variant in cmd.game.squads:
		if not _owns(seat, sq) or sq.has_meta(&"hq_guard") or sq.alive().is_empty() \
				or sq.alive().size() >= load(FORCE).SECTION_MIN_MEN:
			continue
		var what := _what(sq)
		count[what] = count.get(what, 0) + 1
		if what == "remains":
			idle += int(not cmd._plan.has(sq.get_instance_id()))
			ways.append(_to_refill(seat, sq.centre()))
	if count.is_empty():
		return ""
	var said := PackedStringArray()
	for what: String in count:
		said.append("%s %d" % [what, count[what]])
	if ways.is_empty():
		return "small squads: " + ", ".join(said)
	ways.sort()
	var way: float = ways[ways.size() / 2]
	return "small squads: %s (of the remains %d without a job, refill %s)" % [", ".join(said), idle,
		"nowhere" if way == INF else "%d m off" % way]


## By the men it was made with, who the game remembers when they are dead. It has no such list for
## men it has split off from a squad.
func _what(sq: Variant) -> String:
	if sq.has_meta(&"op_garrison"):
		return "outpost crews"
	if sq.has_meta(&"fubar_crew"):
		return "bunker crews"
	var kinds: Dictionary = load(SOLDIER).Kind
	var made: Array = sq.get_meta(&"made_men", {}).values()
	var known := not made.is_empty()
	if not known:
		made = sq.alive().filter(func(man: Variant) -> bool: return man.body != null).map(
			func(man: Variant) -> int: return man.body.cls.kind)
	if sq.has_meta(&"wreck_crew") or sq.has_meta(&"howitzer_crew") or made.has(kinds.CREW):
		return "crews"
	if made.has(kinds.MANPADS):
		return "missile"
	if made.has(kinds.ATGM) or (made.has(kinds.ROCKET) and known and made.size() < load(FORCE).SECTION_MIN_MEN):
		return "anti-tank"
	if made.has(kinds.PORTER) or made.has(kinds.MEDEVAC):
		return "porters and medics"
	if made.has(kinds.ENGINEER):
		return "diggers"
	if not known:
		return "split off"
	return "remains" if made.size() >= load(FORCE).SECTION_MIN_MEN else "other teams"


## How far it is to the nearest place where the game puts new men into a squad: a barracks or a base
## of his side. It does so within 55 m.
func _to_refill(seat: Dictionary, from: Vector3) -> float:
	var net: Variant = seat.cmd.net
	var barracks: int = load(FACILITY).Kind.BARRACKS
	var way := INF
	for place: Variant in net.facilities.filter(func(f: Variant) -> bool:
			return is_instance_valid(f) and f.kind == barracks) + net.fobs:
		if is_instance_valid(place) and place.team == seat.team and place.built and place.hp > 0.0:
			way = minf(way, Vector2(place.global_position.x - from.x, place.global_position.z - from.z).length())
	return way


## The game has begun the attack itself, and knows of nobody at the target.
func _is_empty(g: Dictionary) -> bool:
	return g.phase == load(FORCE).Phase.ATTACK and g.get("weak", false)


## Asks for the mark while the squad is still on its way, and says whether the game gave it.
## Where it is going is the attack's line, about 100 m short of the target. A raid doesn't stop
## there, so it is on its way until the game would have it close in. To an empty target it is on its
## way all along.
func _mark(seat: Dictionary, force: Variant, g: Dictionary, sq: Variant) -> bool:
	var kinds: Script = load(FORCE)
	var at: Vector3 = g.target.at
	var here: Vector3 = sq.centre()
	var is_empty := _is_empty(g)
	if sq.ride_on or not (sq.in_contact() or sq.far_n >= 0) \
			or (g.phase == kinds.Phase.ATTACK and not is_empty and here.distance_to(at) <= kinds.CLOSE_WALK_UP):
		return false
	var to: Vector3 = g.ld if g.ld != Vector3.INF else at + force._back(g) * kinds.LD_DIST
	if is_empty:
		to = at
	seat.cmd.war._far_mark(sq, to, here.distance_to(to))
	return sq.far_n >= 0


## For the log: what walking on costs him. Counts the second that has just passed: the time his
## squads spent in attacks, and their men who went down, with the mark and without it.
func _count(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.attacks
	for squad: Dictionary in his.squads.values():
		var how := "far" if squad.far else "other"
		his[how + "_s"] += now - his.at
		for man: Variant in squad.men:
			if is_instance_valid(man) and (man.body.dead or man.body.downed):
				his[how + "_down"] += 1
	his.at = now


## The game ends a look in the same moment that it sees its target, so one that has just ended is
## checked once more.
func _count_looks(seat: Dictionary) -> void:
	var his: Dictionary = seat.attacks
	var force: Variant = seat.cmd.war.force
	var kinds: Script = load(FORCE)
	var running := {}
	for g: Dictionary in force._groups.get(force._k(seat.team), []):
		if g.plan != kinds.Plan.PROBE or g.phase == kinds.Phase.FORM:
			continue
		var squads: Array = g.get("secs", []).filter(func(sq: Variant) -> bool: return _owns(seat, sq))
		if squads.is_empty():
			continue
		var men: int = squads.reduce(func(n: int, sq: Variant) -> int: return n + sq.alive().size(), 0)
		if his.looking.has(g.id):
			running[g.id] = true
		else:
			running[g.id] = true
			his.looking[g.id] = {"squads": squads, "at": g.target.at, "saw": false}
			his.looks.append(str(men))
	for id: int in his.looking.keys():
		var look: Dictionary = his.looking[id]
		if not look.saw and look.squads.any(func(sq: Variant) -> bool: return _owns(seat, sq) and _sees(sq, look.at)):
			look.saw = true
			his.saw += 1
		if not running.has(id):
			his.looking.erase(id)


## Counts for the log why his squads stay out of an attack that is short of them, and lets in those
## that only a far enemy keeps out. Returns how many men are free to attack or gathering for one.
## Which attacks are short, and which squads could come, is also for fubarfor_relief.gd.
func _gather(seat: Dictionary, now: float) -> int:
	var cmd: Variant = seat.cmd
	var force: Variant = cmd.war.force
	var kinds: Script = load(FORCE)
	var groups: Array = force._groups.get(force._k(seat.team), [])
	if groups.any(func(g: Dictionary) -> bool: return g.phase == kinds.Phase.HOLD):
		seat.attacks.took_at = now
	var lead := _lead(seat)
	if lead != "":
		var ahead: Dictionary = seat.attacks.get_or_add("ahead", {"behind": 0, "close": 0, "leads": 0})
		ahead[lead] += 1
	var presses: bool = lead != "leads" or now - seat.attacks.took_at <= MOMENTUM_S
	var forming := groups.filter(func(g: Dictionary) -> bool: return g.phase == kinds.Phase.FORM and not g.has("answer"))
	var men := 0
	for g: Dictionary in forming:
		for sq: Variant in g.get("secs", []):
			if _owns(seat, sq) and not sq.alive().is_empty():
				men += sq.alive().size()
				if presses:
					_pass_by(seat, sq, g.assembly)
	var short := forming.filter(func(g: Dictionary) -> bool:
		return g.get("secs", []).size() < g.get("want", {}).get("sec", 0))
	var stay: Dictionary = seat.attacks.out
	seat.attacks.presses = presses
	seat.attacks.short = short
	seat.attacks.free = []
	for sq: Variant in cmd._my_squads(seat.team):
		if force.holds_section(sq):
			continue
		var to: Vector3 = sq.centre() if short.is_empty() else short[0].assembly
		var why := _kept_out(seat, sq, to)
		var guards: bool = cmd._plan.get(sq.get_instance_id(), {}).get("task", -1) == load(COMMANDER).Task.GARRISON
		var free := why.begins_with("free")
		var passes: bool = presses and not guards and why == "enemy far off"
		if passes or free:
			men += sq.alive().size()
			seat.attacks.free.append(sq.get_instance_id())
		if short.is_empty():
			continue
		stay[why] = stay.get(why, 0) + 1
		# With the mark a squad is free, until it's time to ask again.
		if passes or (presses and not guards and free and sq.far_n >= 0):
			_pass_by(seat, sq, to)
	return men


## "leads" with more flags than the others and, in a match with tickets, LEAD more of them than anybody else.
## With more flags alone, "behind" or "close" on tickets. Otherwise nothing.
func _lead(seat: Dictionary) -> String:
	var flags: Array = seat.cmd.war.points_held(seat.team)
	if flags[0] <= flags[1]:
		return ""
	var supply: Variant = seat.cmd.game.get("supply")
	var count: Variant = supply.get("rts_conquest") if is_instance_valid(supply) else null
	if not is_instance_valid(count):
		return "leads"
	var more := INF
	for side: int in count.tickets.size():
		if side != seat.team:
			more = minf(more, count.tickets[seat.team] - count.tickets[side])
	return "leads" if more >= LEAD else "close" if more >= 0.0 else "behind"


## Asks for the game's mark, or for it once more: it lasts for five seconds.
func _pass_by(seat: Dictionary, sq: Variant, to: Vector3) -> void:
	if not sq.ride_on and (sq.in_contact() or sq.far_n >= 0):
		seat.cmd.war._far_mark(sq, to, sq.centre().distance_to(to))


func _reckon(seat: Dictionary, men: int) -> void:
	var cmd: Variant = seat.cmd
	var sheet: Dictionary = load(ROSTER)._sheet[seat.key]
	if men >= FREE_MEN:
		var known: float = load(ODDS).men_equiv(cmd.brain.intel.mix_all(seat.team))
		var died: int = cmd.brain._kills_total.get(seat.team, 0)
		sheet[PRIOR] = (UNSEEN + died + known) / (PRIOR_START + cmd.economy.units_bought(seat.team))
	elif seat.entry.dials.has(PRIOR):
		sheet[PRIOR] = seat.entry.dials[PRIOR]
	else:
		sheet.erase(PRIOR)


## The first of the game's checks that keeps this squad from the attack: some take it before attacks
## get their pick, and the rest are the attack's own. One that passes them all comes with its job.
func _kept_out(seat: Dictionary, sq: Variant, to: Vector3) -> String:
	var cmd: Variant = seat.cmd
	var jobs: Dictionary = load(COMMANDER).Task
	var job: int = cmd._plan.get(sq.get_instance_id(), {}).get("task", -1)
	if sq.alive().size() < load(FORCE).SECTION_MIN_MEN:
		return "under 3 men"
	if cmd.ops.holds_squad(sq):
		return "in an operation"
	if cmd.war.is_picket(seat.team, sq):
		return "at a flag"
	if cmd.war.is_scout(seat.team, sq):
		return "scouting"
	if job == jobs.DIG:
		return "digging"
	if cmd.war.stuck_out(sq):
		return "got stuck"
	if sq.ammo_state() < cmd.generals[seat.team].attack_ammo:
		return "short of rounds"
	if sq.in_contact():
		return "enemy near" if cmd.war._held_by_contact(sq, to) else "enemy far off"
	return "free (%s)" % (jobs.find_key(job).to_lower() if job >= 0 else "no job")


func _sees(sq: Variant, at: Vector3) -> bool:
	return sq.alive().any(func(man: Variant) -> bool:
		return man.body.global_position.distance_to(at) <= man.body.cls.sight_range + SEEN_PAD)


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team \
		and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)
