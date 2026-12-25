extends RefCounted
## FUBAR's attacks go round the enemies he knows of. fubarfor.gd, beside this file, runs it every
## second of the match, inside his own turn. What it remembers is in seat.ways.
##
## The game sends an attack straight at its target, whoever stands in between. In one match nobody
## guarded the flag beside the enemy's headquarters for 27 minutes. FUBAR's two raids on it walked
## into the enemy's army at the middle flag, and nobody got through.
##
## So when one of his attacks sets off, this looks for the way with the least danger. A metre near
## an enemy flag, base, man or vehicle that he knows of counts for more than a metre. He goes round
## only if that saves him much of the danger and isn't much longer. Tried on 350 recorded attacks,
## with what each side could have seen by then, 64 would have gone round. At the worst place on
## their way they met 1,025 enemies, all added up, and would have met 446.
##
## The game goes on leading the attack. For every squad and vehicle it remembers a place on the line
## where they form up before the target, and sends them there. This puts the next point of the way
## in that place, and gives it back after the last one.
##
## Some attacks don't form up in the game, they go straight in: raids, looks, and those on a weak
## base. Those that go round do it too. So does every look: it gets 150 s from the moment it goes
## in, and that isn't enough for a long walk.
##
## His squads may set out from all over the map. Those that are near the target already are left to the game, and
## the others go round without them. In the recordings three men or more were that near in 5 of 31 attacks that
## hadn't gathered, and in 4 of these more than half of all the men were still farther off.
##
## The way begins at the squad in the middle of them, not at the point between them. In one match two squads stood
## 410 m apart with the enemy's army in between. From there the way round was too long, though each squad had a short one.
##
## A squad that meets an enemy on its way fights him (see holds in fubarfor_army_goes.gd). When nobody
## fights any more and the target is still far, the attack goes on to its line, by a new way. After the
## time that the game gives an attack for its walk, all of this leaves it alone, and it goes in from
## wherever it is. That time is just enough for a walk without a stop. In 62 simulated attacks 30 went in
## because it was up, some of them 400 m from the target. So a fight on the way doesn't count.
##
## Once an attack has gone in, the game ends it when nothing changes at the target for 150 s. That
## time starts when somebody is near the target, or the walk alone would use it up.

const FORCE := "res://scripts/logistics/rts_force.gd"
const ODDS := "res://scripts/logistics/rts_estimator.gd"

## The map in squares, this wide. An enemy makes all squares within FULL of him dangerous, those
## further off less, and none beyond NONE.
const SQUARE := 80.0
const FULL := 100.0
const NONE := 200.0
## How many metres more a metre beside one of these counts for. The numbers hardly matter: half or
## twice as much led nearly the same attacks round in the recordings. His knowing the enemy's bases does.
const HEADQUARTERS := 1.6
const BASE := 1.2
const FLAG := 1.0
const VEHICLE := 0.8
const MAN := 0.3
## What is this near to the target he has to face there anyway.
const AT_TARGET := 150.0
## He goes round when the straight way has at least LEAST, the other at most this share of it, and
## when that is at most so many times as long, or so many metres longer.
const LEAST := 150.0
const SHARE := 0.6
const LONGER := 1.8
const MORE := 300.0
## A group of a larger attack goes round only if that is at most so many times as long. The others don't
## wait much longer than the straight way takes, and then they fight alone.
const LONGER_IN_STEP := 1.3
## Whoever is this near to the target when the others set out is left to the game. So is all of an attack that
## has gone in, once it has somebody there.
const NEAR := 250.0
## The line lies some 100 m before the target, or up to 220 m where his men gather first
## (fubarfor_mass.gd). When he searches from place to place, the game keeps the line of the first: one
## further off than this from the target isn't its line.
const LINE := 250.0
## The way has a point in every second square. A squad goes for the next one this far before it gets
## there: at 35 m the game would take it for having arrived.
const EVERY := 2
const NEXT := 60.0
## Vehicles wait beside each other, this far apart.
const ABREAST := 16.0
## The way keeps this far from the edge of the map.
const EDGE := 40.0
## After a fight he looks for a new way, at most this often.
const AGAIN_S := 15.0
## An attack gets at most this much more time for its fights on the way.
const FIGHTS_S := 300.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("ways"):
		seat.ways = {"led": {}, "round": 0, "there": 0, "went_on": 0, "land": {}}
	var force: Variant = seat.cmd.war.force
	var led := {}
	for g: Dictionary in force._groups.get(force._k(seat.team), []):
		if _is_under_way(force, g):
			led[g.id] = _lead(seat, g, seat.ways.led.get(g.id, {}), now)
		elif g.phase == load(FORCE).Phase.MOVE and not seat.ways.led.get(g.id, {}).get("way", []).is_empty():
			# Its time is up, but it waits to go in with others. The game has places on the line for all.
			g.posts = {}
	seat.ways.led = led
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("ways", {})
	if his.get("round", 0) + his.get("went_on", 0) == 0:
		return ""
	return "attacks round known enemies: %d, %d of them got near their target; gone on after a fight: %d times" % [
		his.round, his.there, his.went_on]


## An attack that has set off, and has a line to form up on (a far-off INF if it has none). One that
## turned on whoever hit it where it gathered has neither, and those who ride or fly in go their own way.
func _is_under_way(force: Variant, g: Dictionary) -> bool:
	var kinds: Script = load(FORCE)
	return g.phase in [kinds.Phase.MOVE, kinds.Phase.ATTACK] and force._sim() < g.get("move_due", 0.0) \
		and _apart(g.ld, g.target.at) < LINE and g.plan != kinds.Plan.AIRBORNE \
		and not g.has("answer") and not g.has("mounted") and not g.has("rush")


## Returns what to remember of this attack.
func _lead(seat: Dictionary, g: Dictionary, his: Dictionary, now: float) -> Dictionary:
	var kinds: Script = load(FORCE)
	var fights: bool = g.secs.any(func(sq: Variant) -> bool: return is_instance_valid(sq) and sq.in_contact())
	if his.is_empty() or his.to != g.target.at:
		his = {"to": g.target.at, "line": Vector3.INF, "way": [], "next": {}, "fought": false, "again": 0.0, "round": false,
			"due": g.move_due}
	# fubarfor_mass.gd moves the line once he knows of enemies at the flag.
	if his.line != g.ld:
		his.line = g.ld
		_set_out(seat, g, his, now)
	his.fought = his.fought or fights
	if his.fought and not fights and now >= his.again:
		_set_out(seat, g, his, now)
	var is_there := _is_there(g, his.to)
	if fights and not is_there:
		# Enough to last until he looks for the new way.
		_give_time(seat, g, his, 2.0 * AGAIN_S)
	if g.phase == kinds.Phase.MOVE:
		_send_on(seat, g, his)
	elif not is_there:
		g.hp_t = seat.cmd.war.force._sim()
	elif his.round:
		his.round = false
		seat.ways.there += 1
	return his


## So many seconds from now at least, but no more than FIGHTS_S beyond the time for the walk.
func _give_time(seat: Dictionary, g: Dictionary, his: Dictionary, seconds: float) -> void:
	g.move_due = maxf(g.move_due, minf(seat.cmd.war.force._sim() + seconds, his.due + FIGHTS_S))


## Whether a squad or vehicle of it is near the target. One that was beaten back to a base still
## belongs to the attack, so where they are on average says little.
func _is_there(g: Dictionary, target: Vector3) -> bool:
	return (_on_foot(g) + _driving(g)).any(func(at: Vector3) -> bool: return _apart(at, target) < NEAR)


## Where its squads are.
func _on_foot(g: Dictionary) -> Array:
	return g.secs.filter(func(sq: Variant) -> bool: return is_instance_valid(sq) and not sq.alive().is_empty()) \
		.map(func(sq: Variant) -> Vector3: return sq.centre())


## Where its vehicles are.
func _driving(g: Dictionary) -> Array:
	return g.hulls.filter(func(v: Variant) -> bool: return is_instance_valid(v) and not v.dead) \
		.map(func(v: Variant) -> Vector3: return v.global_position)


## Looks for the way from where the attack is now, and has the game lead it to its line.
func _set_out(seat: Dictionary, g: Dictionary, his: Dictionary, now: float) -> void:
	var kinds: Script = load(FORCE)
	var force: Variant = seat.cmd.war.force
	var places := _on_foot(g) if not _on_foot(g).is_empty() else _driving(g)
	var goes_on: bool = his.fought
	his.fought = false
	his.again = now + AGAIN_S
	var is_on_its_way: bool = g.phase == kinds.Phase.MOVE
	for id: int in his.next:
		if is_on_its_way and his.next[id] < his.way.size():
			g.posts.erase(id)
	his.next = {}
	his.way = []
	places = places.filter(func(at: Vector3) -> bool: return _apart(at, his.to) >= NEAR)
	if places.is_empty() or (_is_there(g, his.to) and not is_on_its_way):
		return
	var middle: Vector3 = places.reduce(func(sum: Vector3, at: Vector3) -> Vector3: return sum + at) / places.size()
	var from: Vector3 = places.reduce(func(best: Vector3, at: Vector3) -> Vector3:
		return at if _apart(at, middle) < _apart(best, middle) else best)
	his.way = _way_round(seat, from, g.ld, his.to, g.get("op", 0) != 0)
	var walk: float = force._march_time(_measure([from] + his.way + [g.ld], {}).x)
	if goes_on:
		_give_time(seat, g, his, walk)
	if his.way.is_empty() and g.phase == kinds.Phase.ATTACK and g.plan != kinds.Plan.PROBE \
			and (g.plan == kinds.Plan.RAID or not goes_on):
		return
	if goes_on:
		seat.ways.went_on += int(g.phase == kinds.Phase.ATTACK)
	# As the game does it for a new target. Those near this one keep their places, the others get new ones.
	var posts: Dictionary = g.posts if is_on_its_way else {}
	force._phase(g, kinds.Phase.MOVE)
	g.posts = posts
	g.hhour = false
	g.hp_mark = -1.0
	g.hp_t = force._sim()
	if his.way.is_empty():
		return
	if not his.round:
		his.round = true
		seat.ways.round += 1
		# The game reckoned with the straight way.
		g.move_due = maxf(g.move_due, force._sim() + walk)
		his.due = maxf(his.due, force._sim() + walk)
	print("[fubarfor] %d:%02d side %d: F%d goes round known enemies to (%.0f, %.0f), by %s" % [int(now) / 60,
		int(now) % 60, seat.team, g.id, his.to.x, his.to.z, " ".join(his.way.map(func(at: Vector3) -> String:
			return "(%.0f, %.0f)" % [at.x, at.z]))])


# --- Leading them ---

## Gives everyone the next point of the way. Vehicles don't get ahead of the first squad that goes by it.
func _send_on(seat: Dictionary, g: Dictionary, his: Dictionary) -> void:
	var first := 0
	var is_on_foot := false
	for sq: Variant in g.secs:
		if is_instance_valid(sq) and not sq.alive().is_empty() and not _is_left_out(his, sq, sq.centre()):
			is_on_foot = true
			first = maxi(first, _next(seat, g, his, sq, sq.centre(), his.way.size(), 0.0))
	var beside := 0.0
	for v: Variant in g.hulls:
		if is_instance_valid(v) and not v.dead and not _is_left_out(his, v, v.global_position):
			_next(seat, g, his, v, v.global_position, first if is_on_foot else his.way.size(), beside)
			beside += ABREAST


## One that he already leads goes on to the end of the way, though that is near the target too.
func _is_left_out(his: Dictionary, unit: Object, at: Vector3) -> bool:
	return not his.next.has(unit.get_instance_id()) and _apart(at, his.to) < NEAR


## Returns the number of the point that this squad or vehicle goes for now, at first the nearest one.
## After the last one, the game works out its place on the line.
func _next(seat: Dictionary, g: Dictionary, his: Dictionary, unit: Object, at: Vector3, most: int, beside: float) -> int:
	var id := unit.get_instance_id()
	var aside := Vector3(beside, 0, 0)
	var was: int = his.next.get(id, -1)
	var next := was if was >= 0 else mini(_nearest(his.way, at - aside), most)
	for i in range(next, most):
		if _apart(at - aside, his.way[i]) < NEXT:
			next = i + 1
	if next != was:
		his.next[id] = next
		if next < his.way.size():
			var place: Vector3 = his.way[next]
			if beside > 0.0:
				place = seat.cmd.war.force._free_vehicle(place + aside)
			g.posts[id] = {"k": "ld@%d,%d" % [roundi(g.ld.x), roundi(g.ld.z)], "at": place}
		else:
			g.posts.erase(id)
	return next


func _nearest(way: Array, at: Vector3) -> int:
	var best := 0
	for i in way.size():
		if _apart(at, way[i]) < _apart(at, way[best]):
			best = i
	return best


# --- Finding the way ---

## The points to go by. None if the straight way is as good, or if there is no other.
func _way_round(seat: Dictionary, from: Vector3, line_at: Vector3, target: Vector3, in_step: bool) -> Array:
	var danger := _danger(seat, target)
	var straight := _measure([from, line_at], danger)
	if straight.y < LEAST:
		return []
	var grid := _grid(seat, from, line_at, danger)
	if grid == null:
		return []
	var squares := grid.get_id_path(_inside(grid, from), _inside(grid, line_at))
	var way := []
	for i in range(EVERY, squares.size() - 1, EVERY):
		way.append(seat.cmd.war.force._free_vehicle(_middle(squares[i])))
	var other := _measure([from] + way + [line_at], danger)
	var longest := straight.x * LONGER_IN_STEP if in_step else maxf(straight.x * LONGER, straight.x + MORE)
	if other.y > straight.y * SHARE or other.x > longest:
		return []
	return way


## Square -> how much more a metre in it counts for.
func _danger(seat: Dictionary, target: Vector3) -> Dictionary:
	var out := {}
	var reach := ceili(NONE / SQUARE)
	for foe: Array in _foes(seat):
		if _apart(foe[0], target) <= AT_TARGET:
			continue
		for x in range(-reach, reach + 1):
			for y in range(-reach, reach + 1):
				var square := _square(foe[0]) + Vector2i(x, y)
				var share := clampf((NONE - _apart(foe[0], _middle(square))) / (NONE - FULL), 0.0, 1.0)
				if share > 0.0:
					out[square] = out.get(square, 0.0) + foe[1] * share
	return out


## Where he knows of enemies, and how much each counts. The game forgets a man out of sight after
## some four minutes, a vehicle after eight and a dug-in post after twenty.
func _foes(seat: Dictionary) -> Array:
	var out := []
	var points: Variant = seat.cmd.net.points
	if points != null:
		for flag: Variant in points.points:
			if flag.holder >= 0 and flag.holder != seat.team:
				out.append([flag.at, FLAG])
	var picture: Variant = seat.cmd._pic(seat.team)
	var bases := {}
	for known: Dictionary in [picture.rule_bases, picture.bases, seat.get("strikes", {}).get("found", {})]:
		bases.merge(known)
	for id: int in bases:
		var base: Variant = instance_from_id(id)
		if base != null and base.team != seat.team and base.hp > 0.0:
			out.append([base.global_position, HEADQUARTERS if seat.cmd.net.is_main_fob(base) else BASE])
	var roles: Dictionary = load(ODDS).Role
	for foe: Dictionary in seat.cmd.brain.intel._rec.get(seat.team, {}).values():
		if foe.kind != "hull":
			out.append([foe.pos, MAN])
		elif foe.role in [roles.TANK, roles.IFV, roles.TECH]:
			out.append([foe.pos, VEHICLE])
	return out


## The map for the search, or null if a river lies between him and his line: then the game finds the bridge.
func _grid(seat: Dictionary, from: Vector3, line_at: Vector3, danger: Dictionary) -> AStarGrid2D:
	var arena: Variant = seat.cmd.game.arena
	var edge := floori((arena.half - EDGE) / SQUARE)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(-edge, -edge, 2 * edge + 1, 2 * edge + 1)
	grid.update()
	for square: Vector2i in danger:
		if grid.is_in_boundsv(square):
			grid.set_point_weight_scale(square, 1.0 + danger[square])
	var water: Variant = arena.water
	if water != null and water.has_water():
		var his_side: int = water.land_at(_flat(from))
		if his_side < 0 or his_side != water.land_at(_flat(line_at)):
			return null
		for x in range(-edge, edge + 1):
			for y in range(-edge, edge + 1):
				var square := Vector2i(x, y)
				if not seat.ways.land.has(square):
					seat.ways.land[square] = water.land_at(_flat(_middle(square)))
				if seat.ways.land[square] != his_side:
					grid.set_point_solid(square)
	return grid


## How long this way is, and how much danger there is along it.
func _measure(points: Array, danger: Dictionary) -> Vector2:
	var out := Vector2.ZERO
	for i in points.size() - 1:
		var apart := _apart(points[i], points[i + 1])
		var steps := ceili(apart / (SQUARE / 4.0))
		for step in steps:
			var at: Vector3 = points[i].lerp(points[i + 1], (step + 0.5) / steps)
			out.y += danger.get(_square(at), 0.0) * apart / steps
		out.x += apart
	return out


func _inside(grid: AStarGrid2D, at: Vector3) -> Vector2i:
	return _square(at).clamp(grid.region.position, grid.region.end - Vector2i.ONE)


func _square(at: Vector3) -> Vector2i:
	return Vector2i((_flat(at) / SQUARE).round())


func _middle(square: Vector2i) -> Vector3:
	return Vector3(square.x * SQUARE, 0.0, square.y * SQUARE)


func _apart(a: Vector3, b: Vector3) -> float:
	return _flat(a).distance_to(_flat(b))


func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)
