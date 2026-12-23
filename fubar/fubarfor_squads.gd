extends RefCounted
## What is left of FUBAR's beaten squads joins others that have room. fubarfor.gd, beside this
## file, runs it every second of the match, inside his own turn.
##
## The game leaves one or two survivors as a squad of their own, and sends them off alone again.
## It has a routine that joins them to the nearest squad within 220 m, but uses it only under other
## rules (supply lines). This calls that routine for him. It leaves out squads in contact, in an
## attack or on a flag, those within 60 m of a barracks, and crews, medics, and missile, mortar
## and sniper teams. It looks every 8 s and prints a line when somebody joined.

const GENERAL := "res://scripts/logistics/sl_general.gd"
const WATCH := "res://scripts/logistics/exp_base_watch.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"

## The game joins squads with fewer men than this, and only to squads with at least as many.
const WHOLE := 3


func run(seat: Dictionary, _now: float) -> bool:
	if not seat.has("squads"):
		seat.squads = {"joined": 0}
	var cmd: Variant = seat.cmd
	# The game leaves a squad its old job while a carrier or a tank has it.
	var riding: Array = [] if cmd.mounted == null else cmd.mounted.held(seat.team)
	var free: Array = cmd.war._loose(cmd._my_squads(seat.team)).filter(func(sq: Variant) -> bool:
		return not riding.has(sq) and _may_join(sq, seat))
	var small := {}
	for sq: Variant in free:
		if sq.alive().size() < WHOLE:
			small[sq] = sq.alive().duplicate()
	if small.is_empty():
		return true
	load(GENERAL).join_remnants(cmd.war, seat.team, free, "fubarfor")
	for sq: Variant in small:
		if sq.alive().is_empty():
			seat.squads.joined += small[sq].size()
			# The game leaves each man the trench he was told to hold, up to 220 m from his new squad.
			for man: Variant in small[sq]:
				man.clear_order(true)
	return true


func line(seat: Dictionary) -> String:
	var joined: int = seat.get("squads", {}).get("joined", 0)
	return "" if joined == 0 else "leftover men put into squads: %d" % joined


## Not a squad with a job of its own: founding or building a base, digging, or an operation of the
## game's. A base's guards may get men, but they don't leave. Engineers stay by themselves.
func _may_join(sq: Variant, seat: Dictionary) -> bool:
	var cmd: Variant = seat.cmd
	if sq.player or sq == cmd._stakes.get(seat.team, {}).get("sq") or sq == cmd.war._work_party.get(seat.team) \
			or cmd.war._pad_crew.values().has(sq) or cmd.ops.holds_squad(sq):
		return false
	if sq.alive().size() >= WHOLE:
		return true
	var engineer: int = load(SOLDIER).Kind.ENGINEER
	return not load(WATCH)._keep.get(seat.team, {}).values().has(sq.get_instance_id()) \
		and not sq.alive().any(func(man: Variant) -> bool: return man.body != null and man.body.cls.kind == engineer)
