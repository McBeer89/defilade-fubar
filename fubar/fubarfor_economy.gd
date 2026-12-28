extends RefCounted
## FUBAR's bases. fubarfor.gd, beside this file, runs it every second of the match, inside his
## own turn. What it remembers is in seat.economy.
##
## The game itself looks for a first site only when the barracks stands, about 25 seconds in. By
## then the squad nearest to it was building the factory. In one match its two men left at 0:59 and
## founded the base at 1:52, with the money for it in the bank since 1:00.
##
## Only that first party is his own. He used to send two men as well when a later one got no nearer.
## In one match two of him sent 21 pairs like that, and none founded a base. The game gives other
## work out first, to such a pair too, and each one leaves two small squads.
##
## Until his first factory is due, his setting for it (ai_factory_by) says ten hours. A match saved
## before then keeps that: if it's loaded without this mod, the game orders his factory only when it has
## a reason other than that date. His research block has such a date too (ai_research_by), until his first
## vehicle. For that one the game has no other reason: without this mod he'd never build it in such a match.

const FACILITY := "res://scripts/logistics/facility.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const FRONT_PLAN := "res://scripts/logistics/rts_front_plan.gd"
const SETTINGS := "res://scripts/core/rts_settings.gd"
const DIGGERS := "res://scripts/logistics/rts_digger.gd"
const ARMOUR := "res://scripts/logistics/armour_push.gd"
const ADAPT := "res://scripts/logistics/general_adapt.gd"
const ROSTER := "res://scripts/logistics/general_roster.gd"
const CARDS := "res://scripts/logistics/squad_cards.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const OPS := "res://scripts/logistics/rts_ops.gd"
const RETREAT := "res://scripts/ai/tactical_retreat.gd"
## Which site he takes. The game picks one itself too, and that part corrects it.
const SITES := "user://mods/fubar/fubarfor_sites.gd"
const AIR := "user://mods/fubar/fubarfor_air.gd"

## Until when he looks for his first site himself. By then the barracks stands, and the game does.
const OPENING_S := 30.0
## Until when he picks another if that one is lost, and how often he looks. In one match an ally
## founded a base near his first site on both sides, and his own went up only at 4:18 and 4:51.
const SETTLED_S := 240.0
const LOOK_S := 5.0
## The bases that stand this early are the ones he starts with.
const START_S := 5.0
## His first squad, the first of these that he can pay for, and until when he orders it himself. By the
## match, nine riflemen cost 110 to 270 and five men with machine guns 76 to 186.
const SQUADS: Array[String] = ["rifles", "mg"]
const SQUAD_S := 150.0
## What his first trucks had brought by 1:05 in all three matches measured. His first base goes up at
## 1:50 at the earliest.
const EARNED := 180.0
## His first factory waits for this many bases in front of his headquarters, but not beyond that time.
const FRONT_BASES := 2
const FACTORY_S := 450.0
## Two of his settings: by when he wants a factory, and whether his trucks come before it.
const FACTORY_BY := "ai_factory_by"
const TRUCKS_EARLY := "ai_lorry_rush"
const NEVER := 36000.0
## With more than this share of his pool of men there, which is nearly always, his squads may spend half of what
## the game puts aside for a building. In a match alone on a side they took three squads out of the money for his
## factory, and it came 100 s later. No pool is ever twice full.
const POOL := "ai_pool_spend"
const NEVER_FULL := 2.0
## And one for his research block: it waits for his first vehicle, but no longer when the game has had none to buy
## for so long.
const RESEARCH_BY := "ai_research_by"
const NO_POT_S := 10.0

## How often he notes why he founds no further base.
const WHY_S := 10.0

## Lorries bring up to two and a half times as much to a base this near one of the map's rich spots,
## which aren't the flags of the match. Enemies he knows of within the other distance are a danger.
const RICH_M := 60.0
const FOES_M := 200.0
## Where a base can stand at a rich spot, the best place first.
const PLACES: Array[Vector3] = [Vector3.ZERO, Vector3(12, 0, 0), Vector3(-12, 0, 0), Vector3(0, 0, 12),
	Vector3(0, 0, -12), Vector3(24, 0, 0), Vector3(-24, 0, 0), Vector3(0, 0, 24), Vector3(0, 0, -24)]
## A spot is beside a headquarters if men walk there in two minutes.
const BESIDE_M := 350.0
## His digger leaves when he'll have the money in this time, about as long as the drive takes. And
## it's there, for him, within the other distance.
const DRIVE_S := 40.0
const THERE_M := 25.0
## How long he tries, and then leaves it.
const TRY_S := 120.0
const REST_S := 60.0

## Men this near a site can found a base there. It's the game's own number.
const STAKE_M := 46.0

## His digger comes along with a base party, but not to a site with a vehicle he knows of this near:
## that is where fubarfor_diggers.gd has it turn round. Nor with this many men he knows of within the
## other distance. Of 103 diggers lost in 14 matches, 68 had an enemy man that near. Of 150 sites
## where a base went up, 15% had three there, and half had three within 200 m.
const VEHICLE_M := 250.0
const CROWD := 3.0
const CROWD_M := 100.0
const DANGER := "enemies at the site"
## The party gets on when the digger is this much nearer. It's the game's own number for men.
const NEARER_M := 4.0
## How often the digger is sent to one site at most, if something else keeps turning it away.
const SENDS := 12

## His mark on the base he founded on rich ground. A saved match keeps it.
const REAR := &"fubarfor_rear"

## Two men leave a squad of more than this, the starting squads of four included. The game asks the
## same of a squad that gives up two men to build.
const LEAVE_WHOLE := 3


## Which seat goes for a rich spot: [match, side, spot] -> seat. Two of him on a side don't both go.
var _claims := {}


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("economy"):
		# This late it's a saved match or a seat he takes over, so which bases he started with isn't known, and
		# only headquarters count as such. His first squad may be there already.
		var has_squad: bool = seat.cmd.economy.match_t(seat.team) > START_S and _has_first_squad(seat)
		seat.economy = {"opened": false, "chosen": false, "said": [], "pair": null, "paired": false,
			"next_look": 0.0, "start": _headquarters(seat), "why": {}, "next_why": 0.0, "men": "",
			"known": _ids(_sites(seat)), "rich": "", "next_rich": 0.0,
			"rear": {"base": _marked_rear(seat), "at": Vector3.INF, "claim": [], "why": "", "look": 0.0, "sent": -INF, "until": INF},
			"party": {}, "squad": has_squad, "factory": false, "next_factory": 0.0}
		print("[fubarfor] side %d: %s" % [seat.team, rich_ground(seat.cmd)])
	if seat.cmd.economy.match_t(seat.team) <= START_S:
		seat.economy.start = _bases(seat)
		seat.economy.known = _ids(_sites(seat))
	for said: String in _new_bases(seat, now):
		print("[fubarfor] side %d: %s" % [seat.team, said])
	if seat.economy.opened and now >= seat.economy.next_why:
		seat.economy.next_why = now + WHY_S
		var why := _no_base(seat)
		seat.economy.why[why] = seat.economy.why.get(why, 0) + 1
		_next_front(seat)
	_rear_base(seat, now)
	_base_party(seat, now)
	_first_squad(seat)
	_first_factory(seat, now)
	_hold_research(seat)
	return _open(seat, now)


## DEM corrects his date for research again when the seat goes back to him.
func give_back(seat: Dictionary) -> void:
	load(ADAPT)._st.get(seat.team, {}).get("base", {}).erase(RESEARCH_BY)


## Why he founded no further base since the last line, by share of the time. And how it stands with
## the one on rich ground.
func line(seat: Dictionary) -> String:
	var rear: String = seat.get("economy", {}).get("rear", {}).get("why", "")
	return ", ".join([_why(seat), "" if rear == "" else "a base on rich ground: " + rear].filter(
		func(said: String) -> bool: return said != ""))


func _why(seat: Dictionary) -> String:
	var why: Dictionary = seat.get("economy", {}).get("why", {})
	if why.is_empty():
		return ""
	var times: int = why.values().reduce(func(sum: int, n: int) -> int: return sum + n, 0)
	var reasons := why.keys()
	reasons.sort_custom(func(a: String, b: String) -> bool: return why[a] > why[b])
	seat.economy.why = {}
	return "no further base: " + ", ".join(reasons.map(func(reason: String) -> String:
		return "%d%% %s%s" % [roundi(100.0 * why[reason] / times), reason,
			seat.economy.men if reason == "too few men" else ""]))


## What keeps the game from founding a base for him right now, in the order in which it asks.
func _no_base(seat: Dictionary) -> String:
	var blocked := _blocked(seat)
	var other: String = seat.cmd.economy.saving.get(seat.team, "")
	return blocked if blocked != "" else "other" if other == "" else "saving for %s" % other


## This only looks. The game's own check on his men isn't called, as it leaves notes for the game.
func _blocked(seat: Dictionary) -> String:
	var cmd: Variant = seat.cmd
	var team: int = seat.team
	var front: Script = load(FRONT_PLAN)
	var reasons := {
		"one is on its way": cmd._unbuilt(team) > 0 or cmd.staking_party(team),
		"at his limit": cmd.at_ceiling(team, cmd.effective(team)),
		"the front is full": front.full(cmd, team),
		"no site": cmd._now() < cmd._expand_blocked.get(team, -INF) + cmd.EXPAND_RETRY,
	}
	if reasons.values().has(true):
		return reasons.find_key(true)
	var plan: Dictionary = front.frame(cmd.game, cmd.net, team)
	var forward: int = 0 if plan.is_empty() else front._forward_count(plan, cmd.net, team)
	# What the game asks for, and what's enough without the one on rich ground, if the game counts that.
	# With no base away from his gate it asks for nothing.
	seat.economy.asked = load(SETTINGS).i().ai_core_men + front.FRONT_MEN * forward if forward > 0 else 0
	var rear: Variant = _rear(seat)
	if rear != null and not plan.is_empty() and _off(rear.global_position, plan.gate) > plan.sp:
		forward -= 1
	var need: int = load(SETTINGS).i().ai_core_men + front.FRONT_MEN * forward
	if forward > 0 and cmd._men(team) < need:
		seat.economy.men = " (%d of %d)" % [cmd._men(team), need]
		return "too few men"
	return "saving for it" if cmd.net.balance(team) < cmd.net.fob_price(team) else ""


## For each base away from his gate the game wants 20 more men before it founds the next. It counts
## the one on rich ground too, though that covers nothing. So when only that is in the way, he
## founds his next front base himself, where and as the game would.
func _next_front(seat: Dictionary) -> void:
	var cmd: Variant = seat.cmd
	var team: int = seat.team
	var men: int = cmd._men(team)
	if _blocked(seat) != "" or men >= seat.economy.asked \
			or cmd.net.balance(team) < cmd.net.fob_price(team) + cmd.effective(team).reserve \
			or cmd._now() - cmd._last_expand.get(team, -INF) < load(SETTINGS).i().ai_expand_gap:
		return
	var site: Dictionary = load(SITES).pick(seat)
	if not site.has("at"):
		cmd._expand_blocked[team] = cmd._now()
		return
	cmd._start_base(team, site.at)
	print("[fubarfor] side %d: next front base to go at (%.0f, %.0f), %d men are enough without the one on rich ground" % [
		team, site.at.x, site.at.z, men])


## One base on a rich spot beside a headquarters. There it brings about two and a half times what a
## front base does, on a short and safe road. The game's generals leave 230 m between their bases,
## and so never take one. A player may build closer, and so does he.
## His digger goes, with nothing else to do from the first minute on: it counts as men on the spot,
## and digs the base. So no man is missing at the front. In the opening it waits for his second
## barracks, the one at the front. If it came before his front base, it would bring 200 to 800 supply
## more by minute 10, but that base and its barracks would come up to three minutes later.
func _rear_base(seat: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var team: int = seat.team
	var rear: Dictionary = seat.economy.rear
	if cmd.game.get("arena") == null or cmd.game.arena.flags.is_empty():
		return
	if _rear(seat) != null:
		rear.why = ""
		return
	if now < rear.look:
		if rear.claim.is_empty():
			return
	else:
		rear.look = now + LOOK_S
		var found := _rear_site(seat)
		rear.at = found.at
		rear.why = found.why
		if found.at == Vector3.INF:
			_leave_rear(rear)
			return
	var digger: Variant = _digger(seat, rear.at)
	if rear.claim.is_empty():
		rear.why = _rear_waits(seat, digger)
		if rear.why != "":
			return
		rear.claim = [cmd.game.get_instance_id(), team, _nearest_spot(cmd, rear.at)]
		_claims[rear.claim] = seat.force
		rear.until = now + TRY_S
		print("[fubarfor] side %d: his digger goes to found a base on rich ground at (%.0f, %.0f)" % [team, rear.at.x, rear.at.z])
	rear.why = "his digger is on it"
	if digger == null or now >= rear.until:
		_leave_rear(rear)
		rear.why = "no digger" if digger == null else "it took too long"
		rear.look = now + REST_S
		return
	if cmd.net.balance(team) >= cmd.net.fob_price(team) and cmd.net.men_near(rear.at, team):
		var base: Variant = cmd.net.build_fob(rear.at, team, true)
		_leave_rear(rear)
		if base == null:
			rear.why = "the game refused it"
			rear.look = now + REST_S
			return
		rear.base = base.get_instance_id()
		base.set_meta(REAR, true)
		print("[fubarfor] side %d: base on rich ground founded" % team)
	elif _off(digger.global_position, rear.at) > THERE_M and _off(digger.dest, rear.at) > THERE_M \
			and now - rear.sent >= LOOK_S:
		rear.sent = now
		digger.order_to(rear.at)


func _leave_rear(rear: Dictionary) -> void:
	_claims.erase(rear.claim)
	rear.claim = []


## While a base party is out, his nearest digger goes to the site as well. It counts as a man there,
## and digs the base: in 14 matches that took 17 seconds with a digger there and 85 without. When it
## gets nearer, the party isn't given up as stuck. The game has an order like this of its own
## (digger_out), but only one for each site, and into any danger. So he has that switched off.
## The game's limit for the whole walk stays, 252 seconds. In the matches of 23 December it ended six parties. In
## three cases the next one founded a base, each time sooner than the old one would have been there.
func _base_party(seat: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var stake: Dictionary = cmd._stakes.get(seat.team, {})
	var party: Dictionary = seat.economy.party
	if not party.is_empty() and (stake.is_empty() or party.at != stake.at or party.t != stake.get("t")):
		print(_party_over(seat, party, now))
		party = {}
	if stake.is_empty():
		seat.economy.party = {}
		return
	var rear: Dictionary = seat.economy.rear
	var digger: Variant = _digger(seat, stake.at, null if rear.claim.is_empty() else _digger(seat, rear.at))
	var left: float = INF if digger == null else _off(digger.global_position, stake.at)
	if party.is_empty():
		var diggers: int = load(DIGGERS).own_diggers(cmd, seat.team).size()
		party = {"at": stake.at, "t": stake.get("t"), "since": now, "squad": null, "contact": 0, "past": 0, "who": [], "digger": 0, "nearest": INF, "sent": -INF,
			"sends": 0, "kept": "", "start": "no digger" if diggers == 0 else "a digger busy elsewhere" if digger == null
				else "a digger %.0f m away" % left}
		seat.economy.party = party
	var squad: Variant = stake.get("sq")
	var there: bool = is_instance_valid(squad) and not squad.alive().is_empty()
	party.men = _off(squad.centre(), stake.at) if there else INF
	if there:
		if party.squad != squad:
			if is_instance_valid(party.squad):
				print(_passed_on(seat, party.squad, squad, stake.at, now))
			party.squad = squad
		# A squad with an order to walk stops for any enemy it sees, however far off. The game spares only the
		# guards it sends to flags from that. 15 of his 20 parties in one match met an enemy, and 5 of those
		# were called off. The order stays the same until the base is founded, so this holds all the way.
		cmd.war._far_mark(squad, stake.at, party.men)
		party.past += int(squad.far_n >= 0)
		party.contact += int(squad.in_contact())
		for man: Variant in squad.alive():
			if not party.who.has(man):
				party.who.append(man)
	party.left = left
	party.bases = _ids(_sites(seat))
	if digger == null:
		return
	if party.digger != digger.get_instance_id():
		party.digger = digger.get_instance_id()
		party.nearest = left
	elif left < party.nearest - NEARER_M:
		party.nearest = left
		stake.moved = cmd._now()
	var why := _digger_kept(seat, digger, stake.at)
	party.kept = why if why != "" else party.kept
	var goes: bool = _off(digger.dest, stake.at) <= THERE_M
	if left <= THERE_M or now - party.sent < LOOK_S:
		return
	if why == "" and not goes and party.sends < SENDS:
		party.sent = now
		party.sends += 1
		digger.order_to(stake.at)
	elif why == DANGER and goes:
		party.sent = now
		digger.stop()


## The game gives out other work before it looks at the party, to the party's squad as well, and then sends
## another: in 13 of 20 cases one further away. For the log: what the first one does now.
func _passed_on(seat: Dictionary, was: Variant, squad: Variant, at: Vector3, now: float) -> String:
	var cmd: Variant = seat.cmd
	var plan: Dictionary = cmd._plan.get(was.get_instance_id(), {})
	var does: Array[String] = [load(COMMANDER).Task.find_key(plan.task) if plan.has("task") else "no job"]
	for ops: Array in cmd.ops._ops.values():
		for op: Dictionary in ops:
			if op.squads.has(was):
				does.append("operation %s" % load(OPS).Kind.find_key(op.kind))
	for more: Array in [["in an attack", cmd.war.force != null and cmd.war.force.holds_section(was)], ["stuck", cmd.war.stuck_out(was)],
			["in contact", was.in_contact()], ["falling back", load(RETREAT).retreating(was)]]:
		if more[1]:
			does.append(more[0])
	var who := func(sq: Variant) -> String:
		return "nobody" if sq.alive().is_empty() else "%d men %.0f m away" % [sq.alive().size(), _off(sq.centre(), at)]
	return "[fubarfor] %d:%02d side %d: base party to (%.0f, %.0f) is now %s, no longer %s (%s)" % [
		int(now) / 60, int(now) % 60, seat.team, at.x, at.z, who.call(squad), who.call(was), ", ".join(does)]


## Why his digger doesn't go along now.
func _digger_kept(seat: Dictionary, digger: Variant, at: Vector3) -> String:
	var cmd: Variant = seat.cmd
	var work: Variant = digger.get("digger")
	if load(DIGGERS).pads_wait(cmd, seat.team):
		return "his buildings come first"
	if work != null and work.get("_shy_t") is float and work._shy_t > 0.0:
		return "it hides"
	var near: bool = seat.get("diggers", {}).get("vehicles", []).any(func(vehicle: Vector3) -> bool:
		return _off(vehicle, at) <= VEHICLE_M)
	return DANGER if near or cmd.threat_at(cmd.intel(seat.team), at, CROWD_M) >= CROWD else ""


## Returns how it went, for the log. When the site is given up, his digger doesn't drive on to it alone.
func _party_over(seat: Dictionary, party: Dictionary, now: float) -> String:
	var founded: bool = _ids(_sites(seat)).any(func(id: int) -> bool:
		return id != seat.economy.rear.base and not party.bases.has(id))
	if not founded:
		for digger: Variant in load(DIGGERS).own_diggers(seat.cmd, seat.team):
			if digger.get_instance_id() == party.digger and _off(digger.dest, party.at) <= THERE_M:
				digger.stop()
	var away := func(m: float) -> String: return "none" if m == INF else "%.0f m away" % m
	var down: int = party.who.filter(func(man: Variant) -> bool:
		return not is_instance_valid(man) or not is_instance_valid(man.body) or man.body.dead or man.body.downed).size()
	return "[fubarfor] %d:%02d side %d: base party to (%.0f, %.0f) %s after %.0f s. Men: %s, %d of %d down, in contact for %d s, past enemies far off for %d s. At the start %s, at the end %s, sent %d times%s" % [
		int(now) / 60, int(now) % 60, seat.team, party.at.x, party.at.z, "founded it" if founded else "called off",
		now - party.since, away.call(party.men), down, party.who.size(), party.contact, party.past, party.start, away.call(party.left), party.sends,
		"" if party.kept == "" else ", kept back: " + party.kept]


func _marked_rear(seat: Dictionary) -> int:
	for base: Variant in _sites(seat):
		if base.has_meta(REAR):
			return base.get_instance_id()
	return 0


## His base on rich ground, going up or finished, or null.
func _rear(seat: Dictionary) -> Variant:
	for base: Variant in _sites(seat):
		if base.get_instance_id() == seat.economy.rear.base and base.hp > 0.0:
			return base
	return null


## Why his digger doesn't leave yet.
func _rear_waits(seat: Dictionary, digger: Variant) -> String:
	var cmd: Variant = seat.cmd
	var team: int = seat.team
	var barracks: int = load(FACILITY).Kind.BARRACKS
	if (_lacks_factory(cmd, team) and cmd.net.facility_count(team, barracks) < 2) or load(DIGGERS).pads_wait(cmd, team):
		return "his buildings come first"
	if digger == null:
		return "no digger"
	# Beside an ally only what he earns himself: the game's number is the whole side's. Alone nothing is loaded for it: that
	# would move on the engine's count of objects, by which GAMBIT turns a squad's places at a flag (gambit_rush.gd).
	var income: float = cmd.income_rate(team) if seat.force < 0 else load(AIR).own_income(seat)
	return "saving for it" if cmd.net.balance(team) + income * DRIVE_S < cmd.net.fob_price(team) else ""


## Where the base would stand, or why it can't: the rich spot nearest to a headquarters first.
func _rear_site(seat: Dictionary) -> Dictionary:
	var cmd: Variant = seat.cmd
	var beside: Array = cmd.game.arena.flags.filter(func(spot: Vector3) -> bool:
		return _hq_off(seat, spot, false) <= BESIDE_M \
			and _off(spot, cmd._gate_of(seat.team)) < _off(spot, cmd._enemy_ground(seat.team)))
	beside.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		return _hq_off(seat, a, false) < _hq_off(seat, b, false))
	var why := ""
	for spot: Vector3 in beside:
		var place := _place(seat, spot, true)
		var no: String = place.why
		if _claims.get([cmd.game.get_instance_id(), seat.team, spot], seat.force) != seat.force:
			no = "his ally goes for it"
		elif _hq_off(seat, spot, true) < _hq_off(seat, spot, false, true):
			no = "left to the player beside it"
		elif _foes_near(seat, spot):
			no = "enemies near"
		if no == "":
			return place
		why = no if why == "" else why
	return {"at": Vector3.INF, "why": "none beside a headquarters" if why == "" else why}


## How far a spot is from the nearest headquarters of his side: any, only a player's, or only his.
func _hq_off(seat: Dictionary, spot: Vector3, players: bool, his := false) -> float:
	var bots: Script = load(BOTS)
	var best := INF
	for base: Variant in seat.cmd.net.fobs:
		if not is_instance_valid(base) or base.team != seat.team or not base.built or base.hp <= 0.0 \
				or not (base.og or seat.cmd.net.is_main_fob(base)):
			continue
		var whose: int = bots.seat_of(base)
		if (his and whose != seat.force) or (players and not bots.person(seat.cmd.game, seat.team, whose)):
			continue
		best = minf(best, _off(base.global_position, spot))
	return best


## The best place for a base at this rich spot by the game's own check, or its first objection. The
## game wants more room between a general's bases than between a player's.
func _place(seat: Dictionary, spot: Vector3, as_player: bool) -> Dictionary:
	var why := ""
	for beside: Vector3 in PLACES:
		var at := Vector3(spot.x, 0.0, spot.z) + beside
		var no: String = seat.cmd.net.placement_error(at, seat.team, as_player)
		if no == "":
			return {"at": at, "why": ""}
		why = no if why == "" else why
	return {"at": Vector3.INF, "why": why}


func _foes_near(seat: Dictionary, at: Vector3) -> bool:
	return seat.cmd.threat_at(seat.cmd.intel(seat.team), at, FOES_M) > 0.0 \
		or seat.cmd._pic(seat.team).hull_list().any(func(hull: Dictionary) -> bool: return _off(hull.at, at) <= FOES_M)


## His digger nearest to the spot that isn't on the run from a vehicle, or null. Not this other one.
func _digger(seat: Dictionary, to: Vector3, other: Variant = null) -> Variant:
	var best: Variant = null
	for digger: Variant in load(DIGGERS).own_diggers(seat.cmd, seat.team):
		if digger != other and not seat.get("diggers", {}).get("to", {}).has(digger.get_instance_id()) \
				and (best == null or _off(digger.global_position, to) < _off(best.global_position, to)):
			best = digger
	return best


func _nearest_spot(cmd: Variant, at: Vector3) -> Vector3:
	return cmd.game.arena.flags.reduce(func(a: Vector3, b: Vector3) -> Vector3:
		return a if _off(a, at) <= _off(b, at) else b)


func _off(a: Vector3, b: Vector3) -> float:
	return INF if a == Vector3.INF else Vector2(a.x - b.x, a.z - b.z).length()


## For the log only: the game's choice of a site knows these spots already.
static func rich_ground(cmd: Variant) -> String:
	var arena: Variant = cmd.game.get("arena")
	if arena == null or arena.flags.is_empty():
		return "no richer ground on this map"
	return "richer ground at " + " ".join(arena.flags.map(func(p: Vector3) -> String:
		return "(%.0f, %.0f)" % [p.x, p.z]))


## For the log, on each new base of his: whether it stands on rich ground and, if not, how the rich
## spots stood up to ten seconds before. Any later, and his new base is what's in the way.
func _new_bases(seat: Dictionary, now: float) -> Array:
	var arena: Variant = seat.cmd.game.get("arena")
	if arena == null or arena.flags.is_empty():
		return []
	var his: Dictionary = seat.economy
	var lines := []
	for base: Variant in _sites(seat):
		if his.known.has(base.get_instance_id()):
			continue
		his.known.append(base.get_instance_id())
		var at: Vector3 = base.global_position
		var off := _off(_nearest_spot(seat.cmd, at), at)
		lines.append("new base at (%.0f, %.0f) on %s" % [at.x, at.z,
			"rich ground, %.0f m from its middle" % off if off < RICH_M else "ordinary ground, " + his.rich])
	if now >= his.next_rich:
		his.next_rich = now + WHY_S
		his.rich = "rich spots: " + ", ".join(arena.flags.map(_rich_spot.bind(seat)))
	return lines


## Whether the game would found a base for him on a rich spot now, and if not, whether for a player.
func _rich_spot(spot: Vector3, seat: Dictionary) -> String:
	var state: String = _place(seat, spot, false).why
	if state != "":
		state += " but not for a player" if _place(seat, spot, true).why == "" else ""
	elif _foes_near(seat, spot):
		state = "enemies near"
	else:
		state = "free, his nearest man %.0f m away" % seat.cmd.net.nearest_man(spot, seat.team)
	return "(%.0f, %.0f) %s" % [spot.x, spot.z, state]


## What a side has finished and still has standing, for the log only: it sees through the fog.
## The game's own count (its "works") misses the trenches, which it now digs in strokes.
static func defences(cmd: Variant, team: int) -> String:
	var ground: Variant = cmd.game.trench
	var trenches := 0
	var traps := 0
	var mines := 0
	if ground != null:
		for id: Variant in ground.strokes:
			if ground.strokes[id].team == team:
				trenches += ground.strokes[id].dug.count(1)
		for id: Variant in ground.lines:
			if ground.lines[id].team == team and ground.lines[id].job == ground.JOB_TRAPS:
				traps += ground.lines[id].laid.count(1)
		for cell: Variant in ground.mines:
			mines += int(ground.mines[cell].get("team", -1) == team)
	var guns: int = cmd.game.nests.filter(func(n: Variant) -> bool:
		return is_instance_valid(n) and n.team == team and not n.neutral).size()
	var bunkers: int = cmd.game.bunkers.filter(func(b: Variant) -> bool:
		return is_instance_valid(b) and b.team == team and b.built and not b.fallen).size()
	return "%d defences (%d trench, %d guns, %d bunkers, %d tank traps), %d mines" % [
		trenches + guns + bunkers + traps, trenches, guns, bunkers, traps, mines]


## A squad as soon as his barracks stands, if he can still pay for his first base when it is due. The game
## buys no men in the first 150 seconds until that base goes up, so in three matches he had his
## eleven men and no more until 2:20 to 2:55. And as long as he holds no flag, its first would be the
## smallest it has: three men with rockets.
##
## A player who fights as a soldier hands him the seat 10 to 30 seconds in. He took that for a saved match and
## left this to the game: on 23 December his side ordered its first squad at 1:25, the other two at 0:18.
func _first_squad(seat: Dictionary) -> void:
	var cmd: Variant = seat.cmd
	var first: Dictionary = seat.economy
	var barracks: int = load(FACILITY).Kind.BARRACKS
	if first.squad or cmd.economy.match_t(seat.team) > SQUAD_S:
		return
	var founded: bool = _sites(seat).any(func(b: Variant) -> bool:
		return b.get_instance_id() != first.rear.base and not first.start.has(b.get_instance_id()))
	var keeps: float = seat.floor + (0.0 if founded else cmd.net.fob_price(seat.team) - EARNED)
	var cards: Script = load(CARDS)
	for card: String in SQUADS:
		var had: float = cmd.net.balance(seat.team)
		if cmd._order_unit(seat.team, barracks, cards.UNIT_BASE + cards.CARDS.find(card), keeps):
			first.squad = true
			print("[fubarfor] side %d: first squad ordered (%s), for %.0f of %.0f" % [seat.team, card,
				had - cmd.net.balance(seat.team), had])
			return


## The squads he starts with have four men at most, the first he orders has five or nine.
func _has_first_squad(seat: Dictionary) -> bool:
	return seat.cmd._my_squads(seat.team).any(func(sq: Variant) -> bool: return sq.alive().size() > LEAVE_WHOLE + 1)


## His first factory costs 340 of the 840 he starts with. He used to order it at 0:25, and in his two
## matches alone on a side the first tank or carrier came out of it at 14:01 and 15:25. Meanwhile a
## barracks at the front had to wait until 8:26 and 10:19. So the bases and that barracks come first.
## The game must not order it either: until his first income it does so whatever the date. When its
## time has come, his trucks wait for it, and his squads leave its money alone. After his first one,
## all of this is the game's business.
## Diggers don't need it: without one, a base makes them.
func _first_factory(seat: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var first: Dictionary = seat.economy
	if first.factory:
		return
	first.factory = not _lacks_factory(cmd, seat.team)
	var front: int = _bases(seat).filter(func(id: int) -> bool:
		return id != first.rear.base and not first.start.has(id)).size()
	var due: bool = front >= FRONT_BASES or cmd.economy.match_t(seat.team) >= FACTORY_S
	_set_dial(seat, FACTORY_BY, null if first.factory or due else NEVER)
	_set_dial(seat, TRUCKS_EARLY, 0.0 if due and not first.factory else null)
	# fubarfor_air.gd moves this one too. It runs first in each second, so it has it again a second after the order.
	if due or first.factory:
		_set_dial(seat, POOL, null if first.factory else NEVER_FULL)
	if first.factory or not due or now < first.next_factory:
		return
	first.next_factory = now + LOOK_S
	if cmd._place_facility(seat.team, load(FACILITY).Kind.FACTORY, cmd.effective(seat.team)):
		print("[fubarfor] %d:%02d side %d: factory ordered, with %d bases in front" % [int(now) / 60, int(now) % 60,
			seat.team, front])


## The game wants his research block at 8:00, right after his factory, and its price came out of what he saves for
## his first vehicle (fubarfor_air.gd). A carrier doesn't need it, only tanks and helicopters do. So it comes after
## the carrier. Not for a faction without carriers, whose first vehicle may need it.
##
## With much money and few flags DEM halves this date, starting from the number he first finds there. A yes or no he
## leaves alone.
func _hold_research(seat: Dictionary) -> void:
	var air: Dictionary = seat.get("air", {})
	var corrects: Dictionary = load(ADAPT)._st.get(seat.team, {})
	if not air.get("had_vehicle", true) and air.get("no_pot", 0.0) <= NO_POT_S and load(ARMOUR).ifv_kind(seat.team) >= 0:
		_set_dial(seat, RESEARCH_BY, NEVER)
		if corrects.has("base"):
			corrects.base[RESEARCH_BY] = false
	elif load(ROSTER)._sheet[seat.key].get(RESEARCH_BY, 0.0) == NEVER:
		# Only once: from then on DEM may correct it. A saved match has the number too.
		_set_dial(seat, RESEARCH_BY, null)
		corrects.get("base", {}).erase(RESEARCH_BY)


## Null puts it back to what it was.
func _set_dial(seat: Dictionary, dial: String, value: Variant) -> void:
	var sheet: Dictionary = load(ROSTER)._sheet[seat.key]
	if value == null:
		value = seat.entry.dials.get(dial)
	if value == null:
		sheet.erase(dial)
	else:
		sheet[dial] = value


## No factory, none going up, and his faction builds them.
func _lacks_factory(cmd: Variant, team: int) -> bool:
	var factory: int = load(FACILITY).Kind.FACTORY
	return cmd.net.facility_count(team, factory) == 0 and not cmd._staking(team, factory) \
		and not cmd._by_radar(team) and cmd._may_build(team, factory)


## His first base, at the game's own site but with the men on their way from the first seconds. The
## barracks is ordered first, and a squad may be (_first_squad).
## DEM's opening has a site of its own, nearer his headquarters. A base there earns about the same,
## but covers little that the headquarters doesn't.
## One general with a whole side starts with two bases or more, and the game counts all but the
## first as forward bases. So this goes by the bases that weren't there at the start.
## An ally may found a base near his site first, and then the game drops his and looks for another
## only when he can pay for it. So until his base goes up he looks himself, for the same two men.
## His base on rich ground doesn't count here. That one or his first squad may take the money first,
## and the game would drop the site when the two have stood there for 72 seconds without any. So he has
## them wait.
func _open(seat: Dictionary, now: float) -> bool:
	var first: Dictionary = seat.economy
	if first.opened:
		return true
	var cmd: Variant = seat.cmd
	var team: int = seat.team
	first.chosen = first.chosen or cmd.staking_party(team)
	var why := ""
	if _sites(seat).any(func(b: Variant) -> bool: return not b.built and b.get_instance_id() != first.rear.base):
		why = "one is going up"
	elif _bases(seat).any(func(id: int) -> bool: return id != first.rear.base and not first.start.has(id)):
		why = "he has one"
	elif cmd.economy.match_t(team) > (SETTLED_S if first.chosen else OPENING_S):
		why = "it's too late for it"
	if why != "":
		first.opened = true
		if not first.chosen:
			print("[fubarfor] side %d: no early first base, %s" % [team, why])
		return true
	if not cmd.staking_party(team):
		var barracks: int = load(FACILITY).Kind.BARRACKS
		if now < first.next_look or (cmd.net.facility_count(team, barracks) == 0 and not cmd._staking(team, barracks)):
			return true
		first.next_look = now + LOOK_S
		var site: Dictionary = load(SITES).pick(seat)
		if not site.has("at"):
			return true
		cmd._start_base(team, site.at)
		first.chosen = true
		# With men there already the base is founded at once, and nobody has to go.
		if not cmd.staking_party(team):
			_say(seat, site.at, false)
			return true
	first.next_look = 0.0
	var stake: Dictionary = cmd._stakes[team]
	_say(seat, stake.at, _send_pair(seat))
	var party: Variant = stake.get("sq")
	if is_instance_valid(party) and not party.alive().is_empty() and _off(party.centre(), stake.at) <= STAKE_M \
			and cmd.net.balance(team) < cmd.net.fob_price(team):
		stake.moved = cmd._now()
	return true


## Whether his two men are on their way to the site, his own or one the game has picked. They go
## when nobody else does, and it's the same two every time. If the game has given them a flag to
## take, they leave it. If they are dead, the game sends its own party.
func _send_pair(seat: Dictionary) -> bool:
	var cmd: Variant = seat.cmd
	var first: Dictionary = seat.economy
	var stake: Dictionary = cmd._stakes[seat.team]
	var party: Variant = stake.get("sq")
	if is_instance_valid(party) and not party.alive().is_empty():
		return is_instance_valid(first.pair) and party == first.pair
	if not first.paired:
		first.pair = _pair(cmd, seat.team, stake.at)
		first.paired = first.pair != null
	if not is_instance_valid(first.pair) or first.pair.alive().is_empty():
		return false
	var flags: Dictionary = cmd.war._pickets.get(seat.team, {})
	for flag: Variant in flags.keys():
		if flags[flag] == first.pair.get_instance_id():
			flags.erase(flag)
	stake.sq = first.pair
	return true


## For the log, when the site or who goes there has changed.
func _say(seat: Dictionary, at: Vector3, sent: bool) -> void:
	var said: Array = seat.economy.said
	if said == [at, sent]:
		return
	seat.economy.said = [at, sent]
	print("[fubarfor] side %d: first base to go at (%.0f, %.0f)%s, %s" % [seat.team, at.x, at.z,
		" instead, his site is lost" if said.size() > 0 and said[0] != at else "",
		"two men on their way" if sent else "the rest is up to the game"])


## His bases that stand.
func _bases(seat: Dictionary) -> Array:
	return _ids(_sites(seat).filter(func(b: Variant) -> bool: return b.built and b.hp > 0.0))


## Those of them that are a headquarters.
func _headquarters(seat: Dictionary) -> Array:
	return _ids(_sites(seat).filter(func(b: Variant) -> bool:
		return b.built and b.hp > 0.0 and (b.og or seat.cmd.net.is_main_fob(b))))


## His bases, those going up included. An outpost is a base to the game as well, marked as a post.
func _sites(seat: Dictionary) -> Array:
	return seat.cmd.net.fobs.filter(func(b: Variant) -> bool:
		return is_instance_valid(b) and b.team == seat.team and b.get("post") != true \
			and (seat.force < 0 or load(BOTS).seat_of(b) == seat.force))


func _ids(bases: Array) -> Array:
	return bases.map(func(b: Variant) -> int: return b.get_instance_id())


## Two men off the largest squad that isn't putting up a building. If none can spare them, two of the
## builders go: the other two need about ten seconds longer for the barracks. Nobody leaves the squad
## that is off to the middle flag (fubarfor_relief.gd), or any other operation. The game's own function
## takes them, and refuses a squad in contact, riding or out in an attack. One on its way to a flag
## will do: beside an ally he starts with two squads, and the first second gives both of them work.
func _pair(cmd: Variant, team: int, at: Vector3) -> Variant:
	var builders: Array = cmd.war._pad_crew.values()
	for building: bool in [false, true]:
		var squads: Array = cmd._my_squads(team).filter(func(sq: Variant) -> bool:
			return builders.has(sq) == building and not cmd.ops.holds_squad(sq))
		var pair: Variant = cmd.war._detach_party(team, squads, at, "two men sent ahead to found a base", LEAVE_WHOLE, false, true)
		if pair != null:
			return pair
	return null
