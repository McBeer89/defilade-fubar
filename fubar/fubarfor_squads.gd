extends RefCounted
## What is left of FUBAR's beaten squads joins others that have room, and men put into another squad go with it.
## fubarfor.gd, beside this file, runs it every second of the match, inside his own turn.
##
## The game leaves one or two survivors as a squad of their own, and sends them off alone again.
## It has a routine that joins them to the nearest squad within 220 m, but uses it only under other
## rules (supply lines). This calls that routine for him. It leaves out squads in contact, in an
## attack or on a flag, those within 60 m of a barracks, and crews, medics, and missile, mortar
## and sniper teams. It looks every 8 s and prints a line when somebody joined.
##
## It also frees men who still hold a place from their last squad. At a flag or a supply drop each man gets a place
## of his own, and follows that before his squad's orders. A squad that leaves lets its men go, but only when it gave
## them those places itself. The game puts men into other squads all the time: guards of a quiet flag, two men who
## fetched a drop. Those keep the old place, so the new squad marches and they stay. In the match of 25 December, 10:38,
## two men stood in a field for almost three minutes that way, while their attack counted them as on their way.

const GENERAL := "res://scripts/logistics/sl_general.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const SQUAD := "res://scripts/ai/squad.gd"

## The game joins squads with fewer men than this, and only to squads with at least as many.
const WHOLE := 3
## A place farther than this from where the squad is to go isn't one of its own. The game places men up to 8 m from
## their flag or drop, and up to 28 m in its infantry mode.
const FAR_M := 30.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("squads"):
		seat.squads = {"joined": 0, "freed": 0}
	var cmd: Variant = seat.cmd
	for sq: Variant in cmd._my_squads(seat.team):
		_free_from_old_places(seat, sq, now)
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
	var his: Dictionary = seat.get("squads", {})
	var said: Array[String] = []
	if his.get("joined", 0) > 0:
		said.append("leftover men put into squads: %d" % his.joined)
	if his.get("freed", 0) > 0:
		said.append("men freed from a place of their last squad: %d" % his.freed)
	return ", ".join(said)


func _free_from_old_places(seat: Dictionary, sq: Variant, now: float) -> void:
	var squad: Script = load(SQUAD)
	# A squad that gave its men places lets them go itself. One without orders has nowhere to go with them.
	if sq.player or sq._posted or sq.cmd == squad.Cmd.NONE or sq.cmd_at == Vector3.ZERO:
		return
	var men: Array = sq.alive().filter(func(man: Variant) -> bool:
		return _has_old_place(man, squad.CAPTURE_LEASH) and _off(man.order_at, sq.cmd_at) > FAR_M)
	if men.is_empty():
		return
	var place: Vector3 = men[0].order_at
	for man: Variant in men:
		man.clear_order(true)
	seat.squads.freed += men.size()
	print("[fubarfor] %d:%02d side %d: %d of %d men of a squad%s go with it now. They held places of their last squad, by (%.0f, %.0f), %.0f m from where it is to go" % [
		int(now) / 60, int(now) % 60, seat.team, men.size(), sq.alive().size(), _attack_of(seat, sq), place.x, place.z, _off(place, sq.cmd_at)])


## Only the places round a flag or a drop have this much room and no mark for an order given to one man alone. Every
## order from a person has that mark, and so have those of his hunters, rescuers and stormers. The crew of a missile
## launcher has the same room, and a man at a gun keeps his place until he leaves it.
func _has_old_place(man: Variant, room: float) -> bool:
	return man.has_order() and not man.order_posted and man.order_radius == room and not man.suspended \
		and man.body != null and man.body.atgm_team == null


func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _attack_of(seat: Dictionary, sq: Variant) -> String:
	var force: Variant = seat.cmd.war.force
	for g: Dictionary in force._groups.get(force._k(seat.team), []):
		if g.secs.has(sq):
			return " of F%d" % g.id
	return ""


## Not a squad with a job of its own: founding or building a base, digging, or an operation of the
## game's. Engineers stay by themselves.
func _may_join(sq: Variant, seat: Dictionary) -> bool:
	var cmd: Variant = seat.cmd
	if sq.player or sq == cmd._stakes.get(seat.team, {}).get("sq") or sq == cmd.war._work_party.get(seat.team) \
			or cmd.war._pad_crew.values().has(sq) or cmd.ops.holds_squad(sq):
		return false
	if sq.alive().size() >= WHOLE:
		return true
	var engineer: int = load(SOLDIER).Kind.ENGINEER
	return not sq.alive().any(func(man: Variant) -> bool: return man.body != null and man.body.cls.kind == engineer)
