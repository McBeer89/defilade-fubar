extends RefCounted
## Watches why FUBAR's men leave marked digging undone. fubarfor.gd runs this inside his own
## turn. It only looks and writes to the log: nothing he does depends on it.
##
## In his three recorded matches, nobody was digging for more than half of the time although one
## of his men was within 20 m of a marked job. The recordings don't say why, but the men know.

const EVERY_S := 10.0
const NEAR := 20.0
## The game calls a man hit in the last this many seconds under fire.
const HURT_S := 5.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("digging"):
		seat.digging = {"next": now, "jobs": 0, "why": {}}
	var ground: Variant = seat.cmd.game.trench
	if now < seat.digging.next or ground == null:
		return true
	seat.digging.next = now + EVERY_S
	var men := []
	for sq: Variant in seat.cmd._my_squads(seat.team):
		men.append_array(sq.alive())
	for cell: Variant in ground.works:
		var job: Dictionary = ground.works[cell]
		if job.get("team", -1) != seat.team or not job.get("crew", []).is_empty() or _is_building(job):
			continue
		var why := _why_idle(men, ground.centre_of(cell))
		seat.digging.jobs += 1
		seat.digging.why[why] = seat.digging.why.get(why, 0) + 1
	return true


## The minute line's part, for the jobs seen without a digger since the last one.
func line(seat: Dictionary) -> String:
	if not seat.has("digging") or seat.digging.jobs == 0:
		return ""
	var why: Dictionary = seat.digging.why
	var reasons := why.keys()
	reasons.sort_custom(func(a: String, b: String) -> bool: return why[a] > why[b])
	var said := PackedStringArray()
	for reason: String in reasons:
		said.append("%d%% %s" % [roundi(100.0 * why[reason] / seat.digging.jobs), reason])
	seat.digging.jobs = 0
	seat.digging.why = {}
	return "jobs nobody digs: " + ", ".join(said)


## A base or a shed going up has diggers of its own.
func _is_building(job: Dictionary) -> bool:
	var meta: Dictionary = job.get("meta", {})
	return meta.has("fob") or meta.has("facility")


## The reason of the nearest man, but any man nearby who could dig comes first. A squad's men are
## their brains (soldier_brain.gd); the soldier himself is the brain's body.
func _why_idle(men: Array, at: Vector3) -> String:
	var nearest := NEAR
	var why := "nobody near"
	for man: Variant in men:
		var stands: Vector3 = man.body.global_position
		var off := Vector2(stands.x - at.x, stands.z - at.z).length()
		if off > NEAR:
			continue
		var his := _why_not(man, at)
		if his == "a man free to dig":
			return his
		if off <= nearest:
			nearest = off
			why = his
	return why


## The game's own test for digging says yes or no. The rest finds out why it said no.
func _why_not(brain: Variant, at: Vector3) -> String:
	if brain.dig_cell != brain.NO_CELL:
		return "digging another"
	if brain.can_dig():
		return "a man free to dig" if brain.dig_in_range(at) else "too far from his post"
	if brain.has_target() or brain.direct_on:
		return "in a fight"
	if brain._now() - brain._last_hurt_at < HURT_S or brain.body.suppression > brain.FEAR_STOOP:
		return "under fire"
	if brain.squad != null and brain.squad.marching():
		return "on the march"
	if brain._obeying():
		return "under orders"
	return "busy"
