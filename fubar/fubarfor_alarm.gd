extends RefCounted
## FUBAR answers an attack on his flags and bases while it is still on its way. fubarfor.gd,
## beside this file, runs it every second of the match, inside his own turn. What it remembers is
## in seat.alarm.
##
## The game sends a squad once a flag is being taken or a base is hit. In the recordings that came
## 26 to 70 s before the place was lost, and no man got there in time. This looks at what he knows
## of the enemy within RING metres of each place, and starts the game's own counter-attack with
## the nearest squad that has nothing better to do, or else with the guard of a quiet base. If that
## makes fewer than ENOUGH men, a second squad goes along. Without a squad, or when they would lose,
## it does nothing.
##
## The middle flag is worth more: whoever took it first still had it ten minutes later in 11 of 12
## cases. In four of the five recorded losses of one, three or more enemies had been within RING for at
## least 209 s. So there it rings sooner, and a squad comes from further off.
##
## The game leads that squad. It would call it off after 20 to 75 s, so while the alarm is on, this
## sets the start of the counter-attack to now. If this part ever stops, the game ends the
## counter-attack by itself. A beaten squad is taken back: at a base by the game, at a flag by this.
##
## It also looks at the roads which fubarfor_trucks.gd has closed after two losses. In 17 recordings a
## tank beside the road shot 166 of 307 lost trucks, and a carrier 29. The tank or carrier he knows of
## there goes into seat.alarm.road, by its number, or else -1. While there is one, fubarfor_strikes.gd
## leaves his helicopter to the game, which sends it at such a vehicle first. When it is destroyed, this
## marks the road (road.freed), and fubarfor_trucks.gd lets a truck try it at once. Nobody goes there
## on foot yet: the log says how often three rocket men could have.
##
## Rocket men closed 8 of 40 roads. The game sends a squad of its own to lie beside a road where a truck
## was lost (ROAD_GUARD), so this only counts, for the log: how many roads men closed, how many got such
## a guard, and to how many of the men a free squad was near.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const OPS := "res://scripts/logistics/rts_ops.gd"
const WATCH := "res://scripts/logistics/exp_base_watch.gd"
const ESTIMATOR := "res://scripts/logistics/rts_estimator.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const SETTINGS := "res://scripts/core/rts_settings.gd"
const GENERAL := "res://scripts/logistics/exp_general.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"

## How near an enemy must be to count, in metres, and how long ago he may have been seen.
const RING := 130.0
const FRESH_S := 15.0
## This many enemies are an attack. Two men of his alone on a flag (fubarfor_relief.gd) don't hold out
## against three, and the middle flag gets help as soon. Away from the front, two are a raid.
const ATTACK := 4
const ATTACK_SOON := 3
const RAID := 2
## His men this near defend the place. More enemies than that, and it needs help.
const HOME := 60.0
## How far off a squad may be to help in time, and the fewest fighting men it needs.
const FAR := 250.0
const LEAST := 3
## The same at the middle flag, for a squad that waits. The guard of a base stays within FAR.
const FAR_TO_MIDDLE := 400.0
## In the recordings, bases with this many men fell in 2 of 12 fights, and with fewer in 9 of 16.
const ENOUGH := 6
## A base is quiet when he has known of no enemy this near for QUIET_S. A quarter of the places that
## needed help had such a base within FAR, and its guard would mostly have come in time.
const QUIET_R := 200.0
const QUIET_S := 120.0
## The game puts a base's guard into a trench near it, or 60 m in front.
const GUARD_R := 75.0
## The alarm ends when no enemy has been known there for CALM_S, or after LONGEST_S, or as much longer
## as the way there may be. Then the place has a rest from it.
const CALM_S := 20.0
const LONGEST_S := 150.0
const REST_S := 60.0
## A squad with less than this share of its men left is beaten: the game's own rule at a base.
const BEATEN := 0.6
## A tank or carrier this near to where his trucks died is taken for the one that shot them, in metres.
## A tank hits vehicles from up to 240 m.
const SHOOTER := 260.0
## For the log: the rocket men this near to it, and how many of them it takes to beat a tank. In the
## recordings one man destroyed 5 of 29, and three or more 4 of 7.
const ON_FOOT := 400.0
const ROCKETS := 3
## Also for the log. His commander knows where the shooter stood if that was within 150 m of the truck. The
## truck was lost this near to the closed road, the game's guard lies this near to it, and a free squad of
## ENOUGH men is this near to the shooter.
const LOST_AT := 60.0
const GUARD_NOTE := "road guard"
const GUARDED := 160.0
const SQUAD_NEAR := 150.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("alarm"):
		seat.alarm = {"on": {}, "rest": {}, "loud": {}, "rang": 0, "nobody": 0, "odds": 0, "guards": 0,
			"pairs": 0, "road": -1, "roads": [], "shot": 0, "known": 0, "on_foot": 0, "freed": 0,
			"by_men": 0, "guarded": 0, "squad": 0}
	var alarm: Dictionary = seat.alarm
	_watch_roads(seat, now)
	var enemies := _known_enemies(seat)
	var places := _places(seat)
	_listen(alarm, places, enemies, now)
	for id: int in alarm.on.keys():
		if not places.has(id) or not _goes_on(seat, alarm.on[id], places[id], enemies, now):
			_end(seat, id, now)
	for id: int in places:
		if alarm.on.has(id) or now < alarm.rest.get(id, 0.0) or _answered(seat, places[id]) or _is_helped(seat, id):
			continue
		var danger := _danger(seat, places[id], enemies)
		if danger == "":
			continue
		alarm.on[id] = {"since": now, "heard": now, "op": null, "armour": danger == "armour",
			"why": ""}
		alarm.rang += 1
		_send(seat, alarm.on[id], places[id], now)
		print("[fubarfor] %s side %d: alarm at %s, %s" % [_clock(now), seat.team,
			places[id].name, {"": "a squad goes", "nobody": "nobody is free",
			"odds": "the odds are too poor"}[alarm.on[id].why]])
	_free_men(seat)
	return true


func line(seat: Dictionary) -> String:
	var alarm: Dictionary = seat.get("alarm", {})
	var out := PackedStringArray()
	if alarm.get("rang", 0) > 0:
		out.append("alarms: %d, nobody free for %d, odds too poor for %d" % [alarm.rang, alarm.nobody, alarm.odds] \
			+ (", guards of quiet bases sent: %d" % alarm.guards if alarm.guards > 0 else "") \
			+ (", with a second squad: %d" % alarm.pairs if alarm.pairs > 0 else ""))
	if alarm.get("shot", 0) > 0:
		out.append("roads shot at: %d, tank or carrier known at %d, three free rocket men near %d, destroyed %d, " % [
			alarm.shot, alarm.known, alarm.on_foot, alarm.freed] \
			+ "guarded %d, by men %d, a free squad near %d" % [alarm.guarded, alarm.by_men, alarm.squad])
	return ", ".join(out)


## Other parts look at both: no ambush starts during an alarm, and two parts go for the vehicle at a closed
## road first. The game ends the way of a squad that is out by itself.
func give_back(seat: Dictionary) -> void:
	if seat.has("alarm"):
		seat.alarm.on.clear()
		seat.alarm.road = -1


## His finished bases, and the flags of his side: each with its own number.
func _places(seat: Dictionary) -> Dictionary:
	var net: Variant = seat.cmd.net
	var front: Variant = seat.cmd.war._front_base(seat.team)
	var out := {}
	for base: Variant in net.fobs:
		if _owns(seat, base) and base.built and base.hp > 0.0:
			var at: Vector3 = base.global_position
			out[base.get_instance_id()] = {"at": at, "fob": base, "point": -1, "rear": base != front, "enough": ATTACK if base == front else RAID,
				"far": FAR, "name": "his base at %.0f,%.0f" % [at.x, at.z]}
	if net.points != null:
		for flag: Variant in net.points.points:
			if flag.holder == seat.team:
				var middle: bool = load(GENERAL)._is_middle(seat.cmd.war, seat.team, flag)
				out[flag.index] = {"at": flag.at, "fob": null, "point": flag.index, "rear": false,
					"enough": ATTACK_SOON if middle or _left_to_pair(seat, flag.index) else ATTACK,
					"far": FAR_TO_MIDDLE if middle else FAR, "name": "%sflag %s" % ["the middle " if middle else "", flag.letter]}
	return out


## Since when each of his bases is quiet. A new one starts now.
func _listen(alarm: Dictionary, places: Dictionary, enemies: Dictionary, now: float) -> void:
	var loud := {}
	for id: int in places:
		var at: Vector3 = places[id].at
		if places[id].fob != null:
			loud[id] = now if _near(enemies.men, at, QUIET_R) + _near(enemies.hulls, at, QUIET_R) > 0 \
				else alarm.loud.get(id, now)
	alarm.loud = loud


## Only one or two men hold it: the relief's, those who took it in his first minutes, or what is left of a
## squad. The game leads all of them as the flag's guard.
func _left_to_pair(seat: Dictionary, index: int) -> bool:
	var guard: Variant = instance_from_id(seat.cmd.war._pickets.get(seat.team, {}).get(index, 0))
	return guard != null and guard.alive().size() in [1, 2]


## Where he has just seen soldiers, and vehicles that would attack a base.
func _known_enemies(seat: Dictionary) -> Dictionary:
	var picture: Variant = seat.cmd._pic(seat.team)
	var out := {"men": [], "hulls": []}
	for man: Dictionary in picture.contact_list():
		if man.age <= FRESH_S:
			out.men.append(man.pos)
	for hull: Dictionary in _armour(picture):
		if picture._now() - hull.when <= FRESH_S:
			out.hulls.append(hull.at)
	return out


## The tanks and carriers he knows of. The game forgets one that is out of sight after 70 s, and one that
## is destroyed at once.
func _armour(picture: Variant) -> Array:
	var estimator: Script = load(ESTIMATOR)
	var fighting := [estimator.Role.TANK, estimator.Role.IFV, estimator.Role.TECH]
	return picture.hull_list().filter(func(hull: Dictionary) -> bool:
		return estimator.role_of_hull(hull.kind) in fighting)


## "men" or "armour" when the place needs help, or "".
func _danger(seat: Dictionary, place: Dictionary, enemies: Dictionary) -> String:
	var men := _near(enemies.men, place.at, RING)
	# The game answers one attack at a time. During another, it wouldn't see that this place falls.
	if seat.cmd.ops.running(seat.team, load(OPS).Kind.COUNTER) and _being_taken(seat, place):
		return "men"
	var armour: bool = place.rear and _near(enemies.hulls, place.at, RING) > 0
	if men < place.enough and not armour:
		return ""
	var home := _home(seat, place.at)
	if men >= place.enough and men > home.size():
		return "men"
	return "armour" if armour and not home.any(_beats_armour) else ""


## The fighting men of his side who are there.
func _home(seat: Dictionary, at: Vector3) -> Array:
	return seat.cmd.game.soldiers.filter(func(s: Variant) -> bool:
		return is_instance_valid(s) and s.team == seat.team and not s.dead and _fights(s) \
			and _off(s.global_position, at) <= HOME)


## A flag that is being taken shows only when his side sees it.
func _being_taken(seat: Dictionary, place: Dictionary) -> bool:
	if place.fob != null:
		return place.fob.capture_team != seat.team and place.fob.capture_t > 0.0
	var flag: Variant = seat.cmd.net.points.points[place.point]
	return flag.being_taken() and flag.sees(seat.team)


# --- An alarm that is on ---

## False when it is over. Until a squad goes, it tries again.
func _goes_on(seat: Dictionary, one: Dictionary, place: Dictionary, enemies: Dictionary, now: float) -> bool:
	if _near(enemies.men, place.at, RING) + _near(enemies.hulls, place.at, RING) > 0 or _being_taken(seat, place):
		one.heard = now
	if now - one.heard > CALM_S or now - one.since > LONGEST_S * place.far / FAR:
		return false
	if one.op == null:
		one.armour = one.armour and _near(enemies.men, place.at, RING) < RAID
		_send(seat, one, place, now)
		return true
	# The game has ended it.
	if not _running(seat).any(func(op: Dictionary) -> bool: return is_same(op, one.op)):
		return false
	# At a flag the game would go on to the last man. It also remembers where a squad was beaten.
	if place.fob == null and _men_left(one.op) < BEATEN * one.op.men0:
		seat.cmd.ops._note_counter_lost(seat.team, place.at)
		return false
	one.op.since = seat.cmd.ops._now()
	return true


func _men_left(op: Dictionary) -> int:
	var n := 0
	for sq: Variant in op.squads:
		if is_instance_valid(sq):
			n += sq.alive().size()
	return n


## The game takes the squad back at its next turn.
func _end(seat: Dictionary, id: int, now: float) -> void:
	var one: Dictionary = seat.alarm.on[id]
	if one.op != null:
		one.op.since = seat.cmd.ops._now() - 1000.0
	seat.alarm.rest[id] = now + REST_S
	seat.alarm.on.erase(id)


## Sends a squad or two, or notes in one.why what stops him: "nobody" is free, or the "odds". The log
## line counts each alarm by what stops him now.
func _send(seat: Dictionary, one: Dictionary, place: Dictionary, now: float) -> void:
	var squads := []
	var sq: Variant = _spare_squad(seat, place, one.armour, now, squads)
	if sq != null:
		squads.append(sq)
		# Against vehicles alone, more rifles don't help.
		if not one.armour and _with_home(seat, squads, place.at).size() < ENOUGH:
			sq = _spare_squad(seat, place, false, now, squads)
			if sq != null:
				squads.append(sq)
	var why := "nobody"
	if not squads.is_empty():
		why = "" if _can_win(seat, squads, place) else "odds"
	for reason: String in ["nobody", "odds"]:
		seat.alarm[reason] += int(why == reason) - int(one.why == reason)
	one.why = why
	if why != "":
		return
	var cmd: Variant = seat.cmd
	seat.alarm.guards += squads.filter(func(s: Variant) -> bool:
		return cmd._plan[s.get_instance_id()].task == load(COMMANDER).Task.GARRISON).size()
	seat.alarm.pairs += int(squads.size() > 1)
	var op: Dictionary = cmd.ops._launch(seat.team, cmd.effective(seat.team), {"kind": load(OPS).Kind.COUNTER,
		"at": place.at, "fob": place.fob, "point": place.point, "squads": squads,
		"note": "counter-attack: %s, before it is hit" % place.name})
	cmd.ops._ops[cmd.ops._k(seat.team)] = _running(seat) + [op]
	one.op = op


## The fighting men of these squads, and those of his side who are there.
func _with_home(seat: Dictionary, squads: Array, at: Vector3) -> Array:
	var out := []
	for sq: Variant in squads:
		out.append_array(_bodies(sq).filter(_fights))
	return out + _home(seat, at).filter(func(man: Variant) -> bool: return not out.has(man))


func _bodies(sq: Variant) -> Array:
	return sq.alive().map(func(man: Variant) -> Variant: return man.body)


## Whether the squads and the men who are there match the attackers, by the game's own odds and bar.
## Like the game, it doesn't ask while the place is being taken, and sends nobody where a squad was
## beaten lately.
##
## The game's own check looks within 70 m of one spot. Most attackers are farther out when the alarm
## rings, so this counts everyone he knows of within RING. It leaves out the enemies which the game
## supposes where his men fell: here those men fell defending the place.
func _can_win(seat: Dictionary, squads: Array, place: Dictionary) -> bool:
	var ops: Variant = seat.cmd.ops
	if seat.cmd.brain == null or _being_taken(seat, place):
		return true
	# Where one was beaten a short while ago, the next would be as well.
	var beaten: Array = ops._counter_lost.get(seat.team, []).filter(func(lost: Dictionary) -> bool:
		return _off(lost.at, place.at) < ops.COUNTER_LOST_R and ops._now() < lost.when + ops.COUNTER_LOST_LIFE)
	if not beaten.is_empty():
		return false
	var estimator: Script = load(ESTIMATOR)
	var ours: Dictionary = estimator.mix_of(squads, [])
	var going := []
	for sq: Variant in squads:
		going.append_array(_bodies(sq))
	for man: Variant in _home(seat, place.at):
		if not going.has(man):
			estimator.add(ours, estimator.role_of_class(man.cls.kind))
	var theirs: Dictionary = seat.cmd.brain.intel.near(seat.team, place.at, RING)
	return estimator.ratio(ours, theirs.mix, theirs.fort, theirs.unc) >= load(SETTINGS).i().ai_counter_odds


## The nearest squad that waits or digs, or else the nearest guard of a quiet base. It is calm, and
## not at a flag, in an attack, building a base or answering another alarm. Against vehicles alone,
## one with a rocket.
func _spare_squad(seat: Dictionary, place: Dictionary, armour: bool, now: float, but: Array) -> Variant:
	var garrison: int = load(COMMANDER).Task.GARRISON
	var best: Variant = _nearest_squad(seat, place.at, place.far, armour, but, _waits.bind(seat))
	return best if best != null else _nearest_squad(seat, place.at, FAR, armour, but,
		func(_sq: Variant, job: Dictionary) -> bool:
			return job.get("task", -1) == garrison and _may_leave(seat, job.at, now))


## Whether the squad waits or digs, and doesn't guard a base.
func _waits(sq: Variant, job: Dictionary, seat: Dictionary) -> bool:
	var tasks: Dictionary = load(COMMANDER).Task
	return job.get("task", -1) in [tasks.SCREEN, tasks.DIG] \
		and not load(WATCH)._keep.get(seat.team, {}).values().has(sq.get_instance_id())


## His squads whose job fits and that nothing else needs: no tunnel, base, flag, attack, fight or
## carrier. A carrier's squad keeps the job it had before.
func _free_squads(seat: Dictionary, fits: Callable) -> Array:
	var cmd: Variant = seat.cmd
	var war: Variant = cmd.war
	return war._loose(cmd._my_squads(seat.team)).filter(func(sq: Variant) -> bool:
		var job: Dictionary = cmd._plan.get(sq.get_instance_id(), {})
		return fits.call(sq, job) and not job.get("tunnel", false) and not war._pad_crew.values().has(sq) \
			and not war.is_picket(seat.team, sq) and not war.force.holds_section(sq) \
			and not cmd.ops.holds_squad(sq) and not sq.in_contact() \
			and not (cmd.mounted != null and cmd.mounted.held(seat.team).has(sq)))


func _nearest_squad(seat: Dictionary, at: Vector3, far: float, armour: bool, but: Array, fits: Callable) -> Variant:
	var nearest := far
	var best: Variant = null
	for sq: Variant in _free_squads(seat, fits):
		if but.has(sq):
			continue
		var men := _bodies(sq).filter(_fights)
		if men.size() < LEAST or (armour and not men.any(_beats_armour)):
			continue
		var off: float = _off(sq.centre(), at)
		if off < nearest:
			nearest = off
			best = sq
	return best


## Whether the guard who stands here may leave: his base is quiet, and neither his headquarters nor
## his last one.
func _may_leave(seat: Dictionary, at: Vector3, now: float) -> bool:
	var bases: Array = seat.alarm.loud.keys().map(func(id: int) -> Variant: return instance_from_id(id))
	bases.sort_custom(func(a: Variant, b: Variant) -> bool:
		return _off(a.global_position, at) < _off(b.global_position, at))
	return bases.size() > 1 and _off(bases[0].global_position, at) <= GUARD_R \
		and not seat.cmd.net.is_main_fob(bases[0]) \
		and now - seat.alarm.loud[bases[0].get_instance_id()] >= QUIET_S


func _running(seat: Dictionary) -> Array:
	return seat.cmd.ops._ops.get(seat.cmd.ops._k(seat.team), [])


## A counter-attack is an order to the squads only. A man at a post or with something to dig follows
## his own order first, so those would stay behind. The game leaves it at that for its own ones, too.
## A saved match has the operation, so its note is a plain true.
func _free_men(seat: Dictionary) -> void:
	var brain: Script = load(BRAIN)
	for op: Dictionary in _running(seat):
		if op.kind != load(OPS).Kind.COUNTER or op.has("fubar_freed"):
			continue
		op.fubar_freed = true
		for sq: Variant in op.squads:
			for man: Variant in sq.alive() if is_instance_valid(sq) else []:
				if brain.posts(man.stance):
					man.set_stance(brain.Stance.ATTACK_MOVE)
				if man.has_order():
					man.clear_order()


## Whether a counter-attack goes there already, his own or the game's.
func _answered(seat: Dictionary, place: Dictionary) -> bool:
	return _running(seat).any(func(op: Dictionary) -> bool:
		return op.kind == load(OPS).Kind.COUNTER and (op.point == place.point if place.fob == null
			else is_same(op.fob, place.fob)))


## Whether men whom fubarfor_rescue.gd has sent are on their way there.
func _is_helped(seat: Dictionary, id: int) -> bool:
	return not seat.get("rescue", {}).get("on", {}).get(id, {}).get("men", {}).is_empty()


# --- A tank beside the road ---

## Of two roads, the one with the last loss counts.
func _watch_roads(seat: Dictionary, now: float) -> void:
	var alarm: Dictionary = seat.alarm
	var closed: Array = seat.get("trucks", {}).get("closed", [])
	alarm.roads = alarm.roads.filter(func(one: Dictionary) -> bool:
		return closed.any(func(road: Dictionary) -> bool: return is_same(road, one.road)))
	for road: Dictionary in closed:
		if not alarm.roads.any(func(one: Dictionary) -> bool: return is_same(one.road, road)):
			alarm.roads.append({"road": road, "vehicle": null, "known": false, "by_men": false, "guarded": false,
				"squad": false})
			alarm.shot += 1
	var known := []
	if not closed.is_empty():
		known = _armour(seat.cmd._pic(seat.team)).filter(func(hull: Dictionary) -> bool:
			return is_instance_valid(hull.v) and not hull.v.dead)
	var last := -INF
	alarm.road = -1
	for one: Dictionary in alarm.roads:
		_find_shooter(seat, one, known, now)
		_count_answers(seat, one)
		if one.vehicle != null and one.road.last > last:
			last = one.road.last
			alarm.road = one.vehicle.get_instance_id()


## Keeps to the same vehicle while he knows of it there, or else takes the nearest.
func _find_shooter(seat: Dictionary, one: Dictionary, known: Array, now: float) -> void:
	var off := func(hull: Dictionary) -> float:
		return one.road.spots.map(func(spot: Vector3) -> float: return _off(hull.at, spot)).min()
	var there := known.filter(func(hull: Dictionary) -> bool: return off.call(hull) <= SHOOTER)
	if there.any(func(hull: Dictionary) -> bool: return is_same(hull.v, one.vehicle)):
		return
	# A null isn't a destroyed vehicle, and the game takes a destroyed one off the map after a while.
	var destroyed: bool = typeof(one.vehicle) == TYPE_OBJECT and (not is_instance_valid(one.vehicle) or one.vehicle.dead)
	one.vehicle = null
	if there.is_empty():
		if destroyed:
			one.road.freed = true
			seat.alarm.freed += 1
			print("[fubarfor] %s side %d: the vehicle at the road is destroyed, near (%.0f, %.0f)" % [_clock(now),
				seat.team, one.road.spots[0].x, one.road.spots[0].z])
		return
	there.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return off.call(a) < off.call(b))
	one.vehicle = there[0].v
	if one.known:
		return
	one.known = true
	seat.alarm.known += 1
	var rockets := _rockets_near(seat, there[0].at)
	seat.alarm.on_foot += int(rockets.x >= ROCKETS)
	print("[fubarfor] %s side %d: a %s is %.0f m from where his trucks died, %d of %d rocket men within %.0f m are free" % [
		_clock(now), seat.team, load(VEHICLE).KIND_NAME[there[0].kind], off.call(there[0]), rockets.x, rockets.y, ON_FOOT])


## Counts each of these once for a closed road. Of who shot, only where from, and whether it was a vehicle:
## that much the game tells every general about his own trucks. A shooter he doesn't know is put down
## where the truck was. An ambush of his, and his men on their way to a flag, are sent by the same kind of
## order, but guard no road. The game says in the note what its own are.
func _count_answers(seat: Dictionary, one: Dictionary) -> void:
	var by_it := func(at: Vector3, r: float) -> bool:
		return one.road.spots.any(func(spot: Vector3) -> bool: return _off(at, spot) <= r)
	var men: Array = seat.cmd.opponents[seat.team].raiders.filter(func(shot: Dictionary) -> bool:
		return not shot.hull and shot.at != shot.lorry and by_it.call(shot.lorry, LOST_AT)) if seat.cmd.opponents.has(seat.team) else []
	var free := _free_squads(seat, _waits.bind(seat)).filter(func(sq: Variant) -> bool:
		return _bodies(sq).filter(_fights).size() >= ENOUGH) if not men.is_empty() and not one.squad else []
	var is_so := {
		"by_men": not men.is_empty(),
		"guarded": _running(seat).any(func(op: Dictionary) -> bool:
			return op.kind == load(OPS).Kind.ROAD_GUARD and op.note.begins_with(GUARD_NOTE) and by_it.call(op.watch, GUARDED)),
		"squad": free.any(func(sq: Variant) -> bool: return _off(sq.centre(), men.back().at) <= SQUAD_NEAR)}
	for what: String in is_so:
		if is_so[what] and not one[what]:
			one[what] = true
			seat.alarm[what] += 1


## His rocket men near a place: those in squads that wait, and all.
func _rockets_near(seat: Dictionary, at: Vector3) -> Vector2i:
	var free := _free_squads(seat, _waits.bind(seat))
	var out := Vector2i.ZERO
	for sq: Variant in seat.cmd._my_squads(seat.team):
		var n := _bodies(sq).filter(func(man: Variant) -> bool:
			return _fights(man) and _beats_armour(man) and _off(man.global_position, at) <= ON_FOOT).size()
		out += Vector2i(n if free.has(sq) else 0, n)
	return out


# --- Small things ---

func _clock(now: float) -> String:
	return "%d:%02d" % [int(now) / 60, int(now) % 60]


func _near(spots: Array, at: Vector3, r: float) -> int:
	return spots.filter(func(p: Vector3) -> bool: return _off(p, at) <= r).size()


func _fights(soldier: Variant) -> bool:
	var kinds: Dictionary = load(SOLDIER).Kind
	return soldier.cls != null and not soldier.downed and soldier.cls.kind not in [kinds.MEDEVAC,
		kinds.PORTER, kinds.MORTAR, kinds.MORTAR_AMMO, kinds.DRONE, kinds.ENGINEER, kinds.CREW, kinds.MANPADS]


func _beats_armour(soldier: Variant) -> bool:
	var kinds: Dictionary = load(SOLDIER).Kind
	return soldier.cls.kind in [kinds.ROCKET, kinds.ATGM]


## On the map, without the height.
func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team \
		and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)
