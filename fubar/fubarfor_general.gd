extends "res://scripts/logistics/rts_commander.gd"
## The general that leads your side while you fight as a soldier (fubarfor_deputy.gd), when you have the side to yourself.
##
## To the game he sits in your seat, beside you. GAMBIT plays without his opening from such a seat: no race for the
## first flags, no parties to the nearest ones, no crates from the air. The game does all that only for a general of a
## whole side. So in his own turn, and only in it, he is one: the game looks him up where it looks for the general of
## the other side, and puts both back before anybody else has a turn.
##
## The game leaves a building whose base is gone out of a general's count, so that he builds another one. A player has to
## count them himself, and to the game a player has this side: you. So while he spends, no player has it.
##
## What the game tells its first general of strikes, hits and losses meanwhile, that one still hears.

const STRIKES := "user://mods/fubar/fubarfor_strikes.gd"
const NET := "res://scripts/core/net.gd"

## Whether his strikes play in this match: the KA-52 is there for them.
var strikes := true

var _whole := false
var _first: Node = null


func runs(team: int) -> bool:
	return (_whole and team == seat_team) or super(team)


func _step_team(team: int) -> void:
	as_whole_side(_step_task.bind(team))


func as_whole_side(what: Callable) -> void:
	_first = game.rts_commander
	var force := seat_force
	game.rts_commander = self
	seat_force = -1
	_whole = true
	what.call()
	_whole = false
	seat_force = force
	game.rts_commander = _first


func _run_step(team: int, step: int) -> void:
	var match_up: Object = load(NET).session
	if not _whole or match_up == null or step != _spending():
		super(team, step)
		return
	var people: Array = match_up.human_sides
	match_up.human_sides = range(game.cfg.teams).map(func(side: int) -> bool: return side != team and game.human_team(side))
	super(team, step)
	match_up.human_sides = people
	# A building ordered by a general goes on producing by itself unless he turns that off, and then you may have the seat.
	_take_production(team)


## Which step that is, or -1 if an update has renamed it.
static func _spending() -> int:
	return load("res://scripts/logistics/rts_commander.gd").get_script_constant_map().get("Step", {}).get("SPEND", -1)


## What he orders for a helipad. A Hind that you order stays one.
func pad_aircraft(team: int) -> int:
	var unit: int = super(team)
	return load(STRIKES).aircraft(self, team, unit) if strikes else unit


func note_air_strike(bomber) -> void:
	if _whole:
		_first.note_air_strike(bomber)
	else:
		super(bomber)


func note_hit(base, from, amount) -> void:
	if _whole:
		_first.note_hit(base, from, amount)
	else:
		super(base, from, amount)


func note_death(who) -> void:
	if _whole:
		_first.note_death(who)
	else:
		super(who)


func note_lorry_lost(team, at, truck = null, truck_id = 0) -> void:
	if _whole:
		_first.note_lorry_lost(team, at, truck, truck_id)
	else:
		super(team, at, truck, truck_id)


func on_side_out(team) -> void:
	if _whole:
		_first.on_side_out(team)
	else:
		super(team)
