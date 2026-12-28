extends RefCounted
## FUBAR founds a base on the rich place in the middle of the map. fubarfor.gd, beside this file, runs it every second
## of the match, inside his own turn. What it remembers is in seat.middle.
##
## A truck brings 1.85 times as much to a base on the square there, and it lies within 45 m of the middle flag on most
## maps. The game lets a base be founded by anybody within 46 m. So his men at that flag need not take a step for it.
##
## GAMBIT leaves the squares near the flags between the two sides out, and waits for his men before he founds a second
## base in front, often with the price of two in the bank. Here that base goes onto the square as soon as he has his
## first one, the money and a man near it. It isn't founded where he knows of more enemies than men of his own, or near a
## flag they hold. All others stay GAMBIT's.
##
## GAMBIT's own next base would often lie beside the square, and nothing can stand within 184 m of it afterwards. So it waits
## while his first men are on their way to the flag there (fubarfor_farther.gd leads them) and somebody of his is near enough
## to found one that shuts it, or while another man has less than a minute to walk. A delivery can bring the price between two
## seconds, so this part listens for it. Once his first men go in, or are there before the money is, the square is planned as
## GAMBIT plans a base of his: he keeps the price for it, and his digger drives there and builds it. If the enemy comes, the
## plan is dropped and GAMBIT goes on with his own.
##
## As long as nobody is that near, GAMBIT isn't kept from his next base. On a large map his first men walk for four minutes: in
## a player's match of 26 December 2026, 23:36, it waited from 0:55 on, and at 4:03 the enemy had three bases and he had two.
##
## fubarfor_first_four.gd, beside this file, sends four of his first eight there instead of two where he has the shorter way.
##
## With a player on his side the middle is theirs for the first five minutes.
##
## The log says once who has the shorter way there, and in every minute's line why no base stands there yet.

const FIRST_FOUR := "user://mods/fubar/fubarfor_first_four.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const FAIR := "res://scripts/logistics/gambit_fair.gd"
const GROWTH := "res://scripts/logistics/gambit_growth.gd"
const PURSE := "res://scripts/logistics/gambit_purse.gd"
const RICH := "res://scripts/logistics/gambit_rich.gd"
const AHEAD := "res://scripts/logistics/gambit_digger.gd"

## In the middle, neither gate is more than this many times as far off as the other. GAMBIT's own number.
const HALF := 1.2
## The flag in the middle lies this near to that place, or to the point halfway between the gates: at most 114 m on the 50 maps of
## the recordings.
const MIDDLE_M := 150.0
## A base this near to the square's middle earns more than elsewhere.
const PAYS_M := 60.0
## At 24 m from the square's middle a truck still brings 1.4 times as much as elsewhere.
const FROM_MIDDLE: Array[float] = [0.0, 6.0, 12.0, 18.0, 24.0]
const ROUND := 12
## If nothing can stand there now.
const AGAIN_S := 10.0
const MOST := 3
## GAMBIT's own next base waits for a man this near who has come nearer lately, but for no more than so many seconds in a
## match. While it waits he doesn't save for a base either, so it never does before the price is there, and it goes on soon
## after.
const COMING_M := 200.0
const NEARER_M := 3.0
const LATELY_S := 4.0
const WAITS_S := 60
const GOES_ON_S := 2.0
## For his first men it waits longer: they gather, go in and fight for the flag, which is this near to the square.
const FIRST_WAITS_S := 180
const FLAG_M := 70.0
const PLAYERS_S := 300.0
## GAMBIT founds one short of its planned place if a man is this many times STAKE_R from it. His nearest man may walk on for
## a few seconds before he does.
const SHORT_OF_PLAN := 2.2
const WALKS_ON_M := 12.0

## The generals who wait without the price, by their commander's id and their side: what a base costs them.
var _waits_for_money := {}


func run(seat: Dictionary, now: float) -> bool:
	var his: Dictionary = seat.get_or_add("middle", {"look": 0.0, "founded": 0, "waited": 0, "first_waited": 0, "off": INF,
		"nearer": 0.0, "why": "", "told": false, "plan": {}, "plans": 0, "next_plan": 0.0,
		"four": load(FIRST_FOUR).new()})
	var cmd: Variant = seat.cmd
	_waits_for_money.erase([cmd.get_instance_id(), seat.team])
	if not his.four.is_over:
		var said: String = his.four.step(seat, flag_in_the_middle(cmd, seat.team) if cmd.net.points != null else null, now)
		if said != "":
			_say(seat, now, said)
	if his.founded < 0 or his.founded >= MOST or now < his.look:
		return true
	if not _fits(cmd):
		his.founded = -1
		his.why = "an update changed how a base is founded"
		print("[fubarfor] an update changed how a base is founded: the rich place in the middle is left to chance")
		return true
	var squares := _squares(seat)
	if not his.told:
		his.told = true
		_say(seat, now, _who_is_nearer(seat, squares))
	his.why = _not_now(seat, squares, now)
	if his.why != "":
		_drop_plan(seat, his)
		return true
	for square: Vector3 in squares:
		if _has_base(seat, square):
			his.why = "his side has one there"
			if not his.plan.is_empty():
				_founded(seat, his, square, _base_at(seat, square).global_position, now)
			continue
		if _place(cmd, seat.team, square, [], true) == Vector3.INF:
			his.why = "nothing can stand there now"
			his.look = now + AGAIN_S
			_drop_plan(seat, his)
			continue
		var is_theirs: bool = not load(GROWTH).quiet(cmd, seat.team, square) or load(PURSE).hot(cmd, seat.team, square)
		if is_theirs:
			_drop_plan(seat, his)
		var first: String = _first_men(seat, square)
		var pays: bool = cmd.net.balance(seat.team) >= cmd.net.fob_price(seat.team)
		if first != "" and his.first_waited < FIRST_WAITS_S and _keeps_free(seat, his, square, pays):
			his.first_waited += 1
			if his.first_waited == 1:
				_say(seat, now, "his next base waits for his first men: the rich place in the middle is to stay free")
		var men := _men(seat, square)
		if men.is_empty() and first == "":
			his.why = "no man of his is within %.0f m" % COMING_M
			_drop_plan(seat, his)
			continue
		if is_theirs:
			his.why = "the enemy is there"
			continue
		var at := Vector3.INF if men.is_empty() else _place(cmd, seat.team, square, men, true)
		if at != Vector3.INF and pays:
			if cmd.net.build_fob(at, seat.team, true) == null:
				his.why = "the game refused it"
				continue
			_founded(seat, his, square, at, now)
			return true
		if at != Vector3.INF:
			his.why = "the money isn't there"
			_plan(seat, his, square, men, now)
		elif first == "goes in" or _shut_by_plan(seat, square):
			his.why = "his men go there"
			_plan(seat, his, square, [], now)
		elif first != "":
			his.why = "his first men are on their way"
		elif not pays:
			his.why = "the money isn't there"
		else:
			his.why = "his men aren't near enough yet"
			if his.waited < WAITS_S and _comes(his, men, square, now):
				his.waited += 1
				_wait(cmd, seat.team)
	return true


func give_back(seat: Dictionary) -> void:
	_waits_for_money.erase([seat.cmd.get_instance_id(), seat.team])
	if seat.has("middle"):
		_drop_plan(seat, seat.middle)
	seat.erase("middle")


func line(seat: Dictionary) -> String:
	var why: String = seat.get("middle", {}).get("why", "")
	return "" if why == "" else "no base in the middle: " + why


## Whoever has the shorter way there mostly gets it.
func _who_is_nearer(seat: Dictionary, squares: Array) -> String:
	if squares.is_empty():
		return "no rich place lies in the middle of this map"
	var ours := _off(seat.cmd._gate_of(seat.team), squares[0])
	var theirs := _off(load(FAIR).their_gate(seat.cmd, seat.team), squares[0])
	return "the rich place in the middle is at (%.0f, %.0f), %.0f m from his gate and %.0f m from the enemy's: %s" % [squares[0].x, squares[0].z,
		ours, theirs, "he is nearer" if ours < theirs else "the enemy is nearer" if theirs < ours else "both are as near"]


## What has to be so before he looks at the place itself, or nothing.
func _not_now(seat: Dictionary, squares: Array, now: float) -> String:
	var net: Variant = seat.cmd.net
	if squares.is_empty():
		return "no rich place lies there"
	if load(PURSE).ending(seat.cmd.game):
		return "the match is nearly over"
	if now < PLAYERS_S and _has_a_player(seat):
		return "it is the player's until %d:00" % (PLAYERS_S / 60.0)
	if net.hq_due_now(seat.team):
		return "his headquarters comes first"
	return "" if _has_one_in_front(seat) else "he needs one in front first"


## Which step his first men are at, if they are on their way to the flag beside this place, or nothing.
func _first_men(seat: Dictionary, square: Vector3) -> String:
	var theirs: Dictionary = seat.get("farther", {})
	var step: String = theirs.get("step", "")
	return step if step in ["starts", "gathers", "goes in"] and _off(theirs.flag.at, square) <= FLAG_M else ""


## Whether GAMBIT's own next base had to wait for it now. One that he has planned too near is dropped: he plans it anew
## afterwards.
func _keeps_free(seat: Dictionary, his: Dictionary, square: Vector3, pays: bool) -> bool:
	var cmd: Variant = seat.cmd
	var shut := _shut_by_plan(seat, square) or _shut_short_of_plan(seat, square)
	if shut:
		cmd._stakes.erase(seat.team)
	if _is_planned(seat, his) or not _could_shut(seat, square):
		return shut
	if pays:
		_wait(cmd, seat.team)
	else:
		_listen(cmd, seat.team)
	return shut or pays


## GAMBIT's digger drives ahead to where his next base will be. If that is far enough away, he goes on with it: this one can
## be founded after it.
func _goes_elsewhere(seat: Dictionary, square: Vector3) -> bool:
	var ahead: Variant = load(AHEAD)._st.get(seat.team, {}).get("at")
	return ahead != null and _off(ahead, square) >= seat.cmd.net.own_spacing()


## Whether a man or a digger of his is so near that GAMBIT could found one at once that keeps this one from standing. He picks
## the place first and asks his digger's only if he finds none.
func _could_shut(seat: Dictionary, square: Vector3) -> bool:
	var net: Variant = seat.cmd.net
	return net.nearest_man(square, seat.team) < net.own_spacing() + net.STAKE_R


## He plans none for the next two seconds.
func _wait(cmd: Variant, team: int) -> void:
	cmd._expand_blocked[team] = cmd._now() - cmd.EXPAND_RETRY + GOES_ON_S


## A delivery can bring the price in the second before GAMBIT's turn, and he would found at once. If he waited without the
## price as well, he wouldn't save for it.
func _listen(cmd: Variant, team: int) -> void:
	_waits_for_money[[cmd.get_instance_id(), team]] = cmd.net.fob_price(team)
	if not cmd.net.supply_changed.is_connected(_money_came):
		cmd.net.supply_changed.connect(_money_came)


## From the game, with all that this side has now.
func _money_came(team: int, amount: float) -> void:
	for who: Array in _waits_for_money.keys():
		var cmd: Variant = instance_from_id(who[0])
		if cmd == null:
			_waits_for_money.erase(who)
		elif who[1] == team and amount >= _waits_for_money[who]:
			_wait(cmd, team)


## Whether a base that GAMBIT has planned himself would keep this one from standing.
func _shut_by_plan(seat: Dictionary, square: Vector3) -> bool:
	var plan: Dictionary = seat.cmd._stakes.get(seat.team, {})
	return not plan.is_empty() and not is_same(plan, seat.middle.plan) and plan.get("force", -1) in [-1, seat.force] \
		and _off(plan.at, square) < seat.cmd.net.own_spacing()


## Whether he could found one that he has planned farther off so far short of its place that it would.
func _shut_short_of_plan(seat: Dictionary, square: Vector3) -> bool:
	var cmd: Variant = seat.cmd
	var plan: Dictionary = cmd._stakes.get(seat.team, {})
	var short_of: float = cmd.net.STAKE_R * SHORT_OF_PLAN
	if plan.is_empty() or is_same(plan, seat.middle.plan) or not plan.get("force", -1) in [-1, seat.force] \
			or _off(plan.at, square) >= cmd.net.own_spacing() + short_of or cmd.net.nearest_man(plan.at, seat.team) >= short_of + WALKS_ON_M:
		return false
	var at: Vector3 = cmd._stake_short_site(seat.team, plan.at)
	return at != Vector3.INF and _off(at, square) < cmd.net.own_spacing() + WALKS_ON_M


## Plans it as GAMBIT does one that nobody is near enough to found yet: from then on he keeps the price for it and sends
## his digger. He founds it himself if he comes to it before this part does.
func _plan(seat: Dictionary, his: Dictionary, square: Vector3, men: Array, now: float) -> void:
	var cmd: Variant = seat.cmd
	if his.plans >= MOST or now < his.next_plan or _goes_elsewhere(seat, square) or (cmd._stakes.has(seat.team) and not _shut_by_plan(seat, square)):
		return
	var at := _place(cmd, seat.team, square, men, false)
	if at == Vector3.INF:
		his.next_plan = now + AGAIN_S
		return
	his.plans += 1
	his.plan = {"at": at, "t": cmd._now(), "moved": cmd._now(), "best": cmd.net.nearest_man(at, seat.team), "force": seat.force}
	cmd._stakes[seat.team] = his.plan
	_waits_for_money.erase([cmd.get_instance_id(), seat.team])
	# With the money there GAMBIT founds one up to 100 m short of its place, beside the nearest man. Not one that is in his book
	# of rich places, if the ground is worse there.
	load(RICH)._st.get_or_add(seat.team, {}).fubarfor = at
	_say(seat, now, "his next base is planned on the rich place in the middle, at (%.0f, %.0f): his digger goes there" % [at.x, at.z])


## GAMBIT drops it himself if nobody comes nearer to it for two minutes.
func _is_planned(seat: Dictionary, his: Dictionary) -> bool:
	return not his.plan.is_empty() and is_same(seat.cmd._stakes.get(seat.team), his.plan)


func _drop_plan(seat: Dictionary, his: Dictionary) -> void:
	if _is_planned(seat, his):
		seat.cmd._stakes.erase(seat.team)
	his.plan = {}
	load(RICH)._st.get(seat.team, {}).erase("fubarfor")


func _founded(seat: Dictionary, his: Dictionary, square: Vector3, at: Vector3, now: float) -> void:
	_drop_plan(seat, his)
	his.founded += 1
	his.look = now + AGAIN_S
	seat.cmd._last_expand[seat.team] = seat.cmd._now()
	_say(seat, now, "a base founded on the rich place in the middle, at (%.0f, %.0f), %.0f m from its square" % [at.x, at.z, _off(at, square)])


func _has_base(seat: Dictionary, square: Vector3) -> bool:
	return _base_at(seat, square) != null


func _base_at(seat: Dictionary, square: Vector3) -> Variant:
	for base: Variant in seat.cmd.net.fobs:
		if is_instance_valid(base) and base.team == seat.team and base.hp > 0.0 and _off(base.global_position, square) <= PAYS_M:
			return base
	return null


## The rich places that are neither side's.
func _squares(seat: Dictionary) -> Array:
	return _rich_in_the_middle(seat.cmd, seat.team)


## The flag in the middle of the map, for all parts, or null: the one nearest to the rich place there, or to the point halfway
## between the gates where there is no such place. Until 27 December 2026 the ways from the gates to the flag decided, neither more
## than 1.2 times the other. On 10 of 50 maps that found none or one at the side. In a player's match of 11:30 the flag in the middle
## was at 1.22, and he gathered for one 448 m from there.
static func flag_in_the_middle(cmd: Variant, team: int) -> Variant:
	var halfway: Vector3 = (cmd._gate_of(team) + load(FAIR).their_gate(cmd, team)) * 0.5
	var middle: Vector3 = _nearest_to(halfway, _rich_in_the_middle(cmd, team), halfway)
	var best: Variant = null
	for flag: Variant in cmd.net.points.points:
		if _off(flag.at, middle) <= (MIDDLE_M if best == null else _off(best.at, middle)):
			best = flag
	return best


static func _nearest_to(at: Vector3, places: Array, otherwise: Vector3) -> Vector3:
	return places.reduce(func(best: Vector3, place: Vector3) -> Vector3: return place if _off(place, at) < _off(best, at) else best, places[0]) \
		if not places.is_empty() else otherwise


static func _rich_in_the_middle(cmd: Variant, team: int) -> Array:
	var ours: Vector3 = cmd._gate_of(team)
	var theirs: Vector3 = load(FAIR).their_gate(cmd, team)
	return cmd.game.arena.flags.filter(func(square: Vector3) -> bool:
		return _off(square, ours) <= _off(square, theirs) * HALF and _off(square, theirs) <= _off(square, ours) * HALF)


## His men who aren't farther than COMING_M from there. Not those who go with his digger to where GAMBIT founds the next base.
func _men(seat: Dictionary, square: Vector3) -> Array:
	var bases: Variant = seat.get("bases", {}).get("own")
	var with_digger: Array = bases.front.with_it() if bases != null else []
	return seat.cmd.game.soldiers.filter(func(man: Variant) -> bool:
		return is_instance_valid(man) and seat.cmd.net.can_stake(man, seat.team) and _off(man.global_position, square) <= COMING_M \
			and _is_his(seat, man) and not man in with_digger)


## Whether the nearest of them is nearer than the nearest has been, now or a moment ago.
func _comes(his: Dictionary, men: Array, square: Vector3, now: float) -> bool:
	var off: float = men.reduce(func(least: float, man: Variant) -> float: return minf(least, _off(man.global_position, square)), INF)
	if off <= his.off - NEARER_M:
		his.off = off
		his.nearer = now
	return now - his.nearer < LATELY_S


## Where a player could build with one of these men near enough to found it, as near to the square's middle as can be, or
## Vector3.INF. Without men, wherever something could stand. His own bases may stand nearer to each other by a player's rule
## than by GAMBIT's.
func _place(cmd: Variant, team: int, square: Vector3, men: Array, by_players: bool) -> Vector3:
	for metres in FROM_MIDDLE:
		for i in ROUND if metres > 0.0 else 1:
			var at := Vector3(square.x, 0.0, square.z) + Vector3(metres, 0.0, 0.0).rotated(Vector3.UP, TAU * i / ROUND)
			if (men.is_empty() or men.any(func(man: Variant) -> bool: return _off(man.global_position, at) <= cmd.net.STAKE_R)) \
					and cmd.net.placement_error(at, team, by_players) == "":
				return at
	return Vector3.INF


## Beside his headquarters. One that is still being built counts.
func _has_one_in_front(seat: Dictionary) -> bool:
	return seat.cmd.net.fobs.any(func(base: Variant) -> bool:
		return is_instance_valid(base) and base.team == seat.team and base.hp > 0.0 and _is_his(seat, base) and not base.post \
			and not base.og and not seat.cmd.net.is_main_fob(base))


## Whether somebody who isn't a bot has a headquarters on his side.
func _has_a_player(seat: Dictionary) -> bool:
	var bots: Script = load(BOTS)
	return seat.cmd.net.fobs.any(func(base: Variant) -> bool:
		return is_instance_valid(base) and base.team == seat.team and base.hp > 0.0 and not _is_his(seat, base) \
			and bots.person(seat.cmd.game, seat.team, bots.seat_of(base)))


func _is_his(seat: Dictionary, one: Variant) -> bool:
	return seat.force < 0 or load(BOTS).seat_of(one) == seat.force


static func _fits(cmd: Variant) -> bool:
	return cmd.has_method("_gate_of") and cmd.has_method("_now") and cmd.has_method("_stake_short_site") and cmd.net.has_signal("supply_changed") and cmd.get("_expand_blocked") is Dictionary \
		and cmd.get("_last_expand") is Dictionary and cmd.get("_stakes") is Dictionary and cmd.get("EXPAND_RETRY") != null \
		and "arena" in cmd.game and cmd.game.arena != null and "soldiers" in cmd.game \
		and ["placement_error", "build_fob", "can_stake", "fob_price", "balance", "is_main_fob", "own_spacing", "nearest_man", "hq_due_now"].all(
			cmd.net.has_method) \
		and cmd.net.get("STAKE_R") != null and [FAIR, GROWTH, PURSE, RICH, AHEAD].all(func(path: String) -> bool: return ResourceLoader.exists(path)) \
		and load(AHEAD).get("_st") is Dictionary and load(RICH).get("_st") is Dictionary


static func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
