extends RefCounted
## FUBAR's helicopter, and his defence against yours. fubarfor.gd, beside this file, runs it
## every second of the match, inside his own turn. What it remembers is in seat.air.
##
## - His first tank or carrier (see _first_vehicle).
## - Then his first helicopter, from his second base on, when fubarfor_strikes.gd knows a way to an enemy
##   base (see _may_be_early). In 17 recordings bot sides had their first at 29:34 in the middle, if at
##   all. When it came before any vehicle, one of him had none until 22:25, and it was no earlier.
## - Once his strikes have paid: a lost one is replaced before the next tank, and a second one joins the
##   first (see _which_early). Two are the most he gets that way.
## - The next ones: the game saves up for one only on a side with two or more generals. Alone, he
##   buys one from what is left over, and his next vehicle always takes that. So after his first
##   tank, what he puts aside for his next vehicle goes to a helicopter first. While he has one, even that
##   has to wait until his strikes have paid, and so do a second helipad (see _may_join) and what the game
##   orders for one that stands empty (see _hold_second).
## - Missile teams: the game buys them once it has seen an aircraft, and they walk off with the
##   army. So he buys one for his headquarters, one for his base nearest the enemy and one for his
##   helipad, in that order, and they stay there. In the recordings 37 of 46 visits by helicopters
##   went to one of the two bases nearest the enemy, and one to a helipad. The game itself puts one
##   missile man at each starting base, and he replaces that man first. One alone isn't enough: in
##   the recordings one shot down 2 of 6 helicopters that came near, and two or more hit all 4.
## - An anti-air vehicle when fubarfor_antiair.gd wants one, unless he is saving for a helicopter.
##
## No team is bought while his trucks stand (see _trucks_short).
## New bases, trucks and soldiers he badly needs come before all of this (see _urgent_first). A
## vehicle he has saved up for, which he then also gets, comes before all but the team at his
## headquarters (see _vehicle_first).
## It moves three of his settings, BANK, PAD and POOL, and the date in the pot for his next vehicle.

const ROSTER := "res://scripts/logistics/general_roster.gd"
const SETTINGS := "res://scripts/core/rts_settings.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const CARDS := "res://scripts/logistics/squad_cards.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
const VEHICLE := "res://scripts/vehicles/vehicle.gd"
const FACTION := "res://scripts/core/faction.gd"
const DIGGERS := "res://scripts/logistics/rts_digger.gd"
const ARMY_CAP := "res://scripts/logistics/army_cap.gd"
const ADAPT := "res://scripts/logistics/general_adapt.gd"
const ESTIMATOR := "res://scripts/logistics/rts_estimator.gd"
const FRONT_PLAN := "res://scripts/logistics/rts_front_plan.gd"
const SITES := "user://mods/fubar/fubarfor_sites.gd"

## The supply he never spends, and the match second he wants his helipad by.
const BANK := "ai_bank_floor"
const PAD := "ai_helipad_by"
const NEVER := 36000.0
## With more than this share of his pool of men there, his soldiers may spend half of BANK as well. His
## is a half. In three matches his pool was fuller than that for 99% of the time or more, and quite full
## for 18% to 63% of it. Until 23 December they got nothing of what he saved. In 24 simulated matches against
## DEM he then had 54 fighters at 15:00 and 49 at 20:00. With half of it for them, and the times below for his
## missile teams, he had 19 and 25 more, and his helicopter came some 70 s later. Only what he saves for the
## team at his headquarters they still leave him while that is urgent (see _men_wait). No pool is ever twice full.
const POOL := "ai_pool_spend"
const NEVER_FULL := 2.0

## When he starts saving for the team at his headquarters, unless he knows of an enemy helicopter
## or helipad earlier. With all he bought in a match on 22 December he would have ordered it at 7:30
## to 7:45. A side needs some 2,050 supply for its first helicopter, so it can have one at 5:30 to
## 7:00 if it buys nothing else, and at about 8:00 with a barracks and one squad. With two starting
## bases, both sides have twice the supply.
const FIRST_TEAM_AT := 240.0
## From here on that team comes before all but a new base, trucks and his last few men, until it stands
## there. The same as soon as he knows of an enemy helicopter or helipad. Only one missile of a side
## flies at a helicopter at a time, and about half of them hit. A second man fires while the first
## loads. In the recordings a headquarters with one was gone 9 and 12 s after a helicopter came near,
## at 10:42 the earliest, and one with three held. His second man used to come at 13:06 to 22:02.
## Against a person that is also before his first vehicle (see _aircraft_early).
const TEAM_DUE_AT := 450.0
## Against bots no team comes before these times, unless he knows of an enemy helicopter or helipad: first the
## one for his headquarters, then those for his front base and his helipad. In the recordings seven sides led
## by bots had an attack helicopter, the first at 21:49. Another FUBAR had his at 14:30 at the earliest and at
## 16:40 in the middle, in simulated matches. The first team used to come at 12:04 in the middle, and from 10:00
## to 15:00 the teams took 540 supply and squads got 236. DEM in his place spent 1,015 on squads.
const BOTS_MAIN_AT := 900.0
const BOTS_REST_AT := 1260.0
## All he earns in this time would buy it twice. If it isn't ordered by then, something keeps him from it,
## and for REBUY_S everything else goes on.
const DUE_S := 180.0
## The share of his own income he saves. The game puts the same share aside for his vehicle, but on a side with two
## generals it goes by what both earn. Until 26 December he did so too, and that was more than all he earned himself.
const SHARE := 0.6
## His part of what the side earns goes by the loads of this time. The game's own number goes by 90 s, but a base with one
## truck gets a load every two minutes or so, and he would have all of it one minute and nothing the next.
const LOADS_S := 180.0
## After ordering anti-air he waits this long before ordering more, so losses don't drain him.
const REBUY_S := 120.0
## While his trucks stand at a closed road, or he has fewer of them than bases, he buys no missile team and
## saves for none, unless he has seen an enemy helicopter. A helipad alone doesn't count here: on 25 December
## he knew of one that never had a helicopter, and paid 376 of his last 461 for a team when his trucks had stood
## for 3:44. In 64 simulated matches against GAMBIT 26 of 38 teams were
## bought while they stood, on the road to three of his bases or more, and in the middle they stood for another
## 4.8 minutes. The longest stop was about this long. Then he buys one anyway: something else may be wrong.
const TRUCKS_FIRST_S := 600.0
## The same for the team at his front base, where more of them die.
const FRONT_REBUY_S := 300.0
## The longest he keeps his money together for one vehicle, and the longest a full pot goes before
## the anti-air that can wait. Both count from when he has the army for it. At 6.6 supply a second,
## which he had in the match this was measured in, 300 s bring some 2,000, and a tank costs 1,263.
const HOLD_S := 300.0
## He does that from this many places in use, or from half of what he may have if that is less.
## Before that, men win him more than a vehicle. In that match both ECHELONs had 45 or 46 places in
## use when they bought their first vehicle, and he had 66 and 101 when his money got away. An
## earlier vehicle stays the game's business: it has sold him one at 28 men. Until then a full pot
## doesn't stop him buying men either.
const ARMY_FIRST := 45.0
## His army shrinks when he has a tenth fewer fighting men than SHRINK_S before, and at least this many. Then, and
## while he holds fewer flags than an enemy, squads come before the money for his next vehicle, for SQUADS_LEAST_S
## at least: what the pot says beyond the bank is gone after the first second. In a match against GAMBIT on 25
## December it said 1,263 of 1,263 for his last five minutes, with 225 to 983 in the bank. He lost 30 men in them
## and got 5.
const SHRINK_S := 180.0
const SHRINK_MEN := 5
const SQUADS_LEAST_S := 60.0
## The game's cards for riflemen, a machine gun and rockets. It orders one of these three.
const SQUAD_CARDS := 3
## He saves for no helicopter with fewer bases than this, his headquarters included.
const BASES_FIRST := 3
## For his first one these are enough. The base on rich ground doesn't count.
const BASES_EARLY := 2
## He keeps the money for his first tank or carrier together from this many fighting men on, or from this
## second of the match. Before that he needs the men more. In four matches he had 30 only at 12:07 to 25:18.
const VEHICLE_MEN := 30
const VEHICLE_AT := 450.0
## What it costs, until his factory stands and the game says which one.
const VEHICLE_PRICE := 800.0
## The game looks at that pot every few seconds.
const NO_POT_S := 10.0
## While he saves for his first, there may be no way to an enemy base for so long before he gives the
## money back: one missile man who walks by would cost him all he has saved.
const SHUT_S := 60.0
## A second one flies beside the first only when the strikes have destroyed this many bases more than
## they have cost helicopters.
const SECOND_PAYS := 2
## How long the game takes him to have just lost two, and what marks these two as not real (see _hold_second).
const MARK_S := 5.0
const MARK := "fubar"
## The longest he saves for one helicopter, in case something keeps him from ever buying it.
const TURN_S := 1200.0
## With a helipad there or going up, and half the price saved, he gets this much more. On 23 December the 20
## minutes were over when his helipad had stood for 18 seconds and he was 128 of 1,459 short. The money went
## elsewhere at once, and his helicopter came more than four minutes later.
const PAD_S := 300.0
## After this long, the log says what he still waits for.
const LONG_S := 300.0
## How far from the middle of the base or helipad a team stands, in metres, and how far a team's
## or a man's place may move before he is sent to it again.
const POST_RADIUS := 12.0
const POST_STEP := 3.0
## A gun, bunker or tower that one of a team has been called to is no further from his post than this.
const CALLED_NEAR := 60.0

const TEAM := "a missile team"
const HELICOPTER := "a helicopter"
## The helicopters that come before his next vehicle, by what the log calls them.
const FIRST := "his first helicopter"
const NEXT := "his next helicopter"
const SECOND := "a second helicopter"

## The game's tag on the three guards it raises at a starting base, one of them with missiles, and
## how far from its middle they are at most.
const GUARDS := &"hq_guard"
const GUARDS_NEAR := 30.0


## The loads heard of lately (see _hear_loads), what each of his sides had earned by then, and the match second he ran last.
var _loads := []
var _known := {}
var _clock := 0.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("air"):
		_start(seat, now)
	# With one general for the whole side all of it is his, and there is nothing to hear.
	if seat.force >= 0:
		_hear_loads(seat, now)
	_unmark(seat)
	seat.air.tank = seat.air.tank or seat.cmd._tanks(seat.team) > 0
	seat.air.flew = seat.air.flew or _helicopters(seat) > 0
	seat.air.seen = seat.air.seen or _knows_of_helicopter(seat)
	seat.air.flies = seat.air.flies or _knows_of_aircraft(seat)
	seat.air.short = _trucks_short(seat, now)
	_no_hinds(seat, now)
	var first := _first_vehicle(seat, now)
	_note_room(seat)
	_post_teams(seat, now)
	_cancel_extra(seat, now)
	var turn := _helicopter_turn(seat, now)
	_date_helipad(seat, turn)
	_count_answers(seat)
	_count_lent(seat)
	var wanted := _anti_air_wanted(seat, turn, now)
	if first and (seat.air.can_wait or not _aircraft_early(seat)):
		wanted.clear()
	_squads_first(seat, now)
	_count_real_money(seat)
	if _vehicle_first(seat, turn, now) and not seat.air.flies:
		# The team at his headquarters is there for a helicopter in the first ten minutes.
		wanted = wanted.filter(func(one: Array) -> bool: return one[0] == TEAM and not seat.air.can_wait)
	if turn:
		wanted.append([HELICOPTER, load(FACILITY).Kind.HELIPAD, _aircraft(seat)])
	_note_due(seat, now)
	# While that team is due, it is the first one in there, and he saves for no other.
	if seat.air.early != "" and not seat.air.due:
		_build_helipad(seat, now)
	var for_vehicle := _save_for_vehicle(seat, now) if first else 0.0
	var kept := maxf(_save_for(seat, wanted, now), for_vehicle)
	_set_dial(seat, BANK, seat.floor + kept if kept > 0.0 else null)
	_set_dial(seat, POOL, NEVER_FULL if kept > 0.0 and _men_wait(seat) else null)
	seat.air.saved = kept
	seat.air.bank = seat.cmd.net.balance(seat.team)
	_hold_second(seat, now)
	return true


func line(seat: Dictionary) -> String:
	var air: Dictionary = seat.get("air", {})
	if air.is_empty() or (air.posts == 0 and air.goal == "" and not air.holding and air.vehicle == 0.0 and air.extra == 0 \
			and air.lent == 0.0):
		return ""
	var out := "missile teams at %d of %d posts" % [air.posts - air.open, air.posts]
	if air.extra > 0:
		out += ", %d extra orders for teams cancelled" % air.extra
	if air.due:
		out += ", the one at his headquarters comes first" + (", after a base or his last men" if air.waits else "")
	if air.kept:
		out += ", none for his headquarters while his trucks stand"
	if not air.had_vehicle and air.vehicle > 0.0:
		out += ", keeps %.0f for his first vehicle" % air.vehicle if air.no_pot <= NO_POT_S \
			else ", keeps nothing for his first vehicle, as the game can make none"
	if air.why != "":
		out += ", not yet %s: %s" % [air.whose, air.why]
	if seat.force >= 0 and seat.cmd.economy.shape.seats(seat.team) > 1:
		out += ", earns %.1f of his side's %.1f a second" % [own_income(seat), seat.cmd.income_rate(seat.team)]
	if air.goal != "":
		out += ", %.0f of %.0f saved for %s" % [air.pot, air.most, air.goal]
		var time: float = air.at - air.since
		if air.goal.contains(HELICOPTER) and time >= LONG_S:
			out += " in %d:%02d, waits for %s" % [int(time) / 60, int(time) % 60, _waits_for(seat)]
	if air.lent > 0.0:
		out += ", squads have spent %.0f of his savings" % air.lent
	if air.squads_s > 0.0:
		out += ", squads before his next vehicle for %.0f s" % air.squads_s
	if air.holding:
		out += ", holds for a %s since %.0f s" % [_pot_for(seat), air.held]
	return out


## What he had saved when a match was saved is still in BANK. seat.floor is what that is normally.
## A helipad then says that he has had his first helicopter, unless PAD says that he is still at it.
## Or he would buy one before his first tank again after each load, also when it was shot down.
func _start(seat: Dictionary, now: float) -> void:
	var sheet: Dictionary = load(ROSTER)._sheet[seat.key]
	var bank: float = sheet.get(BANK, seat.floor)
	var saved := maxf(bank - seat.floor, 0.0)
	var had_first: bool = sheet.get(PAD, 0.0) != NEVER \
		and seat.cmd.net.facility_count(seat.team, load(FACILITY).Kind.HELIPAD) > 0
	seat.air = {"pot": saved, "left": saved, "answers": seat.cmd.answers.get(seat.team, 0), "bank": 0.0,
		"vehicle": saved, "vehicle_since": now if saved > 0.0 else -1.0, "had_vehicle": false, "had_factory": false,
		"no_pot": 0.0, "most": 0.0, "goal": "", "at": now, "tank": false, "owed": saved > 0.0,
		"since": now, "after": 0, "next_buy": 0.0, "next_front": 0.0, "front_due": false,
		"posts": 0, "open": 0, "extra": 0, "for_front": false,
		"can_wait": false, "main_open": false, "short": false, "short_since": -1.0, "kept": false, "said": -1.0, "due": false, "due_s": 0.0, "next_due": 0.0, "waits": false,
		"flies": false, "seen": false, "refused_s": 0.0, "passed": 0.0, "bought": 0, "full_at": -1.0, "held": 0.0, "holding": false,
		"saved": 0.0, "queued": 0.0, "lent": 0.0, "no_second": false,
		"army": [], "squads_first": false, "squads_since": 0.0, "squads_s": 0.0,
		"easing": false, "flew": had_first, "early": "", "early_after": 0, "open_at": -INF, "whose": "", "why": ""}


## Null puts it back to what it was.
##
## DEM corrects some of his own dials every 20 s, starting from the number he first found there, and never
## goes past what the game's settings page allows: 1.0 for POOL. For that one turn a full pool would let his
## men at the savings. A dial that says yes or no is left alone there, so for these he finds a no.
func _set_dial(seat: Dictionary, dial: String, value: Variant) -> void:
	var sheet: Dictionary = load(ROSTER)._sheet[seat.key]
	if value == null:
		value = seat.entry.dials.get(dial)
	if value == null:
		sheet.erase(dial)
	else:
		sheet[dial] = value
	var corrects: Dictionary = load(ADAPT)._st.get(seat.team, {})
	if corrects.has("base"):
		corrects.base[dial] = false


## DEM corrects them again when the seat goes back to him.
func give_back(seat: Dictionary) -> void:
	for dial: String in [BANK, PAD, POOL]:
		load(ADAPT)._st.get(seat.team, {}).get("base", {}).erase(dial)
	_unmark(seat)


# --- Saving up ---

## Buys the first of `wanted` ([what, building, unit] each) that he can pay for, and saves for the
## rest. Returns how much of the bank to keep for that.
##
## The game puts 60% of his income aside for his next vehicle, in a pot of its own. While he saves
## here, that goes into this pot instead, so he puts no more aside than before.
##
## What is in that pot already moves over at once, unless his men may spend it (shape.free_men, on a
## side with more generals). There it is only a number, but what he saves here is kept from them. So
## it moves over second by second, and squads get what comes in faster than that. All at once would
## stop them until the team is paid for. He does that only when he knows of an enemy helicopter or
## helipad.
func _save_for(seat: Dictionary, wanted: Array, now: float) -> float:
	var cmd: Variant = seat.cmd
	var air: Dictionary = seat.air
	var game_pot: Dictionary = cmd.economy.shape._jar.get(seat.team, {})
	var passed := clampf(now - air.at, 0.0, 5.0)
	air.at = now
	air.passed = passed
	air.goal = ""
	if wanted.is_empty():
		_set_pot(air, game_pot, 0.0)
		# With a full pot the game stops before it looks for a new base or a barracks further forward.
		if not game_pot.is_empty() and game_pot.v >= game_pot.cost - 0.5:
			_urgent_first(seat)
		return 0.0
	air.waits = _urgent_first(seat)
	if air.waits:
		_set_pot(air, game_pot, minf(air.pot, maxf(cmd.net.balance(seat.team) - seat.floor, 0.0)))
		return 0.0

	if air.due:
		return _save_for_due(seat, wanted[0], game_pot, passed, now)
	var hold := _kept_back(seat)
	air.most = 0.0
	var saving_for: Array[String] = []
	for one: Array in wanted:
		var price: float = cmd._unit_cost(one[1], one[2], seat.team)
		if _order(seat, one, hold, now):
			air.pot = maxf(air.pot - price, 0.0)
			_bought(seat, one, now)
			continue
		air.most += price
		saving_for.append(one[0])
	if saving_for.is_empty():
		return 0.0
	air.goal = " and ".join(saving_for)
	# Never more than there is: the game may have spent some on an emergency. For an early helicopter
	# he leaves it what it saves for a building, or his research block would never come.
	var most := minf(air.most, maxf(cmd.net.balance(seat.team) - (_spoken_for(seat) if air.early != "" else seat.floor), 0.0))
	var share: float = own_income(seat) * SHARE * passed
	if air.early != "" and cmd.economy.shape.takes_gunship(seat.team):
		air.pot = minf(air.pot + _own_share(seat) * passed, most)
		if not game_pot.is_empty():
			game_pot.v = 0.0
	elif not game_pot.is_empty():
		var all_at_once: bool = air.flies or not cmd.economy.shape.free_men(seat.team)
		_set_pot(air, game_pot, minf(air.pot + (game_pot.v if all_at_once else minf(game_pot.v, share)), most))
	elif saving_for != [HELICOPTER]:
		air.pot = minf(air.pot + share, most)
	else:
		air.pot = minf(air.pot, most)
	# When the bank holds all of it he has it, whatever his share has come to: what his men can't use lies
	# there as well. In a match he had 1,671 and counted 1,013 of 1,459, and ordered no helipad before his
	# 20 minutes were over. One that isn't early needs no such rule: the game orders its helipad by a date.
	if air.early != "" and most >= air.most:
		air.pot = most
	return air.pot if saving_for != [HELICOPTER] or air.owed else 0.0


## What he puts aside a second beside an ally. The game's pot grows by what both of them earn, whatever is
## in the bank. This is 60% of his own, and like the game half of that while it saves for a building.
func _own_share(seat: Dictionary) -> float:
	return own_income(seat) * SHARE * (0.5 if seat.cmd.economy._jar.has(seat.team) else 1.0)


## What he earns a second. The game counts it for the whole side, but a truck pays only whoever owns the base it goes
## to. So beside an ally this is his part of it: what the trucks brought to his bases lately, of all they brought the side.
## His part of the bases and trucks would promise too much: a truck that stands at a closed road brings nothing. While
## nobody has had a load, all have the same.
static func own_income(seat: Dictionary) -> float:
	var whole: float = seat.cmd.income_rate(seat.team)
	if seat.force < 0:
		return whole
	var seats: int = seat.cmd.economy.shape.seats(seat.team)
	var his := 0.0
	var all := 0.0
	for one: Dictionary in seat.get("air", {}).get("loads", []):
		if one.team == seat.team:
			all += one.brought
			if one.seat == seat.force:
				his += one.brought
			elif one.seat < 0:
				# What came without a truck, or to a base that is nobody's own.
				his += one.brought / seats
	return whole * his / all if all > 0.0 else whole / seats


## Hears of every load that reaches a base. One list for all he plays, it begins with the match or with a loaded one.
##
## What a side earns without a truck, nobody says. That is the crate that comes down at every headquarters every two
## minutes, and what men take from wrecks. It counts for all seats alike.
func _hear_loads(seat: Dictionary, now: float) -> void:
	var net: Variant = seat.cmd.net
	if not net.delivered.is_connected(_brought):
		_loads.clear()
		_known.clear()
		net.delivered.connect(_brought)
	_clock = now
	var earned: float = net.earned_total(seat.team)
	if earned - _known.get_or_add(seat.team, earned) > 0.5:
		_loads.append({"at": now, "team": seat.team, "seat": -1, "brought": earned - _known[seat.team]})
	_known[seat.team] = earned
	while not _loads.is_empty() and now - _loads[0].at > LOADS_S:
		_loads.pop_front()
	seat.air.loads = _loads


func _brought(base: Variant, amount: float) -> void:
	_loads.append({"at": _clock, "team": base.team, "seat": load(BOTS).seat_of(base), "brought": amount})
	if _known.has(base.team):
		_known[base.team] += amount


## Whether his men are kept from what he saves for a helicopter: as long as the game says that he is due
## another vehicle (shape.owes). When he has no room for one, he has none for a helicopter either.
##
## The game also says no while he has no factory that is supplied. Before his first one that is right: men
## and bases come first then, and his savings are only a number. But when he loses it or it is cut off, his
## men would spend at once what took him minutes to save. Once his research block stands, a helicopter needs
## no factory. So the last answer from before stands until he has one again.
func _note_room(seat: Dictionary) -> void:
	var cmd: Variant = seat.cmd
	var makes_some: bool = cmd.net.producer(seat.team, load(FACILITY).Kind.FACTORY) != null \
		or cmd.net.radar_of(seat.team) != null
	if makes_some:
		seat.air.owed = cmd.economy.shape.owes(seat.team)


## All there is goes to it, also what the game saves for a building. What he has saved for a helicopter
## is less by its price afterwards.
func _save_for_due(seat: Dictionary, team: Array, game_pot: Dictionary, passed: float, now: float) -> float:
	var cmd: Variant = seat.cmd
	var air: Dictionary = seat.air
	var price: float = cmd._unit_cost(team[1], team[2], seat.team)
	if _order(seat, team, seat.floor + _party_price(seat), now):
		air.pot = maxf(air.pot - price, 0.0)
		_bought(seat, team, now)
		return air.pot if air.early != "" and air.owed else 0.0
	var there := maxf(cmd.net.balance(seat.team) - seat.floor, 0.0)
	_set_pot(air, game_pot, minf(maxf(air.pot, price), there))
	air.goal = TEAM
	air.most = price
	air.due_s += passed
	return air.pot


## An early helicopter only while there is a way to an enemy base, whatever the game says of missile men.
func _order(seat: Dictionary, one: Array, hold: float, now: float) -> bool:
	var ask := func() -> bool: return seat.cmd._order_unit(seat.team, one[1], one[2], hold)
	if one[0] == HELICOPTER and seat.air.early != "":
		if not seat.strikes.open or not _pays(seat):
			return false
		if _past_missile_men(seat, ask):
			return true
		_note_refusal(seat, one, hold, now)
		return false
	return ask.call()


## What he puts in his own pot comes out of the one for his next vehicle, as far as there is something in
## it, and what he takes out goes back there.
func _set_pot(air: Dictionary, game_pot: Dictionary, amount: float) -> void:
	if not game_pot.is_empty():
		game_pot.v = clampf(game_pot.v + air.pot - amount, 0.0, game_pot.cost)
	air.pot = amount


func _bought(seat: Dictionary, one: Array, now: float) -> void:
	var why := ""
	if one[0] == TEAM and seat.air.main_open:
		why = " for his headquarters, " + ("because he knows of an enemy helicopter or helipad" if seat.air.flies
			else "after his first vehicle" if seat.air.had_vehicle else "because a person plays against him")
	print("[fubarfor] %d:%02d side %d: orders %s, with %d bases%s" % [int(now) / 60, int(now) % 60, seat.team, one[0],
		seat.cmd.net.fobs_owned(seat.team), why])
	if one[1] == load(FACILITY).Kind.HELIPAD:
		seat.air.after = seat.cmd.economy.shape.bought.get(seat.team, 0) + 1
		seat.air.flew = true
		seat.air.since = now
		seat.air.refused_s = 0.0
	else:
		seat.air.next_buy = now + REBUY_S
		if one[1] == load(FACILITY).Kind.BARRACKS and seat.air.for_front:
			seat.air.next_front = now + FRONT_REBUY_S
			seat.air.front_due = true


# --- His first vehicle ---

## Whether his first tank or carrier comes before his helicopter and the anti-air that nothing calls for yet.
##
## In a match one of him saved for his helicopter from 1:58 on, had 1,013 of 1,459 at 21:58, and no vehicle
## until 22:25. ECHELON beside him had one at 10:10. shape.bought counts tanks and carriers, dead ones too,
## but no anti-air vehicles, diggers or trucks. It misses a carrier that the game buys along with his squads,
## so one that he has or that is on order counts as well. If something keeps him from ever getting one, this
## ends after HOLD_S with the money there, or TURN_S after he began.
func _first_vehicle(seat: Dictionary, now: float) -> bool:
	var air: Dictionary = seat.air
	var shape: Variant = seat.cmd.economy.shape
	var roles: Dictionary = load(ESTIMATOR).Role
	air.had_vehicle = air.had_vehicle or air.tank or air.flew or shape.bought.get(seat.team, 0) > 0 \
		or shape._count_roles(seat.team, [roles.TANK, roles.IFV]) > 0
	if air.had_vehicle:
		return false
	if air.held >= HOLD_S or (air.vehicle_since >= 0.0 and now - air.vehicle_since > TURN_S):
		air.had_vehicle = true
		print("[fubarfor] %d:%02d side %d: gives up on his first vehicle after %.0f s, %.0f of them with the money there" % [
			int(now) / 60, int(now) % 60, seat.team, now - air.vehicle_since, air.held])
	elif air.vehicle_since < 0.0 and (now >= VEHICLE_AT or _fighters(seat) >= VEHICLE_MEN):
		air.vehicle_since = now
		print("[fubarfor] %d:%02d side %d: saves for his first vehicle, with %d bases and %.0f in the bank" % [int(now) / 60,
			int(now) % 60, seat.team, seat.cmd.net.fobs_owned(seat.team), seat.cmd.net.balance(seat.team)])
	return not air.had_vehicle


## Whether an enemy helicopter may come early: he knows of one or of a helipad, or a person plays against him.
func _aircraft_early(seat: Dictionary) -> bool:
	return seat.air.flies or _against_a_person(seat)


## Whether a person plays on another side. Then the team at his headquarters doesn't wait for that vehicle:
## a person rushed him with a helicopter at 10:46, two minutes after buying it, and once he sees one it is too
## late. Bots had their first at 29:34 in the middle. Everybody can see in the lobby who plays where.
func _against_a_person(seat: Dictionary) -> bool:
	var game: Variant = seat.cmd.game
	return range(game.cfg.teams).any(func(side: int) -> bool: return side != seat.team and game.human_team(side))


## The game's list leaves out the crews of his outposts and the guard at his headquarters. In a match he had 35
## places in use and 21 men who could attack.
func _fighters(seat: Dictionary) -> int:
	var kinds: Dictionary = load(SOLDIER).Kind
	var others := [kinds.MEDEVAC, kinds.PORTER, kinds.MORTAR, kinds.MORTAR_AMMO, kinds.DRONE, kinds.ENGINEER,
		kinds.CREW, kinds.MANPADS]
	var n := 0
	for sq: Variant in seat.cmd._my_squads(seat.team):
		n += sq.alive().filter(func(man: Variant) -> bool: return man.body != null and man.body.cls.kind not in others).size()
	return n


## Returns how much of the bank to keep for it. Beside an ally the game's pot for a vehicle is only a
## number, and his men spend what it says: in a match it was full at 5:03, with 48 in the bank, and the
## vehicle came at 15:01. So here it never says more than what is there. When it is full, _vehicle_first
## holds, and the game buys it from the whole bank. Alone on a side the game keeps the money by itself.
##
## He saves before his factory stands, or the vehicle would come 90 s later. When he has lost it, his men
## and a new one come first. While it stands, the game drops its pot in every round in which it can make
## none: the factory is cut off, say, or his army is full. After NO_POT_S of that his men have the money.
func _save_for_vehicle(seat: Dictionary, now: float) -> float:
	var cmd: Variant = seat.cmd
	var air: Dictionary = seat.air
	var stands: bool = cmd.net.facility_count(seat.team, load(FACILITY).Kind.FACTORY) > 0
	air.had_factory = air.had_factory or stands
	var game_pot: Dictionary = cmd.economy.shape._jar.get(seat.team, {})
	air.no_pot = air.no_pot + clampf(now - air.at, 0.0, 5.0) if stands and game_pot.is_empty() else 0.0
	if air.vehicle_since < 0.0 or air.holding or (air.had_factory and not stands) or air.no_pot > NO_POT_S \
			or not cmd.economy.shape.takes_gunship(seat.team):
		return 0.0
	var price: float = game_pot.get("cost", VEHICLE_PRICE)
	var there := maxf(cmd.net.balance(seat.team) - _spoken_for(seat), 0.0)
	air.vehicle = price if there >= price else minf(air.vehicle + _own_share(seat) * clampf(now - air.at, 0.0, 5.0), there)
	if not game_pot.is_empty():
		game_pot.v = air.vehicle
	return 0.0 if _urgent_first(seat) else air.vehicle


## Alone on a side, his men have to leave in the bank what the vehicle's pot says, also when bases
## and trucks have spent it. So while his army is small, it says no more than there is. Then he
## always has 40% of his income for men.
func _count_real_money(seat: Dictionary) -> void:
	var cmd: Variant = seat.cmd
	var pot: Dictionary = cmd.economy.shape._jar.get(seat.team, {})
	if not pot.is_empty() and not cmd.economy.shape.free_men(seat.team) and not _has_an_army(seat):
		var for_men := _squad_price(seat) if seat.air.squads_first else 0.0
		pot.v = minf(pot.v, maxf(cmd.net.balance(seat.team) - _kept_back(seat) - seat.air.pot - for_men, 0.0))


## Whether squads come before the money for his next vehicle: while his army shrinks or he holds fewer flags. Not
## before he has had his first one: he hardly ever got it when his men came first there, too.
func _squads_first(seat: Dictionary, now: float) -> void:
	var air: Dictionary = seat.air
	var men := _fighters(seat)
	air.army.append([now, men])
	while air.army.size() > 1 and now - air.army[1][0] >= SHRINK_S:
		air.army.pop_front()
	var before: Array = air.army[0]
	var shrinks: bool = now - before[0] >= SHRINK_S and before[1] - men >= maxf(SHRINK_MEN, before[1] / 10.0)
	var first: bool = air.had_vehicle and (shrinks or _fewer_flags(seat) \
		or (air.squads_first and now - air.squads_since < SQUADS_LEAST_S))
	if first:
		air.squads_s += clampf(now - air.at, 0.0, 5.0)
	if first == air.squads_first:
		return
	air.squads_first = first
	if first:
		air.squads_since = now
		print("[fubarfor] %d:%02d side %d: squads come before his next vehicle, %d fighting men for %d before, %.0f in the bank" % [
			int(now) / 60, int(now) % 60, seat.team, men, before[1], seat.cmd.net.balance(seat.team)])
	else:
		print("[fubarfor] %d:%02d side %d: his next vehicle's money is kept again after %.0f s, %d fighting men, %.0f in the bank" % [
			int(now) / 60, int(now) % 60, seat.team, now - air.squads_since, men, seat.cmd.net.balance(seat.team)])


## The dearest squad he has the men for: the game picks one of them by the money there is.
func _squad_price(seat: Dictionary) -> float:
	var cards: Script = load(CARDS)
	var most := 0.0
	for card in SQUAD_CARDS:
		if seat.cmd.net.has_men(seat.team, cards.men_of(card)):
			most = maxf(most, seat.cmd._unit_cost(load(FACILITY).Kind.BARRACKS, cards.unit_of(card), seat.team))
	return most


## Everybody can see on the map who holds which flag. Some maps have none.
func _fewer_flags(seat: Dictionary) -> bool:
	if seat.cmd.net.points == null:
		return false
	var held := {}
	for flag: Variant in seat.cmd.net.points.points:
		held[flag.holder] = held.get(flag.holder, 0) + 1
	return held.keys().any(func(side: int) -> bool: return side >= 0 and held[side] > held.get(seat.team, 0))


## Whether his men leave him what he saves, also with a full pool: only while it is for the team at his
## headquarters, and an enemy helicopter may come early.
func _men_wait(seat: Dictionary) -> bool:
	return seat.air.goal.contains(TEAM) and not seat.air.can_wait and _aircraft_early(seat)


## How much of his savings went into squads, for his minute line. The game doesn't note what it spends on what.
## So that is what is missing since the last look, up to the price of the men his barracks have on order since
## then. His missile teams don't count, nor do trucks and bases.
func _count_lent(seat: Dictionary) -> void:
	var cmd: Variant = seat.cmd
	var barracks: int = load(FACILITY).Kind.BARRACKS
	var team := _team_unit(cmd)
	var queued := 0.0
	for building: Variant in cmd.net.facilities:
		if _owns(seat, building) and building.kind == barracks:
			for unit: int in building.queue:
				queued += cmd._unit_cost(barracks, unit, seat.team) if unit != team else 0.0
	var missing: float = seat.air.saved - maxf(cmd.net.balance(seat.team) - seat.floor, 0.0)
	seat.air.lent += clampf(queued - seat.air.queued, 0.0, maxf(missing, 0.0))
	seat.air.queued = queued


## Without a tank the game answers enemy tanks with one at once, from the whole bank, and doesn't count
## it as the vehicle he saves for. The pot would stay full with nothing in the bank, and he would hold for
## another one. So after such a purchase it says no more than there is. The game also answers with a rocket
## man or an anti-air vehicle. Those are cheap, and change nothing here.
func _count_answers(seat: Dictionary) -> void:
	var cmd: Variant = seat.cmd
	var air: Dictionary = seat.air
	var answers: int = cmd.answers.get(seat.team, 0)
	var bank: float = cmd.net.balance(seat.team)
	var pot: Dictionary = cmd.economy.shape._jar.get(seat.team, {})
	if answers != air.answers and not pot.is_empty() and air.bank - bank >= pot.cost / 2.0:
		pot.v = minf(pot.v, maxf(bank - _kept_back(seat), 0.0))
	air.answers = answers


## Whether the vehicle he saves for comes before the anti-air that can wait: the pot for it is full,
## and he can make and man it. With an army, or for his very first one, he then also keeps his money
## together until he has bought it. Otherwise he goes on buying men.
##
## The pot is only a number. When it is full, the game stops most other buying, but for 120 of every
## 180 s, and in the rest everything may spend. With his income 120 s bring about 790, and a BMP-3
## needs 820. So he reached 617 and 851, spent it on men, and began again: in 13 minutes he bought
## no vehicle at all. The game counts those 180 s from pot.full_t, so while he holds, that is now.
## In a match on 22 December that got him a howitzer after some 270 s. A squad or a missile team
## first, and it would have been minutes later, if at all.
##
## What the game buys before it looks at the pot, it still does: lost trucks, answers to tanks and
## his last few men. An ambulance waits like everything else. While he saves for a
## helicopter, BANK keeps that together, and he goes on buying men with the rest.
func _vehicle_first(seat: Dictionary, turn: bool, now: float) -> bool:
	var cmd: Variant = seat.cmd
	var air: Dictionary = seat.air
	var shape: Variant = cmd.economy.shape
	var pot: Dictionary = shape._jar.get(seat.team, {})
	var factory: int = load(FACILITY).Kind.FACTORY
	# Both times are for one vehicle. What he buys in between empties the pot a little, and if they
	# began again each time it is full, a missile team would never get its turn.
	var bought: int = shape.bought.get(seat.team, 0)
	if bought != air.bought:
		if air.holding:
			print("[fubarfor] %d:%02d side %d: has the vehicle he held for, after %.0f s" % [int(now) / 60, int(now) % 60,
				seat.team, air.held])
		air.bought = bought
		air.full_at = -1.0
		air.held = 0.0
	if pot.is_empty() or pot.v < pot.cost - 0.5 or pot.get("trainer", factory) != factory \
			or _bases(seat) < 2:
		air.holding = false
		air.easing = false
		return false
	var army: bool = _has_an_army(seat) or not air.had_vehicle
	if army and air.full_at < 0.0:
		air.full_at = now
	var can: bool = cmd._can_produce(seat.team, factory, pot.get("kind", -1)) \
		and cmd.net.has_men(seat.team, shape.crew_kept(seat.team)) and not _seats_enough(seat, pot.kind)
	if air.holding:
		air.held += clampf(now - air.at, 0.0, 5.0)
	var may: bool = can and not turn and air.held < HOLD_S
	var holds: bool = may and army
	if holds:
		pot.full_t = cmd._now()
	elif air.holding:
		# On with the game's own turns, from where he may spend. When only his army has shrunk, they
		# begin with 120 s more, or one dead man would let all of it go.
		air.easing = may
		if not may:
			pot.full_t = cmd._now() - shape.FULL_HOLD
		print("[fubarfor] %d:%02d side %d: no longer holds for a %s, after %.0f s with %.0f in the bank" % [
			int(now) / 60, int(now) % 60, seat.team, _pot_for(seat), air.held, cmd.net.balance(seat.team)])
	if not army and not (air.easing and cmd._now() - pot.full_t < shape.FULL_HOLD):
		air.easing = false
		pot.full_t = cmd._now() - shape.FULL_HOLD
	air.holding = holds
	return can and (holds or air.full_at < 0.0 or now - air.full_at < HOLD_S)


## The game buys no carrier while he has seats for all his men.
func _seats_enough(seat: Dictionary, kind: int) -> bool:
	var mounted: Variant = seat.cmd.mounted
	return mounted != null and mounted.full_up(seat.team) and mounted.carries(kind)


func _has_an_army(seat: Dictionary) -> bool:
	if seat.air.squads_first:
		return false
	var places: Vector2 = load(ARMY_CAP).held_cap(seat.cmd.net, seat.team, seat.force)
	if places.y <= 0.0:
		return seat.cmd.economy.shape.men(seat.team) >= ARMY_FIRST
	return places.x >= minf(ARMY_FIRST, places.y / 2.0)


## The vehicle he saves for.
func _pot_for(seat: Dictionary) -> String:
	return load(VEHICLE).KIND_NAME[seat.cmd.economy.shape._jar[seat.team].kind]


## His normal minimum, and what the game has put aside for the building it wants next.
func _spoken_for(seat: Dictionary) -> float:
	return seat.floor + seat.cmd.economy._jar.get(seat.team, {}).get("v", 0.0)


## The same, and the price of the base a party is on its way to.
func _kept_back(seat: Dictionary) -> float:
	return _spoken_for(seat) + _party_price(seat)


## He pays for a base when his party arrives. In a match he had 635 when it set out and 59 when it
## was there, and it stood at the site for a minute.
func _party_price(seat: Dictionary) -> float:
	return seat.cmd.net.fob_price(seat.team) if seat.cmd.staking_party(seat.team) else 0.0


## The game buys new bases, trucks, a barracks further forward and his last few soldiers before it
## saves for a vehicle, but only with money above BANK, and with a full pot it doesn't get as far as
## bases. So while this part raises BANK, or the pot is full, the game's own functions look at them
## here every second. They buy nothing twice: one base party at a time, trucks by the number a base
## has, no barracks while one is being built. A base and its trucks cost some 650 and bring 125 a
## minute, so they come before the vehicle.
##
## They get his normal minimum, not BANK. True: he needs all he has for a base or for soldiers. The
## game's answers to tanks and lost bases don't look at BANK.
func _urgent_first(seat: Dictionary) -> bool:
	var cmd: Variant = seat.cmd
	var economy: Variant = cmd.economy
	if cmd._men(seat.team) < load(SETTINGS).i().ai_core_men:
		return true
	# Without a single truck he only keeps his hands off the money. The game buys that one itself, as one of the
	# first things in its buying round and whatever BANK says, once the road to the base hasn't been shot at lately.
	if _trucks(seat) == 0:
		return true
	var his: Variant = cmd.effective(seat.team)
	var income := maxf(own_income(seat), 0.05)
	if not seat.air.due:
		economy._forward_barracks(seat.team, his, seat.floor + _party_price(seat))
	# The game's order: his second base, for which it saves from three times as far off, then the
	# next building (a factory, a helipad), then more bases and trucks.
	var second := _bases(seat) < 2
	if _next_base(seat, his, seat.floor if second else _spoken_for(seat), income, 3.0 if second else 1.0):
		return true
	economy._lorries(seat.team, _kept_back(seat), income)
	# While he holds or saves for an early helicopter, the game doesn't get as far as its rule for diggers
	# either. Without any he builds nothing. At other times one would only push back the team at his
	# headquarters.
	var diggers: Script = load(DIGGERS)
	if (seat.air.holding or seat.air.early != "") and not seat.air.due and diggers.owned(cmd.game, cmd.net, seat.team) == 0:
		diggers.answer(cmd, seat.team, _kept_back(seat), economy.match_t(seat.team))
	return false


## The game's rule for the next base. True: he saves for one. The rule ends with a search over the whole map, and in
## matches that took up to 335 ms in one frame. So he searches himself, which is quicker. With more put aside than there
## is, the rule stops short of its search, and says "save:" when nothing but a site is missing.
func _next_base(seat: Dictionary, his: Variant, kept: float, income: float, horizon: float) -> bool:
	var cmd: Variant = seat.cmd
	var bank: float = cmd.net.balance(seat.team)
	var short: bool = bank < cmd.net.fob_price(seat.team) + kept
	var said: String = cmd.economy._ground(seat.team, cmd.intel(seat.team), his, kept if short else bank + 1.0, income,
		horizon if short else INF)
	if short:
		return said.begins_with("save:")
	var sites: Script = load(SITES)
	if said == "" or sites.too_soon(seat):
		return false
	var site: Dictionary = sites.pick(seat)
	if site.has("at"):
		cmd._start_base(seat.team, site.at)
		return false
	# As the game does when it finds none.
	cmd._expand_blocked[seat.team] = cmd._now()
	load(FRONT_PLAN).note_refused(cmd, seat.team)
	return false


# --- His helicopter ---

## An early one has rules of its own (see _may_be_early). Without those, it is a helicopter's turn after
## his first tank, or once a helipad stands: the game builds one early when it knows of many enemy tanks
## and no anti-air. Not with fewer than BASES_FIRST bases, because bases are what raises his income.
## `_unit_allowed` says no while he knows of enemy anti-air, or lost two lately. After each one, a
## vehicle has its turn first.
func _helicopter_turn(seat: Dictionary, now: float) -> bool:
	var cmd: Variant = seat.cmd
	var air: Dictionary = seat.air
	var shape: Variant = cmd.economy.shape
	var helipad: int = load(FACILITY).Kind.HELIPAD
	var pads: int = cmd.net.facility_count(seat.team, helipad)
	var vehicles_bought: int = shape.bought.get(seat.team, 0)
	var turn: bool = vehicles_bought >= air.after and (pads == 0 or not cmd.net.hinds_over_pads(seat.team))
	var saved_before: String = air.early
	air.early = _which_early(seat) if vehicles_bought >= air.early_after and _may_be_early(seat, now) else ""
	# On a side with more generals the game has a turn for the next ones already.
	turn = air.early != "" or (turn and not shape.takes_gunship(seat.team) and (air.tank or pads > 0) \
		and (_is_for_strikes(seat) or not air.flew) \
		and cmd.net.fobs_owned(seat.team) >= BASES_FIRST and _may_join(seat) \
		and cmd._unit_allowed(seat.team, helipad, _aircraft(seat)))
	if not turn:
		air.since = now
		air.refused_s = 0.0
	elif _gives_up(seat, now, pads > 0 or cmd._staking(seat.team, helipad)):
		air.after = vehicles_bought + 1
		air.early_after = vehicles_bought + 1
		air.early = ""
		turn = false
	_keep_savings(seat, saved_before)
	if air.early != saved_before:
		print("[fubarfor] %d:%02d side %d: %s %s, with %d bases and %.0f in the bank%s" % [
			int(now) / 60, int(now) % 60, seat.team, "saves for" if air.early != "" else "no longer saves for",
			air.early if air.early != "" else saved_before,
			cmd.net.fobs_owned(seat.team), cmd.net.balance(seat.team), ": " + air.why if air.why != "" else ""])
	return turn


## Whether he has saved for a helicopter for long enough. What he has saved for a second one that hasn't earned
## its place goes to his next vehicle.
func _gives_up(seat: Dictionary, now: float, has_pad: bool) -> bool:
	var air: Dictionary = seat.air
	var price: float = seat.cmd._unit_cost(load(FACILITY).Kind.HELIPAD, _aircraft(seat), seat.team)
	var most: float = TURN_S + (PAD_S if has_pad and 2.0 * air.pot >= price else 0.0)
	return now - air.since > most or air.refused_s > HOLD_S or (not _pays(seat) and air.pot >= price)


## Beside an ally, what he gives back to the game's pot is only a number there, and his men may spend it.
## So when he starts again, after a load or because the way was shut for a while, he takes back what is
## still in the bank. The money that he gave up on purpose stays with his next vehicle.
func _keep_savings(seat: Dictionary, before: String) -> void:
	var cmd: Variant = seat.cmd
	var air: Dictionary = seat.air
	if air.early == "" and before != "":
		air.left = air.pot if air.early_after <= cmd.economy.shape.bought.get(seat.team, 0) else 0.0
	elif air.early != "" and before == "" and cmd.economy.shape.takes_gunship(seat.team):
		air.pot = maxf(air.pot, minf(air.left, maxf(cmd.net.balance(seat.team) - _spoken_for(seat), 0.0)))


## Which helicopter would go before his next vehicle now, or "".
##
## In the recordings a gunship took fewer losses than any vehicle, and a lost base costs its side 25
## tickets. So he tries his first one at once. The ones after it have to have paid: more bases
## destroyed than helicopters lost. In the recordings 10 of 13 were lost, 6 of them within 66 s.
func _which_early(seat: Dictionary) -> String:
	if not seat.air.flew:
		return FIRST
	if seat.strikes.fallen.size() <= seat.strikes.lost:
		return ""
	var has := _has(seat)
	return "" if has > 1 else SECOND if has == 1 else NEXT


## Whether he may order the one he saves for. He starts saving for a second one with a lead of one base.
func _pays(seat: Dictionary) -> bool:
	return seat.air.early != SECOND or _may_join(seat)


## A helicopter that joins another one needs more than a lead of one base. That goes for one in its ordinary turn
## as well, and for its helipad. The game wants a second helipad for a Black Hawk, a minute after the first one:
## in a trial run it stood there, so he ordered another Apache before the first had flown a strike.
func _may_join(seat: Dictionary) -> bool:
	return not seat.has("strikes") or _has(seat) == 0 \
		or seat.strikes.fallen.size() >= seat.strikes.lost + SECOND_PAYS


## The game orders a helicopter for any helipad of his that stands empty, whatever his strikes have brought. On
## 23 December one stood empty beside a living helicopter for 11 minutes in one match and for 6 in another, where it
## then got a Black Hawk. So while a second one has to wait, his brain says that he has just lost two. Then the game
## neither orders one nor saves for it. His own turn never sees these marks, and a few seconds after the last ones the
## game takes no notice of them any more.
func _hold_second(seat: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var waits: bool = cmd.brain != null and not _may_join(seat)
	if waits:
		var at: float = cmd._now() - cmd.brain.BURN_WINDOW + MARK_S
		for i in 2:
			cmd.brain._burns.get_or_add(seat.team, []).append({"role": load(VEHICLE).Kind.HIND, "t": at, MARK: true})
	waits = waits and not cmd.net.hinds_over_pads(seat.team)
	if waits and not seat.air.no_second:
		print("[fubarfor] %d:%02d side %d: a helipad stands empty, but a second helicopter waits, with %d bases destroyed and %d lost" % [
			int(now) / 60, int(now) % 60, seat.team, seat.strikes.fallen.size(), seat.strikes.lost])
	seat.air.no_second = waits


func _unmark(seat: Dictionary) -> void:
	var brain: Variant = seat.cmd.brain
	if brain != null and brain._burns.has(seat.team):
		brain._burns[seat.team] = brain._burns[seat.team].filter(func(one: Dictionary) -> bool: return not one.has(MARK))


## His helicopters, and one on order, which may also be the game's.
func _has(seat: Dictionary) -> int:
	var kinds := [_aircraft(seat), load(VEHICLE).Kind.HIND]
	return _helicopters(seat) + int(kinds.any(func(unit: int) -> bool:
		return _on_order(seat, load(FACILITY).Kind.HELIPAD, unit)))


## Whether there is anything for one to do, and the game lets him have it.
##
## The game allows no helicopter while he believes in two missile men, wherever they are, and most
## sides have two for most of a match. fubarfor_strikes.gd says whether there is a way to a base with
## none of them on it. Without that part, or without a way, everything goes as if this rule weren't there.
func _may_be_early(seat: Dictionary, now: float) -> bool:
	var air: Dictionary = seat.air
	air.why = ""
	# One general for a whole side starts with two headquarters.
	var mains: int = seat.cmd.net.fobs.filter(func(base: Variant) -> bool:
		return _owns(seat, base) and seat.cmd.net.is_main_fob(base)).size()
	if not seat.has("strikes") or _bases(seat) - maxi(mains - 1, 0) < BASES_EARLY:
		return false
	air.whose = _which_early(seat)
	if air.whose == "":
		return false
	if not air.had_vehicle:
		air.why = "his first vehicle comes first"
		return false
	if not _is_for_strikes(seat):
		air.why = "the game has none for his side with enough rockets for a base"
		return false
	if seat.strikes.open:
		air.open_at = now
	if now - air.open_at > SHUT_S:
		air.why = "no way to an enemy base"
		return false
	# Before his research block stands, the game allows none at all. He saves already.
	var cmd: Variant = seat.cmd
	if not _past_missile_men(seat, func() -> bool: return not cmd.net.tech_open(seat.team) \
			or cmd._unit_allowed(seat.team, load(FACILITY).Kind.HELIPAD, _aircraft(seat))):
		air.why = "the game allows none"
		return false
	return true


## Asks the game something about helicopters without its rule about missile men. That rule asks his
## brain, so his brain is away until the answer is there. What else it would say is asked here: whether
## he has just lost two of them, and whether he believes in an anti-air vehicle.
func _past_missile_men(seat: Dictionary, ask: Callable) -> bool:
	var cmd: Variant = seat.cmd
	var brain: Variant = cmd.brain
	if brain != null and (brain.burned(seat.team, _aircraft(seat)) \
			or brain.intel.believed(seat.team, [load(ESTIMATOR).Role.AA_HULL]) >= 0.5):
		return false
	cmd.brain = null
	# Whatever goes wrong in there, the brain comes back.
	var answer: Variant = ask.call()
	cmd.brain = brain
	return answer == true


## Which helicopter he wants: RED's KA-52. It costs the same as a Hind and loads for the same, but takes 40 of
## the same rockets along instead of 16. The game's bots never buy one, so his first will be the first. BLUE's
## Hind comes as an Apache, with 38. Asked for a second one, the game says a Black Hawk, which has none.
func _aircraft(seat: Dictionary) -> int:
	return load(VEHICLE).Kind.KA52 if _fields(seat, load(VEHICLE).Kind.KA52) else load(VEHICLE).Kind.HIND


## The game's own turns order a Hind for RED whenever there is an empty helipad and enough money in the bank. It
## would take the place of his KA-52 until it is lost. So the one on order becomes a KA-52, if that costs no more:
## the helipad works on it for just as long.
func _no_hinds(seat: Dictionary, now: float) -> void:
	var kinds: Dictionary = load(VEHICLE).Kind
	var helipad: int = load(FACILITY).Kind.HELIPAD
	if not _fields(seat, kinds.KA52) or seat.cmd._unit_cost(helipad, kinds.KA52, seat.team) \
			> seat.cmd._unit_cost(helipad, kinds.HIND, seat.team):
		return
	for pad: Variant in seat.cmd.net.facilities:
		if not _owns(seat, pad) or pad.kind != helipad:
			continue
		for i: int in pad.queue.size():
			if pad.queue[i] == kinds.HIND:
				pad.queue[i] = kinds.KA52
				print("[fubarfor] %d:%02d side %d: the Hind that the game has ordered becomes a KA-52" % [int(now) / 60,
					int(now) % 60, seat.team])


## fubarfor_strikes.gd leaves a Hind with 16 rockets to the game. For that he needn't hurry.
func _is_for_strikes(seat: Dictionary) -> bool:
	return _fields(seat, load(VEHICLE).Kind.KA52) or _fields(seat, load(VEHICLE).Kind.APACHE)


func _fields(seat: Dictionary, kind: int) -> bool:
	return load(FACTION).fields(seat.cmd.game.faction_of(seat.team), kind)


## The game only says no to an order, so the log says what it may be. After HOLD_S of that with the money there
## his next vehicle comes first (see _helicopter_turn).
func _note_refusal(seat: Dictionary, one: Array, hold: float, now: float) -> void:
	var cmd: Variant = seat.cmd
	var air: Dictionary = seat.air
	var price: float = cmd._unit_cost(one[1], one[2], seat.team)
	var bank: float = cmd.net.balance(seat.team)
	if cmd.net.hinds_over_pads(seat.team) or bank < price + hold:
		return
	if air.refused_s == 0.0:
		var places: Vector2 = load(ARMY_CAP).held_cap(cmd.net, seat.team, seat.force)
		print("[fubarfor] %d:%02d side %d: the game refuses him a %s for %.0f of %.0f, with men for it: %s, army %.0f of %.0f" % [
			int(now) / 60, int(now) % 60, seat.team, load(VEHICLE).KIND_NAME[one[2]], price, bank,
			cmd.net.has_men(seat.team, 2), places.x, places.y])
	air.refused_s += air.passed


## For the log: all that is still missing for the helicopter he saves for.
func _waits_for(seat: Dictionary) -> String:
	var net: Variant = seat.cmd.net
	var helipad: int = load(FACILITY).Kind.HELIPAD
	var missing := PackedStringArray()
	if seat.air.early != "" and not seat.strikes.open:
		missing.append("a way to an enemy base")
	if seat.air.pot < seat.cmd._unit_cost(helipad, _aircraft(seat), seat.team):
		missing.append("the price")
	if not net.tech_open(seat.team):
		missing.append("his research block")
	if net.hinds_over_pads(seat.team):
		missing.append("a free helipad")
	if not net.has_men(seat.team, 2):
		missing.append("two men")
	return ", ".join(missing) if not missing.is_empty() else "nothing"


func _helicopters(seat: Dictionary) -> int:
	return seat.cmd.game.vehicles.filter(func(v: Variant) -> bool:
		return _owns(seat, v) and not v.dead and v.get("heli") != null).size()


## The helipad for an early helicopter, and another one for the second. The game would order it as soon as
## he can pay for it, save half of his income for it, which leaves hardly any for men, and build none in
## the five minutes after a truck is lost. So he orders it here, once he has saved the price of the
## helicopter. In the recordings a helipad was built in 64 s in the middle of 52 cases, and saving its
## price again takes him about two minutes. The enemy also sees it no sooner than that.
func _build_helipad(seat: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var helipad: int = load(FACILITY).Kind.HELIPAD
	if not seat.strikes.open or not cmd.net.tech_open(seat.team) or not cmd._may_build(seat.team, helipad) \
			or cmd.net.facility_count(seat.team, helipad) > int(seat.air.early == SECOND) or cmd._staking(seat.team, helipad) \
			or seat.air.pot < cmd._unit_cost(helipad, _aircraft(seat), seat.team):
		return
	var had: float = cmd.net.balance(seat.team)
	if cmd._place_facility(seat.team, helipad, cmd.effective(seat.team)):
		seat.air.pot = maxf(seat.air.pot - had + cmd.net.balance(seat.team), 0.0)
		print("[fubarfor] %d:%02d side %d: orders %s helipad, with %d bases" % [int(now) / 60, int(now) % 60,
			seat.team, "a second" if seat.air.early == SECOND else "his", cmd.net.fobs_owned(seat.team)])


## No helipad before its helicopter's turn. Then at once. The one for an early one he orders himself. No second
## one either before a second helicopter may come, nor a new one for a helicopter whose helipad is gone: it lands and
## takes on rockets where it stood all the same. Until his first is ordered, PAD stays as it is: _start needs it.
func _date_helipad(seat: Dictionary, turn: bool) -> void:
	var cmd: Variant = seat.cmd
	var stands: bool = cmd.net.facility_count(seat.team, load(FACILITY).Kind.HELIPAD) > 0
	if not seat.air.had_vehicle or seat.air.early == FIRST or (seat.air.early != "" and not stands) \
			or not _may_join(seat):
		_set_dial(seat, PAD, NEVER)
	elif stands or cmd.economy.shape.takes_gunship(seat.team):
		_set_dial(seat, PAD, null)
	else:
		_set_dial(seat, PAD, 0.0 if turn else NEVER)


# --- His anti-air ---

## Whether the team at his headquarters comes before everything now. One he has ordered is on its way.
func _note_due(seat: Dictionary, now: float) -> void:
	var air: Dictionary = seat.air
	var barracks: int = load(FACILITY).Kind.BARRACKS
	var unit := _team_unit(seat.cmd)
	var was: bool = air.due
	if air.due_s > DUE_S:
		air.due_s = 0.0
		air.next_due = now + REBUY_S
	var due: bool = air.main_open and (air.flies or (now >= TEAM_DUE_AT and _against_a_person(seat)) \
			or (now >= BOTS_MAIN_AT and air.had_vehicle)) \
		and now >= maxf(air.next_buy, air.next_due) \
		and seat.cmd._can_produce(seat.team, barracks, unit) and seat.cmd.net.has_men(seat.team, 2) \
		and not _on_order(seat, barracks, unit)
	air.due = due and not air.short
	air.kept = due and air.short
	if not air.main_open:
		air.due_s = 0.0
	if air.kept and air.said != air.short_since:
		air.said = air.short_since
		print("[fubarfor] %d:%02d side %d: no missile team for his headquarters while his trucks stand: %d wait, %d for %d bases, %.0f in the bank" % [
			int(now) / 60, int(now) % 60, seat.team, _waiting(seat), _trucks(seat), _supplied(seat).size(),
			seat.cmd.net.balance(seat.team)])
	if air.due and not was:
		print("[fubarfor] %d:%02d side %d: a missile team for his headquarters comes first now, with %.0f in the bank" % [
			int(now) / 60, int(now) % 60, seat.team, seat.cmd.net.balance(seat.team)])


func _knows_of_helicopter(seat: Dictionary) -> bool:
	return seat.cmd._pic(seat.team).hulls.values().any(func(hull: Dictionary) -> bool: return hull.get("heli", false))


## Whether his supply is stopped, so that a missile team has to wait.
func _trucks_short(seat: Dictionary, now: float) -> bool:
	var air: Dictionary = seat.air
	if _waiting(seat) == 0 and _trucks(seat) >= _supplied(seat).size():
		air.short_since = -1.0
		return false
	if air.short_since < 0.0:
		air.short_since = now
	return not air.seen and now - air.short_since < TRUCKS_FIRST_S


## How many of his trucks fubarfor_trucks.gd holds before a closed road.
func _waiting(seat: Dictionary) -> int:
	var his: Dictionary = seat.get("trucks", {})
	return his.get("gate", 0) + his.get("waiting", {}).size()


## How many trucks his bases have. The game counts one as gone from when it is shot until the next is bought or,
## at his headquarters, made for nothing.
func _trucks(seat: Dictionary) -> int:
	return _supplied(seat).reduce(func(n: int, base: Variant) -> int: return n + seat.cmd.net.lorries_of(base), 0)


func _supplied(seat: Dictionary) -> Array:
	return seat.cmd.net.fobs.filter(func(base: Variant) -> bool:
		return _owns(seat, base) and base.built and base.hp > 0.0)


## What is missing and can be made, the most urgent first.
func _anti_air_wanted(seat: Dictionary, turn: bool, now: float) -> Array:
	if now < seat.air.next_buy:
		return []
	var kinds: Dictionary = load(FACILITY).Kind
	var out := []
	# A team costs up to 376 supply. Those for his helipad and his front base must not hold up his
	# factory, nor his first tank or helicopter, unless he knows of an enemy helicopter or helipad.
	var had_one: bool = seat.air.tank or seat.air.flew
	var from := BOTS_REST_AT if seat.air.can_wait else BOTS_MAIN_AT
	if seat.air.open > 0 and not seat.air.short and (now >= from or _aircraft_early(seat)) and (not seat.air.can_wait \
			or (seat.cmd.net.facility_count(seat.team, kinds.FACTORY) > 0 \
				and (had_one or seat.air.flies) \
				and (not seat.air.for_front or now >= seat.air.next_front))):
		out.append([TEAM, kinds.BARRACKS, _team_unit(seat.cmd)])
	if seat.get("antiair", {}).get("wants", false) and not turn:
		out.append(["an anti-air vehicle", kinds.FACTORY, load(VEHICLE).Kind.SAM])
	return out.filter(func(one: Array) -> bool:
		return seat.cmd._can_produce(seat.team, one[1], one[2]) and not _on_order(seat, one[1], one[2])).slice(0, 1)


## The game's card for a missile team: one man with missiles and one rifleman.
func _team_unit(cmd: Variant) -> int:
	return load(CARDS).unit_for(cmd.game, load(FACILITY).Kind.BARRACKS, load(SOLDIER).Kind.MANPADS)


func _on_order(seat: Dictionary, trainer: int, unit: int) -> bool:
	return seat.cmd.net.facilities.any(func(f: Variant) -> bool:
		return _owns(seat, f) and f.kind == trainer and f.queue.has(unit))


## The game answers aircraft with missile teams, until he has two missile men more than it counts aircraft, and
## four at most. For an enemy helipad alone it wants one. But it doesn't see those that are still in training, and
## orders one more in every round. In a match on 22 December ECHELON had three within 7 s, for some 1,100 supply.
## So he keeps what is missing, and gets the price and the men back for the rest, also for one in training. The
## game orders again until the last one is there, so this can happen a few times in a row.
func _cancel_extra(seat: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var barracks: int = load(FACILITY).Kind.BARRACKS
	var unit := _team_unit(cmd)
	var ordered := 0
	for building: Variant in cmd.net.facilities:
		if _owns(seat, building) and building.kind == barracks:
			ordered += building.queue.count(unit)
	# He orders one at a time for his posts, and never while another is on order.
	var needed := mini(seat.air.open, 1)
	if ordered <= needed or not load(CARDS).is_unit(unit):
		return
	var known: int = cmd._air_seen(seat.team)
	var most := mini(known + 1, cmd.AIR_DEFENCE_MAX) + 1 if known > 0 else 1
	var has: int = cmd._class_count(seat.team, load(SOLDIER).Kind.MANPADS)
	for i in ordered - maxi(most - has, needed):
		# From the end of the queue.
		var back: Vector2 = cmd.net.cancel_unit(seat.team, cmd._unit_tool(barracks, unit))
		if back.x < 0.0:
			return
		ordered -= 1
		seat.air.extra += 1
		print("[fubarfor] %d:%02d side %d: cancels a missile team that the game ordered on top, %.0f supply back. He has %d missile men and %d teams on order, for %d aircraft" % [
			int(now) / 60, int(now) % 60, seat.team, back.x, has, ordered, known])


## A team keeps its post. The posts without one get the nearest of the others, and any left over go
## with the army. Nothing is remembered, so it works the same after a save is loaded.
func _post_teams(seat: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var cards: Variant = load(CARDS)
	var unit := _team_unit(cmd)
	seat.air.posts = 0
	seat.air.open = 0
	seat.air.for_front = false
	seat.air.main_open = false
	# Without the squad cards a missile man comes alone and joins some other squad.
	if not cards.is_unit(unit):
		return
	var teams: Array = cmd.game.squads.filter(func(sq: Variant) -> bool:
		return _owns(seat, sq) and not sq.player and sq.has_meta(&"card") \
			and cards.unit_of(sq.get_meta(&"card")) == unit and not sq.alive().is_empty())
	var posts := _posts(seat, now)
	var urgent := posts.size()
	posts.append_array(_helipads(seat))
	var front: Variant = _front_post(seat)
	if front != null:
		# The team he bought for it goes there. Is that one lost soon after, the helipad's turn is first.
		posts.insert(urgent if seat.air.front_due or now >= seat.air.next_front else posts.size(), front)
	seat.air.posts = posts.size()
	var without: Array[Vector3] = []
	for post in posts:
		var there: Array = teams.filter(func(sq: Variant) -> bool:
			return sq.has_meta(&"stage_hold") and sq.objective.distance_to(post) < POST_STEP)
		if there.is_empty():
			without.append(post)
		else:
			teams.erase(there[0])
			_stand(seat, there[0], post)
	for post in without:
		if teams.is_empty():
			# The posts are in order, so the first open one says whether it can wait.
			if seat.air.open == 0:
				seat.air.can_wait = posts.find(post) >= urgent
				seat.air.for_front = front != null and post == front
			seat.air.open += 1
			seat.air.main_open = seat.air.main_open or _is_headquarters(seat, post)
			continue
		var nearest: Variant = teams.reduce(func(a: Variant, b: Variant) -> Variant:
			return b if b.centre().distance_to(post) < a.centre().distance_to(post) else a)
		teams.erase(nearest)
		_stand(seat, nearest, post)
		if front != null and post == front:
			seat.air.front_due = false
	for sq: Variant in teams:
		if sq.has_meta(&"stage_hold"):
			sq.remove_meta(&"stage_hold")
			for man: Variant in sq.alive():
				man.clear_order(true)


## The starting bases that lost their own missile man, his headquarters before others. Then his
## headquarters in any case, from FIRST_TEAM_AT on.
func _posts(seat: Dictionary, now: float) -> Array[Vector3]:
	var net: Variant = seat.cmd.net
	var out: Array[Vector3] = []
	var starting: Array = net.fobs.filter(func(base: Variant) -> bool:
		return _owns(seat, base) and (base.og or net.is_main_fob(base)) and base.built and base.hp > 0.0)
	for base: Variant in starting:
		if not _has_missile_guard(seat, base.global_position):
			out.insert(0 if net.is_main_fob(base) else out.size(), base.global_position)
	for base: Variant in starting:
		if net.is_main_fob(base) and not out.has(base.global_position) \
				and (seat.air.flies or now >= FIRST_TEAM_AT / starting.size()):
			out.append(base.global_position)
	return out


func _is_headquarters(seat: Dictionary, at: Vector3) -> bool:
	return seat.cmd.net.fobs.any(func(base: Variant) -> bool:
		return _owns(seat, base) and seat.cmd.net.is_main_fob(base) and base.global_position == at)


func _helipads(seat: Dictionary) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for building: Variant in seat.cmd.net.facilities:
		if _owns(seat, building) and building.kind == load(FACILITY).Kind.HELIPAD and building.built and building.hp > 0.0:
			out.append(building.global_position)
	return out


## By what he has seen himself.
func _knows_of_aircraft(seat: Dictionary) -> bool:
	return _knows_of_helicopter(seat) or seat.cmd._pic(seat.team).sheds.values().any(
		func(shed: Dictionary) -> bool: return shed.kind == load(FACILITY).Kind.HELIPAD)


func _has_missile_guard(seat: Dictionary, at: Vector3) -> bool:
	return _missile_guard(seat, at) != null


## The missile man of the game's own guards there, or null.
func _missile_guard(seat: Dictionary, at: Vector3) -> Variant:
	for sq: Variant in seat.cmd.game.squads:
		if _owns(seat, sq) and sq.has_meta(GUARDS):
			for man: Variant in sq.alive():
				if _has_missiles(man) and man.body.global_position.distance_to(at) < GUARDS_NEAR:
					return man
	return null


func _has_missiles(man: Variant) -> bool:
	return man.body.cls.kind == load(SOLDIER).Kind.MANPADS


## The base of his nearest the enemy's gate, as the game itself picks it, unless that is a starting
## base or the one on rich ground beside it. The gate stays where it is, so this changes only when a
## base is built or lost.
func _front_post(seat: Dictionary) -> Variant:
	var base: Variant = seat.cmd.war._front_base(seat.team)
	return null if base == null or base.og or seat.cmd.net.is_main_fob(base) or _is_rear(seat, base) \
		else base.global_position


## His bases, but not the one on rich ground: his second base is the one towards the enemy.
func _bases(seat: Dictionary) -> int:
	var net: Variant = seat.cmd.net
	return net.fobs_owned(seat.team) - net.fobs.filter(func(base: Variant) -> bool:
		return _owns(seat, base) and base.hp > 0.0 and _is_rear(seat, base)).size()


## The base that fubarfor_economy.gd founds on rich ground beside a headquarters.
func _is_rear(seat: Dictionary, base: Variant) -> bool:
	return base.get_instance_id() == seat.get("economy", {}).get("rear", {}).get("base", 0)


## The game's planner gives no orders to a squad with this tag, and the men get the same kind of
## order as the game's own guards at a headquarters, who never leave. The missile man stands across from
## the guards' own, or one burst of rockets could take both.
##
## All the same, the game calls whoever is near to a gun that nobody mans, or into a bunker or a tower, unless he
## leads his squad. In a match on 22 December his missile man at the front base went to and fro between his post
## and a gun for the last five minutes, and whoever has to walk doesn't fire. So the missile man leads his team.
## The other one may go where he is called.
func _stand(seat: Dictionary, sq: Variant, post: Vector3) -> void:
	sq.set_meta(&"stage_hold", true)
	sq.objective = post
	var men: Array = sq.alive().duplicate()
	men.sort_custom(func(a: Variant, b: Variant) -> bool: return _has_missiles(a) and not _has_missiles(b))
	if _has_missiles(men[0]) and not is_same(sq.leader, men[0]):
		sq.make_leader(men[0])
	var guard: Variant = _missile_guard(seat, post)
	var away := Vector3(POST_RADIUS, 0.0, 0.0)
	if guard != null:
		# Where he was sent, not where he is: whoever has to walk doesn't fire.
		var his: Vector3 = guard.order_at if guard.has_order() else guard.body.global_position
		var from: Vector3 = (post - his) * Vector3(1, 0, 1)
		away = from.normalized() * POST_RADIUS if from.length() > 1.0 else away
	for i in men.size():
		if not _has_missiles(men[i]) and _is_called(men[i], post):
			continue
		var side := away.rotated(Vector3.UP, TAU * i / men.size())
		var spot: Vector3 = seat.cmd.game._free_spot(post + side)
		var off := Vector2(men[i].order_at.x - spot.x, men[i].order_at.z - spot.z)
		if not men[i].has_order() or off.length() > POST_STEP:
			men[i].take_order(spot, null, 2.0, true)


## Whether he is at a gun near the post, on his way to one, or in a building there or on his way.
func _is_called(man: Variant, post: Vector3) -> bool:
	if man.body.global_position.distance_to(post) > CALLED_NEAR:
		return false
	return is_instance_valid(man.body.on_gun) or is_instance_valid(man.order_house) \
		or (is_instance_valid(man.gun_walk) and is_same(man.gun_walk.walker, man.body))


static func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team \
		and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)
