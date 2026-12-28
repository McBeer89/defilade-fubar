extends RefCounted
## Where FUBAR's next base goes, and who gets there first. fubarfor.gd, beside this file, runs it every
## second of the match, inside his own turn. What it remembers is in seat.sites.
##
## The game's choice of a site looks at the bases that exist, never at one an ally has only planned.
## In the 2v2 of 22 December his ally's bot planned a site 108 m from his first one, and later he
## chose the very spot his ally had planned 28 seconds before. The ally founded first both times. His
## first base came a minute late, and his second at 10:10. So he leaves such a site at once.
##
## The game founds a base as soon as any man of the side is near the site, in a fight as well. Of 135
## bases of bots in 18 matches, 18 were founded with an enemy man within 120 m and none of their
## diggers within 500 m: 12 were lost unfinished, and 3 stood for five minutes. With an enemy near and
## a digger within 250 m it was 4 lost and 10 good. The 500 m came out of trying several forms of
## the rule on the same matches, so take it as a rough number. An enemy near alone says too little:
## it would have stopped 18 good bases for 17 lost ones.
##
## A base site nobody works at holds up all his other bases: the game plans none meanwhile, and gives the
## site up after 150 seconds, with all of his money back. In that match an ally's FUBAR founded three in a
## row beside a flag of the enemy's, 82 to 94 m from it. None was ever begun, and he had two bases until
## 25:26. So he gives such a site up himself, sooner, and doesn't go back there for a while. In 19 matches
## 25 sites had an enemy near after 45 seconds, nobody at work and no digger within 500 m: 22 were never built.
##
## In the match of 24 December, 23:43, he planned a base 31 m from a flag the enemy had held for 18 minutes. He knew of
## no man there, so nothing spoke against it, and it held up his other bases for three minutes. The trench round a base
## lies 28 m out, so there it would have run through the enemy's flag. Hence no base within 60 m of one. That number is
## judgement: of 184 sites only this one was so near when he picked it. Farther out the count speaks against a rule: of
## 19 sites 60 to 120 m from an enemy's flag 5 became good bases, and one of them stood 86 m from it to the end.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const FRONT_PLAN := "res://scripts/logistics/rts_front_plan.gd"
const DIGGERS := "res://scripts/logistics/rts_digger.gd"
const ROSTER := "res://scripts/logistics/general_roster.gd"
const OPS := "res://scripts/logistics/rts_ops.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const SWITCHES := "res://scripts/logistics/exp_general.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const STUCK := "user://mods/fubar/fubarfor_stuck.gd"
const HIS_ID := "experimental_fubarfor"

## No base this near an enemy man he knows of, unless a digger of his is within the other distance.
const FOE_M := 120.0
const DIGGER_M := 500.0
## Nor this near a flag the enemy holds, whoever he knows of there.
const FLAG_M := 60.0
## Any man of the side founds a base, whoever planned it. So he stays with his site when the side has
## a man this much nearer to it than to his ally's.
const CLEARLY_M := 50.0
## A site he left to an ally, and the ground this near to it, stays out for so long.
const OUT_S := 150.0
const OUT_M := 60.0
## The same for one that failed: enemies there, the party called off, or never built.
const FAILED_S := 600.0
const FAILED_M := 150.0
## The game moves a site to a house within 38 m if there is one, so one that close to the edge is all right.
const HOUSE_M := 40.0
## How long nobody may work at a site with enemies near and no digger, and how near men work.
const IDLE_S := 45.0
const WORK_M := 26.0
## With fewer bases than this he takes the best site there is, also one the game finds too poor. Even beside
## his headquarters a base pays for itself within a few minutes.
const ANY_UNDER := 4
## So many of the best sites he tries. The game tries 8, and those are often neighbours with the same fault.
const TRIES := 24
## How far apart the spots are that he looks at, unless the map is so wide that it would take more steps than this
## from one side to the other. And how far he stays from the edge of the map.
const SPOT_M := 18.0
const MOST_STEPS := 54
const EDGE_M := 12.0
## Round so many of the best he looks more closely, and with fewer than this to choose from at every spot.
const LOOK_ROUND := 8
const FEW := 16
## How long he waits after a search before the next one, and if it found nothing for a site he should
## leave.
const PICK_S := 10.0
const NONE_S := 30.0
## Men whose site is gone go on to one within this distance of them. To one farther off the game
## sends whoever is nearest.
const REACH_M := 400.0

## How often he looks for a nearer man than the party's, among those who guard a flag. No enemy he
## knows of may be this near the flag, and the guard must be at it.
const WALK_S := 10.0
const QUIET_M := 150.0
const AT_FLAG_M := 40.0
## Two men go from a squad of this many, one from a smaller one.
const TWO_FROM := 4
## The game's own number: men this near can found the base.
const STAKE_M := 46.0

const ALLYS_PLAN := "his ally plans one there"
const ALLY_FIRST := "his ally founded one there first"
const FIGHT := "enemies there and no digger near"
const FAILED := "a base failed there lately"
const ENEMYS_FLAG := "the enemy holds the flag beside it"

## What his own search asks the game's commander. If an update takes one of these away, the game chooses.
const ASKS: Array[StringName] = [&"_spaced_ok", &"_road_ok", &"_avoided", &"_site_seen_ok", &"_site_pre", &"_site_score",
	&"_owns_base", &"front_line", &"_gate_of", &"_enemy_ground"]
const PLAN_ASKS: Array[StringName] = [&"scan", &"rim_pack", &"legal"]


func run(seat: Dictionary, now: float) -> bool:
	var his := _his(seat)
	_note_called_off(seat)
	_watch_unbuilt(seat, now)
	var stake: Dictionary = seat.cmd._stakes.get(seat.team, {})
	if stake.is_empty():
		_end_walk(seat)
		_after_ally(seat, now)
		return true
	# A site the game chose in this very second has just cost a search.
	var why := "" if seat.cmd._now() - stake.t < 1.0 else _fault(seat, stake.at)
	if why != "":
		_leave(seat, stake, why, now)
	stake = seat.cmd._stakes.get(seat.team, {})
	if stake.is_empty():
		his.plan = {}
		return true
	his.plan = {"at": stake.at, "sq": stake.get("sq"), "bases": _ids(_side_bases(seat))}
	_walk(seat, stake, now)
	return true


## How often he left a site since the last line, by the reason, and the men who were sent from a flag.
func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("sites", {})
	if his.is_empty():
		return ""
	var said := []
	if not his.why.is_empty():
		said.append("base sites left: " + ", ".join(his.why.keys().map(func(why: String) -> String:
			return "%d because %s" % [his.why[why], why])))
	if his.given_up > 0:
		said.append("base sites given up unbuilt: %d" % his.given_up)
	if his.sent > 0:
		said.append("guards of flags sent to found a base: %d" % his.sent)
	if his.searches > 0:
		said.append("searches for a base site: %d, the longest %.1f ms" % [his.searches, his.longest])
	his.why = {}
	his.given_up = 0
	his.sent = 0
	his.searches = 0
	his.longest = 0.0
	return ", ".join(said)


## The best site for his next base, or an empty dictionary. The game's commander says how good a spot is,
## as for its own generals. He leaves out what an ally has planned, what he left or lost lately, any spot near
## an enemy man he knows of, and any his men can't walk to. If that finds nothing, the next search takes those as
## well, as the game does. A spot beside a flag of the enemy's he never takes. Where he can't search himself,
## the game does it. Too soon after a search the answer is nothing.
static func pick(seat: Dictionary) -> Dictionary:
	var cmd: Variant = seat.cmd
	var his := _his(seat)
	if too_soon(seat):
		return {}
	if _can_search(cmd):
		var best := _search(seat, Vector3.INF, his.any_spot)
		his.any_spot = best.is_empty() and not his.any_spot
		return best
	var began := Time.get_ticks_usec()
	var site: Dictionary = cmd._best_site(seat.team, cmd.intel(seat.team), cmd.effective(seat.team), true)
	_took(seat, began)
	return site


static func too_soon(seat: Dictionary) -> bool:
	return seat.cmd._now() < _his(seat).next_pick


static func _his(seat: Dictionary) -> Dictionary:
	if not seat.has("sites"):
		seat.sites = {"out": [], "unbuilt": {}, "given_up": 0,
			"plan": {}, "why": {}, "sent": 0, "next_pick": 0.0, "any_spot": false,
			"searches": 0, "longest": 0.0, "next_walk": 0.0, "walk": {}}
	return seat.sites


static func _can_search(cmd: Variant) -> bool:
	var front: Script = load(FRONT_PLAN)
	var arena: Variant = cmd.game.get("arena")
	return arena != null and "half" in arena and ASKS.all(func(what: StringName) -> bool: return cmd.has_method(what)) \
		and PLAN_ASKS.all(func(what: StringName) -> bool: return front.has_method(what))


## Notes how long a search took, for the log, and when the next may be.
static func _took(seat: Dictionary, began: int) -> void:
	var his := _his(seat)
	his.searches += 1
	his.longest = maxf(his.longest, (Time.get_ticks_usec() - began) / 1000.0)
	his.next_pick = seat.cmd._now() + PICK_S


## With `from`, only sites within reach of there count. With `any_spot` also those that he would rather leave out.
static func _search(seat: Dictionary, from: Vector3, any_spot := false) -> Dictionary:
	var began := Time.get_ticks_usec()
	var site := _first_to_build(seat, _ranked(seat, from, any_spot), any_spot) if _can_search(seat.cmd) else {}
	_took(seat, began)
	return site


## The spots he may use, the best first. They lie in a grid over the whole map, 3,025 of them on a wide one. When he
## asked the game's commander about each, that took up to 268 ms in one frame, and no unit moved meanwhile. So he
## begins with every second one of every second row, and then looks round the best of those. In 107 looks in simulated
## matches he found a site whenever there was one, nine times in ten the best of all, in a quarter of the time.
static func _ranked(seat: Dictionary, from: Vector3, any_spot: bool) -> Array[Dictionary]:
	var cmd: Variant = seat.cmd
	var width: float = 2.0 * (cmd.game.arena.half - EDGE_M)
	var steps := clampi(ceili(width / SPOT_M), 1, MOST_STEPS)
	var view := _view(seat, any_spot)
	var sites: Array[Dictionary] = []
	var looked := {}
	var look := func(row: int, nth: int) -> void:
		var spot := Vector2i(row, nth)
		if mini(row, nth) < 0 or maxi(row, nth) > steps or looked.has(spot):
			return
		looked[spot] = true
		var at := Vector3(row - steps / 2.0, 0.0, nth - steps / 2.0) * width / steps
		if (from == Vector3.INF or _off(from, at) <= REACH_M) and _may_use(seat, at, view):
			sites.append({"at": at, "spot": spot, "score": cmd._site_score(seat.team, at, view.beside, view.home,
				view.away, view.his, 0.0 if view.first else view.apart, view.first, view.line, view.extra)})
	var best_first := func(one: Dictionary, other: Dictionary) -> bool: return one.score > other.score
	for row in range(0, steps + 1, 2):
		for nth in range(0, steps + 1, 2):
			look.call(row, nth)
	sites.sort_custom(best_first)
	if sites.size() < FEW:
		for row in steps + 1:
			for nth in steps + 1:
				look.call(row, nth)
	else:
		for site: Dictionary in sites.slice(0, LOOK_ROUND):
			for row in range(site.spot.x - 1, site.spot.x + 2):
				for nth in range(site.spot.y - 1, site.spot.y + 2):
					look.call(row, nth)
	sites.sort_custom(best_first)
	return sites


## What the game's commander wants to hear with each spot, asked for once. If it has a plan of the front, a base
## has to fit into that. If not, it goes by the line between the sides, and by the rim of the ground he holds.
## It takes something off for enemies beside a spot, `beside`. He uses no spot near one, so then there are none.
static func _view(seat: Dictionary, any_spot: bool) -> Dictionary:
	var cmd: Variant = seat.cmd
	var front: Script = load(FRONT_PLAN)
	var enemies: Array = cmd.intel(seat.team)
	var view := {"first": not cmd._owns_base(seat.team), "apart": cmd.net.min_spacing(), "his": cmd.effective(seat.team),
		"enemies": [] if any_spot else enemies, "beside": enemies if any_spot else [],
		"out": [] if any_spot else _left_out(seat), "home": cmd._gate_of(seat.team),
		"away": cmd._enemy_ground(seat.team), "extra": cmd._site_pre(seat.team), "line": {}, "ground": {}, "front": front,
		"flags": _enemys_flags(seat)}
	if view.first:
		return view
	view.ground = front.scan(cmd, seat.team)
	if not view.ground.is_empty():
		view.extra.plan = view.ground
		return view
	view.ground = front.rim_pack(cmd, seat.team)
	view.extra.rim = view.ground
	view.line = cmd.front_line(seat.team)
	return view


## Where he won't build now: near a base that an ally plans, and where he left or lost one lately.
static func _left_out(seat: Dictionary) -> Array:
	var cmd: Variant = seat.cmd
	var his := _his(seat)
	his.out = his.out.filter(func(left: Dictionary) -> bool: return left.until > cmd._now())
	return his.out + _allies(seat).map(func(ally: Variant) -> Dictionary:
		return {"at": ally._stakes[seat.team].at, "within": cmd.net.min_spacing()})


## The quick questions first, and those that rule out most.
static func _may_use(seat: Dictionary, at: Vector3, view: Dictionary) -> bool:
	var cmd: Variant = seat.cmd
	return view.front.legal(view.ground, at) and cmd._site_seen_ok(seat.team, at, view.extra) \
		and not cmd._avoided(seat.team, at) and cmd._spaced_ok(at, seat.team, view.apart) and cmd._road_ok(at) \
		and not view.out.any(func(no: Dictionary) -> bool: return _off(no.at, at) < no.within) \
		and not _beside(view.flags, at) \
		and cmd.threat_at(view.enemies, at, FOE_M) <= 0.0


## Who holds a flag is on everybody's map.
static func _enemys_flags(seat: Dictionary) -> Array:
	if seat.cmd.net.points == null:
		return []
	return seat.cmd.net.points.points.filter(func(flag: Variant) -> bool: return flag.holder >= 0 and flag.holder != seat.team)


static func _beside(flags: Array, at: Vector3) -> bool:
	return flags.any(func(flag: Variant) -> bool: return _off(flag.at, at) < FLAG_M)


## The first of these sites where the game lets him build, and to which his men can walk. With `any_spot` no way there
## is asked for, and none may be too poor for the game.
static func _first_to_build(seat: Dictionary, sites: Array[Dictionary], any_spot: bool) -> Dictionary:
	var cmd: Variant = seat.cmd
	var map: Variant = cmd.game.get("map")
	var stuck: Script = load(STUCK)
	var here: int = -1 if any_spot else stuck.ground(map, _his_ground(seat, cmd._gate_of(seat.team)))
	var bases := _side_bases(seat).filter(func(base: Variant) -> bool: return _is_his(seat, base)).size()
	var worst: float = -INF if bases < ANY_UNDER and not any_spot else cmd.effective(seat.team).expand_threshold
	var tries := TRIES
	for site in sites:
		if tries == 0 or site.score < worst:
			break
		if here >= 0 and stuck.ground(map, site.at) != here:
			continue
		if cmd.net.placement_error(site.at, seat.team) == "":
			return site
		tries -= 1
	return {}


## Where his men come from: a barracks of his own, or his side's edge of the map. An ally's men come from theirs.
static func _his_ground(seat: Dictionary, home: Vector3) -> Vector3:
	var barracks: int = load(FACILITY).Kind.BARRACKS
	for shed: Variant in seat.cmd.net.facilities:
		if is_instance_valid(shed) and shed.team == seat.team and shed.kind == barracks and _is_his(seat, shed):
			return shed.global_position
	return home


## Why he shouldn't found a base there, or "".
func _fault(seat: Dictionary, at: Vector3) -> String:
	var cmd: Variant = seat.cmd
	var net: Variant = cmd.net
	for ally: Variant in _allies(seat):
		var theirs: Vector3 = ally._stakes[seat.team].at
		if _off(theirs, at) >= net.min_spacing():
			continue
		# Two of him on one side: the seat with the lower number stays.
		if load(ROSTER)._seated.get(load(BOTS).key(seat.team, ally.seat_force), {}).get("id") == HIS_ID:
			if ally.seat_force < seat.force:
				return ALLYS_PLAN
		elif net.nearest_man(at, seat.team) + CLEARLY_M >= net.nearest_man(theirs, seat.team):
			return ALLYS_PLAN
	if _in_a_fight(seat, at):
		return FIGHT
	if _beside(_enemys_flags(seat), at):
		return ENEMYS_FLAG
	# Only the game's own choice can be there.
	if seat.sites.out.any(func(left: Dictionary) -> bool:
			return left.within == FAILED_M and left.until > cmd._now() and _off(left.at, at) < FAILED_M - HOUSE_M):
		return FAILED
	return ""


func _in_a_fight(seat: Dictionary, at: Vector3) -> bool:
	var cmd: Variant = seat.cmd
	return cmd.threat_at(cmd.intel(seat.team), at, FOE_M) > 0.0 \
		and not load(DIGGERS).own_diggers(cmd, seat.team).any(func(digger: Variant) -> bool:
			return _off(digger.global_position, at) <= DIGGER_M)


## The other bots of his side that have planned a base. A player's plans are nobody's to know.
static func _allies(seat: Dictionary) -> Array:
	var cmd: Variant = seat.cmd
	if seat.force < 0:
		return []
	return cmd.get_parent().get_children().filter(func(other: Variant) -> bool:
		return other != cmd and other.get_script() == cmd.get_script() and other.seat_team == seat.team \
			and other.seat_force >= 0 and other._stakes.has(seat.team))


## Another site, and the same men go there. Without one he keeps a site his ally wants as well, the
## first to get there has it, and also one where a base failed. In a fight or beside a flag of the enemy's he drops
## it all the same, and the game looks again when it next would.
func _leave(seat: Dictionary, stake: Dictionary, why: String, now: float) -> void:
	var cmd: Variant = seat.cmd
	var his: Dictionary = seat.sites
	var next := {}
	if why == FIGHT:
		_failed(seat, stake.at, cmd._now())
	if cmd._now() >= his.next_pick:
		next = _search(seat, Vector3.INF)
		if next.is_empty():
			his.next_pick = cmd._now() + NONE_S
	if next.is_empty() and why != FIGHT and why != ENEMYS_FLAG:
		return
	var party: Variant = stake.get("sq")
	_note(seat, stake.at, why, next, now)
	cmd._stakes.erase(seat.team)
	if next.is_empty():
		cmd._stake_failed[seat.team] = {"at": stake.at, "t": cmd._now()}
		cmd._expand_blocked[seat.team] = cmd._now()
	else:
		_go(seat, next.at, party)


## His site is gone. If that's because someone else of his side founded a base too near to it, his men
## go on to the next one within reach. Otherwise the game goes on as it would.
func _after_ally(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.sites
	var plan: Dictionary = his.plan
	if plan.is_empty():
		return
	var bots: Script = load(BOTS)
	var fresh := _side_bases(seat).filter(func(base: Variant) -> bool: return not plan.bases.has(base.get_instance_id()))
	var allys: bool = seat.force >= 0 and not fresh.any(func(base: Variant) -> bool: return bots.seat_of(base) == seat.force) \
		and fresh.any(func(base: Variant) -> bool: return _off(base.global_position, plan.at) < seat.cmd.net.min_spacing())
	# If he has just searched, his men go on when he may again.
	if allys and seat.cmd._now() < his.next_pick:
		return
	his.plan = {}
	if not allys:
		return
	var party: Variant = plan.sq
	var next := {}
	if is_instance_valid(party) and not party.alive().is_empty():
		next = _search(seat, party.centre())
		if next.is_empty():
			# As the game does after a search that found nothing. Otherwise it could search in this same second.
			seat.cmd._expand_blocked[seat.team] = seat.cmd._now()
	_note(seat, plan.at, ALLY_FIRST, next, now)
	if not next.is_empty():
		_go(seat, next.at, party)


func _go(seat: Dictionary, at: Vector3, party: Variant) -> void:
	var cmd: Variant = seat.cmd
	# With men there already the base is founded at once.
	if cmd._start_base(seat.team, at) or not cmd._stakes.has(seat.team):
		return
	if is_instance_valid(party) and not party.alive().is_empty() and not party.in_contact():
		cmd._stakes[seat.team].sq = party


func _note(seat: Dictionary, at: Vector3, why: String, next: Dictionary, now: float) -> void:
	var his: Dictionary = seat.sites
	his.why[why] = his.why.get(why, 0) + 1
	if why != FIGHT:
		his.out.append({"at": at, "until": seat.cmd._now() + OUT_S, "within": OUT_M})
	print("[fubarfor] %d:%02d side %d: base site (%.0f, %.0f) left, %s. %s" % [int(now) / 60, int(now) % 60, seat.team,
		at.x, at.z, why, "None instead yet" if next.is_empty() else "Next: (%.0f, %.0f)" % [next.at.x, next.at.z]])


# --- What failed ---

static func _failed(seat: Dictionary, at: Vector3, when: float) -> void:
	seat.sites.out.append({"at": at, "until": when + FAILED_S, "within": FAILED_M})


## The game calls a party off when it takes too long or can't build there any more, and notes where. When
## somebody else of his side has a base there now, that was why, and nothing is wrong with the place.
func _note_called_off(seat: Dictionary) -> void:
	var last: Dictionary = seat.cmd._stake_failed.get(seat.team, {})
	if last.is_empty() or seat.sites.out.any(func(left: Dictionary) -> bool:
			return left.at == last.at and left.until >= last.t + FAILED_S):
		return
	if not _side_bases(seat).any(func(base: Variant) -> bool:
			return not _is_his(seat, base) and _off(base.global_position, last.at) < seat.cmd.net.min_spacing()):
		_failed(seat, last.at, last.t)


## His sites that aren't built yet: gives up one that nobody will build, and notes those that are gone.
func _watch_unbuilt(seat: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var his: Dictionary = seat.sites
	var was: Dictionary = his.unbuilt
	his.unbuilt = {}
	for base: Variant in _side_bases(seat):
		if not _is_his(seat, base):
			continue
		var id: int = base.get_instance_id()
		if base.built:
			was.erase(id)
		if base.built or base.hp <= 0.0 or base.og:
			continue
		var at: Vector3 = base.global_position
		var site: Dictionary = was.get(id, {"at": at, "worked": cmd._now()})
		if base.count_builders() > 0 or cmd.net.nearest_man(at, seat.team) <= WORK_M:
			site.worked = cmd._now()
		if cmd._now() - site.worked >= IDLE_S and _in_a_fight(seat, at):
			# The price goes back in his bank.
			cmd.net.call_off_site(base)
			his.given_up += 1
			print("[fubarfor] %d:%02d side %d: gives up his base site at (%.0f, %.0f), %s, and nobody has worked there for %.0f s" % [
				int(now) / 60, int(now) % 60, seat.team, at.x, at.z, FIGHT,
				cmd._now() - site.worked])
			continue
		was.erase(id)
		his.unbuilt[id] = site
	for gone: Dictionary in was.values():
		_failed(seat, gone.at, cmd._now())


# --- Who gets there first ---

## The game sends the nearest squad that has nothing to do. The men at a flag count as busy, so in the
## match above a party walked for 163 seconds, and men of his stood 211 to 240 m from the site. In 13 of
## 16 recorded cases another man of the side was over 50 m nearer when the party left, by 41 seconds in the
## middle of them. So one of the guards of a quiet flag goes, and the others stay. The party goes on.
##
## Men added to the party itself didn't work: the game gives a party other work first. In one match he sent
## 21 pairs like that, and none founded a base. So these go as an operation of the game's, which nothing
## else may take men from, and any man at the site founds the base.
func _walk(seat: Dictionary, stake: Dictionary, now: float) -> void:
	var his: Dictionary = seat.sites
	if not his.walk.is_empty():
		if his.walk.at == stake.at and _walking(seat):
			# Without this they would stop for any enemy they see, however far off.
			seat.cmd.war._far_mark(his.walk.sq, stake.at, _off(his.walk.sq.centre(), stake.at))
			return
		_end_walk(seat)
	# While others are off to an open flag (fubarfor_flags.gd) nobody goes: the game takes both for guards on
	# his supply road, and would post none of its own.
	if now < his.next_walk or not seat.get("economy", {}).get("opened", false) \
			or not seat.get("flags", {}).get("open", {}).get("walks", {}).is_empty():
		return
	his.next_walk = now + WALK_S
	var cmd: Variant = seat.cmd
	var left := _party_off(seat, stake)
	if left == INF or cmd.net.points == null:
		return
	var best := {}
	for flag: Variant in cmd.net.points.points:
		var men := _sparable(seat, flag, stake.at)
		if men.is_empty():
			continue
		var off := _off(men[0].body.global_position, stake.at)
		if off + CLEARLY_M < left and (best.is_empty() or off < best.off):
			best = {"men": men, "off": off, "flag": flag}
	if best.is_empty():
		return
	for walk: Dictionary in seat.get("flags", {}).get("walks", {}).values():
		for man: Variant in best.men:
			walk.men.erase(man)
	var squad: Variant = cmd.war.party_of(seat.team, best.men, stake.at, "guards of a quiet flag sent to found a base")
	# A saved match has this, so it is plain data.
	var op: Dictionary = cmd.ops._launch(seat.team, cmd.effective(seat.team), {"kind": load(OPS).Kind.ROAD_GUARD,
		"at": stake.at, "watch": stake.at, "squads": [squad], "why": "to found a base",
		"note": "guards of a quiet flag go to found a base"})
	_free_to_walk(squad)
	var key: int = cmd.ops._k(seat.team)
	cmd.ops._ops[key] = cmd.ops._ops.get(key, []) + [op]
	his.walk = {"at": stake.at, "op": op, "sq": squad}
	his.sent += 1
	print("[fubarfor] %d:%02d side %d: %d of the guards at %s go to found the base at (%.0f, %.0f), %.0f m off. The party: %.0f m" % [
		int(now) / 60, int(now) % 60, seat.team, best.men.size(), best.flag.letter, stake.at.x, stake.at.z, best.off, left])


## How far his party still has to go, or his digger if that goes there and is nearer. INF as long as the
## game hasn't sent anyone.
func _party_off(seat: Dictionary, stake: Dictionary) -> float:
	var party: Variant = stake.get("sq")
	if not is_instance_valid(party) or party.alive().is_empty():
		return INF
	var left := _off(party.centre(), stake.at)
	for digger: Variant in load(DIGGERS).own_diggers(seat.cmd, seat.team):
		if _off(digger.dest, stake.at) <= STAKE_M:
			left = minf(left, _off(digger.global_position, stake.at))
	return left


## The men who could leave this flag for the site, the nearest first. One always stays: the leader, as
## the squad is his. Nobody leaves the middle flag's guard to found a base.
func _sparable(seat: Dictionary, flag: Variant, at: Vector3) -> Array:
	var cmd: Variant = seat.cmd
	var id: int = cmd.war._pickets.get(seat.team, {}).get(flag.index, 0)
	var guard: Variant = instance_from_id(id) if id != 0 and is_instance_id_valid(id) else null
	if guard == null or flag.holder != seat.team or load(SWITCHES)._is_middle(cmd.war, seat.team, flag) \
			or guard.player or guard.in_contact() or cmd.ops.holds_squad(guard) \
			or _off(guard.centre(), flag.at) > AT_FLAG_M or cmd.threat_at(cmd.intel(seat.team), flag.at, QUIET_M) > 0.0:
		return []
	var able: Array = guard.alive().filter(func(man: Variant) -> bool:
		return man != guard.leader and not man.suspended and man.body != null and not man.body.stowed() and man.body.carrier == null)
	able.sort_custom(func(a: Variant, b: Variant) -> bool:
		return _off(a.body.global_position, at) < _off(b.body.global_position, at))
	return able.slice(0, 2 if guard.alive().size() >= TWO_FROM else 1)


## The game frees only men at a post for a new way.
func _free_to_walk(squad: Variant) -> void:
	var brain: Script = load(BRAIN)
	for man: Variant in squad.alive():
		if brain.posts(man.stance):
			man.set_stance(brain.Stance.ATTACK_MOVE)
		if man.has_order():
			man.clear_order()


func _walking(seat: Dictionary) -> bool:
	var ops: Variant = seat.cmd.ops
	var walk: Dictionary = seat.sites.walk
	if not is_instance_valid(walk.sq) or walk.sq.alive().is_empty() \
			or not ops._ops.get(ops._k(seat.team), []).any(func(op: Dictionary) -> bool: return is_same(op, walk.op)):
		return false
	# The game ends a guard whose road is quiet, and posts it wherever it is after four minutes.
	walk.op.hot_t = ops._now()
	if walk.op.phase == load(OPS).Phase.GO:
		walk.op.since = ops._now()
	return true


## The base is founded, or the site is another. The men are free, and the nearest to dig.
func _end_walk(seat: Dictionary) -> void:
	var walk: Dictionary = seat.sites.walk
	seat.sites.walk = {}
	if walk.is_empty():
		return
	var ops: Variant = seat.cmd.ops
	var key: int = ops._k(seat.team)
	var running: Array = ops._ops.get(key, [])
	if running.any(func(op: Dictionary) -> bool: return is_same(op, walk.op)):
		ops._guard_unpost(ops._op_men(walk.op))
		ops._ops[key] = running.filter(func(op: Dictionary) -> bool: return not is_same(op, walk.op))


# --- Small things ---

## All bases of his side, his allies' and those going up included.
static func _side_bases(seat: Dictionary) -> Array:
	return seat.cmd.net.fobs.filter(func(base: Variant) -> bool:
		return is_instance_valid(base) and base.team == seat.team and base.get("post") != true)


static func _is_his(seat: Dictionary, base: Variant) -> bool:
	return seat.force < 0 or load(BOTS).seat_of(base) == seat.force


func _ids(bases: Array) -> Array:
	return bases.map(func(base: Variant) -> int: return base.get_instance_id())


static func _off(a: Vector3, b: Vector3) -> float:
	return INF if a == Vector3.INF or b == Vector3.INF else Vector2(a.x - b.x, a.z - b.z).length()
