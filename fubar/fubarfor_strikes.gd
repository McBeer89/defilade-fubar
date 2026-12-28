extends RefCounted
## FUBAR's helicopter strikes at enemy bases. fubarfor.gd, beside this file, runs it every second of
## the match, inside his own turn. What it remembers is in seat.strikes.
##
## A lost base costs its side 25 tickets, as many as 25 dead men, and all it brings in. Two
## helicopters of a player's took a whole one down in 8 seconds, from 100 m away. But in 19 recorded matches no
## bot ever tried: the game sends their helicopters after vehicles, men and single buildings. In
## minutes 10 to 20 there, 4 of 5 bases away from the headquarters had no missile man within 170 m,
## and 3 of 4 headquarters had one.
##
## So a helicopter with its rockets on board flies at a base he knows of, near ones sooner than far, and one on a
## rich place sooner than one on plain ground. It goes round one side where he knows of fewer enemies than on the
## straight way, and of fewer of their bases, as that player did. It stays away from the anti-air he knows of. Its
## way home is chosen like that too. The game would bring it back straight: that is how his first one was shot down,
## over the next base. Once it has turned for its pad, or while no base has a way in, the game has it: it may
## support an attack meanwhile.
##
## Never at a headquarters: missile men guard it from the start, and one flight isn't enough for it. In the
## matches of 22 and 23 December his strikes destroyed 19 of 23 bases that had no missile man within 170 m when he
## set out, for 4 helicopters. With one there it was 1 of 9 for 3 helicopters, and 1 of 14 headquarters for 8.
## Wherever the recordings show it he hadn't known of those men.
##
## The game tells its generals of an enemy base only when their soldiers see it. A person's map also
## shows the bases that their side's vehicles and helicopters pass, so he remembers those as well. In 8 of 9
## recordings he knew of one besides the headquarters by 13:06, before his first helicopter was there.
##
## GAMBIT has a rule of his own for his helicopters (gambit_wings.gd): whoever comes onto his ground, the flag he
## attacks, and a lone vehicle, in that order. All of that comes first. But he keeps them away from enemy bases, and in
## between they have no orders: that is when one flies here.
##
## Before each of those flights, and in every second of it, he looks for anti-air on the straight way. But the game's
## generals count on 240 m for any anti-air vehicle, and RED's hits out to 260. On 26 December one flew at a tank to
## about that distance, and was shot down. So he gets the real reach from here, in the list he keeps of what his
## helicopters have seen themselves. And once one turns for home he looks no more: it flies round from here as well.
##
## On its way to a point it looks for no targets. By itself it turns to any vehicle or group of men within 200 m, and
## fires its rockets at them. It needs nearly all of them for one base, and a new load costs 400.
##
## While one is under way, the game has it down as called back and as looking at a place, and leaves it alone. A hurt or
## an empty one turns for its pad by itself, so while it flies round on its way home, it has none. The
## game saves only while it is paused, so both go back when the game stops, and again when it goes on.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const DAMAGE := "res://scripts/logistics/structure_damage.gd"
const INTEL := "res://scripts/logistics/rts_intel.gd"

## The share of its rockets it sets out with at least. A load of about 40 is enough for one base.
const LOADED := 0.75
## One that carries fewer than this strikes no base. A Hind's 16 took a quarter to half of one, and
## the game's generals have a base mended that is below 75%, long before the next flight comes.
const LEAST_ROCKETS := 30
## The game doesn't get it for other tasks while it takes on rockets. Until those are paid for, he waits for so long
## after it fired the last one. The way home is part of that.
const LOADING_S := 180.0
## How much sooner he goes for a base he has damaged, and the distance in metres that halves his interest in one.
const DAMAGED := 1.5
const HALF_AS_GOOD := 800.0
## How far a vehicle sees a base on a person's map, in metres.
const SEES := 58.0
## A base with his own side's men this near is left alone, in metres.
const OWN_MEN := 45.0
## A way round passes the middle of the straight one at this distance. Nearer bases need none.
const ROUND := 400.0
const STRAIGHT := 400.0
const EDGE := 60.0
## Each enemy he knows of this near to a way counts like so many metres more, and how sure he has to
## be that the enemy is still there.
const SEEN_NEAR := 130.0
const SEEN_COSTS := 100.0
const SURE := 0.3
## So does each other base of theirs this near, as missile men come out of the barracks there, and on
## the way home each anti-air he knows of within its reach.
const BASE_NEAR := 150.0
## A way round is up to 494 m longer, so he never flies past a single one that he can go round.
const BASE_COSTS := 500.0
const ANTI_AIR_COSTS := 1000.0
## And up to so much more, the nearer the way comes to it. If he can't get out of its reach, he still doesn't fly over it.
const NEARER_COSTS := 3000.0
## It turns for the next leg this near to the point it flies to, and doesn't turn back any more this
## near to the base.
const THERE := 70.0
const COMMITTED := 220.0
## He leaves a base alone for so long after losing a helicopter there, after one was hit there or used up its
## flares, and after turning back.
const LOST_S := 600.0
const HIT_S := 300.0
const TURNED_S := 120.0
## After so many flights in a row that got no base lower than an earlier one had, he strikes nothing
## for so long.
const IN_VAIN := 3
const REST_S := 600.0
const LONGEST_S := 180.0
## After this long on its way round, it flies straight home.
const HOME_S := 60.0
## The game looks for a target when this runs out. It is set again every second.
const NO_TARGET_S := 2.0
const WINGS := "res://scripts/logistics/gambit_wings.gd"
const ARMS := "res://scripts/logistics/gambit_arms.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const FACTION := "res://scripts/core/faction.gd"
const SAM_HULL := "res://scripts/vehicles/sam_hull.gd"
## He stays this much further away from an anti-air vehicle than it reaches, in metres: it moves about its place, and he
## only knows where it was seen.
const BEYOND := 20.0
## What his rows in GAMBIT's list begin with.
const OURS := "fubar"

## His seats, for paused().
var _seats := {}
## Whether the game's rule for helicopters is the one we know, or null before the first look.
var _is_known: Variant = null
## The same for the reach of anti-air vehicles.
var _says_reach: Variant = null
## And for the place a helicopter flies to.
var _says_goal: Variant = null
## And for what a truck's load is worth at a place.
var _says_worth: Variant = null


func run(seat: Dictionary, now: float) -> bool:
	var air: Variant = seat.cmd.air
	if air == null:
		return true
	if not _fits(air):
		return true
	if not seat.has("strikes"):
		# In "last", for each of his helicopters: the flight it is on or flies home from, or an empty one.
		seat.strikes = {"flights": {}, "last": {}, "wary": {}, "damaged": {}, "loading": {}, "vain": 0, "rest": 0.0, "now": [],
			"flown": 0, "fallen": {}, "lost": 0, "found": {}, "told": {}}
		_seats[seat.key] = seat
	var his: Dictionary = seat.strikes
	_no_hinds(seat, now)
	var alive := {}
	_tell_who_fired(seat)
	_look_out(seat, now)
	_tell_gambit(seat)
	his.now = []
	for v: Variant in _helicopters(seat):
		var id: int = v.get_instance_id()
		alive[id] = true
		var seen: Dictionary = his.loading.get_or_add(id, {"rockets": -1})
		if seen.rockets != v.heli.rockets:
			seen.rockets = v.heli.rockets
			seen.at = now
		if his.flights.has(id):
			his.now.append("on its way home" if his.flights[id].has("pad") else "under way")
			_follow(seat, v, his.flights[id], now)
		else:
			if not his.last.has(id) or not v.heli.airborne():
				his.last[id] = {}
			his.now.append("on its way home" if _goes_round(seat, v, now) else _send(seat, v, now))
	for id: int in his.last.keys().filter(func(one: int) -> bool: return not alive.has(one)):
		_lost(seat, id, now)
	return true


## Whether GAMBIT's rule for helicopters is there in the shape we know. Without it they would get two orders at a time.
func _fits(air: Variant) -> bool:
	if _is_known == null:
		_is_known = "_held" in air and "_looking" in air and ResourceLoader.exists(WINGS) and load(WINGS).get_script_method_list().any(
			func(method: Dictionary) -> bool: return method.name == "_mine" and method.args.size() == 1)
		if not _is_known:
			print("[fubarfor] an update changed the rule for GAMBIT's helicopters: no strikes at enemy bases")
	return _is_known


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("strikes", {})
	if his.is_empty():
		return ""
	if his.flown + his.lost == 0 and his.now.is_empty():
		return "helicopter strikes: no helicopter yet"
	return "helicopter strikes: %d flown, %d bases destroyed, %d helicopters lost, %d bases found; now: %s" % [his.flown,
		his.fallen.size(), his.lost, his.found.size(), ", ".join(his.now) if not his.now.is_empty() else "no helicopter"]


func paused(stopped: bool) -> void:
	for seat: Dictionary in _seats.values():
		if not is_instance_valid(seat.cmd):
			continue
		# It is back a second after the match goes on.
		_forget(seat)
		for id: int in seat.strikes.flights:
			var flight: Dictionary = seat.strikes.flights[id]
			if stopped:
				_release(seat, id)
				_give_pad(seat, id, flight)
			else:
				_claim(seat, id, flight)
				if flight.has("pad") and is_instance_id_valid(id):
					instance_from_id(id).heli.pad = Vector3.INF


## A helicopter of GAMBIT's is his own again.
func give_back(seat: Dictionary) -> void:
	var flights: Dictionary = seat.get("strikes", {}).get("flights", {})
	_forget(seat)
	for id: int in flights:
		_release(seat, id)
		_give_pad(seat, id, flights[id])
		# Its order still takes it to the turn, and there it would stay.
		if flights[id].has("pad") and is_instance_id_valid(id) and not instance_from_id(id).dead:
			instance_from_id(id).order_to(instance_from_id(id).heli.pad)
	seat.erase("strikes")
	_seats.erase(seat.key)


## While the game has it down as called back, GAMBIT's own rule for helicopters leaves it alone, for a minute. As on
## its way to look at a place, the game doesn't count it as free for anything else either.
func _claim(seat: Dictionary, id: int, flight: Dictionary) -> void:
	seat.cmd.air._held[id] = seat.cmd.air._now()
	seat.cmd.air._looking[id] = flight.at


func _release(seat: Dictionary, id: int) -> void:
	seat.cmd.air._held.erase(id)
	seat.cmd.air._looking.erase(id)


## RED's GAMBIT only ever buys a Hind, whose 16 rockets are too few for a base. The KA-52 has 40 of the same, so FUBAR
## gets that one instead, if it costs no more. It has no gun and carries nobody.
static func aircraft(cmd: Variant, team: int, unit: int) -> int:
	var kinds: Dictionary = load(VEHICLE).Kind
	var helipad: int = load(FACILITY).Kind.HELIPAD
	if unit != kinds.HIND or not load(FACTION).fields(cmd.game.faction_of(team), kinds.KA52) \
			or cmd._unit_cost(helipad, kinds.KA52, team) > cmd._unit_cost(helipad, unit, team):
		return unit
	return kinds.KA52


## GAMBIT orders Hinds, so the one on order is swapped. In your seat it can be yours, and then it stays one: only
## GAMBIT's own orders are in his count.
func _no_hinds(seat: Dictionary, now: float) -> void:
	var arms: Script = load(ARMS)
	var ordered: int = arms.bought.get(seat.team, {}).get("gunship", 0) if "bought" in arms else 0
	var before: int = seat.strikes.get("ordered", ordered)
	seat.strikes.ordered = ordered
	if seat.cmd.name == &"RtsSeat_you" and ordered <= before:
		return
	# Beside a KA-52, a Hind on order is for carrying men (fubarfor_lift.gd).
	if _helicopters(seat).any(func(v: Variant) -> bool: return v.kind == load(VEHICLE).Kind.KA52):
		return
	for pad: Variant in seat.cmd.net.facilities:
		if not _owns(seat, pad) or pad.kind != load(FACILITY).Kind.HELIPAD:
			continue
		for i: int in pad.queue.size():
			var unit := aircraft(seat.cmd, seat.team, pad.queue[i])
			if unit != pad.queue[i]:
				pad.queue[i] = unit
				_say(seat, now, "the Hind on order becomes a KA-52")


## His attack helicopters. One with a gun in its door is for carrying men.
func _helicopters(seat: Dictionary) -> Array:
	return seat.cmd.game.vehicles.filter(func(v: Variant) -> bool:
		return _owns(seat, v) and not v.dead and not v.player and v.heli != null and v.heli.door_gun == null)


## An anti-air vehicle gives itself away when it fires at a helicopter. The game then takes that one back from its task,
## and notes the vehicle. But it tells only its first general, and beside an ally that is another one.
func _tell_who_fired(seat: Dictionary) -> void:
	var cmd: Variant = seat.cmd
	if is_same(cmd, cmd.game.rts_commander):
		return
	for v: Variant in cmd.game.vehicles:
		if not _owns(seat, v) or v.dead or v.heli == null or v.heli.evade == null:
			continue
		var told: Dictionary = seat.strikes.told.get_or_add(v.get_instance_id(), {})
		var known: Dictionary = v.heli.evade._known
		for id: int in known:
			if told.get(id, -INF) < known[id].told and is_instance_id_valid(id):
				told[id] = known[id].told
				cmd.air.fired_on(v, instance_from_id(id))


## The enemy bases that a vehicle of his side passes now, and that no soldier has seen.
func _look_out(seat: Dictionary, now: float) -> void:
	var picture: Variant = seat.cmd._pic(seat.team)
	var eyes: Array = seat.cmd.game.vehicles.filter(func(v: Variant) -> bool:
		return is_instance_valid(v) and v.team == seat.team and not v.dead)
	for base: Variant in seat.cmd.net.fobs:
		if not is_instance_valid(base) or base.team == seat.team or not base.built or base.hp <= 0.0:
			continue
		var id: int = base.get_instance_id()
		if not [picture.rule_bases, picture.bases, seat.strikes.found].any(func(known: Dictionary) -> bool: return known.has(id)) \
				and eyes.any(func(v: Variant) -> bool: return _apart(v.global_position, base.global_position) <= SEES):
			seat.strikes.found[id] = true
			_say(seat, now, "a vehicle of his side finds an enemy base at (%.0f, %.0f)" % [base.global_position.x, base.global_position.z])


# --- Setting out ---

## Says what it does now, for the log.
func _send(seat: Dictionary, v: Variant, now: float) -> String:
	if v.heli.rockets_max < LEAST_ROCKETS:
		return "too few rockets for a base"
	# It takes on flares with the rockets. With its last ones gone, at the second missile, it turns for home.
	var is_loaded: bool = v.heli.rockets >= v.heli.rockets_max * LOADED and v.heli.flares >= v.heli.FLARE_SALVOS
	var bases := _targets(seat, v.global_position, now)
	if now < seat.strikes.rest:
		return "no strikes for a while, as the last got nowhere"
	if bases.is_empty():
		return "no base to strike"
	if not is_loaded and not _is_loading(seat, v, now):
		return "gets no rockets"
	var goal: Variant = null
	var way: Array[Vector3] = []
	for base: Variant in bases:
		if not _own_men_near(seat, base.global_position):
			way = _way_in(seat, v.global_position, base.global_position)
			if not way.is_empty():
				goal = base
				break
	if goal == null:
		return "no way in"
	if not is_loaded:
		return "takes on rockets, %d of %d" % [v.heli.rockets, v.heli.rockets_max]
	var why := _busy(seat, v)
	if why != "":
		return why
	var flight := {"base": goal.get_instance_id(), "at": goal.global_position, "way": way, "since": now, "hp": goal.hp,
		"low": seat.strikes.damaged.get(goal.get_instance_id(), goal.hp)}
	if not _fly_on(seat, v, flight):
		seat.strikes.wary[flight.base] = now + TURNED_S
		return "may not attack it"
	seat.strikes.flights[v.get_instance_id()] = flight
	seat.strikes.last[v.get_instance_id()] = flight
	seat.strikes.flown += 1
	_claim(seat, v.get_instance_id(), flight)
	_say(seat, now, "his helicopter sets out against the enemy base at (%.0f, %.0f), %s" % [flight.at.x, flight.at.z,
		"straight" if way.size() == 1 else "round by (%.0f, %.0f)" % [way[0].x, way[0].z]])
	return "sets out"


## What keeps a loaded one from a strike, or nothing.
func _busy(seat: Dictionary, v: Variant) -> String:
	var heli: Variant = v.heli
	var id: int = v.get_instance_id()
	var his: Dictionary = load(WINGS)._mine(seat.team)
	if heli.down() or heli.damaged() or v.hp < v.max_hp() * heli.HURT_HOME:
		return "hurt"
	if his.fly.has(id) or his.last.has(id):
		return "flies for GAMBIT"
	var why := _is_taken(seat, v)
	if why != "":
		return why
	if heli.has_orders():
		return "busy: under orders"
	return ""


## Whether it is about something that isn't to be disturbed, or nothing.
func _is_taken(seat: Dictionary, v: Variant) -> String:
	var heli: Variant = v.heli
	var id: int = v.get_instance_id()
	if seat.cmd.air._held.has(id):
		return "busy: called back"
	if seat.cmd.air._lift.has(id):
		return "busy: carries men"
	if heli.evade != null and heli.evade.active():
		return "busy: gets away from anti-air"
	if v.bay != null and (v.bay.aboard() > 0 or v.bay.has_claims()):
		return "busy: men in it or about to get in"
	return ""


## Whether a new load is paid for, or its last rocket or its last strike wasn't long ago.
func _is_loading(seat: Dictionary, v: Variant, now: float) -> bool:
	return v.heli._rearm_paid or now - seat.strikes.loading[v.get_instance_id()].at < LOADING_S


## The enemy bases he knows of that are worth a strike now, the best first.
func _targets(seat: Dictionary, from: Vector3, now: float) -> Array:
	var worth := {}
	for base: Variant in _known_bases(seat):
		var id: int = base.get_instance_id()
		if now < seat.strikes.wary.get(id, 0.0) or seat.cmd.net.is_main_fob(base):
			continue
		worth[base] = _pays(seat, base.global_position) * (DAMAGED if seat.strikes.damaged.has(id) else 1.0) \
				/ (1.0 + _apart(from, base.global_position) / HALF_AS_GOOD)
	var out := worth.keys()
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return worth[a] > worth[b])
	return out


## What a truck brings a base at this place, as the game has it: in the middle of a rich place 2.5 times as much as on
## plain ground.
func _pays(seat: Dictionary, at: Vector3) -> float:
	var net: Variant = seat.cmd.net
	if _says_worth == null:
		_says_worth = net.get_method_argument_count("area_value") == 1
		if not _says_worth:
			print("[fubarfor] an update changed what a place is worth: he strikes the nearest bases first, rich or not")
	return net.area_value(at) if _says_worth else 1.0


func _known_bases(seat: Dictionary) -> Array:
	var picture: Variant = seat.cmd._pic(seat.team)
	var out := {}
	for known: Dictionary in [picture.rule_bases, picture.bases, seat.strikes.found]:
		for id: int in known:
			var base: Variant = instance_from_id(id)
			if base != null and base.team != seat.team and base.hp > 0.0:
				out[base] = true
	return out.keys()


## The anti-air he knows of: where, and how far away from it he stays.
func _anti_air(seat: Dictionary) -> Array:
	var tasks: Variant = seat.cmd.air.task()
	var flak: Array = tasks._flak_list(seat.team, seat.cmd.brain.intel, tasks._now())
	var reach := _reach(seat, tasks)
	if reach <= 0.0:
		return flak
	return flak.map(func(one: Array) -> Array: return [one[0], reach] if one[1] == tasks.AA_HULL_R else one)


## The same for an anti-air vehicle of theirs, or 0 when the game says it elsewhere by now.
func _reach(seat: Dictionary, tasks: Variant) -> float:
	if _says_reach == null:
		_says_reach = "AA_HULL_R" in tasks and ResourceLoader.exists(SAM_HULL) and load(SAM_HULL).get_script_method_list().any(
			func(method: Dictionary) -> bool: return method.name == "spec_of" and method.args.size() == 1) \
			and load(SAM_HULL).spec_of(seat.cmd.game.faction_of(1 - seat.team)).has("reach")
		if not _says_reach:
			print("[fubarfor] an update changed the reach of anti-air vehicles: helicopters stay as far away as GAMBIT's do")
	return load(SAM_HULL).spec_of(seat.cmd.game.faction_of(1 - seat.team)).reach + BEYOND if _says_reach else 0.0


## GAMBIT forgets a row after two minutes. These are new every second, so what is gone from his picture is gone here.
func _tell_gambit(seat: Dictionary) -> void:
	_forget(seat)
	seat.strikes.seen = load(WINGS)._mine(seat.team).get("seen", {})
	var flak := _anti_air(seat)
	for i in flak.size():
		seat.strikes.seen[OURS + str(i)] = [flak[i][0], flak[i][1], seat.cmd.air._now()]


func _forget(seat: Dictionary) -> void:
	var seen: Dictionary = seat.get("strikes", {}).get("seen", {})
	for key: Variant in seen.keys():
		if key is String and key.begins_with(OURS):
			seen.erase(key)


func _own_men_near(seat: Dictionary, at: Vector3) -> bool:
	return seat.cmd.game.squads.any(func(sq: Variant) -> bool:
		return is_instance_valid(sq) and sq.team == seat.team and sq.alive().any(func(man: Variant) -> bool:
			return _apart(man.body.global_position, at) <= OWN_MEN))


# --- The way in, and home ---

## The points to fly to, the base last. Empty when anti-air he knows of closes every way.
func _way_in(seat: Dictionary, from: Vector3, base: Vector3) -> Array[Vector3]:
	return _way(seat, from, base, func(way: Array[Vector3]) -> float: return INF if _is_closed(seat, from, way) else 0.0)


## The points to fly to, the pad last. There is always one, because it can't stay.
func _way_home(seat: Dictionary, from: Vector3, pad: Vector3) -> Array[Vector3]:
	var flak := _anti_air(seat)
	return _way(seat, from, pad, func(way: Array[Vector3]) -> float:
		return flak.reduce(func(sum: float, one: Array) -> float:
			var far := _passes(from, way, one[0])
			return sum if far > one[1] else sum + ANTI_AIR_COSTS + NEARER_COSTS * (1.0 - far / one[1]), 0.0))


## The shortest way, when each enemy and each of their bases that he knows of beside it counts like so
## many metres more, and what "more" says as well.
func _way(seat: Dictionary, from: Vector3, to: Vector3, more: Callable) -> Array[Vector3]:
	var clock: float = seat.cmd.air.task()._now()
	var foes: Array = seat.cmd.brain.intel._rec.get(seat.team, {}).values().filter(func(foe: Dictionary) -> bool:
		return load(INTEL).conf_of(foe, clock) >= SURE)
	var bases := _known_bases(seat)
	var best: Array[Vector3] = []
	var least := INF
	for way: Array[Vector3] in _ways(from, to, seat.cmd.game.arena.half - EDGE):
		var cost: float = more.call(way) + _length(from, way) \
			+ SEEN_COSTS * foes.filter(func(foe: Dictionary) -> bool: return _passes(from, way, foe.pos) <= SEEN_NEAR).size() \
			+ BASE_COSTS * bases.filter(func(base: Variant) -> bool:
				return _passes(from, way, base.global_position) <= BASE_NEAR).size()
		if cost < least:
			least = cost
			best = way
	return best


func _ways(from: Vector3, to: Vector3, half: float) -> Array:
	var straight: Array[Vector3] = [to]
	var out := [straight]
	if _apart(from, to) < STRAIGHT:
		return out
	var aside := Vector3(to.z - from.z, 0.0, from.x - to.x).normalized() * ROUND
	for by: Vector3 in [(from + to) / 2.0 + aside, (from + to) / 2.0 - aside]:
		var way: Array[Vector3] = [Vector3(clampf(by.x, -half, half), 0.0, clampf(by.z, -half, half)), to]
		out.append(way)
	return out


## A single missile man at the base is enough: with one there, 1 of 9 strikes destroyed it.
func _is_closed(seat: Dictionary, from: Vector3, way: Array[Vector3]) -> bool:
	return _anti_air(seat).any(func(one: Array) -> bool: return _passes(from, way, one[0]) <= one[1])


## How near a way comes to a place, in metres.
func _passes(from: Vector3, way: Array[Vector3], place: Vector3) -> float:
	var there := _on_map(place)
	var start := _on_map(from)
	var least := INF
	for point in way:
		least = minf(least, there.distance_to(Geometry2D.get_closest_point_to_segment(there, start, _on_map(point))))
		start = _on_map(point)
	return least


func _length(from: Vector3, way: Array[Vector3]) -> float:
	var out := 0.0
	for point in way:
		out += _apart(from, point)
		from = point
	return out


# --- Under way ---

func _follow(seat: Dictionary, v: Variant, flight: Dictionary, now: float) -> void:
	# The game takes one back that a vehicle has shot at: it isn't down as looking any more then.
	if seat.cmd.air._looking.has(v.get_instance_id()):
		_claim(seat, v.get_instance_id(), flight)
	# On its way to a point, there or home.
	if flight.way.size() > 1:
		v.heli._look_t = NO_TARGET_S
	if flight.has("pad"):
		if _apart(v.global_position, flight.way[0]) <= THERE or now - flight.since > HOME_S or not v.heli.has_orders():
			_let_go(seat, v)
			v.order_to(v.heli.pad)
		return
	var base: Variant = instance_from_id(flight.base)
	if base == null or base.hp <= 0.0:
		seat.strikes.fallen[flight.base] = true
		seat.strikes.vain = 0
		_say(seat, now, "the enemy base at (%.0f, %.0f) is destroyed, %.0f s after his helicopter set out" % [
			flight.at.x, flight.at.z, now - flight.since])
		_end(seat, v, now)
		return
	if base.hp < flight.hp:
		seat.strikes.damaged[flight.base] = minf(base.hp, flight.low)
	# Its rockets hit friend and enemy alike, and the game doesn't ask who is there.
	if _own_men_near(seat, flight.at):
		_turn_back(seat, v, flight, "men of his side are there", now)
		return
	var far := _apart(v.global_position, flight.at)
	if far > COMMITTED and _is_closed(seat, v.global_position, flight.way):
		_turn_back(seat, v, flight, "anti-air on its way", now)
	elif flight.way.size() > 1 and _apart(v.global_position, flight.way[0]) <= THERE:
		flight.way.remove_at(0)
		if not _fly_on(seat, v, flight):
			# For 90 s it remembers an anti-air vehicle that has fired at it, and attacks nothing in its reach.
			_turn_back(seat, v, flight, "the game doesn't let it attack", now)
	elif now - flight.since > LONGEST_S or _is_over(seat, v, flight):
		_say(seat, now, "his helicopter breaks off, the enemy base at (%.0f, %.0f) lost %.0f of %.0f" % [
			flight.at.x, flight.at.z, flight.hp - base.hp, flight.hp])
		# Whoever hit it is still there. Not because the base is mended by then: of 15 that were hit and stood,
		# 11 were as damaged as before three minutes later, or worse.
		if v.heli.damaged() or (v.heli._going_home and v.heli.rockets > 0):
			seat.strikes.wary[flight.base] = now + HIT_S
		seat.strikes.vain = 0 if base.hp < flight.low else seat.strikes.vain + 1
		if seat.strikes.vain >= IN_VAIN:
			seat.strikes.vain = 0
			seat.strikes.rest = now + REST_S
		_end(seat, v, now)


func _turn_back(seat: Dictionary, v: Variant, flight: Dictionary, why: String, now: float) -> void:
	_say(seat, now, "his helicopter turns back, %.0f m before the enemy base at (%.0f, %.0f): %s" % [
		_apart(v.global_position, flight.at), flight.at.x, flight.at.z, why])
	seat.strikes.wary[flight.base] = now + TURNED_S
	_end(seat, v, now, true)


## Out of rockets, hurt, or without its order. The game turns one for home itself when it is out of
## flares, say, and takes one back that a vehicle has shot at. It may also drop its target and pick men instead: the
## vehicle's own order says nothing of that.
func _is_over(seat: Dictionary, v: Variant, flight: Dictionary) -> bool:
	return v.heli.rockets <= 0 or v.heli.damaged() or v.heli._going_home or not v.heli.has_orders() \
		or (flight.way.size() == 1 and v.heli.target_struct == null) or not seat.cmd.air._looking.has(v.get_instance_id())


## To the next point, or at the base. A base that his side's men are taking isn't shot at. Like the
## game's own runs, it attacks from further off where he knows of defenders.
func _fly_on(seat: Dictionary, v: Variant, flight: Dictionary) -> bool:
	if flight.way.size() > 1:
		v.order_to(flight.way[0])
		v.heli._look_t = NO_TARGET_S
		return true
	var base: Variant = instance_from_id(flight.base)
	var target: Variant = load(DAMAGE).Target.new(base)
	target.asker = seat.team
	if not v.attack(target):
		return false
	if seat.cmd.air.task()._held(seat.team, seat.cmd.brain.intel, flight.at):
		v.heli.range_attack = true
	return true


## Home when it is hurt, out of flares or short of rockets. By itself an empty one stays there for up
## to 26 s, and one with guided missiles left, which it has only for vehicles, until those are gone too.
func _end(seat: Dictionary, v: Variant, now: float, turns_back := false) -> void:
	var pad: Vector3 = v.heli.pad
	seat.strikes.loading[v.get_instance_id()].at = now
	if pad == Vector3.INF or not (turns_back or v.heli._going_home or v.heli.damaged()
			or v.heli.rockets < v.heli.rockets_max * LOADED):
		_let_go(seat, v)
		return
	var way := _way_home(seat, v.global_position, pad)
	if way.size() == 1:
		_let_go(seat, v)
	else:
		seat.strikes.flights[v.get_instance_id()].merge({"pad": pad, "way": way, "since": now}, true)
		v.heli.pad = Vector3.INF
		v.heli._look_t = NO_TARGET_S
		_say(seat, now, "it flies home round by (%.0f, %.0f)" % [way[0].x, way[0].z])
	v.order_to(way[0])


## One that flew for GAMBIT turns for its pad straight over whatever is there. It goes round the anti-air he knows of
## instead, once a flight, if there is such a way.
func _goes_round(seat: Dictionary, v: Variant, now: float) -> bool:
	if _says_goal == null:
		_says_goal = v.heli.has_method("order_point")
		if not _says_goal:
			print("[fubarfor] an update changed where a helicopter says it flies to: GAMBIT's fly home straight")
	if not _says_goal:
		return false
	var id: int = v.get_instance_id()
	var pad: Vector3 = v.heli.pad
	var straight: Array[Vector3] = [pad]
	if not v.heli.airborne() or pad == Vector3.INF or _apart(v.heli.order_point(), pad) > 1.0 \
			or seat.strikes.last[id].has("pad") or _is_taken(seat, v) != "" or not _is_closed(seat, v.global_position, straight):
		return false
	var way := _way_home(seat, v.global_position, pad)
	if way.size() == 1:
		return false
	# After a strike it still has that base in it.
	var flight: Dictionary = seat.strikes.last[id]
	flight.merge({"pad": pad, "way": way, "since": now}, true)
	flight.merge({"at": way[0]})
	seat.strikes.flights[id] = flight
	_claim(seat, id, flight)
	v.heli.pad = Vector3.INF
	v.heli._look_t = NO_TARGET_S
	_say(seat, now, "his helicopter flies home round by (%.0f, %.0f): anti-air on the straight way" % [way[0].x, way[0].z])
	v.order_to(way[0])
	return true


## The game has it back.
func _let_go(seat: Dictionary, v: Variant) -> void:
	var id: int = v.get_instance_id()
	_give_pad(seat, id, seat.strikes.flights[id])
	seat.strikes.flights.erase(id)
	_release(seat, id)


## Its own, or the next free one: the game may have put a new helicopter there meanwhile.
func _give_pad(seat: Dictionary, id: int, flight: Dictionary) -> void:
	var v: Variant = instance_from_id(id)
	if flight.has("pad") and v != null and v.heli.pad == Vector3.INF:
		v.heli.pad = v.heli.stand_for(seat.cmd.game, flight.pad)


## Most come down on their way home: the first missile rarely does it, but it ends the flight. One that
## he loses while the game has it for something else counts too, as he pays the same for the next.
func _lost(seat: Dictionary, id: int, now: float) -> void:
	var flight: Dictionary = seat.strikes.last[id]
	var was_under_way: bool = seat.strikes.flights.erase(id) and not flight.has("pad")
	_give_pad(seat, id, flight)
	seat.strikes.last.erase(id)
	_release(seat, id)
	var v: Variant = instance_from_id(id)
	if v != null and v.player:
		return  # Somebody flies it by hand now.
	seat.strikes.lost += 1
	if not flight.has("base"):
		_say(seat, now, "his helicopter is lost, on no strike")
		return
	seat.strikes.wary[flight.base] = now + LOST_S
	var base: Variant = instance_from_id(flight.base)
	var has_fallen: bool = base == null or base.hp <= 0.0
	if has_fallen:
		seat.strikes.fallen[flight.base] = true
	_say(seat, now, "his helicopter is lost%s, the enemy base at (%.0f, %.0f) %s" % ["" if was_under_way else " on its way home",
		flight.at.x, flight.at.z, "is destroyed" if has_fallen else "lost %.0f of %.0f" % [flight.hp - base.hp, flight.hp]])


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])


func _apart(a: Vector3, b: Vector3) -> float:
	return _on_map(a).distance_to(_on_map(b))


## Without the height: helicopters are high up.
func _on_map(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)
