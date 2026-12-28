extends RefCounted
## FUBAR moves men by air. Once a match he buys a transport helicopter. It fetches squads where they stand and flies them to
## flags that are far off and not his side's. fubarfor.gd, beside this file, runs it every second of the match, inside his
## own turn. What it remembers is in seat.lift.
##
## GAMBIT only ever has his gunship and one helipad. In a player's 2v2 of 26 December 2026 a player flew a squad to a flag
## 1200 m away three times. Set down 32 m and 97 m from it, helicopter and men were lost to a missile. Set down 224 m from
## it, with the missile men 217 m off, nothing was hit, and all twelve were on the ground 124 s after they were called.
##
## Until 0.2.10 it only took squads within 150 m of its pad. In the lab's fourth match of 27 December 2026 it stood there for
## 27 minutes, as his men come out of the bases at the front. So now it flies to them, wherever they are. Three things decide
## whether a flight is worth it, on the recordings of 13 of his matches. Eight men or more: 12 of 18 took
## their flag, with fewer 10 of 33. No flag in the middle, where both armies stand. And a way that keeps off the bases and
## flags of theirs that he knows of, for that is where their missile men stand.
##
## The men are new ones. In the field GAMBIT has a job for nearly every squad, and in the simulator there were never eight
## free men together. New ones out of one barracks took 17 flags in 31 flights by the same recordings, with 4 shot down.
##
## So he does what a player does in their own matches: a rifle squad and an AT squad, twelve men, are bought for the flight at
## a barracks beside the helipad, and get in while the helicopter stands on it. Of the 75 helipads in the recordings 39 have
## no barracks within 150 m. So the second helipad goes to a base that has one, and if there is none, one is built there.
## The twelve are his next men, not more of them: he pays for them like GAMBIT for a squad, and not when a tank or carrier
## is due. Men in the field are fetched only when no flight from the pad is to be had, or no money for its men.
##
## Buying: only in a long match, when he has his gunship, his side isn't behind on bases, and there was such a flight in the
## last five minutes. First a second helipad, as soon as the gunship is on order. Then he takes a jet that he has just paid
## for off the helipad's list and orders the transport with that money. Or a tank or carrier, if he keeps two. When the
## transport is lost, that was the only one. While he has it, GAMBIT buys no new gunship, as he only counts helicopters. So he
## gets that one here, in the same way. While he knows of anti-air, the game lets no general order a helicopter.
##
## Flying: the game's own lift does it, which its generals use for bases only. For a player's helicopter that stands on its
## pad the game lets men within 90 m walk to the door. For a general's it lifts off for them, hovers, and they climb up: two
## at a time on each of four ropes, and who isn't at a rope 24 s after they came down is sent away. So here it is kept on the
## pad for men who are that near. By the game's rule it leaves as soon as 60% of a squad are in. Here it waits up to 80 s for all of them, and then leaves
## if 60% are in. The place to set down and the way there are ours. Meanwhile nobody else gives the helicopter orders, and the
## squads have the game's own mark for those that no general may move, until the flag is his. From where they get out each man
## has an order to the flag, as in the attack on the middle one: as a squad they would stop at the first enemy in sight.
##
## While he leads your own seat he does all of this as well, also with the squad that your soldier is in: it waits for you
## as for the others. A helicopter that you fly yourself is yours until you leave its controls.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const CARDS := "res://scripts/logistics/squad_cards.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const ARMS := "res://scripts/logistics/gambit_arms.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const INTEL := "res://scripts/logistics/rts_intel.gd"
const RETREAT := "res://scripts/ai/tactical_retreat.gd"
const SETTINGS := "res://scripts/core/rts_settings.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"
const STRIKES := "user://mods/fubar/fubarfor_strikes.gd"
const PADS := "user://mods/fubar/fubarfor_pad.gd"
const FIRST_ATTACK := "user://mods/fubar/fubarfor_first_attack.gd"
const GO_IN := "user://mods/fubar/fubarfor_go_in.gd"
const SQUAD_TABLE := "user://mods/fubar/fubarfor_squad_table.gd"
## The game's own mark for a squad that no general may move.
const HELD := &"stage_hold"
## Squads with one of these are needed where they are.
const TAGS: Array[StringName] = [HELD, &"hq_guard", &"gambit_ambush", &"recon", &"op_garrison", &"wreck_crew", &"gambit_visit"]

## A match is long from this many tickets at the start.
const LONG := 300.0
## So many tanks and carriers he keeps when he gives up one for the transport.
const ARMOUR := 2
## After the game refused an order he tries again so much later.
const AGAIN_S := 30.0
## So often in a match. Each time the vehicle loses its place on the list, and what was built of it.
const REFUSALS := 2
## The squads that go: how many men at least in each, how many together, and how near to each other they stand.
const SQUAD_MEN := 3
const FEWEST := 8
const SEATS := 12
const TOGETHER_M := 60.0
## New squads wait for it so long at most.
const WAITS_S := 90.0
## Who is bought for a flight from the pad: nine men and three. After CREW_S it goes without those who aren't there yet. After
## UNPAID_S without money it goes without those who aren't paid for, or he looks for men in the field.
const CREW: Array[String] = ["rifles", "at"]
const CREW_S := 180.0
const UNPAID_S := 60.0
## A barracks this near to the helipad is beside it, and a squad this near to the barracks came out of it.
const BESIDE_M := 80.0
const DOOR_M := 40.0
## So far men walk to the door of a player's helicopter on its pad, by the game's own rule.
const ON_PAD_M := 90.0
## No enemy he knows of is so near to them.
const CALM_M := 150.0
## So many of them for each enemy he knows of within AROUND_M of the flag.
const ODDS := 3
const AROUND_M := 100.0
## No transport when there was no flight for one for so long.
const CHANCE_S := 300.0
## In the middle, neither side has more than so many times the other's way. fubarfor_middle.gd has the same number.
const HALF := 1.2
## The way keeps so far off their bases and off the other flags they hold.
const OFF_BASES_M := 215.0
const OFF_FLAGS_M := 165.0
## It sets its men down so far from the flag, and at least so far from any anti-air he knows of.
const DROP_M := 220.0
const DIRECTIONS := 16
## The place may be moved by so much, to where there is room.
const MOVED_M := 40.0
## Each enemy he knows of this near to the place counts like so many metres more of a way.
const NEAR_DROP := 150.0
const SEEN_COSTS := 100.0
const SURE := 0.3
const EDGE := 60.0
## The game ends a lift 170 s after it leaves.
const LONGEST_M := 1800.0
## What it takes: metres a second on foot and in the air, and the seconds to get in and out. It has to save this many.
const WALKS := 3.8
const FLIES := 22.0
const IN_AND_OUT_S := 70.0
const SAVES_S := 45.0
## Once it is there it waits so many seconds for all of them, and then leaves with this share. Both are the game's own numbers.
const BOARDS_S := 80.0
## What it takes to lift off and to stop over them.
const STARTS_S := 15.0
const ENOUGH := 0.6
## Whoever is this near to a flag is at it.
const AT_FLAG := 60.0
## He looks for a squad and a flag so often.
const LOOK_S := 5.0
## A flag where he lost a squad is left alone for so long, and one that a lift didn't get to.
const LOST_S := 600.0
const FAILED_S := 120.0
## The log tells what came of the men after this long at the latest.
const WATCH_S := 300.0
## Foot Soldier puts you at the controls first, also if you only want to ride along. A lift goes on if you leave them by then.
const YOURS_S := 5.0

## His seats, for paused().
var _seats := {}
## Why there are none for a seat, by its number.
var _idle := {}
## Whether the game's functions are the ones we know, or null before the first look.
var _is_known: Variant = null
## Knows the enemy's bases and anti-air, and the ways round them.
var _strikes: Object = load(STRIKES).new()
## Knows how to lead men past an enemy in sight.
var _leads: Object = load(FIRST_ATTACK).new()


func run(seat: Dictionary, now: float) -> bool:
	var cmd: Variant = seat.cmd
	_idle[seat.key] = _leaves_it(seat)
	if _idle[seat.key] != "":
		_release(seat)
		return true
	var kind := _kind(seat)
	if not seat.has("lift"):
		seat.lift = {"had": false, "pad": false, "chance": -INF, "wait": 0.0, "look": 0.0, "seen": {}, "on": {}, "yours": {}, "walks": [], "wary": {}, "known": null, "fresh": [], "crew": {}, "laid": -INF,
			"refused": 0, "lifts": 0, "taken": 0, "now": ""}
		_seats[seat.key] = seat
	var his: Dictionary = seat.lift
	var transports: Array = cmd.game.vehicles.filter(func(v: Variant) -> bool:
		return _owns(seat, v) and not v.dead and v.kind == kind and v.bay != null)
	_note_lost(seat, transports, now)
	_watch(seat, now)
	_meet(seat, transports, now)
	if transports.is_empty():
		his.crew = {}
		his.now = _buy(seat, kind, now)
	else:
		his.had = true
		if cmd.air.gunships(seat.team) == 0 and not _is_behind(seat):
			_swap(seat, cmd.pad_aircraft(seat.team), "a new gunship", now)
	for v: Variant in transports:
		if v.player:
			_leave_to_you(seat, v, now)
		else:
			his.yours.erase(v.get_instance_id())
			_steer(seat, v, now)
	return true


## Why there are none for him, or nothing.
func _leaves_it(seat: Dictionary) -> String:
	if seat.cmd.air == null:
		return "no aircraft in this match"
	# Without the part for strikes there are no known bases and no gunship to come first.
	if not seat.has("strikes"):
		return "not without his strikes"
	if not _fits(seat.cmd):
		return "an update changed how"
	return "his side has no other helicopter for men" if _kind(seat) < 0 else ""


func line(seat: Dictionary) -> String:
	if _idle.get(seat.key, "") != "":
		return "squads by air: " + _idle[seat.key]
	if not seat.has("lift"):
		return ""
	return "squads by air: %d flown, %d flags taken with them; now: %s" % [seat.lift.lifts, seat.lift.taken, seat.lift.now]


## The game saves only while it is paused, and what we claim isn't to be in there.
func paused(stopped: bool) -> void:
	for seat: Dictionary in _seats.values():
		if stopped:
			_release(seat)
		else:
			for squad: Object in _led(seat):
				squad.set_meta(HELD, true)


func give_back(seat: Dictionary) -> void:
	_release(seat)
	_seats.erase(seat.key)
	_idle.erase(seat.key)
	seat.erase("lift")


## The general of a match that ended by itself is gone, but his seat is still among these.
func _release(seat: Dictionary) -> void:
	if seat.has("lift") and is_instance_valid(seat.cmd) and seat.cmd.air != null:
		for id: int in seat.lift.seen:
			seat.cmd.air._held.erase(id)
			seat.cmd.air._looking.erase(id)
			_to_game(seat, id)
		_free(_led(seat))


## The squads that this part leads: waiting for a flight, on one, or on their way from it to the flag.
static func _led(seat: Dictionary) -> Array:
	var out := []
	for one: Dictionary in seat.lift.on.values() + seat.lift.walks:
		out.append_array(one.squads.filter(is_instance_valid))
	for one: Dictionary in seat.lift.fresh:
		if one.held and is_instance_valid(one.squad):
			out.append(one.squad)
	return out


## They are GAMBIT's again.
func _free(squads: Array) -> void:
	for squad: Variant in squads:
		if is_instance_valid(squad):
			_leads._free(squad)


static func _men(squads: Array) -> Array:
	var out := []
	for squad: Variant in squads:
		if is_instance_valid(squad):
			out.append_array(squad.alive())
	return out


## Whether the game still has what is called here, in the shape we know. Says so once if not.
func _fits(cmd: Variant) -> bool:
	if _is_known == null:
		_is_known = ResourceLoader.exists(ARMS) and _has(cmd.air, {"start_lift": 5, "lift_stage": 1, "lifting": 1, "lift_unit": 1,
				"separate_lift": 1, "gunships": 1, "idle": 1}, ["_lift", "_held", "_looking"]) \
			and _has(cmd, {"_place_facility": 4, "_order_unit": 5, "_unit_cost": 3, "_can_produce": 3, "_unit_allowed": 3, "_assign": 2, "pad_aircraft": 1,
				"general": 1, "_gate_of": 1, "_enemy_of": 1, "_lorry_hold": 1, "staking_party": 1}, ["_plan", "economy"]) \
			and _has(cmd.net, {"credit": 3, "credit_men": 3, "balance": 2, "has_men": 3, "hinds_over_pads": 2, "aircraft_unit": 1, "fob_price": 1}, ["facilities", "fobs", "points"]) \
			and _has(cmd.economy, {}, ["sheds", "shape"]) and _has(cmd.economy.sheds, {"held": 1}, []) and _has(cmd.economy.shape, {}, ["_jar"]) \
			and _has(cmd.war, {"is_picket": 2, "stuck_out": 1}, ["force"]) \
			and (cmd.war.force == null or _has(cmd.war.force, {"out_with_group": 1, "holds_section": 1, "release": 1}, []))
		if not _is_known:
			print("[fubarfor] an update changed what a transport helicopter needs: no squads by air")
	return _is_known


static func _has(what: Object, methods: Dictionary, members: Array) -> bool:
	return methods.keys().all(func(method: String) -> bool:
			return what.has_method(method) and what.get_method_argument_count(method) == methods[method]) \
		and members.all(func(member: String) -> bool: return member in what)


## The helicopter with room for men, if his gunship is another one, or -1.
func _kind(seat: Dictionary) -> int:
	var kind: int = seat.cmd.air.lift_unit(seat.team)
	if kind < 0 or seat.cmd.air.separate_lift(seat.team):
		return kind
	return -1 if _strikes.aircraft(seat.cmd, seat.team, load(VEHICLE).Kind.HIND) == kind else kind


# --- Buying ---

## Says what it does now, for the log.
func _buy(seat: Dictionary, kind: int, now: float) -> String:
	var his: Dictionary = seat.lift
	var cmd: Variant = seat.cmd
	var helipad: int = load(FACILITY).Kind.HELIPAD
	var count: Variant = cmd.net.get("rts_conquest")
	if count == null or count.start < LONG:
		return "only in matches of %d tickets and more" % LONG
	if his.had:
		return "had his transport"
	var pads := _sheds(seat, helipad)
	var flies: bool = cmd.game.vehicles.any(func(v: Variant) -> bool: return _owns(seat, v) and not v.dead and v.heli != null)
	if not flies and not pads.any(func(pad: Variant) -> bool: return Array(pad.queue).any(cmd.net.aircraft_unit)):
		return "no gunship yet"
	# With a second one that he can't remember, the match was loaded: he has had his transport, or can do without.
	if pads.size() > 1 and not his.pad or pads.size() < 2 and his.pad:
		his.had = true
		return "had his transport"
	if now >= his.look:
		his.look = now + LOOK_S
		if pads.any(func(pad: Variant) -> bool:
				return _choice(seat, pad.global_position, now, _twelve(pad.global_position)).why == "" or _choice(seat, pad.global_position, now).why == ""):
			his.chance = now
	if _is_behind(seat):
		return "behind on bases"
	if now - his.chance > CHANCE_S:
		return "no flight for a transport"
	if not cmd._unit_allowed(seat.team, helipad, kind):
		return "the game lets him order none now, for anti-air he knows of or helicopters he lost"
	if not his.pad:
		his.pad = _lay_pad(seat, helipad)
		if his.pad:
			_say(seat, now, "a second helipad, for a transport helicopter")
		return "lays out a second helipad" if his.pad else "no money or no room for a second helipad"
	if not pads.all(func(pad: Variant) -> bool: return pad.built):
		return "builds a second helipad"
	# Not before: as RED he would get a second KA-52 then (fubarfor_strikes.gd).
	if not flies:
		return "waits for his gunship"
	if his.refused >= REFUSALS:
		return "the game takes no order for a transport"
	his.had = _swap(seat, kind, "a transport", now)
	return "a transport is on order" if his.had else "a transport comes in place of his next jet, tank or carrier"


## In the rear, beside a barracks for the men who are to fly if there is one with room.
func _lay_pad(seat: Dictionary, helipad: int) -> bool:
	var cmd: Variant = seat.cmd
	return (load(PADS).bases(seat) + [null]).any(func(base: Variant) -> bool:
		return cmd._place_facility(seat.team, helipad, cmd.general(seat.team), base))


## Bases come first.
func _is_behind(seat: Dictionary) -> bool:
	var bases: Array = seat.cmd.net.fobs.filter(func(base: Variant) -> bool:
		return is_instance_valid(base) and base.team == seat.team and base.built and base.hp > 0.0)
	return bases.size() < _strikes._known_bases(seat).size()


## The buildings with something on their list that he may give up: a jet always, a tank or carrier if he keeps enough.
func _givers(seat: Dictionary) -> Array:
	var armour: Array = seat.cmd.game.vehicles.filter(func(v: Variant) -> bool:
		return _owns(seat, v) and not v.dead and not v.player and _is_armour(v.kind))
	var kinds: Dictionary = load(FACILITY).Kind
	return _sheds(seat, kinds.HELIPAD) + (_sheds(seat, kinds.FACTORY) if armour.size() >= ARMOUR else [])


static func _is_jet(kind: int) -> bool:
	return load(ARMS).word(kind) == "jet"


static func _is_armour(kind: int) -> bool:
	return load(ARMS).word(kind) in ["tank", "IFV"]


## Takes a jet, tank or carrier off its list, for its money and its crew, and orders the helicopter instead, if he has the
## difference and a pad is free. If the game doesn't take that order, what he gave up goes back on the list.
func _swap(seat: Dictionary, unit: int, what: String, now: float) -> bool:
	var his: Dictionary = seat.lift
	var cmd: Variant = seat.cmd
	var kinds: Dictionary = load(FACILITY).Kind
	if now < his.wait or his.refused >= REFUSALS or not cmd._can_produce(seat.team, kinds.HELIPAD, unit) \
			or cmd.net.hinds_over_pads(seat.team, seat.force):
		return false
	var cost: float = cmd._unit_cost(kinds.HELIPAD, unit, seat.team)
	var keeps: float = maxf(load(SETTINGS).i().ai_bank_floor, 0.0)
	for shed: Variant in _givers(seat):
		# The last one first: the first one is being built.
		for i: int in range(mini(shed.queue.size(), shed.queue_paid.size()) - 1, -1, -1):
			var gives: int = shed.queue[i]
			var paid: Vector2 = shed.queue_paid[i]
			if not (_is_armour(gives) or _is_jet(gives)) or paid.x <= 0.0 or cmd.net.balance(seat.team, seat.force) + paid.x < cost + keeps \
					or not cmd.net.has_men(seat.team, cmd.net.men_for(kinds.HELIPAD, unit) - int(maxf(paid.y, 0.0)), seat.force):
				continue
			shed.cancel_at(i)
			cmd.net.credit(seat.team, paid.x, seat.force)
			cmd.net.credit_men(seat.team, maxf(paid.y, 0.0), seat.force)
			if not cmd._order_unit(seat.team, kinds.HELIPAD, unit, 0.0, null):
				cmd._order_unit(seat.team, shed.kind, gives, 0.0, null)
				his.wait = now + AGAIN_S
				his.refused += 1
				return false
			_say(seat, now, "%s in place of his next %s: %.0f supply, and %.0f back" % [
				what, "jet" if _is_jet(gives) else load(VEHICLE).KIND_NAME[gives], cost, paid.x])
			return true
	return false


func _sheds(seat: Dictionary, kind: int) -> Array:
	return seat.cmd.net.facilities.filter(func(shed: Variant) -> bool:
		return _owns(seat, shed) and shed.kind == kind and shed.hp > 0.0)


# --- New men ---

## His men come out of the barracks a squad at a time, and GAMBIT soon has a job for each. In the field there are hardly ever
## eight whom nobody needs. So while the transport stands ready and no men are bought for it, new squads wait where they are
## until there are enough for a flight.
func _meet(seat: Dictionary, transports: Array, now: float) -> void:
	var his: Dictionary = seat.lift
	var squads: Array = seat.cmd.game.squads.filter(func(sq: Variant) -> bool: return _owns(seat, sq))
	if his.known == null:
		his.known = {}
		for squad: Object in squads:
			his.known[squad.get_instance_id()] = true
	for one: Dictionary in his.fresh.duplicate():
		if not is_instance_valid(one.squad) or one.squad.alive().is_empty() or now - one.since > (CREW_S if one.crew else WAITS_S):
			_let_go(one)
			his.fresh.erase(one)
	for squad: Object in squads:
		if not his.known.has(squad.get_instance_id()):
			his.known[squad.get_instance_id()] = true
			his.fresh.append({"squad": squad, "at": squad.centre(), "since": now, "held": false, "over": false, "asks": now,
				"crew": _is_crew(his.crew, squad)})
	var ready: Array = transports.filter(func(v: Variant) -> bool:
		return not v.player and not his.on.has(v.get_instance_id()) and not v.heli.airborne() and _is_ready(seat, v))
	var needed := _needed(seat)
	var foes := _foes(seat)
	for one: Dictionary in his.fresh:
		if one.over:
			continue
		var may: bool = not ready.is_empty() and _near(foes, one.squad.centre(), CALM_M) == 0 and (one.crew or not _is_bought(his.crew))
		if may and one.crew and one.since == now and not needed.has(one.squad.get_instance_id()) and not _is_called(seat, one.squad):
			_stay(seat, one.squad)
		var waits := may and _is_free(seat, one.squad, needed)
		if one.held and not waits:
			_let_go(one)
		elif waits and not one.held and now >= one.asks:
			one.asks = now + LOOK_S
			var go := _choice(seat, ready[0].global_position, now, [{"squads": [], "men": FEWEST, "at": one.squad.centre()}])
			if not one.crew and (go.why != "" or not _is_for(seat.cmd, one.squad, go.flag.at)):
				continue
			one.held = true
			one.squad.set_meta(HELD, true)
			_stay(seat, one.squad)


## GAMBIT has had a turn since these men came out, and may have put them in an attack already or sent them off.
static func _stay(seat: Dictionary, squad: Object) -> void:
	load(GO_IN).off_his_attack(seat.cmd, seat.team, squad)
	seat.cmd._assign(squad, {"at": squad.centre(), "task": load(COMMANDER).Task.RESERVE, "score": 99.0, "ref": null})


func _is_ready(seat: Dictionary, v: Variant) -> bool:
	return seat.cmd.air.idle(v) and _has(v.bay, {"order_aboard": 4, "release_claims": 0}, ["_pickup_dirty"]) and _has(v.heli, {"can_board": 0}, ["pad"])


func _let_go(one: Dictionary) -> void:
	if one.held:
		_free([one.squad])
	one.held = false
	one.over = true


## How many men wait for it.
static func _waiting(seat: Dictionary) -> int:
	return _men(seat.lift.fresh.filter(func(one: Dictionary) -> bool: return one.held).map(func(one: Dictionary) -> Variant: return one.squad)).size()


# --- Men from the barracks at the pad ---

## Twelve men who don't exist yet, at this place.
static func _twelve(at: Vector3) -> Array:
	return [{"squads": [], "men": SEATS, "at": at}]


## Buys the men for a flight from the pad, squad by squad, and says what it waits for. Nothing once they are there, or if
## there are to be none.
func _man(seat: Dictionary, v: Variant, now: float) -> String:
	var his: Dictionary = seat.lift
	var cmd: Variant = seat.cmd
	var crew: Dictionary = his.crew
	if crew.is_empty():
		if now < his.look:
			return his.now
		var go := _choice(seat, v.global_position, now, _twelve(v.global_position))
		if go.why != "":
			return ""
		var door: Variant = _door(seat, v, now)
		if door == null:
			return ""
		crew.merge({"door": door, "flag": go.flag, "since": now, "left": CREW.duplicate(), "due": []})
	var cards: Script = load(CARDS)
	if not is_instance_valid(crew.door) or crew.door.hp <= 0.0 or crew.flag.holder == seat.team:
		his.crew = {}
		return ""
	while not crew.left.is_empty():
		var card: int = cards.CARDS.find(crew.left[0])
		if _is_vehicle_due(seat) or not cmd._order_unit(seat.team, load(FACILITY).Kind.BARRACKS, cards.unit_of(card), _keeps(seat), crew.door):
			break
		if not _is_bought(crew):
			crew.since = now
			_say(seat, now, "men for a lift to flag %s are bought at his barracks %.0f m from the helipad" % [crew.flag.letter,
				_apart(crew.door.global_position, v.global_position)])
		crew.left.pop_front()
		crew.due.append(card)
	if crew.due.is_empty() and (crew.left.is_empty() or now - crew.since >= UNPAID_S) or now - crew.since > CREW_S:
		return ""
	return "waits for its men, %d are there" % _waiting(seat) if _is_bought(crew) else "waits for the money for its men"


## Whether at least the first of the squads for the flight is paid for.
static func _is_bought(crew: Dictionary) -> bool:
	return not crew.is_empty() and crew.left.size() < CREW.size()


## His barracks beside the helipad, or nothing. If there is none he lays one out, from money that GAMBIT keeps for nothing else.
func _door(seat: Dictionary, v: Variant, now: float) -> Variant:
	var barracks: int = load(FACILITY).Kind.BARRACKS
	var pad: Vector3 = v.heli.pad if v.heli.pad.is_finite() else v.global_position
	var near := _sheds(seat, barracks).filter(func(shed: Variant) -> bool: return _apart(shed.global_position, pad) <= BESIDE_M)
	var open := near.filter(func(shed: Variant) -> bool: return shed.built and shed.supplied())
	if not open.is_empty():
		return open[0]
	var cmd: Variant = seat.cmd
	if near.is_empty() and now - seat.lift.laid >= AGAIN_S and not _is_vehicle_due(seat) \
			and cmd.net.balance(seat.team) >= load(FACILITY).cost(barracks) + _keeps(seat):
		seat.lift.laid = now
		for base: Variant in cmd.net.fobs:
			if _owns(seat, base) and base.built and _apart(base.global_position, pad) <= BESIDE_M \
					and cmd._place_facility(seat.team, barracks, cmd.general(seat.team), base):
				_say(seat, now, "lays out a barracks beside the helipad of his transport")
				break
	return null


## Whether this new squad is one of those he bought for the flight. The game notes on each squad what it was bought as.
static func _is_crew(crew: Dictionary, squad: Object) -> bool:
	if crew.is_empty() or not is_instance_valid(crew.door) or _apart(squad.centre(), crew.door.global_position) > DOOR_M:
		return false
	var card: Variant = squad.get_meta(&"card", -1)
	if not crew.due.has(card):
		return false
	crew.due.erase(card)
	return true


## What GAMBIT keeps in the bank for a lost lorry, his next building and a base on its way.
static func _keeps(seat: Dictionary) -> float:
	var cmd: Variant = seat.cmd
	return cmd._lorry_hold(seat.team) + cmd.economy.sheds.held(seat.team) + (cmd.net.fob_price(seat.team) if cmd.staking_party(seat.team) else 0.0)


## Whether GAMBIT has set aside all of the money for his next vehicle and waits until it is in the bank.
static func _is_vehicle_due(seat: Dictionary) -> bool:
	var pot: Dictionary = seat.cmd.economy.shape._jar.get(seat.team, {})
	return pot.get("cost", 0.0) > 0.0 and pot.get("v", 0.0) >= pot.cost


# --- Flying ---

func _steer(seat: Dictionary, v: Variant, now: float) -> void:
	var his: Dictionary = seat.lift
	var air: Variant = seat.cmd.air
	var id: int = v.get_instance_id()
	his.seen[id] = true
	if his.on.has(id):
		_follow(seat, v, his.on[id], now)
		if his.on.has(id):
			return
	air._held[id] = air._now()
	air._looking[id] = Vector3.INF
	if v.heli.airborne():
		if not v.heli.has_orders():
			_fly_home(seat, v)
		his.now = "flies home"
	elif v.bay.aboard() > 0:
		v.bay.unload()
		his.now = "lets its men out at the pad"
	elif not _is_ready(seat, v):
		his.now = "isn't ready"
	else:
		var waits := _man(seat, v, now)
		if waits != "":
			his.now = waits
		elif now >= his.look:
			his.look = now + LOOK_S
			his.now = _send(seat, v, now)


func _leave_to_you(seat: Dictionary, v: Variant, now: float) -> void:
	var his: Dictionary = seat.lift
	var id: int = v.get_instance_id()
	his.now = "you fly his transport"
	if now - his.yours.get_or_add(id, now) >= YOURS_S and his.on.has(id):
		_say(seat, now, "no lift to flag %s: you fly his transport" % his.on[id].flag.letter)
		# Else those still on their way to its door would run after you.
		v.bay.release_claims()
		_free(his.on[id].squads)
		seat.cmd.air._lift.erase(id)
		his.on.erase(id)


## Says what it does now, for the log.
func _send(seat: Dictionary, v: Variant, now: float) -> String:
	var his: Dictionary = seat.lift
	var go := {"why": "no men from the pad"}
	if _is_bought(his.crew):
		var here: Array = his.fresh.filter(func(one: Dictionary) -> bool: return one.crew and one.held).map(func(one: Dictionary) -> Dictionary:
			return {"squad": one.squad, "at": one.squad.centre()})
		his.crew = {}
		if not here.is_empty():
			go = _choice(seat, v.global_position, now, _groups(here))
	if go.why != "":
		go = _choice(seat, v.global_position, now)
	if go.why == "":
		his.crew = {}
		return _begin(seat, v, go, now)
	# Nowhere to fly them to: they are not to stand about for it.
	for one: Dictionary in his.fresh:
		if one.crew:
			_let_go(one)
	return go.why if _waiting(seat) == 0 else "waits for more men, %d of %d" % [_waiting(seat), FEWEST]


## The flight that saves most time for a helicopter that stands here, or "why" there is none. With "groups" only for those,
## else for all squads that are free.
func _choice(seat: Dictionary, from: Vector3, now: float, groups := []) -> Dictionary:
	var cmd: Variant = seat.cmd
	var needed := _needed(seat)
	var squads: Array = [] if not groups.is_empty() else cmd.game.squads.filter(func(sq: Variant) -> bool:
		return _owns(seat, sq) and _is_free(seat, sq, needed))
	var foes := _foes(seat)
	var best := {"why": "no squads for it", "saves": 0.0}
	for flag: Variant in cmd.net.points.points if cmd.net.points != null else []:
		if flag.holder == seat.team or now < seat.lift.wary.get(flag.letter, 0.0) or _is_middle(cmd, seat.team, flag.at):
			continue
		var fit := squads.filter(func(sq: Variant) -> bool: return _is_for(cmd, sq, flag.at)).map(func(sq: Variant) -> Dictionary:
			return {"squad": sq, "at": sq.centre()})
		for group: Dictionary in groups + _groups(fit):
			if best.why != "":
				best.why = "no flag for it"
			if group.men < ODDS * _near(foes, flag.at, AROUND_M) or _near(foes, group.at, CALM_M) > 0:
				continue
			# Even straight there it has to be worth it, before he looks for a place.
			if _saves(group.at, from, flag.at, _apart(group.at, flag.at) - DROP_M) < maxf(SAVES_S, best.saves):
				continue
			if _strikes._is_closed(seat, from, [group.at] as Array[Vector3]):
				continue
			var drop := _drop(seat, group.at, flag, foes)
			if drop.is_empty():
				continue
			var saves := _saves(group.at, from, flag.at, drop.length)
			if saves >= SAVES_S and saves > best.saves:
				best = {"why": "", "squads": group.squads, "from": group.at, "flag": flag, "at": drop.at, "way": drop.way, "saves": saves}
	return best


## The squads that hold his bases, or take a lost one back: GAMBIT's book of them, and what fubarfor_home.gd adds to it.
static func _needed(seat: Dictionary) -> Array:
	var own: Variant = seat.get("bases", {}).get("own")
	if own == null:
		return []
	var out: Array = own.held()
	for base: Dictionary in own.homes.values():
		out.append_array(base.sqs + [base.watch])
	return out


## Whether his headquarters is attacked and whoever stands here is to help.
static func _is_called(seat: Dictionary, sq: Object) -> bool:
	var own: Variant = seat.get("bases", {}).get("own")
	return own != null and own.siege.reaches(sq.centre())


func _is_free(seat: Dictionary, squad: Variant, needed: Array) -> bool:
	return not needed.has(squad.get_instance_id()) and _may_fly(seat, squad) and not _is_called(seat, squad)


## Of these, each a "squad" and where it is "at", those that are near each other and fit in together: the "squads", how many
## "men", and "at" where.
static func _groups(ones: Array) -> Array:
	var out := []
	for first: Dictionary in ones:
		var near := ones.filter(func(one: Dictionary) -> bool: return _apart(one.at, first.at) <= TOGETHER_M)
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _apart(a.at, first.at) < _apart(b.at, first.at))
		var go := []
		var men := 0
		var middle := Vector3.ZERO
		for one: Dictionary in near:
			var more: int = one.squad.alive().size()
			if men + more <= SEATS:
				go.append(one.squad)
				men += more
				middle += one.at * more
		if men >= FEWEST:
			out.append({"squads": go, "men": men, "at": middle / men})
	return out


static func _is_middle(cmd: Variant, team: int, at: Vector3) -> bool:
	var ways := [_apart(cmd._gate_of(team), at), _apart(cmd._gate_of(cmd._enemy_of(team)), at)]
	return ways.max() <= ways.min() * HALF


## A squad that nobody needs where it is: no guard, in no attack, not fighting, and with all its men free. Your soldier is
## out of action to the game, and counts as free.
func _may_fly(seat: Dictionary, sq: Variant) -> bool:
	var cmd: Variant = seat.cmd
	var force: Variant = cmd.war.force
	var men: Array = sq.alive()
	var tasks: Dictionary = load(COMMANDER).Task
	return men.size() >= SQUAD_MEN and men.size() <= SEATS and not sq.player and not sq.medical \
		and not TAGS.any(func(tag: StringName) -> bool: return sq.has_meta(tag) and not (tag == HELD and _waits(seat, sq))) \
		and cmd._plan.get(sq.get_instance_id(), {}).get("task", tasks.RESERVE) in [tasks.RESERVE, tasks.MUSTER, tasks.CAPTURE] \
		and not sq.in_contact() and not load(RETREAT).retreating(sq) and not cmd.air.lifting(sq) \
		and not cmd.war.is_picket(seat.team, sq) and not cmd.war.stuck_out(sq) and not load(SQUAD_TABLE).is_for_the_road(cmd, seat.team, sq) \
		and (force == null or not force.out_with_group(sq) and not force.holds_section(sq)) \
		and men.all(func(man: Variant) -> bool:
			return man.body.carrier == null and man.body.on_gun == null and not man.direct_on \
				and (not man.suspended or cmd.name == &"RtsSeat_you"))


static func _waits(seat: Dictionary, squad: Object) -> bool:
	return seat.lift.fresh.any(func(one: Dictionary) -> bool: return one.held and is_same(one.squad, squad))


## One that is on its way to a flag already flies to that one only.
func _is_for(cmd: Variant, sq: Variant, flag: Vector3) -> bool:
	var plan: Dictionary = cmd._plan.get(sq.get_instance_id(), {})
	return plan.get("task", -1) != load(COMMANDER).Task.CAPTURE or _apart(plan.at, flag) <= AT_FLAG


## How many seconds sooner they are at the flag than on foot, when the helicopter comes from here and then flies so far.
static func _saves(men: Vector3, from: Vector3, flag: Vector3, flies: float) -> float:
	return _apart(men, flag) / WALKS - (_apart(from, men) + flies) / FLIES - IN_AND_OUT_S - DROP_M / WALKS


## Where it sets its men down: "at", the "way" there and its "length". Empty if there is no such place.
func _drop(seat: Dictionary, from: Vector3, to: Variant, foes: Array) -> Dictionary:
	var flag: Vector3 = to.at
	var flak: Array = _strikes._anti_air(seat)
	var theirs := _theirs(seat, from, to)
	var half: float = seat.cmd.game.arena.half - EDGE
	var best := {}
	var least := INF
	for i in DIRECTIONS:
		var at := flag + Vector3(DROP_M, 0.0, 0.0).rotated(Vector3.UP, TAU * i / DIRECTIONS)
		if maxf(absf(at.x), absf(at.z)) > half:
			continue
		at = seat.cmd.war.force._free_vehicle(at) if seat.cmd.war.force != null else at
		if absf(_apart(at, flag) - DROP_M) > MOVED_M \
				or flak.any(func(one: Array) -> bool: return _apart(at, one[0]) < maxf(one[1], DROP_M)):
			continue
		var way: Array[Vector3] = _strikes._way(seat, from, at, func(one: Array[Vector3]) -> float:
			return INF if _strikes._is_closed(seat, from, one) or _is_over(from, one, theirs) else 0.0)
		if way.is_empty():
			continue
		var length: float = _strikes._length(from, way)
		var cost := length + SEEN_COSTS * _near(foes, at, NEAR_DROP)
		if length <= LONGEST_M and cost < least:
			least = cost
			best = {"at": at, "way": way, "length": length}
	return best


## What the way keeps off besides known anti-air, and how far: their bases and the other flags they hold. Not what the men
## stand beside already.
func _theirs(seat: Dictionary, from: Vector3, to: Variant) -> Array:
	var out: Array = _strikes._known_bases(seat).map(func(base: Variant) -> Array: return [base.global_position, OFF_BASES_M])
	for flag: Variant in seat.cmd.net.points.points:
		if flag != to and flag.holder >= 0 and flag.holder != seat.team:
			out.append([flag.at, OFF_FLAGS_M])
	return out.filter(func(one: Array) -> bool: return _apart(from, one[0]) > one[1])


func _is_over(from: Vector3, way: Array[Vector3], places: Array) -> bool:
	return places.any(func(one: Array) -> bool: return _strikes._passes(from, way, one[0]) <= one[1])


func _begin(seat: Dictionary, v: Variant, go: Dictionary, now: float) -> String:
	var his: Dictionary = seat.lift
	var cmd: Variant = seat.cmd
	var air: Variant = cmd.air
	var id: int = v.get_instance_id()
	for squad: Object in go.squads:
		if _waits(seat, squad):
			continue
		squad.set_meta(HELD, true)
		load(GO_IN).off_his_attack(cmd, seat.team, squad)
		# With the flag as its order the squad would walk off while it gets in.
		cmd._assign(squad, {"at": go.from, "task": load(COMMANDER).Task.RESERVE, "score": 99.0, "ref": null})
	# fubarfor_bases.gd has this list until its next turn, and may call whoever waits.
	for one: Dictionary in his.fresh:
		one.held = one.held and not go.squads.has(one.squad)
	his.fresh = his.fresh.filter(func(one: Dictionary) -> bool: return not go.squads.has(one.squad))
	# The game's lift knows one squad. The others get in and out with it.
	if not air.start_lift(seat.team, v, go.squads[0], go.flag.at, go.at) \
			or not air._lift.get(id, {}).has_all(["wp", "drop", "roof", "team", "since", "started"]):
		air._lift.erase(id)
		_free(go.squads)
		his.wary[go.flag.letter] = now + FAILED_S
		return "may not fly"
	# The game would fly its own way, and to a roof beside the flag if there is one.
	air._lift[id].merge({"wp": go.way[0], "drop": go.at, "roof": false}, true)
	air._looking.erase(id)
	var men := _men(go.squads).size()
	his.on[id] = {"squads": go.squads, "from": go.from, "flag": go.flag, "at": go.at, "way": go.way, "full": false, "flew": false, "out": false, "men": men,
		"until": air._now() + BOARDS_S + STARTS_S + _apart(v.global_position, go.from) / FLIES}
	_board(seat, v, his.on[id])
	_say(seat, now, "a lift to flag %s: %d men in %d squads get in at (%.0f, %.0f), %.0f m from his transport. Drop at (%.0f, %.0f), %.0f m from the flag, about %.0f s sooner than on foot" % [
		go.flag.letter, men, go.squads.size(), go.from.x, go.from.z, _apart(v.global_position, go.from), go.at.x, go.at.z,
		_apart(go.at, go.flag.at), go.saves])
	return "men get in"


## Until it leaves, the lift is entered for no side: so the game passes it by, and the men are called from here.
func _board(seat: Dictionary, v: Variant, flight: Dictionary) -> void:
	if flight.full:
		return
	var clock: float = seat.cmd.air._now()
	var lift: Dictionary = seat.cmd.air._lift[v.get_instance_id()]
	for squad: Variant in flight.squads.duplicate():
		if is_instance_valid(squad) and _is_called(seat, squad) and squad.alive().all(func(man: Variant) -> bool: return man.body.carrier == null):
			flight.squads.erase(squad)
			_free([squad])
	if v.heli.airborne() and _apart(v.global_position, flight.from) > CALM_M and _strikes._is_closed(seat, v.global_position, [flight.from] as Array[Vector3]):
		flight.until = -INF
	var men := _men(flight.squads)
	var outside := men.filter(func(man: Variant) -> bool: return man.body.carrier == null)
	# Told to get in, they are fetched where they stand. Damaged in the air, the game ends the lift.
	if not outside.is_empty() and clock <= flight.until and not v.heli.damaged():
		lift.team = -1
		for man: Variant in outside:
			v.bay.order_aboard(man.body)
		# The game would now send it up to fetch them. Kept down, it lets everybody in who comes to its door.
		if v.heli.can_board() and men.all(func(man: Variant) -> bool: return _apart(man.body.global_position, v.global_position) <= ON_PAD_M):
			v.bay._pickup_dirty = false
		return
	flight.full = true
	lift.team = seat.team
	lift.started = clock
	# With too few in it, the game finds that its time is up, and calls it off.
	lift.since = clock if v.bay.aboard() > 0 and v.bay.aboard() >= ceili(men.size() * ENOUGH) else -INF


static func _to_game(seat: Dictionary, id: int) -> void:
	if seat.cmd.air._lift.has(id):
		seat.cmd.air._lift[id].team = seat.team


func _follow(seat: Dictionary, v: Variant, flight: Dictionary, now: float) -> void:
	var his: Dictionary = seat.lift
	var air: Variant = seat.cmd.air
	var id: int = v.get_instance_id()
	var stages: Array = air.LIFT_NAME
	var stage: int = air.lift_stage(v)
	var is_at: String = stages[stage] if stage >= 0 else ""
	if is_at == "COLLECT":
		his.now = "men get in"
		_board(seat, v, flight)
		return
	if is_at == "RUN":
		his.now = "flies to flag %s" % flight.flag.letter
		if not flight.flew:
			flight.flew = true
			_say(seat, now, "his transport leaves for flag %s with %d of %d men" % [flight.flag.letter, v.bay.aboard(), flight.men])
			flight.men = v.bay.aboard()
		var left: Array[Vector3] = flight.way.slice(mini(int(air._lift[id].leg), flight.way.size() - 1))
		if _strikes._is_closed(seat, v.global_position, left):
			air._lift.erase(id)
			his.on.erase(id)
			his.wary[flight.flag.letter] = now + FAILED_S
			v.cancel_orders()
			_free(flight.squads)
			_say(seat, now, "his transport turns back with its men, %.0f m before flag %s: anti-air on its way" % [
				_apart(v.global_position, flight.flag.at), flight.flag.letter])
		return
	if is_at == "DROP":
		his.now = "sets its men down"
		if not flight.out:
			flight.out = true
			flight.at = v.global_position
		return
	# Over: the men are out, or they never got in. After 170 s the game lets them out wherever it is.
	if v.bay.rope_active():
		return
	his.on.erase(id)
	if not flight.flew or v.bay.aboard() >= flight.men:
		if flight.flew:
			v.cancel_orders()
		_free(flight.squads)
		his.wary[flight.flag.letter] = now + FAILED_S
		_say(seat, now, "no lift to flag %s: %s" % [flight.flag.letter,
			"its men come back with it" if flight.flew else "too few of the men got in"])
		return
	_set_down(seat, v, flight, now)


## The game now sends the helicopter at an enemy near the flag. But it is to fetch the next squads.
func _set_down(seat: Dictionary, v: Variant, flight: Dictionary, now: float) -> void:
	v.cancel_orders()
	_fly_home(seat, v)
	seat.lift.lifts += 1
	if _men(flight.squads).is_empty():
		return
	seat.lift.walks.append({"squads": flight.squads, "flag": flight.flag, "men": flight.men, "since": now})
	_say(seat, now, "the %d men for flag %s are out, %.0f m from it" % [flight.men, flight.flag.letter, _apart(flight.at, flight.flag.at)])


## Clear of the anti-air he knows of, if there is such a way. At a turn it looks again.
func _fly_home(seat: Dictionary, v: Variant) -> void:
	v.order_to(_strikes._way_home(seat, v.global_position, v.heli.pad)[0])


func _note_lost(seat: Dictionary, transports: Array, now: float) -> void:
	var his: Dictionary = seat.lift
	var alive := transports.map(func(v: Variant) -> int: return v.get_instance_id())
	for id: int in his.seen.keys().filter(func(one: int) -> bool: return not alive.has(one)):
		his.seen.erase(id)
		_to_game(seat, id)
		var flight: Dictionary = his.on.get(id, {})
		his.on.erase(id)
		if not flight.is_empty():
			_free(flight.squads)
			his.wary[flight.flag.letter] = now + LOST_S
		_say(seat, now, "his transport is lost%s. He buys no other in this match" % (
			"" if flight.is_empty() else ", on its lift of %d men to flag %s" % [flight.men, flight.flag.letter]))


## Leads the men who were set down to the flag, and says what came of them.
func _watch(seat: Dictionary, now: float) -> void:
	var his: Dictionary = seat.lift
	for walk: Dictionary in his.walks.duplicate():
		var squads: Array = walk.squads.filter(func(sq: Variant) -> bool: return is_instance_valid(sq) and not sq.alive().is_empty())
		var men := _men(squads).size()
		var took: float = now - walk.since
		var said := ""
		if walk.flag.holder == seat.team:
			his.taken += 1
			said = "flag %s is his side's, %.0f s after the men were set down, %d of %d alive" % [walk.flag.letter, took, men, walk.men]
		elif men == 0:
			his.wary[walk.flag.letter] = now + LOST_S
			said = "the %d men flown to flag %s are dead, %.0f s after they were set down" % [walk.men, walk.flag.letter, took]
		elif took >= WATCH_S:
			said = "the men flown to flag %s haven't taken it in %.0f s: %d of %d alive, %.0f m from it" % [walk.flag.letter, took, men,
				walk.men, _apart(squads[0].centre(), walk.flag.at)]
		if said != "":
			his.walks.erase(walk)
			_free(walk.squads)
			_say(seat, now, said)
			continue
		for i in squads.size():
			_leads._send(seat.cmd, squads[i], walk.flag.at + _leads._in_ring(i, 4.0), "CAPTURE", false)


# --- What he knows ---

## Where the enemies are that he knows of and is sure enough about.
func _foes(seat: Dictionary) -> Array:
	var clock: float = seat.cmd.air.task()._now()
	return seat.cmd.brain.intel._rec.get(seat.team, {}).values().filter(func(foe: Dictionary) -> bool:
		return load(INTEL).conf_of(foe, clock) >= SURE).map(func(foe: Dictionary) -> Vector3: return foe.pos)


func _near(places: Array, at: Vector3, reach: float) -> int:
	return places.filter(func(place: Vector3) -> bool: return _apart(place, at) <= reach).size()


static func _apart(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
