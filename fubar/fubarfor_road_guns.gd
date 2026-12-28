extends RefCounted
## Two gun posts guard the entrance where FUBAR's trucks come onto the map, and the road from there to his headquarters. Both look
## to the rear. fubarfor_flanks.gd, beside this file, asks it every second.
##
## In eleven real matches of 27 December 2026 he lost 46 trucks, 15 of them where an enemy engineer had been, ten of these
## between the gate and his headquarters. The parties are two to nine men on foot, the first at 8:49. They come along the map's
## rear edge from either side, 11 to 86 m in from it, and stay on the last 100 m of the road.
##
## THE FIRST GUN stands about halfway down that road. A gun reaches 216 m and 58 degrees to either side, so one beside the
## headquarters had the raiders in its field for 96% of their time as well. But they were 130 to 200 m off, where his guns hit a
## quarter to a tenth as often as up to 90 m. From halfway 83% of their time is within 120 m. THE SECOND stands beside the
## headquarters: it has the road and the first gun in front of it.
##
## THE CREW is what makes a post. Of 32 guns that he ordered at flags eight never had anybody at them, for nobody had dug them.
## Three men guard his headquarters from the first second. The one with the rocket launcher digs the first gun and sits at it, the
## machine gunner the second, 20 to 30 m from the headquarters. The third stays where he is: he is the only one there who can fire
## at aircraft. GAMBIT has one other job for the one with the rocket: to go for a vehicle that stands on that road. In all
## logs kept so far he was sent once, and didn't get there. Whoever is on such an errand is left alone.
##
## An outpost, which has two guns, wire and runners, would do more, but the game ties one to a forward base, not to a headquarters.
##
## BEHIND THE HEADQUARTERS the second gun stands before a short trench that the guards dig from 4:00 on, with a bunker and a pit for the
## third man: fubarfor_rear_trench.gd. Where none fits, or an update changed what it takes, the gun stands on open ground.
##
## THE RELIEF: from 8:00 to 11:00 on GAMBIT keeps three men halfway down that road against vehicles, two of them with rockets. The
## one without takes over the first gun, and the guard goes back to his headquarters.
##
## When the enemy gets into the headquarters and fewer than three of his are in it, the guard comes back from the first gun: from
## there he doesn't count as one who holds it.

const GUARDS := "res://scripts/logistics/hq_guard.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const GATE_POST := "res://scripts/logistics/gambit_gatepost.gd"
const POSTS := "res://scripts/logistics/gambit_posts.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const GUARD := &"hq_guard"
const TRENCH := "user://mods/fubar/fubarfor_rear_trench.gd"

const FROM_S := 300.0
## The trench costs nothing but the guards' time, and is dug when the guns can be ordered.
const TRENCH_S := 240.0
## Whether a trench fits is asked for so many places a turn, the best first.
const FITS_A_TURN := 4
const LOOK_S := 3.0
## What stays in the bank beside the price, as for the guns at his flags.
const SPARE := 60.0
const KINDS: Array[String] = ["at the entrance of his trucks", "beside his headquarters"]
## The first: so far from the gate, and beside the straight way from there. Where that is less than SHORT_M long, he has the second only.
const FROM_GATE: Array[float] = [95.0, 105.0, 85.0, 115.0]
const OFF_WAY: Array[float] = [12.0, -12.0, 20.0, -20.0, 28.0, -28.0]
const SHORT_M := 140.0
## The second, the nearest places first: from theirs in the headquarters the guards have to be within 46 m of the gun.
const RINGS: Array[float] = [20.0, 25.0, 30.0]
const PLACES_ROUND: Array[float] = [0.0, 25.0, -25.0, 50.0, -50.0, 75.0, -75.0]
const TURNS: Array[float] = [0.0, 25.0, -25.0, 50.0, -50.0]
const PLACES_A_SECOND := 3
const APART_M := 13.0
## From how far off a man is called to each of the two.
const CALL_M: Array[float] = [130.0, 44.0]
const REACH_M := 200.0
const ARC := 58.0
## What the first should see: the last 100 m of the road, which count double, and the strip along the edge on both sides.
const STEP_M := 20.0
const MOUTH_M := 100.0
const IN_M: Array[float] = [10.0, 45.0, 80.0]
const STRIP_M: Array[float] = [-150.0, -100.0, -50.0, 50.0, 100.0, 150.0]
## And the second: all of the road, and the ground beside it.
const BESIDE_M: Array[float] = [-120.0, -60.0, 60.0, 120.0]
const BESIDE_STEP_M := 40.0
const ROAD_WORTH := 2.0
## How often his guns hit in real matches, against up to 90 m.
const HITS := {90.0: 1.0, 120.0: 0.5, 160.0: 0.25, 216.0: 0.1}
## Each has to see this much of it.
const LEAST_SHARE := 0.4
const DIG_M := 14.0
## As the game holds them in the headquarters.
const HOLD_M := 2.0
const NEAR_M := 44.0
## GAMBIT's men on the road stand within some 30 m of the first gun.
const OTHERS_M := 60.0
## Who takes over a gun stands this near before the other gets up.
const BESIDE_IT_M := 6.0
## GAMBIT's men may only be passing, or be called back to the headquarters: they have to have been near for so long.
const THEY_STAY_S := 30.0
## Whoever is this near to the middle of the headquarters counts as in it, and an enemy who was seen there this lately. With so
## many of his in it nobody has to come.
const IN_IT_M := 46.0
const LATELY_S := 15.0
const ENOUGH := 3
## An enemy aircraft this near, seen this lately, has the man with the missiles stand up in his pit.
const AIR_M := 300.0
const AIR_S := 10.0
const AT_IT_M := 1.5
## A lost one is dug again after this.
const AGAIN_S := 180.0

var guns: Array[Dictionary] = []
var why := "it is early"
var _base := 0
var _next := 0.0
var _again := 0.0
var _left := []
## For each of the two.
var _marks: Array = [[], []]
var _places: Array = [[], []]
## Where the game has the guards stand, for each of the three.
var _posts: Array = []
## Whether the enemy is in the headquarters, or has been and it isn't quiet yet.
var _raid := false
## Those who dig, or walk to a gun from GAMBIT's men on the road. GAMBIT gives nobody an order whom this marks.
var _busy := {}
var _told := [false, false]
## Since when one of GAMBIT's men has been near the first gun.
var _near_since := INF
var _road := PackedVector2Array()
var _trench: Object = null
## Where a trench could lie, [place, way] each, the best first, and null before that was asked.
var _sites: Variant = null


## Whether everything of the game's that this calls is there.
static func fits(cmd: Variant) -> bool:
	return _has(GUARDS, ["places", "role_of"]) and _has(GATE_POST, ["line", "road_in"]) \
		and "fobs" in cmd.net and cmd.net.has_method("is_main_fob") and "squads" in cmd.game and cmd.game.trench.has_method("can_place_nest")


static func _has(path: String, functions: Array) -> bool:
	return ResourceLoader.exists(path) and functions.all(func(what: String) -> bool:
		return load(path).get_script_method_list().any(func(one: Dictionary) -> bool: return one.name == what))


## What there is to say, or "". The gate is GAMBIT's rule for the men on that road.
func step(seat: Dictionary, rules: Object, gate: Variant, now: float) -> String:
	if now < _next:
		return ""
	_next = now + (1.0 if not _left.is_empty() else LOOK_S)
	var cmd: Variant = seat.cmd
	var team: int = seat.team
	var base: Variant = _headquarters(seat)
	if base == null:
		lets_go(cmd)
		why = "his headquarters has no guards"
		return ""
	if base.get_instance_id() != _base:
		_begins(cmd, team, base)
	_rate(cmd, team)
	var quiet: bool = rules._quiet(cmd.war, team, base.global_position)
	_raid = _is_raided(cmd, team, base) or _raid and not quiet
	var crew := _crew(cmd)
	var said := _digs_in(cmd, team, crew, base, quiet, now)
	_mans(cmd, team, crew, _on_the_road(gate, team), rules, now)
	_missiles(cmd, team, quiet, now)
	if _trench != null:
		_trench.keeps_free(_first(crew, load(SOLDIER).Kind.ROCKET), _holder(cmd), not quiet)
	return said if said != "" else _orders(cmd, team, crew, base, rules, now)


func manned(cmd: Variant, team: int) -> int:
	return guns.filter(func(gun: Dictionary) -> bool:
		var nest: Variant = _nest(cmd, team, gun.at)
		return nest != null and nest.manned()).size()


func give_back() -> void:
	for id: int in _busy:
		load(POSTS).away.erase(id)
	_busy.clear()


## FUBAR doesn't lead him any more, or there is no headquarters with guards.
func lets_go(cmd: Variant) -> void:
	give_back()
	if _trench != null and cmd.game.trench != null:
		_trench.call_off(cmd)
		_trench.frees()
	var man: Variant = _third(cmd) if _trench != null else null
	if man != null:
		_trench.stands(man, false)


func _headquarters(seat: Dictionary) -> Variant:
	var cmd: Variant = seat.cmd
	for base: Variant in cmd.net.fobs:
		if is_instance_valid(base) and base.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(base) == seat.force) and base.built \
				and base.hp > 0.0 and cmd.net.is_main_fob(base) and _guards(cmd, base) != null:
			return base
	return null


func _guards(cmd: Variant, base: Variant) -> Variant:
	for squad: Variant in cmd.game.squads:
		if is_instance_valid(squad) and squad.team == base.team and squad.get_meta(GUARD, 0) == base.get_instance_id():
			return squad
	return null


## A new headquarters has guards and guns of its own.
func _begins(cmd: Variant, team: int, base: Variant) -> void:
	give_back()
	_base = base.get_instance_id()
	guns.clear()
	_posts = load(GUARDS).places(cmd.game, base).map(func(one: Array) -> Vector3: return one[0])
	_raid = false
	_places = [[], []]
	_marks = [[], []]
	_left.clear()
	_told = [false, false]
	_near_since = INF
	_sites = null
	_trench = load(TRENCH).new() if load(TRENCH).fits(cmd.game.trench) and "bunkers" in cmd.game else null
	var at := _flat(base.global_position)
	var gate := _flat(cmd._gate_of(team))
	var ahead := (gate - at).normalized()
	var beside := ahead.orthogonal()
	var road: PackedVector3Array = load(GATE_POST).road_in(cmd.net, team, cmd._gate_of(team), base.global_position)
	if road.size() < 2:
		road = PackedVector3Array([Vector3(gate.x, 0, gate.y), Vector3(at.x, 0, at.y)])
	_road = PackedVector2Array(Array(road).map(_flat))
	# From the gate in.
	var gone := 0.0
	var next := 0.0
	for i in road.size() - 1:
		var from := _flat(road[i])
		var to := _flat(road[i + 1])
		while next <= gone + from.distance_to(to):
			var mark := {"at": from.move_toward(to, next - gone), "worth": ROAD_WORTH}
			if next <= MOUTH_M:
				_marks[0].append(mark)
			_marks[1].append(mark)
			next += STEP_M
		gone += from.distance_to(to)
	for off in IN_M:
		for side in STRIP_M:
			_marks[0].append({"at": gate - ahead * off + beside * side, "worth": 1.0})
	var out := BESIDE_STEP_M * 2.0
	while out <= at.distance_to(gate):
		for side in BESIDE_M:
			_marks[1].append({"at": at + ahead * out + beside * side, "worth": 1.0})
		out += BESIDE_STEP_M
	if at.distance_to(gate) >= SHORT_M:
		for off in FROM_GATE:
			for side in OFF_WAY:
				_left.append([0, gate - ahead * off + beside * side])
	for ring in RINGS:
		for turn in PLACES_ROUND:
			_left.append([1, at + ahead.rotated(deg_to_rad(turn)) * ring])
	if _trench != null:
		_trench.finds(cmd, team, at, ahead, _next)
		var nest: Variant = _before_trench(cmd, team)
		if nest != null:
			guns.append({"kind": 1, "cell": cmd.game.trench.cell_of(nest.global_position), "at": nest.global_position})


## A few places a second, for each asks the engine for some thirty lines of sight. In a loaded match his guns are there already.
func _rate(cmd: Variant, team: int) -> void:
	var ground: Variant = cmd.game.trench
	for i in mini(PLACES_A_SECOND, _left.size()):
		var one: Array = _left.pop_front()
		var cell: Vector2i = ground.cell_of(Vector3(one[1].x, 0, one[1].y))
		var place: Vector3 = ground.centre_of(cell)
		if _nest(cmd, team, place) != null \
				or ground.works.has(cell) and ground.works[cell].team == team and ground.works[cell].meta.job == ground.JOB_HMG:
			if not guns.any(func(gun: Dictionary) -> bool: return gun.kind == one[0]):
				guns.append({"kind": one[0], "cell": cell, "at": place})
			continue
		if not _may_stand(cmd, cell, place):
			continue
		var marks: Array = _marks[one[0]]
		var sees := []
		for j in marks.size():
			var mark: Vector2 = marks[j].at
			if mark.distance_to(_flat(place)) <= REACH_M and load(GATE_POST).line(cmd.game, place, Vector3(mark.x, 0, mark.y)):
				sees.append(j)
		_places[one[0]].append({"cell": cell, "at": place, "sees": sees})


static func _may_stand(cmd: Variant, cell: Vector2i, at: Vector3) -> bool:
	return cmd.game.trench.can_place_nest(cell) and not (cmd.game.map != null and cmd.game.map.is_solid_world(at)) \
		and not (cmd.game.arena != null and cmd.game.arena.building_at(at, 1.0) != null)


## The trench behind the headquarters, where the second gun would see most and a trench fits.
func _digs_in(cmd: Variant, team: int, crew: Array, base: Variant, quiet: bool, now: float) -> String:
	if _trench == null or _trench.is_laid() or now < TRENCH_S or not _left.is_empty() or not quiet or crew.is_empty() \
			or guns.any(func(gun: Dictionary) -> bool: return gun.kind == 1):
		return ""
	if cmd.net.fobs.filter(func(one: Variant) -> bool: return is_instance_valid(one) and one.team == team and one.built).size() < 2:
		return ""
	if _sites == null:
		_sites = _rated(cmd, 1, crew).map(func(one: Dictionary) -> Array: return [one.at, one.way])
	for i in mini(FITS_A_TURN, _sites.size()):
		var site: Array = _sites.pop_front()
		if _trench.lay(cmd, team, _flat(site[0]), site[1], _road, now):
			return "a trench behind his headquarters, at (%.0f, %.0f), looks to the rear: its guards dig it, for the second gun, a bunker and the man with the missiles" % [site[0].x, site[0].z]
	return ""


## The machine gunner and the one with the rocket launcher, if they sit at a gun or can walk, and GAMBIT hasn't lent them to dig
## elsewhere.
func _crew(cmd: Variant) -> Array:
	var kinds: Dictionary = load(SOLDIER).Kind
	return _guards(cmd, instance_from_id(_base)).alive().filter(func(man: Variant) -> bool:
		return _is_up(man) and man.body.cls.kind in [kinds.LMG, kinds.ROCKET] and not _is_lent(man))


## GAMBIT has him dig somewhere, or found a base.
func _is_lent(man: Variant) -> bool:
	return not _busy.has(man.get_instance_id()) and load(POSTS).away.has(man.get_instance_id())


static func _is_raided(cmd: Variant, team: int, base: Variant) -> bool:
	if base.defenders >= ENOUGH:
		return false
	return cmd._pic(team).contact_list().any(func(one: Dictionary) -> bool:
		return one.age <= LATELY_S and _off(one.pos, base.global_position) <= IN_IT_M)


## Who of them may go to this gun. The machine gunner stays near his headquarters, and in a raid nobody leaves it.
func _for(kind: int, men: Array) -> Array:
	if kind == 0 and _raid:
		return []
	return men if kind == 1 else men.filter(func(man: Variant) -> bool: return man.body.cls.kind != load(SOLDIER).Kind.LMG)


## GAMBIT's men on that road who have no rocket to fire.
func _on_the_road(gate: Variant, team: int) -> Array:
	var squad: Variant = gate._mine(team) if gate is Object and gate.has_method("_mine") else null
	return squad.alive().filter(func(man: Variant) -> bool: return _is_up(man) and not man.body.has_rocket() and not _is_lent(man)) if squad != null else []


static func _is_up(man: Variant) -> bool:
	return man.body != null and is_instance_valid(man.body) and not man.body.dead and not man.body.downed and (not man.suspended or _sits(man)) \
		and man.body.carrier == null


## Each gun gets a guard who has none, to dig it or to sit at it. The first one gets a man of GAMBIT's instead once they stand on
## that road and it is quiet: the guard gets up when the other is beside him. GAMBIT's own rule would call somebody as well, but
## asks every man within 46 m, those with rockets too. Whoever has nothing to do there any more goes back to his place.
func _mans(cmd: Variant, team: int, crew: Array, others: Array, rules: Object, now: float) -> void:
	var ground: Variant = cmd.game.trench
	give_back()
	if _raid:
		_comes_home(cmd, team, crew)
	var free := _free(cmd, team, crew)
	var dig: Vector3 = _trench.to_dig(cmd, now) if _trench != null else Vector3.INF
	if dig.is_finite() and not _raid and rules._quiet(cmd.war, team, dig):
		for man: Variant in free:
			_goes_digging(man, dig)
		free = []
	for gun: Dictionary in guns.duplicate():
		var nest: Variant = _nest(cmd, team, gun.at)
		if nest != null:
			var other: Variant = _nearest(others.filter(func(man: Variant) -> bool: return not _sits(man)), gun.at, OTHERS_M) if gun.kind == 0 else null
			if gun.kind == 0:
				_near_since = INF if other == null else minf(_near_since, now)
			var stays: Variant = _who_stays(cmd, nest)
			var instead: Variant = _nearest(_for(gun.kind, free), gun.at, NEAR_M) if stays != null else null
			if instead != null:
				if nest.manned():
					nest.stand_down()
				stays.gun_walk = null
				_sends_home(cmd, stays)
				nest.order_to_man(instead.body, instead)
				free.erase(instead)
				continue
			if is_instance_valid(nest.walker):
				if other != null and nest.walker == other.body:
					_marks_busy(other)
				continue
			if _fetches(nest):
				continue
			if nest.manned():
				if other == null or now - _near_since < THEY_STAY_S or not crew.any(func(man: Variant) -> bool: return man.body == nest.gunner) or not rules._quiet(cmd.war, team, gun.at):
					continue
				if _off(other.body.global_position, gun.at) > BESIDE_IT_M:
					if _off(other.order_at, gun.at) > AT_IT_M:
						other.take_order(gun.at, null, HOLD_M, true)
					_marks_busy(other)
					continue
				nest.stand_down()
			if other != null and nest.order_to_man(other.body, other):
				_marks_busy(other)
				continue
			var man: Variant = _nearest(_for(gun.kind, free), gun.at, CALL_M[gun.kind])
			if man != null and (gun.kind == 1 or rules._quiet(cmd.war, team, gun.at)):
				free.erase(man)
				# The game calls nobody to a gun who is more than 46 m off.
				if _off(man.body.global_position, gun.at) > NEAR_M:
					if _off(man.order_at, gun.at) > AT_IT_M:
						man.take_order(gun.at, null, HOLD_M, true)
					_marks_busy(man)
				else:
					nest.order_to_man(man.body, man)
		elif ground.works.has(gun.cell):
			var digs := _for(gun.kind, free).filter(func(man: Variant) -> bool: return man.build_ordered and _off(man.order_at, gun.at) <= AT_IT_M)
			if digs.is_empty() and rules._quiet(cmd.war, team, gun.at):
				digs = [_nearest(_for(gun.kind, free), gun.at, CALL_M[gun.kind])].filter(func(man: Variant) -> bool: return man != null)
				for man: Variant in digs:
					_digs(man, gun.at)
			for man: Variant in digs:
				_marks_busy(man)
				free.erase(man)
		elif gun.kind == 1 and _before_trench(cmd, team) != null:
			# Without room for its bay the game puts it onto the edge of the trench.
			gun.at = _before_trench(cmd, team).global_position
		else:
			guns.erase(gun)
			_again = now + AGAIN_S
	var build: Vector3 = _trench.to_build(cmd, now) if _trench != null else Vector3.INF
	for man: Variant in free:
		if build.is_finite() and not _raid and rules._quiet(cmd.war, team, build):
			_goes_digging(man, build)
		elif not _is_home(cmd, man):
			_sends_home(cmd, man)


func _goes_digging(man: Variant, at: Vector3) -> void:
	if not man.build_ordered or _off(man.order_at, at) > 0.1:
		man.order_build_at(at, DIG_M)
	_marks_busy(man)


## Till 9:00, or till he knows of an enemy aircraft, GAMBIT has the third guard look out in front, and then sends him home. From then on he
## has his pit. While it is quiet he helps with the bunker.
func _missiles(cmd: Variant, team: int, quiet: bool, now: float) -> void:
	var man: Variant = _third(cmd)
	if _trench == null or man == null or not _is_up(man) or _sits(man) or _walks(man) or _is_lent(man):
		return
	var build: Vector3 = _trench.to_build(cmd, now)
	var near := _is_aircraft_near(cmd, team, man)
	if _trench.has_inside(man):
		# In an assault he fights from there like the others, but a missile he fires from his pit.
		if not near and not quiet:
			_trench.stands(man, false)
			return
	elif not man.has_order():
		if not _trench.pit(cmd).is_finite():
			return
	elif not man.build_ordered and not [_posts[_posts.size() - 1], _trench.pit(cmd), build].any(func(at: Vector3) -> bool:
			return at.is_finite() and _off(man.order_at, at) <= AT_IT_M):
		return
	if build.is_finite() and quiet and not near and guns.all(func(gun: Dictionary) -> bool: return _nest(cmd, team, gun.at) != null):
		_goes_digging(man, build)
	elif not _is_home(cmd, man):
		_sends_home(cmd, man)
	_trench.stands(man, near)


func _third(cmd: Variant) -> Variant:
	var guards: Variant = _guards(cmd, instance_from_id(_base)) if is_instance_id_valid(_base) else null
	return _first(guards.alive(), load(SOLDIER).Kind.MANPADS) if guards != null else null


static func _first(men: Array, kind: int) -> Variant:
	for man: Variant in men:
		if man.body != null and is_instance_valid(man.body) and man.body.cls.kind == kind:
			return man
	return null


## In whose name the openings of the bunker are taken: any guard who isn't the one for it.
func _holder(cmd: Variant) -> Variant:
	for man: Variant in _guards(cmd, instance_from_id(_base)).alive():
		if man.body.cls.kind != load(SOLDIER).Kind.ROCKET:
			return man.body
	return null


static func _is_aircraft_near(cmd: Variant, team: int, man: Variant) -> bool:
	return cmd._pic(team).hull_list().any(func(one: Dictionary) -> bool:
		return one.heli and cmd._now() - one.when <= AIR_S and _off(one.at, man.body.global_position) <= AIR_M)


## Whoever sits at the first gun, or walks there, is free again.
func _comes_home(cmd: Variant, team: int, crew: Array) -> void:
	for gun: Dictionary in guns:
		var nest: Variant = _nest(cmd, team, gun.at) if gun.kind == 0 else null
		if nest == null:
			continue
		if nest.manned() and crew.any(func(man: Variant) -> bool: return man.body == nest.gunner):
			nest.stand_down()
		for man: Variant in crew:
			if nest.walker == man.body:
				nest.walker = null
				man.gun_walk = null


## The guard with the missiles, if he sits at this gun or walks there. GAMBIT's own rule calls whoever is nearest to a new gun, but
## never the leader of a squad, and that is the machine gunner.
func _who_stays(cmd: Variant, nest: Variant) -> Variant:
	var kinds: Dictionary = load(SOLDIER).Kind
	for man: Variant in _guards(cmd, instance_from_id(_base)).alive():
		if not man.body.cls.kind in [kinds.LMG, kinds.ROCKET] and (man.body == nest.walker or man.body == nest.gunner):
			return man
	return null


## Those who have nothing to do at a gun. One who fetches ammunition for his gun has.
func _free(cmd: Variant, team: int, crew: Array) -> Array:
	var out := crew.filter(func(man: Variant) -> bool: return not _sits(man) and not _walks(man))
	for gun: Dictionary in guns:
		var nest: Variant = _nest(cmd, team, gun.at)
		if nest != null and _fetches(nest):
			out = out.filter(func(man: Variant) -> bool: return man.body != nest.runner)
	return out


## His place: in the position behind the headquarters once it is dug, or where the game has him stand in it.
func _post(cmd: Variant, man: Variant) -> Vector3:
	var kinds: Dictionary = load(SOLDIER).Kind
	var there := Vector3.INF
	if _trench != null and man.body.cls.kind == kinds.ROCKET:
		there = _trench.post(cmd)
	elif _trench != null and man.body.cls.kind == kinds.MANPADS:
		there = _trench.pit(cmd)
	return there if there.is_finite() else _posts[clampi(load(GUARDS).role_of(man.body.cls.kind), 0, _posts.size() - 1)]


func _is_home(cmd: Variant, man: Variant) -> bool:
	return not man.build_ordered and _off(man.order_at, _post(cmd, man)) <= AT_IT_M and (man.body.cls.kind != load(SOLDIER).Kind.ROCKET or _trench == null or _trench.is_inside(man))


func _sends_home(cmd: Variant, man: Variant) -> void:
	if _trench != null and man.body.cls.kind == load(SOLDIER).Kind.ROCKET and _trench.post(cmd).is_finite():
		_trench.sends(cmd, man, HOLD_M)
	else:
		man.take_order(_post(cmd, man), null, HOLD_M, true)


func _digs(man: Variant, at: Vector3) -> void:
	man.order_build_at(at, DIG_M)
	_marks_busy(man)


func _marks_busy(man: Variant) -> void:
	_busy[man.get_instance_id()] = true
	load(POSTS).away[man.get_instance_id()] = true


func _orders(cmd: Variant, team: int, crew: Array, base: Variant, rules: Object, now: float) -> String:
	if now < FROM_S or not _left.is_empty():
		why = "it is early"
		return ""
	if now < _again:
		why = "one was lost not long ago"
		return ""
	why = "more he doesn't order"
	for kind in KINDS.size():
		if guns.any(func(gun: Dictionary) -> bool: return gun.kind == kind) or _told[kind]:
			continue
		if _trench != null and _trench.to_dig(cmd, now).is_finite():
			why = "the trench comes first"
			continue
		var free := _for(kind, _free(cmd, team, crew).filter(func(man: Variant) -> bool: return not man.build_ordered))
		if free.is_empty():
			why = "no guard is free for it"
			continue
		if cmd.net.balance(team) < rules.price() + SPARE:
			why = "the money isn't there"
			return ""
		if not rules._quiet(cmd.war, team, base.global_position):
			why = "there is fighting"
			return ""
		var site: Dictionary = _trench.gun(cmd, team) if kind == 1 and _trench != null else {}
		if not site.is_empty():
			return _orders_before_trench(cmd, team, site, free, rules)
		var best := _best(cmd, kind, free)
		if best.is_empty():
			_told[kind] = true
			return "no place %s sees enough for a gun" % KINDS[kind]
		return _order(cmd, team, kind, best, rules)
	# The bunker comes last, when both guns stand and somebody has time for it.
	if _trench != null and rules._quiet(cmd.war, team, base.global_position) and guns.all(func(gun: Dictionary) -> bool: return _nest(cmd, team, gun.at) != null) \
			and not (_free(cmd, team, crew) + [_third(cmd)]).filter(func(man: Variant) -> bool: return man != null and _is_home(cmd, man)).is_empty():
		return _trench.orders_bunker(cmd, team, SPARE, now)
	return ""


func _orders_before_trench(cmd: Variant, team: int, site: Dictionary, free: Array, rules: Object) -> String:
	var ground: Variant = cmd.game.trench
	if not cmd.net.spend(team, rules.price()):
		return ""
	if not ground.plan_lip_nest(site, team, atan2(site.out.x, site.out.z)):
		cmd.net.credit(team, rules.price())
		_told[1] = true
		return "no gun before the trench behind his headquarters: refused"
	# With a bay of its own it stands farther out than the edge.
	var at: Vector3 = ground.works[site.cell].meta.at
	guns.append({"kind": 1, "cell": site.cell, "at": at})
	var man: Variant = _nearest(free, at, CALL_M[1])
	if man != null:
		_digs(man, at)
	return "a gun %s, at (%.0f, %.0f), before the trench there, looks to the rear" % [KINDS[1], at.x, at.z]


func _order(cmd: Variant, team: int, kind: int, best: Dictionary, rules: Object) -> String:
	var ground: Variant = cmd.game.trench
	if not cmd.net.spend(team, rules.price()):
		return ""
	if not ground.plan_job(best.cell, ground.JOB_HMG, team, {"yaw": atan2(best.way.x, best.way.y)}):
		cmd.net.credit(team, rules.price())
		_places[kind].erase(best.place)
		return ""
	guns.append({"kind": kind, "cell": best.cell, "at": best.at})
	_digs(best.man, best.at)
	return "a gun %s, at (%.0f, %.0f), looks to the rear and sees %d of %d places there: of the headquarters guards the %s digs it and sits at it" \
		% [KINDS[kind], best.at.x, best.at.z, best.sees.size(), _marks[kind].size(),
		"machine gunner" if best.man.body.cls.kind == load(SOLDIER).Kind.LMG else "man with the rocket launcher"]


## The place and the way from which a gun would hit most.
func _best(cmd: Variant, kind: int, free: Array) -> Dictionary:
	var all := _rated(cmd, kind, free)
	return all[0] if not all.is_empty() else {}


## All of them, the best first.
func _rated(cmd: Variant, kind: int, free: Array) -> Array:
	var base: Variant = instance_from_id(_base)
	var marks: Array = _marks[kind]
	var least: float = LEAST_SHARE * marks.reduce(func(sum: float, mark: Dictionary) -> float: return sum + mark.worth, 0.0)
	var ahead := (_flat(cmd._gate_of(base.team)) - _flat(base.global_position)).normalized()
	var out := []
	for place: Dictionary in _places[kind]:
		var man: Variant = _nearest(free, place.at, CALL_M[kind])
		if man == null or not _may_stand(cmd, place.cell, place.at) \
				or cmd.game.nests.any(func(nest: Variant) -> bool: return is_instance_valid(nest) and _off(nest.global_position, place.at) < APART_M) \
				or guns.any(func(gun: Dictionary) -> bool: return _off(gun.at, place.at) < APART_M):
			continue
		for turn in TURNS:
			var way := ahead.rotated(deg_to_rad(turn))
			var sees: Array = place.sees.filter(func(j: int) -> bool:
				return absf(rad_to_deg(way.angle_to(marks[j].at - _flat(place.at)))) <= ARC)
			var all := 0.0
			var hits := 0.0
			for j: int in sees:
				all += marks[j].worth
				hits += marks[j].worth * _hits(marks[j].at.distance_to(_flat(place.at)))
			if all >= least and hits > 0.0:
				out.append({"place": place, "cell": place.cell, "at": place.at, "way": way, "sees": sees, "man": man, "hits": hits, "turn": out.size()})
	# Of two that are as good the nearer one, and that is the first.
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.hits > b.hits or a.hits == b.hits and a.turn < b.turn)
	return out


static func _hits(off: float) -> float:
	for metres: float in HITS:
		if off <= metres:
			return HITS[metres]
	return 0.0


static func _nest(cmd: Variant, team: int, at: Vector3) -> Variant:
	for nest: Variant in cmd.game.nests:
		if is_instance_valid(nest) and nest.team == team and _off(nest.global_position, at) <= AT_IT_M:
			return nest
	return null


func _before_trench(cmd: Variant, team: int) -> Variant:
	if _trench != null:
		for nest: Variant in cmd.game.nests:
			if is_instance_valid(nest) and nest.team == team and _trench.takes(nest.global_position):
				return nest
	return null


static func _fetches(nest: Variant) -> bool:
	return is_instance_valid(nest.runner) and not nest.runner.dead and not nest.runner.downed


static func _nearest(men: Array, at: Vector3, most: float) -> Variant:
	var best: Variant = null
	for man: Variant in men:
		var off := _off(man.body.global_position, at)
		if off <= most and (best == null or off < _off(best.body.global_position, at)):
			best = man
	return best


static func _sits(man: Variant) -> bool:
	return is_instance_valid(man.body.on_gun)


static func _walks(man: Variant) -> bool:
	return is_instance_valid(man.gun_walk) and man.gun_walk.walker == man.body


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


static func _off(a: Vector3, b: Vector3) -> float:
	return _flat(a).distance_to(_flat(b))
