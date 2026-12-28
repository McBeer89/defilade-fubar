extends RefCounted
## GAMBIT's table of squads counts all that FUBAR has, and he buys rifle squads. fubarfor.gd, beside this file, runs it
## every second of the match, inside his own turn. What it remembers is in seat.squad_table.
##
## GAMBIT buys his squads by a table: so many machine-gun teams, support squads and rocket teams by so many minutes. He
## counts the ones he has by the list of those he can give orders to. Squads that FUBAR's own parts lead aren't on it: those
## who gather for a flag, those who guard his bases. So the table took them for missing, and bought them again. In a player's
## match of 27 December 2026, 14:02, FUBAR had 15 support squads made in ten minutes, GAMBIT seven. At 5:03 FUBAR's parts
## led 7 of his 12 squads, at 10:05 12 of 22.
##
## A support squad is an engineer and two riflemen for 59 supply: made to dig, with few magazines, and slow to fire. GAMBIT's
## own attacks mostly go without them. So here the table reads anew every second with those squads on the list, and that
## reading holds until the next. GAMBIT also makes one squad of six out of two of them and counts it as one. Here it is two.
##
## GAMBIT never buys a rifle squad, his table has none. FUBAR's has: nine men with a marksman, a medic and a man with
## rockets. They are paid as GAMBIT pays for his: not from what he holds for a base, a lorry or his next vehicle.
##
## Three more of GAMBIT's rules order support squads, for the enemy's supply road: six men who go there with mines, and three
## after them. They don't ask how many he has, or see only the free ones. They may have three squads more than the table
## wants. With more than that alive, they wait.

const ARMY := "res://scripts/logistics/gambit_army.gd"
const CARDS := "res://scripts/logistics/squad_cards.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const PURSE := "res://scripts/logistics/gambit_purse.gd"
const GROWTH := "res://scripts/logistics/gambit_growth.gd"
const SETTINGS := "res://scripts/core/rts_settings.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const SHUT := "res://scripts/logistics/gambit_shut.gd"
const CORDON := "res://scripts/logistics/gambit_cordon.gd"
const RELAY := "res://scripts/logistics/gambit_relay.gd"
const HELD := &"stage_hold"
## The table reads by itself again a second after this, should a turn of his come late.
const HOLDS_S := 2.0
const RIFLES := 0
const SUPPORT := 9
const SUPPORT_MEN := 3
const FOR_THE_ROAD := 3
## Whom GAMBIT has ordered for the road is left alone for so long. He himself waits as long for them before he orders others.
const ROAD_S := 180.0
const DUE: Array[float] = [150.0, 330.0, 540.0, 750.0, 960.0, 1170.0]
## With fewer men left it counts as gone, and he buys the next.
const WHOLE := 5
const NAMES := {0: "rifle", 1: "machine-gun", 2: "rocket", 9: "support"}

var _seats := {}


func run(seat: Dictionary, now: float) -> bool:
	var his: Dictionary = seat.get_or_add("squad_table", {"rifles": 0, "led": {}, "men": {}, "told": {}})
	_seats[seat.key] = seat
	if not _fits(seat.cmd, seat.team):
		_say(seat, now, "an update changed how squads are bought. He buys them as GAMBIT does")
		return true
	var table: Dictionary = _reads(seat, his)
	if not table.is_empty():
		_road_waits(seat, table, now)
		_buys_rifles(seat, his, table, now)
	return true


## The table reads for itself again at GAMBIT's next turn.
func paused(stopped: bool) -> void:
	if stopped:
		for seat: Dictionary in _seats.values():
			_lets_go(seat)


func give_back(seat: Dictionary) -> void:
	_lets_go(seat)
	_seats.erase(seat.key)
	seat.erase("squad_table")


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("squad_table", {})
	var table: Dictionary = load(ARMY)._st.get(seat.team, {}).get("have", {})
	var has := []
	for card: int in NAMES:
		if table.get(card, 0) > 0:
			var led: int = his.get("led", {}).get(card, 0)
			has.append("%d %s%s" % [table[card], NAMES[card], " (%d led by him)" % led if led > 0 else ""])
	return "squads that count: %s, rifle squads bought: %d" % [", ".join(has) if not has.is_empty() else "none", his.get("rifles", 0)]


## The marks come off for the length of one reading, in which nothing else happens, and go back on.
func _reads(seat: Dictionary, his: Dictionary) -> Dictionary:
	var army: Script = load(ARMY)
	var led: Array = seat.cmd.game.squads.filter(func(squad: Variant) -> bool:
		return _is_his(seat, squad) and squad.has_meta(HELD))
	var marks: Array = led.map(func(squad: Variant) -> Variant: return squad.get_meta(HELD))
	his.led = {}
	for squad: Variant in led:
		squad.remove_meta(HELD)
		if squad.has_meta(&"card") and not squad.alive().is_empty():
			var card: int = squad.get_meta(&"card")
			his.led[card] = his.led.get(card, 0) + 1
	if army._st.has(seat.team):
		army._st[seat.team].t = -INF
	army.look(seat.cmd, seat.team)
	for i: int in led.size():
		led[i].set_meta(HELD, marks[i])
	var table: Dictionary = army._st.get(seat.team, {})
	if not table.is_empty():
		for squad: Variant in seat.cmd._my_squads(seat.team) + led:
			if squad.has_meta(&"card") and squad.get_meta(&"card") == SUPPORT:
				table.have[SUPPORT] += maxi(roundi(squad.alive().size() / float(SUPPORT_MEN)) - 1, 0)
		table.t = seat.cmd._now() + HOLDS_S
	return table


func _lets_go(seat: Dictionary) -> void:
	# Seats of an earlier match may still be here.
	if not is_instance_valid(seat.cmd):
		return
	var books: Variant = load(ARMY).get("_st") if ResourceLoader.exists(ARMY) else null
	if books is Dictionary and books.get(seat.team, {}).get("t", 0.0) > seat.cmd._now():
		books[seat.team].t = seat.cmd._now()


## Each of the three asks when it last ordered, and waits a minute or longer from then. What the table wants is asked as if he
## weren't short of men: then it always wants one more than he has.
func _road_waits(seat: Dictionary, table: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var army: Script = load(ARMY)
	var wants: Dictionary = army.want(cmd.economy.match_t(seat.team), table.merged({"hands": false, "men": army.TOP}, true))
	if table.have[SUPPORT] < wants[SUPPORT] + FOR_THE_ROAD:
		return
	if not _has_road_rules(seat):
		_say(seat, now, "an update changed how squads for the enemy's supply road are bought. GAMBIT buys them as he likes")
		return
	cmd.war.force.frontal(seat.team).gambit.ambush._ordered_t = cmd._now()
	load(RELAY)._asked[seat.team] = cmd._now()
	var asked: Dictionary = load(SHUT)._ask.get(seat.team, {})
	if asked.has("t"):
		load(CORDON)._got[seat.team] = asked.t
	_say(seat, now, "%d support squads are enough: no more for the enemy's supply road for now" % table.have[SUPPORT])


## Whether GAMBIT has ordered this squad for the enemy's supply road and it is about to set out. Then it isn't called to a flag, to
## a base with somebody in it, or into a helicopter. While GAMBIT sends nobody there it is as free as any other.
static func is_for_the_road(cmd: Variant, team: int, squad: Variant) -> bool:
	if not squad.has_meta(&"support") or not ResourceLoader.exists(SHUT) or not load(SHUT).get("_ask") is Dictionary:
		return false
	var ambush: Variant = _ambush(cmd, team)
	if ambush != null and ambush.get("_next_at") is float and ambush._next_at > cmd._now():
		return false
	var asked: Dictionary = load(SHUT)._ask.get(team, {})
	return asked.get("t") is float and asked.get("had") is Array and cmd._now() - asked.t < ROAD_S and not squad.get_instance_id() in asked.had


static func _has_road_rules(seat: Dictionary) -> bool:
	var ambush: Variant = _ambush(seat.cmd, seat.team)
	return ambush != null and ambush.get("_ordered_t") is float \
		and [[SHUT, "_ask"], [CORDON, "_got"], [RELAY, "_asked"]].all(func(one: Array) -> bool:
			return ResourceLoader.exists(one[0]) and load(one[0]).get(one[1]) is Dictionary)


## GAMBIT's rule for the enemy's supply road, or null if there is none.
static func _ambush(cmd: Variant, team: int) -> Variant:
	var force: Variant = cmd.war.get("force") if cmd.get("war") != null else null
	var front: Variant = force.frontal(team) if force != null and force.has_method("frontal") else null
	var plan: Variant = front.get("gambit") if front != null else null
	return plan.get("ambush") if plan != null else null


## One squad at a time, for as long as he has fewer than DUE says for this minute.
func _buys_rifles(seat: Dictionary, his: Dictionary, table: Dictionary, now: float) -> void:
	var minute: float = seat.cmd.economy.match_t(seat.team)
	var due := DUE.filter(func(from: float) -> bool: return from <= minute).size()
	var next := _rifles(seat, his.men) + 1
	if next > due or not _has_second_base(seat, minute) or not _has_men_for_it(seat, table):
		return
	var bank: Variant = seat.cmd.net
	var had: float = bank.balance(seat.team)
	if load(ARMY)._order(seat.cmd.economy, seat.team, table, RIFLES, _put_aside(seat, table, minute), minute, "%d of %d" % [next, due]):
		his.rifles += 1
		_say(seat, now, "a rifle squad ordered, %d of %d by now, for %.0f of %.0f" % [next, due, had - bank.balance(seat.team), had])


## In the opening the second base comes first.
static func _has_second_base(seat: Dictionary, minute: float) -> bool:
	return minute >= load(ARMY).OPENING_S or seat.cmd.net.fobs_owned(seat.team) >= 2


## Whether nine more fit in GAMBIT's army, and his side has them. With a factory a crew is left over for the next vehicle.
static func _has_men_for_it(seat: Dictionary, table: Dictionary) -> bool:
	var squad: int = load(CARDS).men_of(RIFLES)
	var left: float = seat.cmd.net.men(seat.team)
	if seat.cmd.net.producer(seat.team, load(FACILITY).Kind.FACTORY) != null:
		left -= load(ARMY).CREW
	return left >= squad and load(ARMY).top(table) - table.men >= squad


## What he doesn't touch for them: GAMBIT's own least, a base that men are on their way to, one more that he saves for, what
## his purse holds, and what he keeps for his next vehicle.
static func _put_aside(seat: Dictionary, table: Dictionary, minute: float) -> float:
	var cmd: Variant = seat.cmd
	var bases := int(cmd.staking_party(seat.team)) + int(load(GROWTH).goes(seat.team))
	var purse: Variant = load(PURSE).of(cmd.economy, seat.team)
	var least: float = load(SETTINGS).i().ai_bank_floor + bases * cmd.net.fob_price(seat.team) + (purse.keep if purse != null else 0.0)
	var word: String = cmd.economy.pass_said.get(seat.team, [0, ""])[1]
	# On a copy: it notes there since when GAMBIT has been saving, and he stops after 75 s.
	return least + load(ARMY)._kept(cmd.economy, seat.team, table.duplicate(), load(ARMY).want(minute, table), word, least,
		cmd.income_rate(seat.team), cmd._now())


## Those with enough men left, and those on order. GAMBIT may put one together with two men who were sent ahead, and then the
## squad has no kind any more. So its men are known from when they came.
func _rifles(seat: Dictionary, known: Dictionary) -> int:
	var n := 0
	for squad: Variant in seat.cmd.game.squads:
		if not _is_his(seat, squad):
			continue
		var men: Array = squad.alive().map(func(man: Variant) -> int: return man.get_instance_id())
		if squad.has_meta(&"card") and squad.get_meta(&"card") == RIFLES:
			for man: int in men:
				known[man] = true
		n += int(men.filter(func(man: int) -> bool: return man in known).size() >= WHOLE)
	var unit: int = load(CARDS).unit_of(RIFLES)
	for shed: Variant in seat.cmd.net.facilities:
		if _is_his(seat, shed) and shed.kind == load(FACILITY).Kind.BARRACKS:
			n += Array(shed.queue).count(unit)
	return n


## Where generals share a side, each has his own table in his own turn.
static func _is_his(seat: Dictionary, what: Variant) -> bool:
	return is_instance_valid(what) and what.team == seat.team and (seat.force < 0 or load(BOTS).seat_of(what) == seat.force)


static func _fits(cmd: Variant, team: int) -> bool:
	return ResourceLoader.exists(ARMY) and load(ARMY).get("_st") is Dictionary \
		and _rules(load(ARMY), {"look": 2, "want": 2, "top": 1, "_kept": 8, "_order": 7}) \
		and load(ARMY).get("OPENING_S") is float and load(ARMY).get("CREW") is int and load(ARMY).get("TOP") is int \
		and load(ARMY)._st.get(team, {}).get("t", 0.0) is float \
		and _rules(load(CARDS), {"men_of": 1, "unit_of": 1}) and _rules(load(PURSE) if ResourceLoader.exists(PURSE) else null, {"of": 2}) \
		and _rules(load(GROWTH) if ResourceLoader.exists(GROWTH) else null, {"goes": 1}) \
		and load(SETTINGS).i().get("ai_bank_floor") is float and cmd.get("economy") != null and cmd.economy.get("pass_said") is Dictionary \
		and cmd.economy.has_method("match_t") and ["_now", "staking_party", "income_rate"].all(cmd.has_method) \
		and ["fobs_owned", "producer", "men", "balance", "fob_price"].all(cmd.net.has_method)


static func _rules(rules: Variant, called: Dictionary) -> bool:
	var has := {}
	while rules != null:
		for method: Dictionary in rules.get_script_method_list():
			has.get_or_add(String(method.name), method.args.size())
		rules = rules.get_base_script()
	return called.keys().all(func(name: String) -> bool: return has.get(name, -1) == called[name])


func _say(seat: Dictionary, now: float, what: String) -> void:
	var told: Dictionary = seat.squad_table.told
	if not told.has(what):
		told[what] = true
		print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
