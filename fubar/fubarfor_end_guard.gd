extends RefCounted
## A rocket team stays at the end of FUBAR's line of flags that lies on his own half, with a row of mines before it.
## fubarfor_flanks.gd, beside this file, asks it every second.
##
## In the real matches of 26 and 27 December 2026 FUBAR lost 22 flags at an end of his line. Twelve fell to about six men who came
## in one carrier, from 8:00 on: two or three of his men stood there, and the last was dead after 18 s. In all matches since 22
## December a carrier with men came to a held flag 58 times. With one or two men there it always fell, with three or more and no
## rocket man near in 13 of 17 cases, with three or more and a rocket man in none of six. He had three to five rocket men by 7:00, but within
## 60 m of 4 of 44 such flags.
##
## So one of his rocket teams goes there and stays, each man at a place from which he sees where carriers stop: 11 to 34 m from
## the flag, and mostly within 60 degrees of the way to the enemy's gate. Across that they lay mines, one beside the other. GAMBIT
## lays some at flags as well, but 6 m apart: seven of eight carriers drove past them. A mine takes a track off, and then the
## carrier stands where the rockets reach it.
##
## Drivers don't know of mines, but they go round tank traps. So once the row is down they set some at both ends of it: on the
## game's own route finding, a carrier from 75 degrees off then drives onto a mine in 87 of 100 cases, and without them in 5.

const FIRST_ATTACK := "user://mods/fubar/fubarfor_first_attack.gd"
const GO_IN := "user://mods/fubar/fubarfor_go_in.gd"
const FAIR := "res://scripts/logistics/gambit_fair.gd"
const GATE_POST := "res://scripts/logistics/gambit_gatepost.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const SETTINGS := "res://scripts/core/rts_settings.gd"
const TOOLS := "res://scripts/ui/command.gd"
const HELD := &"stage_hold"

const FROM_S := 300.0
## The end counts as on his own half up to this share of the way to the enemy's gate. Farther on he attacks with many.
const OWN_HALF := 0.55
## A team from so far off comes, and if there is none for either end, one from farther: a walk of five minutes or so. On the
## largest maps his barracks lie 900 m from such a flag.
const COME_M: Array[float] = [700.0, 1200.0]
const AGAIN_S := 60.0
## Once its flag is no end of the line any more for so long, the team goes to one that is.
const MOVED_S := 60.0

## Where a man may stand: so far from the flag, and so many degrees off the way to the enemy. From the side two rockets do, from
## the front it takes three.
const PLACES_M: Array[float] = [20.0, 26.0, 14.0]
const PLACES_DEG: Array[float] = [90.0, -90.0, 70.0, -70.0, 110.0, -110.0, 140.0, -140.0]
const PLACES_A_SECOND := 3
const APART_M := 12.0
const LEASH_M := 8.0
## What he is to see from there.
const MARKS_M: Array[float] = [16.0, 32.0, 50.0]
const MARKS_DEG: Array[float] = [0.0, 30.0, -30.0, 60.0, -60.0]

const ROW_M := 32.0
const ROW_DEG := 60.0
## From there on tank traps. Of 29 carriers in real matches 23 came in within 60 degrees, five more within 90.
const TRAPS_DEG := 100.0
## One for each of the three men. At eight marked places on a side the game marks nothing more, and GAMBIT needs some of them.
const MINES_AT_ONCE := 3
const MOST := {&"MINE": 40, &"TANKTRAP": 24}
const DIG_M := 14.0
const NEAR_M := 60.0
const SPARE := 60.0

var why := "it is early"
var mines := 0
var traps := 0
var _flag: Variant = null
var _team: Variant = null
var _next := 0.0
var _other_since := INF
var _left := []
var _seen := []
var _places: Array[Vector3] = []
var _row: Array[Vector2i] = []
var _wings: Array[Vector2i] = []
var _ordered := {}
var _told := 0
var _paid := {&"MINE": 0, &"TANKTRAP": 0}


static func fits(cmd: Variant) -> bool:
	return [FAIR, GATE_POST, FACILITY, SETTINGS, TOOLS].all(func(path: String) -> bool: return ResourceLoader.exists(path)) \
		and _has(FAIR, "their_gate") and _has(GATE_POST, "line") and _has(FACILITY, "dry_cell") and _has(SETTINGS, "cost") \
		and load(TOOLS).get("Tool") is Dictionary and load(TOOLS).Tool.has("MINE") and cmd.game.trench.get("JOB_MINE") != null \
		and ["can_place_job", "plan_job", "unplan"].all(cmd.game.trench.has_method) and "mines" in cmd.game.trench \
		and cmd.war.get("force") != null and ["stuck_out", "is_picket", "_loose"].all(cmd.war.has_method) and ["holds_section", "release"].all(cmd.war.force.has_method) \
		and cmd.has_method("_assign") and cmd.get("_plan") is Dictionary and "fobs" in cmd.net and "CELL" in cmd.game.trench


static func _has(path: String, function: String) -> bool:
	return load(path).get_script_method_list().any(func(one: Dictionary) -> bool: return one.name == function)


## The flag they stay at, or null.
func flag() -> Variant:
	return _flag if _team != null else null


## ends are the outermost flags he holds, without the one that another team has. rules are GAMBIT's for gun posts, whose word it is
## whether a place is quiet. spare is how many more teams must be free. What there is to say, or "".
func step(seat: Dictionary, ends: Array, rules: Object, spare: int, now: float) -> String:
	var cmd: Variant = seat.cmd
	var team: int = seat.team
	if _team != null and not _is_a_team(_team):
		_lets_go(cmd, team)
		_next = now + AGAIN_S
		return "the rocket team at flag %s has fallen" % _flag.letter
	if _team != null and (_flag.holder != team or load(FIRST_ATTACK)._is_besieged(seat)):
		var letter: String = _flag.letter
		_lets_go(cmd, team)
		_next = now + AGAIN_S
		return "the rocket team leaves flag %s" % letter
	var flags := _on_his_half(cmd, team, ends)
	if _team != null:
		# They stay where their mines are, also when a new base makes the other end the weaker one.
		_other_since = INF if flags.is_empty() or flags.any(func(flag: Variant) -> bool: return is_same(flag, _flag)) else minf(_other_since, now)
		if now - _other_since < MOVED_S or not rules._quiet(cmd.war, team, _flag.at):
			return _holds(cmd, team, rules)
		var team_there: Variant = _team
		_lets_go(cmd, team)
		_begins(cmd, team, flags[0], team_there)
		return "the rocket team goes on to flag %s, the end of his line now" % _flag.letter
	if now < FROM_S or now < _next:
		return ""
	why = "no rocket team is free" if not flags.is_empty() else "no end of his line lies on his own half"
	for metres in COME_M:
		for flag: Variant in flags:
			var free := _free_teams(cmd, team, flag.at, metres)
			if free.size() > spare:
				_begins(cmd, team, flag, free[0])
				return "a rocket team of %d goes to flag %s, the end of his line, from %.0f m, and stays" % [free[0].alive().size(), flag.letter, _off(free[0].centre(), flag.at)]
	return ""


## At a pause, which may be for a save, and when his seat is given back. After a pause they get mark and orders again.
func pauses() -> void:
	if is_instance_valid(_team):
		_without_orders(_team)
		_team.remove_meta(HELD)


func gives_back(cmd: Variant, team: int) -> void:
	_lets_go(cmd, team)


func line() -> String:
	if _team == null:
		return "no rocket team at the end of his line: %s" % why
	return "%d men with rockets at flag %s, %d of %d mines and %d of %d tank traps before it" % [_team.alive().size(), _flag.letter, mines, _row.size(), traps, _wings.size()]


## The flag farthest from his next base comes first: help gets there last.
static func _on_his_half(cmd: Variant, team: int, ends: Array) -> Array:
	var gate := _flat(cmd._gate_of(team))
	var way := _flat(load(FAIR).their_gate(cmd, team)) - gate
	var bases: Array = cmd.net.fobs.filter(func(base: Variant) -> bool: return is_instance_valid(base) and base.team == team and base.built and base.hp > 0.0)
	var help := func(flag: Variant) -> float:
		return bases.reduce(func(least: float, base: Variant) -> float: return minf(least, _off(base.global_position, flag.at)), INF)
	var out: Array = ends.map(func(end: Dictionary) -> Variant: return end.flag).filter(func(flag: Variant) -> bool:
		return (_flat(flag.at) - gate).dot(way) / way.length_squared() <= OWN_HALF)
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return help.call(a) > help.call(b))
	return out


## His squads with rockets that nothing holds, the nearest first.
static func _free_teams(cmd: Variant, team: int, at: Vector3, metres: float) -> Array:
	var rule: Script = load(FIRST_ATTACK)
	var out: Array = cmd._my_squads(team).filter(func(squad: Variant) -> bool:
		return is_instance_valid(squad) and not squad.has_meta(HELD) and _is_a_team(squad) and _off(squad.centre(), at) <= metres \
			and squad.alive().all(rule._can_go) and rule._is_free(cmd, team, squad, false))
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return _off(a.centre(), at) < _off(b.centre(), at))
	return out


## Few enough that rockets are what it is for.
static func _is_a_team(squad: Variant) -> bool:
	if not is_instance_valid(squad):
		return false
	var men: Array = squad.alive()
	return men.filter(_has_rockets).size() * 2 >= men.size() and not men.is_empty()


static func _has_rockets(man: Variant) -> bool:
	return man.body != null and is_instance_valid(man.body) and man.body.cls.kind == load(SOLDIER).Kind.ROCKET


## At once, or the guard of the other end takes them for free in the same second. After a pause once more.
func _keeps(cmd: Variant, team: int) -> void:
	if _team.has_meta(HELD):
		return
	_team.set_meta(HELD, true)
	# Or GAMBIT's main attack counts them as its own and calls nobody in their place.
	load(GO_IN).off_his_attack(cmd, team, _team)
	_without_orders(_team)


func _begins(cmd: Variant, team: int, flag: Variant, squad: Variant) -> void:
	_flag = flag
	_team = squad
	_keeps(cmd, team)
	_other_since = INF
	_told = 0
	_seen.clear()
	_places.clear()
	_left.clear()
	_row.clear()
	_wings.clear()
	mines = 0
	traps = 0
	for off in PLACES_M:
		for turn in PLACES_DEG:
			_left.append([off, turn])
	var ground: Variant = cmd.game.trench
	var way := _way(cmd, team)
	# From the middle to both sides, each cell sharing an edge with the next. Cells of 3.6 m that touch at a corner only leave a gap
	# of 5.1 m, and a carrier sets off what it has within 2 m of its middle.
	var last := {1.0: ground.cell_of(_at(way, ROW_M, 0.0)), -1.0: ground.cell_of(_at(way, ROW_M, 0.0))}
	for metres in floori(deg_to_rad(ROW_DEG) * ROW_M) + 1:
		for side: float in last:
			var cell: Vector2i = ground.cell_of(_at(way, ROW_M, side * rad_to_deg(metres / ROW_M)))
			for one: Vector2i in [Vector2i(last[side].x, cell.y), cell]:
				if not one in _row and load(FACILITY).dry_cell(ground, one):
					_row.append(one)
			last[side] = cell
	for metres in range(ceili(deg_to_rad(ROW_DEG) * ROW_M), floori(deg_to_rad(TRAPS_DEG) * ROW_M) + 1):
		for side: float in last:
			var cell: Vector2i = ground.cell_of(_at(way, ROW_M, side * rad_to_deg(metres / ROW_M)))
			if not cell in _row and not cell in _wings and load(FACILITY).dry_cell(ground, cell):
				_wings.append(cell)


## From the flag to the enemy's gate.
func _way(cmd: Variant, team: int) -> Vector2:
	return (_flat(load(FAIR).their_gate(cmd, team)) - _flat(_flag.at)).normalized()


func _at(way: Vector2, metres: float, degrees: float) -> Vector3:
	var off := way.rotated(deg_to_rad(degrees)) * metres
	return _flag.at + Vector3(off.x, 0, off.y)


func _holds(cmd: Variant, team: int, rules: Object) -> String:
	_keeps(cmd, team)
	var job: Dictionary = cmd._plan.get(_team.get_instance_id(), {})
	var garrison: int = load(COMMANDER).Task.GARRISON
	if job.get("task", -1) != garrison or _off(job.at, _flag.at) > 1.0:
		cmd._assign(_team, {"at": _flag.at, "task": garrison, "score": 99.0, "ref": null})
	_looks(cmd, team)
	var quiet: bool = rules._quiet(cmd.war, team, _flag.at)
	var men: Array = _team.alive().filter(load(FIRST_ATTACK)._can_go) + _team.alive().filter(func(man: Variant) -> bool: return man.build_ordered)
	# The men with rockets have the best places. All of them lay mines and traps while it is quiet: one man alone had 9 of 23 down after three
	# minutes, when the first carriers come.
	men.sort_custom(func(a: Variant, b: Variant) -> bool: return _has_rockets(a) and not _has_rockets(b))
	var digging := _lays(cmd, team, men.filter(func(man: Variant) -> bool: return _off(man.body.global_position, _flag.at) <= NEAR_M), quiet)
	for i in men.size():
		if men[i] in digging:
			continue
		var at: Vector3 = _places[i % _places.size()] if not _places.is_empty() else _flag.at
		at.x += 3.0 * floori(i / float(maxi(_places.size(), 1)))
		if men[i].build_ordered or not men[i].has_order() or _off(men[i].order_at, at) > 1.0:
			men[i].take_order(at, null, LEASH_M, true, load(BRAIN).OrderKind.MOVE)
	if _told == 0 and mines > 0 and mines >= _laid_or_shut(cmd):
		_told = 1
		return "%d mines lie in a row %.0f m before flag %s, and %d men with rockets behind them" % [mines, ROW_M, _flag.letter, men.filter(_has_rockets).size()]
	if _told == 1 and traps > 0 and _ordered.is_empty() and _open(cmd).is_empty():
		_told = 2
		return "tank traps stand at both ends of the mines before flag %s, %d of them" % [_flag.letter, traps]
	return ""


## What is still to be laid, as [cell, job, tool]: the mines first, then the tank traps. Where a road goes through, the game allows no
## trap, and his own vehicles have to get out as well: a mine lies there instead.
func _open(cmd: Variant) -> Array:
	var ground: Variant = cmd.game.trench
	var is_free := func(cell: Vector2i) -> bool: return not ground.works.has(cell) and not ground.mines.has(cell)
	var out: Array = _row.filter(func(cell: Vector2i) -> bool: return is_free.call(cell) and ground.can_place_job(cell, ground.JOB_MINE)).map(func(cell: Vector2i) -> Array:
		return [cell, ground.JOB_MINE, &"MINE"])
	if not out.is_empty() or not _knows_traps(ground):
		return out
	for cell in _wings:
		if ground.traps.has(cell) or not is_free.call(cell):
			continue
		if ground.can_place_job(cell, ground.JOB_TRAPS):
			out.append([cell, ground.JOB_TRAPS, &"TANKTRAP"])
		elif ground.can_place_job(cell, ground.JOB_MINE):
			out.append([cell, ground.JOB_MINE, &"MINE"])
	return out


static func _knows_traps(ground: Variant) -> bool:
	return ground.get("JOB_TRAPS") != null and "traps" in ground and load(TOOLS).Tool.has("TANKTRAP")


## A few places a second, for each asks the engine for 15 lines of sight. The best two on different sides of the flag.
func _looks(cmd: Variant, team: int) -> void:
	if _left.is_empty():
		return
	var way := _way(cmd, team)
	for i in mini(PLACES_A_SECOND, _left.size()):
		var one: Array = _left.pop_front()
		var at: Vector3 = cmd.war.force._free(_at(way, one[0], one[1]))
		if _off(at, _flag.at) > PLACES_M.max() + 6.0 or cmd.game.map != null and cmd.game.map.is_solid_world(at) \
				or cmd.game.arena != null and cmd.game.arena.building_at(at, 1.0) != null:
			continue
		var sees := 0
		for metres in MARKS_M:
			for turn in MARKS_DEG:
				sees += int(load(GATE_POST).line(cmd.game, at, _at(way, metres, turn)))
		if sees > 0:
			_seen.append({"at": at, "sees": sees, "side": signf(one[1]), "turn": _seen.size()})
	if not _left.is_empty() or _seen.is_empty():
		return
	_seen.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.sees > b.sees or a.sees == b.sees and a.turn < b.turn)
	var first: Dictionary = _seen[0]
	_places = [first.at]
	var others := _seen.filter(func(one: Dictionary) -> bool: return _off(one.at, first.at) >= APART_M)
	var opposite := others.filter(func(one: Dictionary) -> bool: return one.side != first.side and one.sees * 2 >= first.sees)
	for one: Dictionary in (opposite + others).slice(0, 1):
		_places.append(one.at)


## Marks the next mines or traps and sends each man to one of his own. Who is at it.
func _lays(cmd: Variant, team: int, men: Array, quiet: bool) -> Array:
	var ground: Variant = cmd.game.trench
	mines = _row.filter(func(cell: Vector2i) -> bool: return ground.mines.has(cell) and ground.mines[cell].team == team).size()
	traps = _wings.filter(func(cell: Vector2i) -> bool: return ground.traps.has(cell)).size() if "traps" in ground else 0
	for cell: Vector2i in _ordered.keys():
		if not ground.works.has(cell):
			_ordered.erase(cell)
	if not quiet or men.is_empty():
		return []
	for one: Array in _open(cmd) if _ordered.size() < MINES_AT_ONCE else []:
		var price: float = load(SETTINGS).cost(load(TOOLS).Tool[one[2]])
		if _ordered.size() >= MINES_AT_ONCE or cmd.net.balance(team) < price + SPARE:
			break
		if _paid[one[2]] >= MOST[one[2]] or not cmd.net.spend(team, price):
			continue
		if ground.plan_job(one[0], one[1], team, {}):
			_ordered[one[0]] = price
			_paid[one[2]] += 1
		else:
			cmd.net.credit(team, price)
	var open := _ordered.keys()
	var out := men.filter(func(man: Variant) -> bool:
		var is_at_one: bool = man.build_ordered and ground.cell_of(man.order_at) in open
		if is_at_one:
			open.erase(ground.cell_of(man.order_at))
		return is_at_one)
	for man: Variant in men:
		if open.is_empty():
			break
		if man in out:
			continue
		var here: Vector3 = man.body.global_position
		var next: Vector2i = open.reduce(func(best: Vector2i, cell: Vector2i) -> Vector2i:
			return cell if _off(ground.centre_of(cell), here) < _off(ground.centre_of(best), here) else best)
		open.erase(next)
		man.order_build_at(ground.centre_of(next), DIG_M)
		out.append(man)
	return out


## How many of the row there can be.
func _laid_or_shut(cmd: Variant) -> int:
	var ground: Variant = cmd.game.trench
	return _row.filter(func(cell: Vector2i) -> bool: return ground.mines.has(cell) or ground.works.has(cell) or ground.can_place_job(cell, ground.JOB_MINE)).size()


func _lets_go(cmd: Variant, team: int) -> void:
	var ground: Variant = cmd.game.trench
	for cell: Vector2i in _ordered:
		if ground.works.has(cell):
			var left: float = 1.0 - ground.works[cell].get("done", 0.0)
			if ground.unplan(cell):
				cmd.net.credit(team, _ordered[cell] * left)
	_ordered.clear()
	pauses()
	# With the order to stay still in GAMBIT's book, no part of ours takes them for free.
	if is_instance_valid(_team):
		cmd._plan.erase(_team.get_instance_id())
	_team = null


static func _without_orders(squad: Variant) -> void:
	for man: Variant in squad.members:
		if is_instance_valid(man) and man.body != null and is_instance_valid(man.body) and not man.body.dead and man.has_order():
			man.clear_order(true)


static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)


static func _off(a: Vector3, b: Vector3) -> float:
	return _flat(a).distance_to(_flat(b))
