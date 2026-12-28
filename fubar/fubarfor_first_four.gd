extends RefCounted
## Which of FUBAR's first eight men go to the middle flag. fubarfor_middle.gd, beside this file, runs it in the first seconds
## of a match.
##
## GAMBIT counts every flag that is more than 40 m nearer to him as his own and sends two men there. The other four go to a flag
## that is as near for both sides, or, if there is none, along with the two for the farthest of his own. The enemy goes by the
## same rule. If no flag is as near for both, his four go to the flag that is nearest to being so, and that is mostly the one
## in the middle, where FUBAR has two.
##
## In a player's match of 27 December 2026, 12:11, his two stood in his new base there at 2:11, four enemies came and they
## left. His own four were at flag B, where no enemy came within 120 m before 5:00. On 13 sides in the matches of 26 and 27
## December three or more of the first eight stood at such another flag, and an enemy came near one of these. Where four met
## three or four in the middle, the side with the shorter way kept the flag, in four real matches of four.
##
## So if his way to the middle is the shorter one, the two parties change places: the four go to the middle and the two to that
## other flag. If there is a flag as near for both, the enemy's four go there and his stay with it. With the longer way
## they would come second. A match of 26 December 2026, 23:36, showed what comes of that: six went, and one was left.
##
## GAMBIT writes in three lists of his who goes where, and only those are changed. So a saved match has nothing of this.

const SPRINT := "res://scripts/logistics/gambit_sprint.gd"
const RACE := "res://scripts/logistics/gambit_race.gd"
## GAMBIT's own number: after that he sends nobody off as his first men.
const DEAL_S := 45.0

var is_over := false


## What the log is to say, or nothing. `middle` is the flag there, or null.
func step(seat: Dictionary, middle: Variant, now: float) -> String:
	if is_over:
		return ""
	var war: Variant = seat.cmd.war
	var plan: Variant = war._gambit_of(seat.team) if war.has_method("_gambit_of") else null
	if plan == null and now <= DEAL_S:
		return ""
	is_over = true
	if plan == null or middle == null or now > DEAL_S:
		return ""
	var first: Variant = plan.get("first_men")
	if not _fits(seat.cmd, plan, first):
		return "an update changed how GAMBIT sends his first men: who goes to the middle flag is left to him"
	if not first.done:
		is_over = false
		return ""
	var two: Variant = _squad(first.sent.get(middle.index, 0))
	var four: Variant = _largest(first)
	if two == null or four.alive().size() <= two.alive().size() or _founds(seat, two) or _founds(seat, four):
		return ""
	first.lead(war, seat.team, middle)
	var ways: Array = first._walks[middle.index]
	# On a small map GAMBIT's own rule for a race leads them.
	if ways[0] >= ways[1] or war.net.points.points.size() <= load(RACE).FLAGS \
			or first.flags(war, seat.team, first.MARGIN * plan.scale)[1] != null:
		return ""
	var other: int = first.sent.find_key(four.get_instance_id())
	_goes(seat, first, two, other)
	_goes(seat, first, four, middle.index)
	# One party a turn begins to run, in this order, and here seconds count.
	var mine: Dictionary = war._pickets[seat.team]
	var rest := mine.duplicate()
	mine.clear()
	mine[middle.index] = four.get_instance_id()
	mine.merge(rest)
	return "flag %s in the middle: %.0f m for him, %.0f m for the enemy. So his first %d go there, and the %d whom GAMBIT had meant for it go to flag %s" % [
		middle.letter, ways[0], ways[1], four.alive().size(), two.alive().size(), war.net.points.points[other].letter]


## In his next turn GAMBIT sees who is down for which flag and has them run there.
func _goes(seat: Dictionary, first: Object, squad: Object, flag: int) -> void:
	var war: Object = seat.cmd.war
	var id := squad.get_instance_id()
	if load(SPRINT).run_of(seat.team, id) != null:
		load(SPRINT)._end(war, seat.team, id, INF)
	first.sent[flag] = id
	war._pickets[seat.team][flag] = id


static func _largest(first: Object) -> Variant:
	var best: Variant = null
	for id: int in first.sent.values():
		var squad: Variant = _squad(id)
		if squad != null and (best == null or squad.alive().size() > best.alive().size()):
			best = squad
	return best


static func _founds(seat: Dictionary, squad: Object) -> bool:
	return is_same(seat.cmd._stakes.get(seat.team, {}).get("sq"), squad)


static func _squad(id: int) -> Variant:
	var squad: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
	return squad if squad != null and not squad.alive().is_empty() else null


static func _fits(cmd: Variant, plan: Object, first: Variant) -> bool:
	return first is Object and first.has_method("lead") and first.has_method("flags") \
		and ["done", "sent", "_walks"].all(func(what: String) -> bool: return what in first) and first.get("MARGIN") != null \
		and plan.get("scale") != null and cmd.war.get("_pickets") is Dictionary and cmd.get("_stakes") is Dictionary \
		and [SPRINT, RACE].all(func(path: String) -> bool: return ResourceLoader.exists(path)) \
		and load(RACE).get_script_constant_map().has("FLAGS") \
		and ["run_of", "_end"].all(func(what: String) -> bool: return load(SPRINT).has_method(what))
