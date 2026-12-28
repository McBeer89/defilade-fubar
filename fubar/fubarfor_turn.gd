extends RefCounted
## GAMBIT reckons and buys with all of FUBAR's squads, also with those that a part of FUBAR's leads. fubarfor.gd, beside this
## file, runs it every second of the match, inside his own turn. What it remembers is in seat.turn.
##
## A squad that one of his parts leads has the mark HELD, and the game leaves it out when GAMBIT asks for the squads he may
## send. But about 45 of GAMBIT's rules count with that same question how many he has. In a player's match of 27 December 2026,
## 14:02, 12 of FUBAR's 22 squads were hidden at 10:05, and he bought support squads that he had.
## This mends the ones of those rules that buy.
##
## GAMBIT's turn has eight steps. In the first five he looks, watches the enemy and buys. The other three hand out the orders.
## So as soon as a turn is due, this runs the five through the game's own function, one each frame, without the marks. The
## other three are the game's again, with every mark back in its place.
##
## One rule in the buying step does take a squad: with armor by his supply road it calls the first free rocket team to his gate
## (gambit_gatepost.gd). So there the rocket teams on hold keep their marks. If another rule touches a squad on hold one day,
## this notices it and leaves the turn to the game from then on.
##
## While it has the turn, the turn isn't due for the game. So nobody is given an order while the marks are off, also if one of
## GAMBIT's rules or this file breaks off in the middle: the marks go back at the next frame at the latest, and only then can
## the turn go on. Nothing of it is in a saved match, for the game saves only in a pause, and a step is never open then.

const SIDES := "res://scripts/modes/three_sides.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const AMBUSH := "res://scripts/logistics/gambit_ambush.gd"
const HELD := &"stage_hold"
## The steps of a turn as this was written for. If they are others, all is left to the game.
const STEPS := ["PIC_UNITS", "PIC_STRUCT", "PIC_FIELDS", "OPPONENT", "SPEND", "ENGINEER", "BOARD", "EXECUTORS", "DONE"]
## He buys in this one, and it is the last without orders.
const LAST := 4

var _seats: Array[Dictionary] = []
## The squads whose mark is off right now, empty outside of a step.
var _bare: Array = []


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("turn"):
		seat.turn = {"has_it": false, "off": false, "held": 0, "men": 0, "turns": 0, "says": ""}
		if _fits(seat.cmd):
			_seats.append(seat)
			_listens(true)
		else:
			seat.turn.off = true
			seat.turn.says = "an update changed the steps of GAMBIT's turn: he buys without the squads that FUBAR leads"
	if seat.turn.says != "":
		print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, seat.turn.says])
		seat.turn.says = ""
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("turn", {})
	if his.is_empty():
		return ""
	if his.off:
		return "he buys without the squads on hold"
	return "turns in which he bought with all his squads: %d, on hold in the last one: %d squads with %d men" % [his.turns, his.held, his.men]


func paused(stopped: bool) -> void:
	if stopped:
		_marks_back()
		for seat: Dictionary in _seats:
			_lets_go(seat)


func give_back(seat: Dictionary) -> void:
	if not seat.has("turn"):
		return
	_marks_back()
	_lets_go(seat)
	_seats = _seats.filter(func(one: Dictionary) -> bool: return not is_same(one, seat))
	seat.erase("turn")
	if _seats.is_empty():
		_listens(false)


## The game sets off a frame with this signal, before any of its scripts has its turn in it.
func _listens(does: bool) -> void:
	var frame: Signal = Engine.get_main_loop().process_frame
	if does and not frame.is_connected(_on_frame):
		frame.connect(_on_frame)
	elif not does and frame.is_connected(_on_frame):
		frame.disconnect(_on_frame)


func _on_frame() -> void:
	_marks_back()
	if Engine.get_main_loop().paused:
		return
	_seats = _seats.filter(func(seat: Dictionary) -> bool: return is_instance_valid(seat.cmd) and is_instance_valid(seat.cmd.game))
	for seat: Dictionary in _seats:
		if not seat.turn.off:
			_goes_on(seat)


## One step a frame, and in the frame after the fifth the turn is the game's again.
func _goes_on(seat: Dictionary) -> void:
	var cmd: Variant = seat.cmd
	var his: Dictionary = seat.turn
	var at: int = cmd._task.get(seat.team, 0)
	if his.has_it and cmd._due.get(seat.team, false):
		# In a very slow game the next turn is due before this one is over. Then the game goes on with it.
		his.has_it = false
		return
	if cmd.game.match_over or load(SIDES).is_out(seat.team) or his.has_it and at > LAST:
		_lets_go(seat)
		return
	if not his.has_it and not cmd._due.get(seat.team, false) or at > LAST:
		return
	his.has_it = true
	cmd._due[seat.team] = false
	_takes(seat, at)


func _takes(seat: Dictionary, at: int) -> void:
	var cmd: Variant = seat.cmd
	var his: Dictionary = seat.turn
	var held: Array = cmd.game.squads.filter(func(squad: Variant) -> bool:
		return is_instance_valid(squad) and squad.team == seat.team and squad.has_meta(HELD) and (seat.force < 0 or load(BOTS).seat_of(squad) == seat.force))
	var before := held.map(_job.bind(cmd))
	_bare = held if at != LAST else held.filter(func(squad: Variant) -> bool: return not load(AMBUSH).team_of_rockets(squad))
	for squad: Variant in _bare:
		squad.remove_meta(HELD)
	cmd._step_team(seat.team)
	_marks_back()
	his.held = held.size()
	his.men = held.reduce(func(sum: int, squad: Variant) -> int: return sum + (squad.alive().size() if is_instance_valid(squad) else 0), 0)
	if cmd._task.get(seat.team, 0) != at + 1:
		_steps_aside(seat, "GAMBIT's step %s broke off" % STEPS[at])
		return
	for i: int in held.size():
		if is_instance_valid(held[i]) and _is_moved(before[i], _job(held[i], cmd)):
			_steps_aside(seat, "GAMBIT's step %s gave an order to a squad that FUBAR leads" % STEPS[at])
			return
	if at == LAST:
		his.turns += 1


func _marks_back() -> void:
	for squad: Variant in _bare:
		if is_instance_valid(squad):
			squad.set_meta(HELD, true)
	_bare = []


## The turn goes on as the game would have it.
func _lets_go(seat: Dictionary) -> void:
	if seat.turn.has_it:
		seat.turn.has_it = false
		seat.cmd._due[seat.team] = true


func _steps_aside(seat: Dictionary, why: String) -> void:
	seat.turn.off = true
	seat.turn.says = why + ": from now on he buys without the squads that FUBAR leads"
	_lets_go(seat)


## All that a rule of GAMBIT's could change on a squad to move it or to take it from what it does.
static func _job(squad: Variant, cmd: Variant) -> Array:
	var id: int = squad.get_instance_id()
	var force: Variant = cmd.war.get("force")
	var front: Variant = force.frontal(squad.team) if force != null and force.has_method("frontal") else null
	var plan: Variant = front.get("gambit") if front != null else null
	# The mark comes back as the last one.
	var marks: Array = squad.get_meta_list()
	marks.sort()
	return [squad.cmd, squad.cmd_at, squad.objective, marks, cmd._plan.get(id, {}).duplicate(),
		force != null and force.has_method("holds_section") and force.holds_section(squad), plan != null and plan.fist.members.has(id),
		squad.alive().map(func(man: Variant) -> Array: return [man.get_instance_id(), man.order_at if man.has_order() else Vector3.INF, man.get("build_ordered") == true])]


## If GAMBIT gives up a place for a base, everybody who was to build there is free of that order, on hold or not. That is right.
static func _is_moved(was: Array, now: Array) -> bool:
	var men: Array = now.back()
	return was.slice(0, -1) != now.slice(0, -1) or was.back().size() != men.size() or range(men.size()).any(func(i: int) -> bool:
		return men[i] != was.back()[i] and (men[i][0] != was.back()[i][0] or not was.back()[i][2] or men[i][1].is_finite()))


static func _fits(cmd: Variant) -> bool:
	return _are_known(_steps_of(cmd)) and cmd.has_method("_step_team") and cmd.get_method_argument_count("_step_team") == 1 and cmd.has_method("_my_squads") \
		and cmd.get("_due") is Dictionary and cmd.get("_task") is Dictionary and cmd.get("_plan") is Dictionary and "match_over" in cmd.game \
		and _can(SIDES, "is_out") and _can(AMBUSH, "team_of_rockets")


static func _can(path: String, what: String) -> bool:
	return ResourceLoader.exists(path) and load(path).get_script_method_list().any(func(one: Dictionary) -> bool: return one.name == what and one.args.size() == 1)


## The steps by the commander itself, or by the one that it is made from.
static func _steps_of(cmd: Variant) -> Variant:
	var rules: Variant = cmd.get_script()
	while rules != null and not rules.get_script_constant_map().has("Step"):
		rules = rules.get_base_script()
	return rules.get_script_constant_map().Step if rules != null else null


static func _are_known(steps: Variant) -> bool:
	return steps is Dictionary and steps.keys().map(func(one: Variant) -> String: return str(one)) == STEPS and steps.values() == range(STEPS.size())
