extends RefCounted
## FUBAR's first tank comes before a second carrier, a medic tent and a second digger. fubarfor.gd, beside this file, runs
## it every second of the match, inside his own turn. What it remembers is in seat.first_tank.
##
## GAMBIT buys a carrier first, then builds research, then buys a tank. But whenever he has no fighting vehicle left, his
## rules buy another carrier, also when he has been saving for the tank. In a match on 26 December 2026 FUBAR lost three
## carriers and bought four, and his tank came at 19:04. GAMBIT, on the other side, had his at 7:42.
##
## So from his first carrier on this holds those three back, through GAMBIT's own memory: he believes that a tent was only
## just placed, and that his digger has only just fallen behind. He waits for the tank by himself after his first carrier,
## but not for long, so here that wait only begins anew. Once research stands he believes that he has just lost two
## carriers. Not sooner: with no carrier to be had he would buy recon teams and the like, which he puts off until then.
##
## All else he buys as ever. A carrier may come first after all while he has no vehicle and an enemy carrier is at one of
## his bases, while he has none and no research either, or while the tank is too far off at his income. Not with an enemy
## tank there: in a second match that evening one stood 45 to 130 m from his base for three minutes, and the two carriers
## that he bought meanwhile, for more than a tank costs, lived 104 s and 47 s. After ten minutes GAMBIT's rules decide alone
## again. One carrier still gets through, and the log doesn't say so: before research stands,
## GAMBIT's own answer to an enemy missile team that he saw within three minutes.
##
## The second thing here is who builds his factory, his research and his helipad. If no squad is free, GAMBIT splits two men
## off his biggest squad, wherever it is, or waits for those at another site. In that match nobody worked on his research
## for the first minute, and it took 154 s. Here two men of the nearest squad go.
##
## The third is who digs a new base. Any man of his who walks past is enough to found one, and nobody has to stay. With his
## digger at the spot it stands after 17 s. Without, GAMBIT's rule asks who is near, but not those on their way to a flag or
## to an attack, and they are the ones who walk past. In two of a player's matches of 26 and 27 December 2026 such a base lay
## there for 168 and 153 s. So here two of them stay until it stands: a minute. They go into GAMBIT's own book of who digs
## what, so that its other rules leave them alone.

const ARMS := "res://scripts/logistics/gambit_arms.gd"
const ARMY := "res://scripts/logistics/gambit_army.gd"
const TENT := "res://scripts/logistics/gambit_tent.gd"
const DIGGERS := "res://scripts/logistics/rts_digger.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const NEARBY := "res://scripts/logistics/gambit_nearby.gd"
const PURSE := "res://scripts/logistics/gambit_purse.gd"

const MOST_S := 600.0
## GAMBIT's own number: he saves for a tank if his income pays for the rest of it within that time.
const REACH_S := 240.0
const AT_BASE_M := 150.0
const LATELY_S := 20.0
## GAMBIT doesn't buy a kind of which he lost two within five minutes.
const LOST := 2

## So long he has to send somebody himself.
const HIS_TURN_S := 4.0
## 47 s on foot.
const NEAR_M := 150.0
## Those already on their way are left to it unless the others are nearer by this much.
const NEARER_M := 50.0
const AGAIN_S := 30.0
const MOST_PAIRS := 3
## So near to a new base somebody stays to dig it. GAMBIT's own number for that, as is the next: a digger so near does it.
const BESIDE_M := 110.0
const DIGGER_M := 120.0
## Whoever is so near to a flag that isn't his is taking it.
const AT_FLAG_M := 60.0
## A squad of so many men goes as a whole.
const SMALL := 3
## GAMBIT's party to the enemy's supply road: from so many men on it can spare two without a rocket. In a simulated match ten
## of them walked past a new base, and it took 240 s.
const RAID := &"gambit_ambush"
const RAID_MEN := 6
## Squads with a job of their own.
const MARKS := [&"recon", &"wreck_crew", &"gambit_visit", &"stage_hold"]

var _seats := {}


func run(seat: Dictionary, now: float) -> bool:
	var his: Dictionary = seat.get_or_add("first_tank", {"step": "new", "sites": {}, "pairs": 0, "hands": null, "digs": null, "bases": 0, "why": "", "told": {}})
	_seats[seat.key] = seat
	if his.step != "over":
		_hold(seat, his, now)
	if his.hands != false:
		_hands(seat, his, now)
	if his.digs != false:
		_new_bases(seat, his, now)
	return true


## A pause may be for a save: nothing of this goes into it. It comes back with the next second.
func paused(stopped: bool) -> void:
	for seat: Dictionary in _seats.values():
		if stopped:
			_forget(seat)


func give_back(seat: Dictionary) -> void:
	if seat.has("first_tank"):
		_forget(seat)
	_seats.erase(seat.key)
	seat.erase("first_tank")


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("first_tank", {})
	if his.is_empty():
		return ""
	var out: String = "his first tank: " + his.why
	if his.step == "waits":
		out = "his first carrier comes before his first tank"
	elif his.step == "holds":
		out = "his first tank comes next, before a tent and a second digger, " \
			+ ("and before a second carrier" if his.why == "" else "but a carrier may come first: " + his.why)
	return out + (", pairs sent to a building beside them: %d" % his.pairs if his.pairs > 0 else "") \
		+ (", new bases dug by men who came past: %d" % his.bases if his.bases > 0 else "")


func _hold(seat: Dictionary, his: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	if his.step == "new":
		his.step = "waits"
		if not _fits(cmd, seat.team):
			his.step = "over"
	if his.step == "over":
		his.why = "an update changed what he buys first"
		print("[fubarfor] an update changed what is bought first: his first tank comes when GAMBIT's rules say so")
		return
	var arms: Script = load(ARMS)
	var alive: Dictionary = arms.counts(cmd, seat.team)
	var bought: Dictionary = arms.bought.get(seat.team, {})
	if bought.get("tank", 0) + alive.tank > 0:
		_over(seat, his, now, "ordered at %d:%02d" % [int(now) / 60, int(now) % 60])
		return
	if his.step == "waits":
		if bought.get("IFV", 0) + alive.ifv == 0:
			return
		his.step = "holds"
		his.since = now
		_say(seat, now, "his first carrier is ordered. No second one, no medic tent and no second digger before his first tank")
	if now - his.since > MOST_S:
		_over(seat, his, now, "not ordered within %.0f minutes, GAMBIT's rules decide" % (MOST_S / 60.0))
		return
	if not _can_have_one(cmd, seat.team):
		_over(seat, his, now, "he can have none in this match")
		return
	_no_tent_or_digger(cmd, seat.team)
	his.why = _carrier_first(seat, alive)
	if his.why != "" and not his.told.has(his.why):
		his.told[his.why] = true
		_say(seat, now, "a carrier may come before his first tank: " + his.why)
	_forget(seat)
	if his.why == "" and not cmd.net.tech_open(seat.team):
		var army: Dictionary = load(ARMY)._st.get(seat.team, {})
		if army.has("wait_t"):
			army.wait_t = cmd._now()
	elif his.why == "":
		var role: int = load(VEHICLE).ROLE[load(VEHICLE).Kind.BMP]
		for i in LOST:
			cmd.brain._burns.get_or_add(seat.team, []).append({"role": role, "t": cmd._now(), "fubar": true})


## Why he shouldn't wait for the tank, or "".
func _carrier_first(seat: Dictionary, alive: Dictionary) -> String:
	var cmd: Variant = seat.cmd
	var short: float = cmd.tank_cost(seat.team) - cmd.net.balance(seat.team)
	if short <= 0.0:
		return ""
	if short > cmd.income_rate(seat.team) * REACH_S:
		return "his income doesn't pay for one within %.0f s" % REACH_S
	if alive.ifv + alive.tank == 0 and _carrier_at_his_base(seat):
		return "an enemy carrier is at his base, and he has no vehicle"
	if alive.ifv + alive.tank == 0 and not cmd.net.tech_open(seat.team):
		return "he has none left, and no research yet"
	return ""


## A carrier is no answer to a tank.
func _carrier_at_his_base(seat: Dictionary) -> bool:
	var cmd: Variant = seat.cmd
	var arms: Script = load(ARMS)
	var bases: Array = cmd.net.fobs.filter(func(base: Variant) -> bool: return _is_his(seat, base) and base.hp > 0.0)
	var there: Array = cmd._pic(seat.team).hull_list().filter(func(theirs: Dictionary) -> bool:
		return cmd._now() - theirs.when <= LATELY_S \
			and bases.any(func(base: Variant) -> bool: return _off(base.global_position, theirs.at) <= AT_BASE_M))
	var words := there.map(func(theirs: Dictionary) -> String: return arms.word(theirs.kind))
	return "IFV" in words and not "tank" in words


## Once research stands, whether his side and this match have tanks. Before that, whether he can get research.
func _can_have_one(cmd: Variant, team: int) -> bool:
	var kinds: Dictionary = load(FACILITY).Kind
	if cmd.net.tech_open(team):
		return cmd._unit_allowed(team, kinds.FACTORY, load(VEHICLE).Kind.TANK)
	return cmd.net.facility_count(team, kinds.RESEARCH) > 0 or cmd._staking(team, kinds.RESEARCH) or cmd._may_build(team, kinds.RESEARCH)


func _no_tent_or_digger(cmd: Variant, team: int) -> void:
	var tents: Dictionary = load(TENT)._mine(team)
	tents.next = maxf(tents.next, cmd._now() + 2.0)
	var behind: Dictionary = load(DIGGERS)._since
	if behind.has(team):
		behind[team] = cmd.economy.match_t(team)


func _forget(seat: Dictionary) -> void:
	var brain: Variant = seat.cmd.get("brain") if is_instance_valid(seat.cmd) else null
	if brain != null and brain.get("_burns") is Dictionary and brain._burns.has(seat.team):
		brain._burns[seat.team] = brain._burns[seat.team].filter(func(lost: Dictionary) -> bool: return not lost.has("fubar"))


func _over(seat: Dictionary, his: Dictionary, now: float, how: String) -> void:
	_forget(seat)
	if his.step == "holds":
		_say(seat, now, "his first tank: %s, %.0f s after his first carrier" % [how, now - his.since])
	his.step = "over"
	his.why = how


func _hands(seat: Dictionary, his: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var kinds: Dictionary = load(FACILITY).Kind
	for shed: Variant in cmd.net.facilities:
		if not _is_his(seat, shed) or shed.built or shed.hp <= 0.0 or not shed.kind in [kinds.FACTORY, kinds.RESEARCH, kinds.HELIPAD]:
			continue
		if his.hands == null:
			his.hands = _can_send(cmd, shed)
		if not his.hands:
			print("[fubarfor] an update changed how men are sent to a building: GAMBIT alone sends them")
			return
		var site: Dictionary = his.sites.get_or_add(shed.get_instance_id(), {"next": now + HIS_TURN_S, "pairs": 0})
		var work: Dictionary = cmd.game.trench.works.get(shed.site_cell, {})
		if now < site.next or site.pairs >= MOST_PAIRS or work.is_empty() or not work.get("crew", []).is_empty() \
				or cmd.game.trench.machine_on(shed.site_cell):
			continue
		if _send_pair(seat, shed, now):
			site.pairs += 1
			his.pairs += 1
			site.next = now + AGAIN_S


func _send_pair(seat: Dictionary, shed: Variant, now: float) -> bool:
	var cmd: Variant = seat.cmd
	var at: Vector3 = shed.global_position
	var crew: Variant = cmd.war._pad_crew.get(shed.get_instance_id())
	var reach := NEAR_M
	if is_instance_valid(crew) and not crew.alive().is_empty():
		reach = minf(reach, _off(crew.centre(), at) - NEARER_M)
	var near: Array = cmd._my_squads(seat.team).filter(func(squad: Variant) -> bool: return _off(squad.centre(), at) <= reach)
	near.sort_custom(func(a: Variant, b: Variant) -> bool: return _off(a.centre(), at) < _off(b.centre(), at))
	var what: String = load(FACILITY).KIND_NAME[shed.kind].to_lower()
	for squad: Variant in near:
		# GAMBIT's own way to split two men off, which leaves alone whoever has a job that can't wait.
		var pair: Variant = cmd.war._detach_party(seat.team, [squad], at, "two men of the nearest squad dig the " + what, 2, true, true)
		if pair == null:
			continue
		cmd.war._pad_crew[shed.get_instance_id()] = pair
		cmd._assign(pair, {"at": at, "task": load(COMMANDER).Task.DIG, "score": 3.0, "ref": shed})
		_say(seat, now, "nobody builds his %s at (%.0f, %.0f): two men go there from %.0f m off" % [what, at.x, at.z, _off(pair.centre(), at)])
		return true
	return false


func _new_bases(seat: Dictionary, his: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	for base: Variant in cmd.net.fobs:
		if not _is_his(seat, base):
			continue
		if his.digs == null:
			his.digs = _can_dig(cmd, base)
		if not his.digs:
			print("[fubarfor] an update changed how a new base is dug: GAMBIT alone sends men")
			return
		if base.post or base.hp <= 0.0:
			continue
		var site: Dictionary = his.sites.get(base.get_instance_id(), {})
		if base.built:
			if site.get("pairs", 0) > 0:
				_say(seat, now, "his base at (%.0f, %.0f) stands, %.0f s after it was founded" % [base.global_position.x, base.global_position.z, now - site.since])
				site.pairs = 0
			continue
		if site.is_empty():
			site = {"since": now, "next": now + HIS_TURN_S, "pairs": 0}
			his.sites[base.get_instance_id()] = site
		var work: Dictionary = cmd.game.trench.works.get(base.site_cell, {})
		if now < site.next or site.pairs >= MOST_PAIRS or work.is_empty() or not work.get("crew", []).is_empty() \
				or _digger_near(cmd, seat.team, base) or load(PURSE).hot(cmd, seat.team, base.global_position):
			continue
		if _stay(seat, base, now):
			site.pairs += 1
			his.bases += int(site.pairs == 1)
			site.next = now + AGAIN_S


## Two men of the nearest squad stay at the new base.
func _stay(seat: Dictionary, base: Variant, now: float) -> bool:
	var cmd: Variant = seat.cmd
	var at: Vector3 = base.global_position
	var crew: Variant = cmd.war.pad_crew_of(base)
	var reach := BESIDE_M
	if crew != null and not crew.alive().is_empty():
		reach = minf(reach, _off(crew.centre(), at) - NEARER_M)
	# Squads are strung out on the way: each man counts from where he is.
	var metres := INF
	var men := []
	for squad: Variant in cmd._my_squads(seat.team).filter(_may_stay.bind(seat)):
		var can: Array = squad.alive().filter(_can_go)
		can.sort_custom(func(a: Variant, b: Variant) -> bool: return _off(a.body.global_position, at) < _off(b.body.global_position, at))
		if squad.alive().size() > SMALL:
			can = can.filter(func(man: Variant) -> bool: return man != squad.leader and not (squad.has_meta(RAID) and man.body.has_rocket())).slice(0, 2)
		if can.size() >= 2 and _off(can[1].body.global_position, at) <= minf(reach, metres):
			metres = _off(can[1].body.global_position, at)
			men = can
	if men.is_empty():
		return false
	# The raid tells each man where to go.
	for man: Variant in men:
		if man.has_order():
			man.clear_order(true)
	# A squad of their own: whoever is on the way to a flag stays on GAMBIT's list for it otherwise.
	var party: Variant = cmd.war.party_of(seat.team, men, at, "%d men stay and dig the new base" % men.size())
	load(NEARBY)._crew.get_or_add(seat.team, {})[base.get_instance_id()] = [party.get_instance_id(), cmd._now()]
	cmd.war._pad_crew[base.get_instance_id()] = party
	cmd._assign(party, {"at": at, "task": load(COMMANDER).Task.DIG, "score": 3.0, "ref": base})
	_say(seat, now, "nobody digs his new base at (%.0f, %.0f): %d men stay there, from %.0f m off" % [at.x, at.z, men.size(), metres])
	return true


func _may_stay(squad: Variant, seat: Dictionary) -> bool:
	var cmd: Variant = seat.cmd
	if squad.has_meta(RAID) and squad.alive().size() < RAID_MEN or squad.medical or squad.ride_on or squad.in_contact() or MARKS.any(squad.has_meta) \
			or cmd.get("mounted") != null and cmd.mounted.holds_squad(squad) or cmd.war.force != null and cmd.war.force.coach_squad(squad):
		return false
	return not cmd.net.points.points.any(func(flag: Variant) -> bool:
		return flag.holder != seat.team and _off(flag.at, squad.centre()) <= AT_FLAG_M)


## At no gun, in no vehicle and at no other building site.
static func _can_go(man: Variant) -> bool:
	return man.body != null and man.body.on_gun == null and man.body.carrier == null and not man.suspended and not man.build_ordered


static func _digger_near(cmd: Variant, team: int, base: Variant) -> bool:
	return load(DIGGERS).own_diggers(cmd, team).any(func(digger: Variant) -> bool:
		return digger.digger != null and digger.digger._shy_t <= 0.0 and _off(digger.global_position, base.global_position) <= DIGGER_M)


static func _is_his(seat: Dictionary, what: Variant) -> bool:
	return is_instance_valid(what) and what.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(what) == seat.force)


## All that it takes to hold something back.
static func _fits(cmd: Variant, team: int) -> bool:
	return _rules(load(ARMS) if ResourceLoader.exists(ARMS) else null, {"counts": 2, "word": 1}) and load(ARMS).get("bought") is Dictionary \
		and _rules(load(TENT) if ResourceLoader.exists(TENT) else null, {"_mine": 1}) and load(TENT)._mine(team).get("next") is float \
		and ResourceLoader.exists(ARMY) and load(ARMY).get("_st") is Dictionary \
		and load(DIGGERS).get("_since") is Dictionary \
		and cmd.get("brain") != null and cmd.brain.get("_burns") is Dictionary and _rules(cmd.brain.get_script(), {"burned": 2}) \
		and cmd.get("economy") != null and cmd.economy.has_method("match_t") \
		and ["tank_cost", "income_rate", "_unit_allowed", "_staking", "_may_build", "_pic"].all(cmd.has_method) \
		and ["tech_open", "facility_count", "balance"].all(cmd.net.has_method)


## And to send men to a building.
static func _can_send(cmd: Variant, shed: Variant) -> bool:
	return cmd.war.get("_pad_crew") is Dictionary and _rules(cmd.war.get_script(), {"_detach_party": 7}) \
		and ["_my_squads", "_assign"].all(cmd.has_method) and load(COMMANDER).get("Task") is Dictionary and "site_cell" in shed \
		and cmd.game.get("trench") != null and cmd.game.trench.get("works") is Dictionary and cmd.game.trench.has_method("machine_on")


## And to have a new base dug.
static func _can_dig(cmd: Variant, base: Variant) -> bool:
	return cmd.war.get("_pad_crew") is Dictionary and _rules(cmd.war.get_script(), {"party_of": 4, "pad_crew_of": 1}) \
		and "force" in cmd.war and (cmd.war.force == null or cmd.war.force.has_method("coach_squad")) \
		and (cmd.get("mounted") == null or cmd.mounted.has_method("holds_squad")) \
		and ["_my_squads", "_assign", "_now"].all(cmd.has_method) and load(COMMANDER).get("Task") is Dictionary \
		and ["post", "built", "hp", "site_cell"].all(func(what: String) -> bool: return what in base) \
		and cmd.game.get("trench") != null and cmd.game.trench.get("works") is Dictionary and cmd.net.get("points") != null \
		and _rules(load(NEARBY) if ResourceLoader.exists(NEARBY) else null, {"keep": 4, "crew": 2}) and load(NEARBY).get("_crew") is Dictionary \
		and _rules(load(PURSE) if ResourceLoader.exists(PURSE) else null, {"hot": 3})


static func _rules(rules: Variant, called: Dictionary) -> bool:
	var has := {}
	while rules != null:
		for method: Dictionary in rules.get_script_method_list():
			has.get_or_add(String(method.name), method.args.size())
		rules = rules.get_base_script()
	return called.keys().all(func(name: String) -> bool: return has.get(name, -1) == called[name])


static func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
