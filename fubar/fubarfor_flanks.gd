extends RefCounted
## FUBAR's gun posts look out to the sides at both ends of his line of flags. fubarfor.gd, beside this file, runs it
## every second of the match, inside his own turn. What it remembers is in seat.flanks.
##
## GAMBIT gives a flag one gun, which looks to where the enemy comes from, and a second one hardly turned from the first.
## A gun reaches 58 degrees to either side. So whoever goes round the outermost flag meets no gun at all.
##
## Here the outermost flags he holds get one more each, once those to the front are there: it looks outward, along a road
## the enemy could take from there if there is one, or else to where the view is best. The men at the flag dig it, and man
## it by GAMBIT's own rules: when enemies are near and none in front of a gun, its man is let off to fight elsewhere.
##
## GAMBIT counts the guns at a flag and doesn't ask where they look. With one on the flank he wouldn't replace a lost one to
## the front, nor add the second that he wants at a flag under pressure. So then his own rule is called for that one.
##
## GAMBIT's rule sends one man to dig, once. In the real matches of 26 and 27 December 2026 eight of 32 guns on the flank were
## never dug: his squad left the same second, or he didn't get there within 45 s. Now the next one goes.
##
## fubarfor_road_guns.gd, beside this file, sees to two more that guard the entrance of his trucks, fubarfor_end_guard.gd to a
## rocket team, mines and tank traps at the end of the line on his own half, and fubarfor_end_post.gd to an outpost there.

const DUG := "res://scripts/logistics/gambit_dug.gd"
const POSTS := "res://scripts/logistics/gambit_posts.gd"
const FAIR := "res://scripts/logistics/gambit_fair.gd"
const TRENCH := "res://scripts/world/trench.gd"
const ROAD_GUNS := "user://mods/fubar/fubarfor_road_guns.gd"
const END_GUARD := "user://mods/fubar/fubarfor_end_guard.gd"
const END_POST := "user://mods/fubar/fubarfor_end_post.gd"

const LOOK_S := 5.0
## A gun this near to a flag is that flag's.
const NEAR_M := 60.0
## As far as a gun turns to either side, in degrees.
const ARC := 58.0
## A road that comes in this near to straight from the side is one to look along.
const ROAD_ARC := 50.0
const ROAD_M := 100.0
## Or else straight to the side, or by this much to the front or the rear.
const TURNS: Array[float] = [0.0, 20.0, -20.0]
## A road counts as much as so many of the 15 looks that GAMBIT rates a gun's view by.
const ROAD_WORTH := 3.0
## Two flags are the ends of a line if they lie this far apart across the map.
const APART_M := 100.0
## One digs, one stays at the flag, one is over for the first gun.
const MEN := 3
## What stays in the bank beside the price. It is GAMBIT's own number.
const SPARE := 60.0
const AGAIN_S := 180.0
## If nobody there is free to dig.
const NOBODY_S := 20.0
## A man who goes to dig is given this long to set out before another one is asked for.
const NEXT_S := 10.0
## GAMBIT's own number, for a flag where he found no place to the front.
const REFUSED_S := 90.0
const MOST := 6

var _guards := {}


func run(seat: Dictionary, now: float) -> bool:
	var his: Dictionary = seat.get_or_add("flanks", {"next": 0.0, "wait": {}, "front": {}, "told": {}, "ours": [], "guns": 0, "off": false,
		"why": "no look taken yet", "undug": {}, "road": load(ROAD_GUNS).new(), "has_road": true,
		"guards": [load(END_GUARD).new(), load(END_GUARD).new()], "has_guard": true,
		"post": load(END_POST).new(), "has_post": true})
	if his.off:
		return true
	_road(seat, his, now)
	_guard(seat, his, now)
	_post(seat, his, now)
	if now < his.next:
		return true
	his.next = now + LOOK_S
	var cmd: Variant = seat.cmd
	if cmd.net.points == null or cmd.game.trench == null:
		return true
	var knows: bool = cmd.war.has_method("_gambit_of")
	var plan: Variant = cmd.war._gambit_of(seat.team) if knows else null
	if knows and plan == null:
		his.why = "GAMBIT's rules don't lead him now"
		return true
	if not knows or not _fits(cmd, plan.get("nests")):
		his.off = true
		his.why = "an update changed how one is ordered"
		print("[fubarfor] an update changed how a gun post is ordered: his flanks get none")
		return true
	var rules: Object = plan.nests
	_dig(seat, his, rules, now)
	if his.guns >= MOST:
		return true
	if cmd.net.balance(seat.team) < rules.price() + SPARE:
		his.why = "the money isn't there"
		return true
	his.why = "he holds no flag"
	for end: Dictionary in _ends(seat):
		var index: int = end.flag.index
		var guns := _guns(seat, end.flag.at)
		var front := guns.filter(func(gun: Dictionary) -> bool: return not _is_ours(his, gun))
		var wants: int = 2 if cmd.net.points.points.size() <= rules.FEW_FLAGS \
			or rules._from.get(index, Vector2.ZERO).length() >= rules.PRESSED else 1
		if not rules._quiet(cmd.war, seat.team, end.flag.at):
			his.why = "there is fighting"
			continue
		if front.size() < wants:
			his.why = "those to the front come first"
			# With fewer guns than he wants in all, GAMBIT orders it himself.
			if guns.size() >= wants and now >= his.front.get(index, 0.0) and rules.staked < rules.MOST \
					and rules._men(cmd.war, seat.team, end.flag.at) >= rules.MEN:
				his.front[index] = now + REFUSED_S
				if rules._stake(cmd.war, seat.team, cmd.game.trench, end.flag):
					_say(seat, now, "a gun to the front at flag %s as well, beside the one on the flank" % end.flag.letter)
					return true
		elif guns.any(func(gun: Dictionary) -> bool: return _apart(gun.way, end.out) <= ARC):
			his.why = "one looks to the side already"
		else:
			his.why = "nobody is free to dig, or there is no place"
			if now >= his.wait.get(index, 0.0) and rules._men(cmd.war, seat.team, end.flag.at) >= MEN:
				his.wait[index] = now + AGAIN_S
				his.guns += int(_order(seat, his, end, rules, now))
				return true
	return true


## A pause may be for a save, and nobody would clear the mark of the men at the end of his line after loading it.
func paused(stopped: bool) -> void:
	for guard: Object in _guards.values().reduce(func(all: Array, those: Array) -> Array: return all + those, []):
		if stopped:
			guard.pauses()


func give_back(seat: Dictionary) -> void:
	if seat.has("flanks"):
		seat.flanks.road.lets_go(seat.cmd)
		for guard: Object in seat.flanks.guards:
			guard.gives_back(seat.cmd, seat.team)
		_guards.erase(seat.key)
	seat.erase("flanks")


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("flanks", {})
	if his.is_empty():
		return ""
	var road: Object = his.road
	var there: Array = his.guards.filter(func(guard: Object) -> bool: return guard.flag() != null)
	if there.is_empty():
		there = [his.guards[0]]
	return "gun posts ordered at the ends of his line: %d, no other: %s; on his supply road, to the rear: %d, manned %d, no other: %s; %s; %s" % [his.guns,
		"more he doesn't order" if his.guns >= MOST else his.why, road.guns.size(), road.manned(seat.cmd, seat.team),
		road.why if his.has_road else "an update changed what it takes",
		"; ".join(there.map(func(guard: Object) -> String: return guard.line())) if his.has_guard else "no rocket team at the end of his line: an update changed what it takes",
		his.post.line() if his.has_post else "no outpost at the end of his line: an update changed what it takes"]


func _road(seat: Dictionary, his: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	if not his.has_road or cmd.game.trench == null or not cmd.war.has_method("_gambit_of"):
		return
	var plan: Variant = cmd.war._gambit_of(seat.team)
	if plan == null or not _fits(cmd, plan.get("nests")):
		return
	if not his.road.fits(cmd):
		his.has_road = false
		print("[fubarfor] an update changed what a gun on his supply road takes: he gets none")
		return
	var said: String = his.road.step(seat, plan.nests, plan.get("gate"), now)
	if said != "":
		_say(seat, now, said)


func _guard(seat: Dictionary, his: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	if not his.has_guard or cmd.game.trench == null or cmd.net.points == null or not cmd.war.has_method("_gambit_of"):
		return
	var plan: Variant = cmd.war._gambit_of(seat.team)
	if plan == null or not _fits(cmd, plan.get("nests")):
		return
	if not his.guards[0].fits(cmd):
		his.has_guard = false
		print("[fubarfor] an update changed what a rocket team at the end of his line takes: none goes there")
		return
	_guards[seat.key] = his.guards
	var ends := _ends(seat)
	for i in 2:
		var other: Variant = his.guards[1 - i].flag()
		# The second end only gets a team if he has one more for other things.
		var said: String = his.guards[i].step(seat, ends.filter(func(end: Dictionary) -> bool: return not is_same(end.flag, other)), plan.nests, i, now)
		if said != "":
			_say(seat, now, said)


func _post(seat: Dictionary, his: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	if not his.has_post or cmd.game.trench == null or cmd.net.points == null or not cmd.war.has_method("_gambit_of"):
		return
	var plan: Variant = cmd.war._gambit_of(seat.team)
	if plan == null or not _fits(cmd, plan.get("nests")):
		return
	if not his.has_guard or not his.post.fits(cmd):
		his.has_post = false
		print("[fubarfor] an update changed what an outpost at the end of his line takes: he founds none there")
		return
	var said: String = his.post.step(seat, _ends(seat), his.guards[0].flag(), now)
	if said != "":
		_say(seat, now, said)


## One that is ordered, with nobody on his way to dig it: GAMBIT's rule is asked for another man.
func _dig(seat: Dictionary, his: Dictionary, rules: Object, now: float) -> void:
	var cmd: Variant = seat.cmd
	var ground: Variant = cmd.game.trench
	for cell: Vector2i in his.undug.keys():
		var job: Dictionary = his.undug[cell]
		if not ground.works.has(cell) or now >= job.until:
			his.undug.erase(cell)
			continue
		var at: Vector3 = ground.centre_of(cell)
		if now < job.next or not rules._quiet(cmd.war, seat.team, job.flag.at) or rules._men(cmd.war, seat.team, job.flag.at) < MEN \
				or cmd._my_squads(seat.team).any(func(squad: Variant) -> bool: return squad.alive().any(func(man: Variant) -> bool:
					return man.build_ordered and _off(man.order_at, at) <= 2.0)):
			continue
		var sent: int = load(DUG).tally[0]
		load(DUG).staked(cmd.war, seat.team, ground, cell, job.flag.at)
		if load(DUG).tally[0] > sent:
			job.next = now + NEXT_S
			_say(seat, now, "another man goes to dig the gun on the flank at flag %s" % job.flag.letter)


## The outermost flags he holds, seen across the map: {"flag", "out"} each, with the way that is outward there.
func _ends(seat: Dictionary) -> Array[Dictionary]:
	var cmd: Variant = seat.cmd
	var gate := _flat(cmd._gate_of(seat.team))
	var ahead := (_flat(cmd._gate_of(cmd._enemy_of(seat.team))) - gate).normalized()
	var across := ahead.orthogonal()
	var held: Array = cmd.net.points.points.filter(func(flag: Variant) -> bool: return flag.holder == seat.team)
	held.sort_custom(func(a: Variant, b: Variant) -> bool: return across.dot(_flat(a.at)) < across.dot(_flat(b.at)))
	if held.is_empty():
		return []
	var first: Variant = held[0]
	var last: Variant = held[-1]
	if across.dot(_flat(last.at) - _flat(first.at)) >= APART_M:
		return [{"flag": first, "out": -across}, {"flag": last, "out": across}]
	# With all of them in one place, the side with more of the map.
	var middle: float = across.dot((_flat(first.at) + _flat(last.at)) * 0.5 - gate)
	return [{"flag": last if middle < 0.0 else first, "out": across if middle < 0.0 else -across}]


## His guns at this flag, dug or ordered: {"at", "way"} each. One that is ordered and still not dug after a while doesn't
## count, as with GAMBIT.
func _guns(seat: Dictionary, at: Vector3) -> Array:
	var out := []
	for gun: Variant in seat.cmd.game.nests:
		if is_instance_valid(gun) and gun.team == seat.team and _off(gun.global_position, at) <= NEAR_M:
			out.append({"at": gun.global_position, "way": Vector2(sin(gun.home_yaw), cos(gun.home_yaw))})
	return out + _ordered(seat, at).filter(func(gun: Dictionary) -> bool:
		return load(DUG).counts(seat.cmd.game, seat.team, seat.team, gun.cell))


## The same for those that are only ordered, however long ago, with their "cell".
func _ordered(seat: Dictionary, at: Vector3) -> Array:
	var ground: Variant = seat.cmd.game.trench
	var out := []
	for cell: Vector2i in ground.works:
		var work: Dictionary = ground.works[cell]
		if work.team == seat.team and work.get("meta", {}).get("job", "") == ground.JOB_HMG and _off(ground.centre_of(cell), at) <= NEAR_M:
			var yaw: float = work.meta.get("yaw", 0.0)
			out.append({"at": ground.centre_of(cell), "way": Vector2(sin(yaw), cos(yaw)), "cell": cell})
	return out


## By its place, as GAMBIT's second one can look outward, too. One of ours is never one to the front, also when the line has
## moved and the flag is now its other end.
func _is_ours(his: Dictionary, gun: Dictionary) -> bool:
	return his.ours.any(func(at: Vector3) -> bool: return _off(at, gun.at) < 1.0)


func _order(seat: Dictionary, his: Dictionary, end: Dictionary, rules: Object, now: float) -> bool:
	var cmd: Variant = seat.cmd
	var ground: Variant = cmd.game.trench
	var at: Vector3 = end.flag.at
	for old: Dictionary in _ordered(seat, at):
		if _is_ours(his, old):
			# Nobody dug it.
			var left: float = 1.0 - ground.works[old.cell].get("done", 0.0)
			if ground.unplan(old.cell):
				cmd.net.credit(seat.team, rules.price() * left)
	var others := _guns(seat, at).map(func(gun: Dictionary) -> Vector3: return gun.at)
	var best := {}
	for look: Array in _looks(seat, end):
		var place: Vector3 = rules.spot(cmd.game, ground, at, look[0], others)
		if place == Vector3.INF:
			continue
		var worth: float = rules.open(cmd.game, place, look[0]) + look[1]
		if best.is_empty() or worth > best.worth:
			best = {"at": place, "way": look[0], "worth": worth, "road": look[1] > 0.0}
	if best.is_empty():
		if not his.told.has(end.flag.index):
			his.told[end.flag.index] = true
			_say(seat, now, "no place with a view for a gun on the flank at flag %s" % end.flag.letter)
		return false
	var cell: Vector2i = ground.cell_of(best.at)
	if not cmd.net.spend(seat.team, rules.price()):
		return false
	if not ground.plan_job(cell, ground.JOB_HMG, seat.team, {"yaw": atan2(best.way.x, best.way.y)}):
		cmd.net.credit(seat.team, rules.price())
		return false
	# GAMBIT sends a man who is free, not the squad's leader, one at a gun or the only one on the flag. In trial matches a gun
	# for which there was none got dug five to nine minutes later, or never.
	var sent: int = load(DUG).tally[0]
	load(DUG).staked(cmd.war, seat.team, ground, cell, at)
	if load(DUG).tally[0] == sent:
		ground.unplan(cell)
		cmd.net.credit(seat.team, rules.price())
		his.wait[end.flag.index] = now + NOBODY_S
		return false
	his.ours.append(ground.centre_of(cell))
	his.undug[cell] = {"flag": end.flag, "next": now + NEXT_S, "until": now + AGAIN_S}
	_say(seat, now, "a gun on the flank at flag %s, at (%.0f, %.0f), looks %s" % [end.flag.letter, best.at.x, best.at.z,
		"along a road that comes in there" if best.road else "to the side"])
	return true


## Where it could look: [way, what a road adds] each. The roads are those from the enemy's gate, bases and flags.
func _looks(seat: Dictionary, end: Dictionary) -> Array:
	var cmd: Variant = seat.cmd
	var at: Vector3 = end.flag.at
	var from: Array = [load(FAIR).their_gate(cmd, seat.team)]
	for base: Dictionary in cmd._pic(seat.team).bases.values():
		from.append(base.at)
	for flag: Variant in cmd.net.points.points:
		if flag.holder >= 0 and flag.holder != seat.team:
			from.append(flag.at)
	var out := TURNS.map(func(turn: float) -> Array: return [end.out.rotated(deg_to_rad(turn)), 0.0])
	for start: Vector3 in from:
		var way := _flat(load(POSTS).approach(cmd.game.map, start, at, ROAD_M) - at).normalized()
		if _apart(way, end.out) <= ROAD_ARC:
			out.append([way, ROAD_WORTH])
	return out


## All that it takes, before anything is paid.
func _fits(cmd: Variant, rules: Variant) -> bool:
	return rules != null and [DUG, POSTS, FAIR].all(func(path: String) -> bool: return ResourceLoader.exists(path)) \
		and ["_quiet", "_men", "_stake", "spot", "open", "price"].all(rules.has_method) \
		and ["_from", "staked", "FEW_FLAGS", "PRESSED", "MOST", "MEN"].all(func(name: String) -> bool: return rules.get(name) != null) \
		and ["plan_job", "unplan", "cell_of", "centre_of"].all(cmd.game.trench.has_method) and cmd.game.trench.get("JOB_HMG") != null \
		and load(DUG).get("tally") != null and cmd.has_method("_my_squads") and "nests" in cmd.game and cmd.net.has_method("spend") and cmd.net.has_method("credit")


static func _apart(a: Vector2, b: Vector2) -> float:
	return absf(rad_to_deg(a.angle_to(b)))


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


static func _off(a: Vector3, b: Vector3) -> float:
	return _flat(a).distance_to(_flat(b))


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
