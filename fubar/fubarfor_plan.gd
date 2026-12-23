extends RefCounted
## FUBAR chooses his plan of battle by what he sees. fubarfor.gd, beside this file, runs it every
## second of the match, inside his own turn. What it remembers is in seat.plan.
##
## DEM draws one of six plans by chance, and another when he is losing. From the sixth minute on, his
## plan moves some of his numbers: which attacks he likes best, how many mines he lays. So this writes
## the plan that fits into the game's own table of them, and the game doesn't draw for him again. It
## keeps that table for each general, and puts the right one in place for his turn.
##
## Which plan fits follows from what each one does. In 8 recorded matches with 12 changes of plan
## nothing shows yet that one wins more than another, so every choice goes in the log with its signs.
## Two plans he never takes: RAIDER, as 105 of 123 raids there never set off, and THE GUNS, as rocket
## launchers destroyed a fifth of what they cost.

const DEM := "res://scripts/logistics/dem_general.gd"
const ADAPT := "res://scripts/logistics/general_adapt.gd"

## The game's names for them. In turn: more assaults, more attacks led by armour, new bases sooner and
## more mines, and still more mines with stronger counter-attacks.
const STORM := "STORM"
const ARMOUR := "ARMOURED FIST"
const CREEP := "THE CREEP"
const DIG_IN := "DIG AND COUNTER"

## The game plans no attack led by armour with fewer fighting vehicles than this.
const VEHICLES := 2
## For this long after an attack on a flag or base of his, he counts as attacked.
const ATTACKED_S := 120.0
## The signs must speak for another plan this long, and a plan stays at least KEEP_S: as long as the
## game keeps one.
const SIGN_S := 60.0
const KEEP_S := 360.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("plan"):
		seat.plan = {"fits": "", "since": now, "attacked_at": -INF, "changes": 0, "said": ""}
	var his: Dictionary = seat.plan
	if _is_attacked(seat, now):
		his.attacked_at = now
	var dem: Script = load(DEM)
	var table: Dictionary = dem._st.get(seat.team, {})
	# The game draws at its first look, some seconds into the match. That one never comes into force.
	if table.get("doctrine", "") == "":
		return true
	var signs := _signs(seat, now)
	var fits := _fitting(signs)
	if not dem.DOCTRINES.has(fits):
		push_error("[fubarfor] the game has no plan called %s any more" % fits)
		return false
	if his.fits != fits:
		his.fits = fits
		his.since = now
	# The game draws anew in the sixth minute if this isn't set, and after three bad looks in a row.
	table.met = true
	table.bad = 0
	var clock: float = seat.cmd._now()
	var in_force_from: float = table.t0 + dem.DOCTRINE_FROM
	if table.doctrine != fits and now - his.since >= SIGN_S \
			and (clock < in_force_from or clock - maxf(table.doctrine_t, in_force_from) >= KEEP_S):
		print("[fubarfor] %d:%02d side %d: his plan is %s, no longer %s: %s" % [int(now) / 60, int(now) % 60, seat.team,
			fits, table.doctrine, _told(signs)])
		table.doctrine = fits
		table.doctrine_t = clock
		his.changes += 1
	# What the game itself says it goes by, so the log shows that it reads what is written here.
	var goes_by: String = load(ADAPT)._st.get(seat.team, {}).get("why", "")
	his.said = "plan: %s (%s), changed %d times" % [table.doctrine,
		"in force" if goes_by.contains("my plan: " + dem.DOCTRINES[table.doctrine].says) else "not in force", his.changes]
	return true


## DEM has to draw for himself again, and do it by his own rules.
func give_back(seat: Dictionary) -> void:
	var table: Dictionary = load(DEM)._st.get(seat.team, {})
	table.doctrine = ""
	table.erase("met")


func line(seat: Dictionary) -> String:
	return seat.get("plan", {}).get("said", "")


func _fitting(signs: Dictionary) -> String:
	if signs.ours > signs.theirs:
		return DIG_IN if signs.attacked else CREEP
	if signs.vehicles >= VEHICLES:
		return ARMOUR
	return STORM if signs.ours < signs.theirs else CREEP


## Under fog he knows few of the enemy's men, but everybody sees who holds the flags.
func _signs(seat: Dictionary, now: float) -> Dictionary:
	var flags: Array = seat.cmd.war.points_held(seat.team)
	return {"ours": flags[0], "theirs": flags[1], "vehicles": _vehicles(seat),
		"attacked": now - seat.plan.attacked_at <= ATTACKED_S}


func _told(signs: Dictionary) -> String:
	return "flags %d to %d, %d fighting vehicles, %s" % [signs.ours, signs.theirs, signs.vehicles,
		"attacked" if signs.attacked else "not attacked"]


## An alarm of fubarfor_alarm.gd, or a flag of his that is being taken before his eyes.
func _is_attacked(seat: Dictionary, now: float) -> bool:
	for alarm: Dictionary in seat.get("alarm", {}).get("on", {}).values():
		if alarm.heard == now:
			return true
	var points: Variant = seat.cmd.net.points
	return points != null and points.points.any(func(flag: Variant) -> bool:
		return flag.holder == seat.team and flag.being_taken() and flag.sees(seat.team))


## Those free for an attack, as the game counts them, and those in one already: an attack led by
## armour shouldn't end the plan that sent it.
func _vehicles(seat: Dictionary) -> int:
	var force: Variant = seat.cmd.war.force
	var count: int = force._loose_roles(seat.team).get("armour", 0)
	for g: Dictionary in force._groups.get(force._k(seat.team), []):
		for v: Variant in g.get("hulls", []):
			if is_instance_valid(v) and not v.dead and g.get("roles", {}).get(v.get_instance_id(), "") == "armour":
				count += 1
	return count
