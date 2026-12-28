extends RefCounted
## FUBAR takes back a flag on his own side, and takes the one in the middle, with enough men at once. fubarfor.gd, beside this
## file, runs it every second of the match, inside his own turn. What it remembers is in seat.first_attack.
##
## GAMBIT's attack sets out 20 s after everybody who belongs to it has come together, if they are at least six. In the match
## of 26 December 2026, 23:36, nine men came to the middle flag that way, at 9:50, and lost eight against four. The others
## of his 44 men were going to flags in squads of two to five, and 14 of them walked round the edge of the map.
##
## So while the middle flag isn't his, new squads don't go anywhere alone: they gather out of sight of it until they are
## enough, and go in together. And until the first time, nobody leaves for the edge of the map, nor while a flag on his own
## side is to be taken back.
##
## Each of GAMBIT's rules takes squads for itself, whatever another one has planned for them. A squad with a mark of the
## game's own is on none of his lists (HELD). So the squads that this part leads have it, and lose it when the flag is his or
## the attack is over. Until then every order comes from here: one for the squad, and one for each man, for as a squad they
## stop again and again on their way.
##
## A flag that the enemy holds on his own side comes before the middle one. In a player's match of 27 December 2026, 09:44, he lost
## one 362 m from his headquarters at 11:00. The enemy had seven men there, later two, at the end one. GAMBIT formed two
## attacks on it. The men of the first were sent after others, those of the second were called to his headquarters one squad
## after the other. After an attack that ended so GAMBIT's plan leaves a target out for 75 s, so the third one went with 20 men
## to a flag 850 m off, and nobody came to this one in nine minutes.
##
## With all of those his and FUBAR clearly ahead, the free squads go for the nearest weakly held flag or base of the enemy's, in
## the same way. fubarfor_presses.gd says when, and which one.

const FAIR := "res://scripts/logistics/gambit_fair.gd"
const REAR := "res://scripts/logistics/gambit_rear.gd"
const POSTS := "res://scripts/logistics/gambit_posts.gd"
const SPRINT := "res://scripts/logistics/gambit_sprint.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const BRAIN := "res://scripts/ai/soldier_brain.gd"
const OPEN_BASE := "res://scripts/logistics/gambit_open_base.gd"
const CARDS := "res://scripts/logistics/squad_cards.gd"
const FACILITY := "res://scripts/logistics/facility.gd"
const LOOKOUT := "user://mods/fubar/fubarfor_lookout.gd"
const MIDDLE := "user://mods/fubar/fubarfor_middle.gd"
const GO_IN := "user://mods/fubar/fubarfor_go_in.gd"
const SQUAD_TABLE := "user://mods/fubar/fubarfor_squad_table.gd"
const PRESSES := "user://mods/fubar/fubarfor_presses.gd"
const HELD := &"stage_hold"

const WANTS_MEN := 16
## With fewer than this they don't go in.
const LEAST_MEN := 12
## Nor with fewer than this many times those he knows of there. He often knows of only a third of them. If MOST_MEN aren't
## enough, he leaves the flag alone for now.
const ODDS := 2.0
const MOST_MEN := 24
## With somebody who looks at the flag, he wants this many men for each one seen round it, at least LOOKED_MEN, and doesn't wait
## for more: GAMBIT mostly holds this flag with two to four until about 8:00. In all real matches 8 to 11 men near a held flag
## took it in 25 of 28 tries against one to four defenders, 6 or 7 in 15 of 23. Against five to eight it took 16. Some fall on
## the way in, and whoever looks sees about half of those who are there.
const LOOKED_ODDS := 4.0
## So many of them are enough for the flag when one squad stays in the base beside it. In all real matches up to 27 December 2026
## eight to eleven men took a flag from three or four in 8 of 11 tries, and six or seven from one or two in 10 of 12.
const STAYS_ODDS := 2.5
const STAYS_MEN := 7
const LOOKED_MEN := 12
## Whoever is this near to where they gather is waited for. The others are let go when these go in: in simulated starts they
## came to the flag in threes, one after the other, and fell.
const SOON_M := 120.0
## For a farther flag nobody comes from beyond OWN_COME_M. In a staged match 14 men walked four minutes towards one from 1300 m,
## and it fell to three of GAMBIT's without them. If nobody is free for it after so long, another may be nearer to those who are.
const NOBODY_S := 30.0
## From then on squads come out of his barracks. His first eight men take the flags near him.
const FROM_S := 120.0
## The first of them wait at most so long for the last ones, and if nobody gets there it is over after twice that.
const WAITS_S := 240.0
## Longer only if with those who are on their way they are enough. In a staged match six went home while nine were coming.
const COMES_S := 120.0
## After an attack that failed or never came to be, before the next one.
const AGAIN_S := 120.0
## After so many in a row without the flag he leaves it to GAMBIT's rules, for the rest of his men are missed elsewhere.
const TRIES := 3
## So long it may take from going in until the flag is his. As squads they are slower: GAMBIT's rule leaves a fight after 210 s by
## itself, and the way there takes up to a minute.
const IN_S := 180.0
const AS_SQUADS_S := 300.0
## With so few left it is over, or once he knows of more there than he leads. Then they run to his nearest base away from the
## flag and are let go there. Let go nearer to it, they stayed or went straight back, a few at a time, and fell.
const BROKEN_MEN := 5
## A flag on his own side needs fewer men, for he goes there again and again: 6 or 7 took one from one or two defenders in 10 of
## 12 tries, 8 to 11 from three or four in 8 of 11, 16 and more from five to eight in 6 of 9, fewer in 5 of 15. So he wants as many
## for each one seen there as at the middle flag, up to MOST_MEN, but after half the time he goes with OWN_ODDS times as many as
## there are. Until he has those they stay where they gather, and whoever comes out of his barracks joins them: that is mostly
## near. Only if MOST_MEN wouldn't even be twice as many do they go home.
const OWN_MEN := 6
const OWN_ODDS := 2.5
const OWN_BROKEN_MEN := 3
const OWN_WAITS_S := 120.0
const OWN_COME_M := 600.0
## For so long nobody comes from farther off: in a player's match of 27 December 2026, 14:02, twelve men came out of the middle for a
## flag with four enemies at it, 820 to 895 m, while his barracks near it made 11 new ones by 15:00. In the middle he had nine men
## left against 33. Later, too, nobody comes who has a fight of his own.
const FROM_NEAR_S := 120.0
const OWN_GIVES_UP_S := 480.0
## Whoever stands on the flag stays, unless he knows of this many times as many there, or of more than they are once they are
## fewer than BROKEN_MEN: in all real matches 95 of 102 attacks that got onto a held flag took it. In a simulated one four men
## on it were called away from two defenders.
const ON_IT_M := 9.0
const ON_IT_ODDS := 2.0
## Then they stay so long, for the base there.
const STAYS_S := 45.0
const BACK_S := 150.0
## So long he remembers the most he has known of there. What he knows of an enemy whom nobody sees is gone after 26 s: in the
## lab's fourth match of 27 December 2026 it was 14, forty seconds later 6, and 22 men went in against 24.
const REMEMBERS_S := 300.0
const KEEPS_S := 540.0
## GAMBIT sends no squad to an open flag with so many known enemies at it.
const TOO_MANY := 2.0
## For each squad that he leaves to such a flag he orders another for the attack, as long as so much is left in the bank.
const LEAVES := 250.0
const ORDERS_S := 20.0
## With an enemy this near to a base of his, and that base this near to where they gather, they are let go: the rule that calls
## help to a base only finds squads that nobody leads. For a base at the flag itself, the attack is the help. For a base
## farther off fubarfor_home.gd takes as many squads out of his.squads as that needs, and leads them.
const AT_BASE_M := 60.0
const BASE_M := 300.0
## So many more than the enemy are enough in his headquarters.
const SPARE_MEN := 2
## Whoever gathers goes at once if the enemy is in a base of his at that flag, or is taking the flag while it is nobody's: with one
## and a half men for each enemy he knows of, and after half a minute with as many as there are. Farther off than this, nobody.
## In a player's match of 27 December 2026, 11:04, eight to fifteen men stood 240 m from his middle base for two minutes, waiting to
## be sixteen, while four to seven enemies took it. To the flag alone nobody goes with fewer than six: one side takes it in 41 s,
## and the way is longer.
const HELPS_M := 400.0
const HELP_ODDS := 1.5
const HELP_SOON_S := 30.0
## It is over when he has known of nobody there for this long.
const HELPED_S := 8.0
const SQUAD_MEN := 3
const SHORT_OF_M: Array[float] = [200.0, 220.0, 240.0, 180.0]
const TURNS: Array[float] = [0.0, 15.0, -15.0, 30.0, -30.0, 45.0, -45.0]
const GATHERED_M := 40.0
const APART_M := 9.0
## Those who hold a flag stand round it, not on it. In a player's match of 27 December 2026, 14:02, they stood 11 to 24 m from it, and
## two of his fell where they gathered, out of sight of the flag itself.
const ROUND_FLAG_M := 25.0
## An enemy farther from a squad than this, whom only the man who looks sees, is no reason to fight from where it is.
const FIGHTS_M := 140.0
const MEN_APART_M := 3.0
const THERE_M := 6.0
const AT_FLAG_M := 120.0
## In the middle, neither side has more than this many times the other's way. fubarfor_middle.gd has the same number.
const HALF := 1.2
const RICH_M := 70.0
const POOR_M := 100000.0
const TAGS: Array[StringName] = [&"gambit_ambush", &"hq_guard", &"recon", &"op_garrison", &"wreck_crew", &"gambit_visit"]

var _seats := {}


func run(seat: Dictionary, now: float) -> bool:
	var his: Dictionary = seat.get_or_add("first_attack", {"step": "new", "why": "", "squads": [], "since": 0.0, "most": 0, "sent": 0, "flag": null, "middle": null, "own": [],
			"book": {}, "left_to": {}, "ordered": 0, "orders": 0.0})
	_seats[seat.key] = seat
	if his.step == "new":
		_begin(seat, his)
	if his.step == "over":
		return true
	_remember(seat, his, now)
	_his_come_first(seat, his, now)
	_own_first(seat, his, now)
	# In a simulated match 33 of his 47 men walked round the edge of the map while seven enemies held a flag on his own side.
	if his.step != "waits" and his.flag in his.own or his.sent == 0 and now < KEEPS_S and his.middle != null and his.middle.holder != seat.team:
		_nobody_leaves(seat.cmd, seat.team, _is_middle(his) or his.step == "waits")
	match his.step:
		"waits":
			_wait(seat, his, now)
		"gathers":
			_gather(seat, his, now)
		"helps":
			_help(seat, his, now)
		"goes in":
			_go_in(seat, his, now)
		"goes back":
			_go_back(seat, his, now)
		"stays":
			if now - his.since >= STAYS_S or _is_besieged(seat) or _base_in_danger(seat, his):
				_leaves_guard(seat, his, now)
				_let_go(his, now + AGAIN_S)
	return true


## A pause may be for a save: nobody but GAMBIT leads anybody then.
func paused(stopped: bool) -> void:
	for seat: Dictionary in _seats.values():
		if stopped and seat.first_attack.has("go_in"):
			seat.first_attack.go_in.rests()
		for squad: Variant in _led(seat.first_attack):
			if stopped:
				_free(squad)
			else:
				squad.set_meta(HELD, true)


func give_back(seat: Dictionary) -> void:
	if seat.has("first_attack"):
		_let_all_go(seat.first_attack)
	_seats.erase(seat.key)
	seat.erase("first_attack")


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("first_attack", {})
	return "" if his.is_empty() else "%s: %s" % [_name(his), his.why]


static func _name(his: Dictionary) -> String:
	if his.get("flag") == null:
		return "the middle flag"
	if _is_farther(his):
		return "the weakly held %s %s" % ["base" if _is_base(his) else "flag", his.flag.letter]
	return ("the middle flag %s" if _is_middle(his) else "the flag %s on his own side") % his.flag.letter


static func _is_middle(his: Dictionary) -> bool:
	return his.flag == his.middle


## One that he goes for because he is ahead.
static func _is_farther(his: Dictionary) -> bool:
	return his.flag != null and not _is_middle(his) and not his.flag in his.own


static func _is_base(his: Dictionary) -> bool:
	return his.flag.get("is_base") == true


func _begin(seat: Dictionary, his: Dictionary) -> void:
	his.step = "over"
	if seat.cmd.net.points == null:
		his.why = "no flags in this match"
		return
	if not _fits(seat.cmd, seat.team):
		his.why = "an update changed how squads are led"
		print("[fubarfor] an update changed how squads are led: the middle flag and those on his side are attacked when GAMBIT's rules say so")
		return
	his.middle = _middle(seat)
	# Where the one in the middle is nearer to him, it would be both.
	his.own = _own(seat).filter(func(flag: Variant) -> bool: return flag != his.middle)
	for flag: Variant in his.own + [his.middle]:
		if flag != null:
			his.book[flag.letter] = _new_page()
	if his.book.is_empty():
		his.why = "no flag lies in the middle or on his side"
		return
	his.flag = his.middle
	his.lookout = load(LOOKOUT).new()
	his.as_squads = false
	his.go_in = load(GO_IN).new()
	his.go_in.on = load(GO_IN).fits()
	if not his.go_in.on:
		print("[fubarfor] an update changed how GAMBIT's squads attack: his men run onto the flags by orders of their own")
	his.step = "waits"


static func _new_page() -> Dictionary:
	return {"failed": 0, "saw": 0.0, "dug_in": 0, "saw_at": -INF, "next": FROM_S}


## Whether everything of GAMBIT's that this part reads or changes is there.
func _fits(cmd: Variant, team: int) -> bool:
	if not ["_my_squads", "_assign", "_gate_of", "_now", "_pic", "intel", "_order_unit"].all(cmd.has_method) or not cmd.get("_plan") is Dictionary \
			or not ["is_picket", "picket_of", "stuck_out", "_loose"].all(cmd.war.has_method) or not cmd.war.get("_pickets") is Dictionary or not ["covers", "sight_clear"].all(cmd.game.map.has_method) \
			or not cmd.net.points.points.all(func(flag: Variant) -> bool: return "capture_team" in flag and "capture_t" in flag):
		return false
	if not cmd.net.has_method("is_main_fob") or not _can(CARDS, "unit_of", 1) or not load(CARDS).get_script_constant_map().has("SUPPORT_CARD") or not ResourceLoader.exists(FACILITY):
		return false
	if not _can(OPEN_BASE, "theirs", 5) or not _can(FAIR, "their_gate", 2) or not _can(POSTS, "approach", 4) or not _can(BRAIN, "take_order", 5) or not _can(BRAIN, "clear_order", 1) \
			or not ResourceLoader.exists(REAR) or not load(REAR).get("_st") is Dictionary:
		return false
	var force: Variant = cmd.war.get("force")
	if force == null or not ["frontal", "release", "holds_section", "_free"].all(force.has_method):
		return false
	var front: Variant = force.frontal(team)
	var plan: Variant = front.get("gambit") if front != null else null
	return plan != null and front.has_method("same_bank") and plan.get("ambush") != null and plan.ambush.get("_next_at") is float \
		and cmd.get("scout") != null and cmd.scout.get("_lost") is Dictionary


static func _can(path: String, does: String, takes: int) -> bool:
	return ResourceLoader.exists(path) and load(path).get_script_method_list().any(func(one: Dictionary) -> bool:
		return one.name == does and one.args.size() == takes)


## The flag in the middle, or null. With none right in the middle, one that both sides have about as near: one with a rich place
## comes first, then the one that is nearest for both sides taken together.
func _middle(seat: Dictionary) -> Variant:
	var cmd: Variant = seat.cmd
	var middle: Variant = load(MIDDLE).flag_in_the_middle(cmd, seat.team)
	if middle != null:
		return middle
	var ours: Vector3 = cmd._gate_of(seat.team)
	var theirs: Vector3 = load(FAIR).their_gate(cmd, seat.team)
	var best: Variant = null
	var least := INF
	for flag: Variant in cmd.net.points.points:
		var ways := [_off(ours, flag.at), _off(theirs, flag.at)]
		if ways.max() > ways.min() * HALF:
			continue
		var far: float = ways[0] + ways[1]
		if not cmd.game.arena.flags.any(func(square: Vector3) -> bool: return _off(square, flag.at) <= RICH_M):
			far += POOR_M
		if far < least:
			least = far
			best = flag
	return best


## The flags much nearer to him than to the enemy, the nearest first.
func _own(seat: Dictionary) -> Array:
	var ours: Vector3 = seat.cmd._gate_of(seat.team)
	var theirs: Vector3 = load(FAIR).their_gate(seat.cmd, seat.team)
	var out: Array = seat.cmd.net.points.points.filter(func(flag: Variant) -> bool: return _off(ours, flag.at) * HALF < _off(theirs, flag.at))
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return _off(ours, a.at) < _off(ours, b.at))
	return out


## The one of them to take back now, or null. After each try in a row that failed he waits longer before the next one, and
## goes for the middle flag meanwhile.
func _lost(seat: Dictionary, his: Dictionary, now: float) -> Variant:
	for flag: Variant in his.own:
		if flag.holder >= 0 and flag.holder != seat.team and now >= his.book[flag.letter].next and _known_of(seat, his, flag, now) * ODDS <= MOST_MEN:
			return flag
	return null


## GAMBIT sends squads of eight round the edge of the map to the enemy's rear bases, two support squads to his supply road, and
## five men to look round. For each he has noted himself when the next one may go. Those for the road don't wait for the first
## attack: with that they set out at 3:19 to 9:13 instead of 2:25 to 3:52, and there were no more men at the flag.
func _nobody_leaves(cmd: Variant, team: int, but_for_the_road: bool) -> void:
	var front: Variant = cmd.war.force.frontal(team)
	if front == null or front.gambit == null:
		return
	var ambush: Object = front.gambit.ambush
	if not but_for_the_road:
		ambush._next_at = maxf(ambush._next_at, cmd._now() + 2.0)
	cmd.scout._lost[team] = cmd._now()
	var rear: Dictionary = load(REAR)._st.get(team, {})
	if not rear.is_empty():
		rear.next = maxf(rear.next, cmd.game._round_t + 2.0)


func _wait(seat: Dictionary, his: Dictionary, now: float) -> void:
	var lost: Variant = _lost(seat, his, now)
	his.flag = lost if lost != null else his.middle
	if lost == null and (his.middle == null or his.middle.holder == seat.team):
		var farther: Variant = load(PRESSES).target(seat, his, now)
		if farther != null:
			his.flag = farther
			his.book.get_or_add(farther.letter, _new_page())
	if his.flag == null:
		his.why = "no flag lies in the middle"
	elif his.flag.holder == seat.team:
		his.why = "it is his"
	elif _is_middle(his) and _its(his).failed >= TRIES:
		his.why = "%d attacks in a row failed, no more" % _its(his).failed
	elif _is_besieged(seat):
		his.why = "the enemy is in his headquarters"
	elif _known_of(seat, his, his.flag, now) * ODDS > MOST_MEN:
		his.why = "too many there" + _dug_in_words(_its(his).dug_in)
	else:
		his.why = "not now"
		if now >= _its(his).next:
			_start(seat, his, now)


## Neither the middle flag nor one on his own side waits until an attack on a farther one is over: whoever is on the way to that or
## back is let go. Whoever stands on it already goes on.
func _his_come_first(seat: Dictionary, his: Dictionary, now: float) -> void:
	if not _is_farther(his) or not his.step in ["goes in", "goes back"] or his.step == "goes in" and _is_on_it(his):
		return
	var lost: Variant = his.middle if his.middle != null and his.middle.holder != seat.team else _lost(seat, his, now)
	if lost == null:
		return
	_say(seat, now, "the %d men for %s are let go: the flag %s is lost" % [_men(_alive(his)), _name(his), lost.letter])
	_let_go(his, now + AGAIN_S)


static func _is_on_it(his: Dictionary) -> bool:
	return _alive(his).any(func(squad: Variant) -> bool: return squad.alive().any(func(man: Variant) -> bool: return _off(man.body.global_position, his.flag.at) <= ON_IT_M))


## Whoever gathers for the middle flag or comes back from there goes for a lost one first, the nearest to it, as many as it
## takes. The others are free for the front. With nobody known there it may be the two to four that GAMBIT mostly leaves.
func _own_first(seat: Dictionary, his: Dictionary, now: float) -> void:
	if not his.step in ["gathers", "goes back"] or his.flag in his.own or _is_besieged(seat):
		return
	var lost: Variant = _lost(seat, his, now)
	if lost == null:
		return
	var enemies := _known_of(seat, his, lost, now)
	var wants := clampi(ceili(enemies * OWN_ODDS), OWN_MEN if enemies > 0.0 else LOOKED_MEN, MOST_MEN)
	var squads := _alive(his)
	squads.sort_custom(func(a: Variant, b: Variant) -> bool: return _off(a.centre(), lost.at) < _off(b.centre(), lost.at))
	var place := _place(seat, seat.cmd._gate_of(seat.team), lost.at)
	var able := squads.filter(func(squad: Variant) -> bool:
		return _off(squad.centre(), place) <= OWN_COME_M and not load(GO_IN).has_a_fight(seat.cmd, seat.team, squad, lost.at, enemies))
	# They would only be let go in the middle. New squads near the lost flag join them soon, and then it is time for this.
	if able.is_empty() and not squads.is_empty() and not _is_farther(his):
		return
	var men := 0
	for squad: Variant in squads:
		if men >= wants or not squad in able:
			_free(squad)
			his.squads.erase(squad)
		else:
			men += squad.alive().size()
	if men > 0:
		_say(seat, now, "the flag %s on his own side comes first: %d of the men for %s go there" % [lost.letter, men, _name(his)])
	_its(his).next = now if his.step == "gathers" else now + AGAIN_S
	his.lookout.is_over()
	_wait(seat, his, now)


## What he remembers of the flag that he goes for.
static func _its(his: Dictionary) -> Dictionary:
	return his.book[his.flag.letter]


func _start(seat: Dictionary, his: Dictionary, now: float) -> void:
	his.place = _place(seat, _from(seat, his), his.flag.at)
	his.step = "gathers"
	his.first = INF
	his.called = INF
	his.near_until = INF if _is_farther(his) else now + FROM_NEAR_S
	his.nobody_until = now + NOBODY_S
	_say(seat, now, "new squads gather at (%.0f, %.0f) for %s, %.0f m short of it, until they are %d men"
		% [his.place.x, his.place.z, _name(his), _off(his.place, his.flag.at), _wants(his, _known_of(seat, his, his.flag, now), ODDS)])


func _gather(seat: Dictionary, his: Dictionary, now: float) -> void:
	if his.flag.holder == seat.team or _is_farther(his) and not load(PRESSES).goes_on(seat, his):
		if not his.squads.is_empty() and his.flag.holder != seat.team:
			_say(seat, now, "the %d men who gather for %s are let go: %s" % [_men(_alive(his)), _name(his), load(PRESSES).why_not(seat, his)])
		_let_go(his, now + AGAIN_S)
		return
	var is_besieged := _is_besieged(seat)
	if is_besieged or not his.squads.is_empty() and _base_in_danger(seat, his):
		if not his.squads.is_empty():
			_say(seat, now, "the men who gather for %s are let go: %s" % [_name(his),
				"the enemy is in his headquarters" if is_besieged else "a base of his near them is attacked"])
		_let_go(his, now + AGAIN_S)
		return
	var squads := _alive(his)
	var call := _call(seat, his)
	if _goes_to_help(seat, his, call, squads, now):
		return
	var base: Variant = _base_beside(seat, his)
	var spare: Array = [] if base == null else seat.bases.own.front.to_spare(seat.bases.own, base)
	var men := _men(squads) + _men(spare)
	var word: String = his.lookout.step(seat.cmd, seat.team, his.flag, squads.filter(func(squad: Variant) -> bool: return _off(squad.centre(), his.place) <= GATHERED_M), _led(his), now)
	if word != "":
		_say(seat, now, word)
	var has_looked: bool = his.lookout.has_looked(now)
	if has_looked and not his.lookout.has_told:
		his.lookout.has_told = true
		_say(seat, now, "the man who looks at the flag %s sees %d there" % [his.flag.letter, his.lookout.count()])
	# What somebody sees there counts more than what he remembers, but whoever sees nobody may only have a bad view.
	var is_seen: bool = has_looked and his.lookout.count() > 0
	var enemies: float = his.lookout.count() if is_seen else _known_of(seat, his, his.flag, now)
	# Whoever is dug in counts for more in how many he wants, but nobody goes home or gives up for it.
	var dug_in: int = mini(load(GO_IN).dug_in(seat.cmd, seat.team, his.flag.at) if is_seen else _its(his).dug_in, ceili(enemies))
	var there_are := "%d there%s" % [ceili(enemies), _dug_in_words(dug_in)]
	# Of those he only remembers it is as many as without anybody who looks.
	var odds := LOOKED_ODDS if is_seen else ODDS
	if enemies * (odds if _is_middle(his) else ODDS) > MOST_MEN and not squads.is_empty():
		_say(seat, now, "the %d men who gather for %s go home: he knew of %s" % [men, _name(his), there_are])
		_send_home(seat, his, now)
		return
	var wants := _wants(his, enemies + (_more_for(dug_in) if _is_middle(his) else 0), odds, LOOKED_MEN if has_looked else WANTS_MEN)
	if men < wants:
		# Whoever is nearer to where the enemy is than to where they gather goes on.
		for squad: Variant in _free_ones(seat, his, now >= his.near_until).filter(func(one: Variant) -> bool: return not _is_nearer(one, call, his)):
			squads.append(squad)
			his.squads.append(squad)
			load(GO_IN).off_his_attack(seat.cmd, seat.team, squad)
			if _runs_there(seat.team, squad):
				load(SPRINT)._end(seat.cmd.war, seat.team, squad.get_instance_id(), INF)
			_hold(squad)
			men += squad.alive().size()
			if men >= wants:
				break
	if _is_farther(his) and squads.is_empty() and now >= his.nobody_until:
		_say(seat, now, "nobody is free within %.0f m of %s" % [OWN_COME_M, _name(his)])
		_let_go(his, now + AGAIN_S)
		return
	if men < wants:
		_order_another(seat, his, now)
	var waits := WAITS_S if _is_middle(his) else OWN_WAITS_S
	if not squads.is_empty():
		his.first = minf(his.first, now + (OWN_WAITS_S if _is_farther(his) else WAITS_S))
	# The base's men are there anyway. Alone they start no clock, or he would give up on a flag that nobody set out for.
	if _there(squads, his) > 0:
		his.first = minf(his.first, now)
	var there := _there(squads, his) + _men(spare)
	his.why = "%d men gather for it, %d are there" % [men, there]
	if not spare.is_empty():
		his.why += ", %d of them in his base beside it" % _men(spare)
	if dug_in > 0:
		his.why += ", he wants %d against %s" % [wants, there_are]
	var is_joined: bool = has_looked and now - his.first < waits and squads.any(func(squad: Variant) -> bool: return not _has_come(squad, his) and _off(squad.centre(), his.place) <= SOON_M)
	var least := maxi(LEAST_MEN, ceili(enemies * odds)) if _is_middle(his) else clampi(ceili(enemies * OWN_ODDS), OWN_MEN, MOST_MEN)
	if not his.lookout.is_awaited(now) and not (is_joined and there < WANTS_MEN) and (there >= wants or (now - his.first >= waits and there >= least)):
		_goes_in(his, now)
		for squad: Variant in squads.duplicate():
			if not _has_come(squad, his):
				_free(squad)
				squads.erase(squad)
				his.squads.erase(squad)
		if base != null:
			_with_the_base(seat, his, base, spare, squads, mini(least, maxi(STAYS_MEN, floori(enemies * STAYS_ODDS))), now)
		_say(seat, now, "%d men in %d squads go in at %s together, he %s %s" \
			% [_men(squads), squads.size(), _name(his), "sees" if has_looked else "knows of", there_are])
		his.eyes = his.lookout.man
		his.lookout.is_over()
		return
	var gives_up := WAITS_S if _is_middle(his) else (OWN_WAITS_S if _is_farther(his) else OWN_GIVES_UP_S)
	var are_coming: bool = there > 0 and men >= least and now - his.first < gives_up + COMES_S
	if now - his.first >= gives_up and are_coming:
		his.why += ", the others are on their way"
	elif now - his.first >= gives_up and not his.lookout.is_awaited(now):
		_say(seat, now, "only %d men are there for %s after %.0f s, he knows of %d at it%s: not now" % [there, _name(his), now - his.first,
			ceili(enemies), _dug_in_words(dug_in)])
		_its(his).failed += 1
		_send_home(seat, his, now)
		return
	for i in squads.size():
		if not _is_nearer(squads[i], call, his):
			_send(seat.cmd, squads[i], his.place + _in_ring(i, APART_M), "MUSTER", true, his.lookout.man)


## His base beside the flag that the enemy holds, or null. Its guard is fubarfor_front.gd's.
static func _base_beside(seat: Dictionary, his: Dictionary) -> Variant:
	var own: Variant = seat.get("bases", {}).get("own")
	if own == null or own.get("front") == null or his.flag.holder < 0:
		return null
	for base: Variant in seat.cmd.net.fobs:
		if is_instance_valid(base) and base.team == seat.team and base.hp > 0.0 and _off(base.global_position, his.flag.at) <= AT_FLAG_M:
			return base
	return null


## Whoever is in that base goes in with the others, but for one squad. If fewer than three are left there, the squad nearest to it
## goes into it now that all go, as long as the others are `enough` without it. A whole one if there is any, and of a big one three.
func _with_the_base(seat: Dictionary, his: Dictionary, base: Object, spare: Array, squads: Array, enough: int, now: float) -> void:
	var own: Object = seat.bases.own
	for squad: Variant in spare:
		own.front.joins_attack(own, base, squad)
		_hold(squad)
		squads.append(squad)
		his.squads.append(squad)
	if own.front.is_guarded(own, base):
		return
	squads.sort_custom(func(a: Variant, b: Variant) -> bool: return _off(a.centre(), base.global_position) < _off(b.centre(), base.global_position))
	var whole := squads.filter(func(one: Variant) -> bool: return one.alive().size() >= SQUAD_MEN)
	for from: Variant in whole + squads.filter(func(one: Variant) -> bool: return not one in whole):
		if _men(squads) - (SQUAD_MEN if own.front.is_big(from) else from.alive().size()) >= enough and not from.alive().has(his.lookout.man):
			var squad: Variant = own.front.three_of(seat.cmd.war, seat.team, from, base.global_position)
			if is_same(squad, from):
				squads.erase(squad)
				his.squads.erase(squad)
			own.front.stays_there(own, base, squad)
			_say(seat, now, "%d men go into his base beside the flag %s and stay there" % [squad.alive().size(), his.flag.letter])
			return


## The base of his at the flag they gather for, with the enemy in it, or that flag, if it is nobody's and the enemy is taking it:
## {"at", "name", "enemies", "base" or "flag"}, or {}. For any other base fubarfor_home.gd takes as many of them as that needs.
func _call(seat: Dictionary, his: Dictionary) -> Dictionary:
	for base: Variant in seat.cmd.net.fobs:
		if is_instance_valid(base) and base.team == seat.team and base.hp > 0.0 and _off(base.global_position, his.flag.at) <= AT_FLAG_M:
			var enemies := _enemies_near(seat, base.global_position)
			if enemies > 0:
				return {"at": base.global_position, "name": "his base at %s" % _name(his), "enemies": enemies, "base": base}
	if his.flag.holder < 0 and _is_taken(seat, his.flag):
		return {"at": his.flag.at, "name": "it, for the enemy is taking it", "enemies": maxi(_enemies_near(seat, his.flag.at), 1), "flag": his.flag}
	return {}


static func _is_taken(seat: Dictionary, flag: Variant) -> bool:
	return flag.capture_team >= 0 and flag.capture_team != seat.team and flag.capture_t > 0.0


static func _is_nearer(squad: Variant, call: Dictionary, his: Dictionary) -> bool:
	return not call.is_empty() and _off(squad.centre(), call.at) < _off(squad.centre(), his.place)


func _goes_to_help(seat: Dictionary, his: Dictionary, call: Dictionary, squads: Array, now: float) -> bool:
	if call.is_empty():
		his.called = INF
		return false
	his.called = minf(his.called, now)
	var near := squads.filter(func(squad: Variant) -> bool: return _off(squad.centre(), call.at) <= HELPS_M)
	if _men(near) < maxi(SQUAD_MEN if call.has("base") else OWN_MEN, ceili(call.enemies * (HELP_ODDS if now - his.called < HELP_SOON_S else 1.0))):
		return false
	his.lookout.is_over()
	for squad: Variant in squads:
		if not squad in near:
			_free(squad)
			his.squads.erase(squad)
	_say(seat, now, "the %d men who gather for %s go at once to %s: he knows of %d enemies there" % [_men(near), _name(his), call.name, call.enemies])
	his.help = call
	his.step = "helps"
	his.since = now
	his.busy = now
	_help(seat, his, now)
	return true


func _help(seat: Dictionary, his: Dictionary, now: float) -> void:
	var squads := _alive(his)
	var men := _men(squads)
	var enemies := _enemies_near(seat, his.help.at)
	var what: Variant = his.help.get("base", his.help.get("flag"))
	var is_lost: bool = not is_instance_valid(what) or (what.team != seat.team or what.hp <= 0.0 if his.help.has("base") else what.holder >= 0 and what.holder != seat.team)
	his.why = "%d men help %s" % [men, "his base there" if his.help.has("base") else "take it"]
	if _is_besieged(seat):
		_let_go(his, now + AGAIN_S)
		return
	if enemies > 0 or not is_lost and his.help.has("flag") and _is_taken(seat, what):
		his.busy = now
	if men == 0 or enemies > men * HELP_ODDS or now - his.since >= IN_S:
		_say(seat, now, "%s: %d of the men who came are left after %.0f s, he knows of %d enemies there" % [_help_name(his), men, now - his.since, enemies])
		_its(his).failed += 1
		_send_home(seat, his, now)
		return
	if is_lost or now - his.busy >= HELPED_S:
		_say(seat, now, "%s is %s after %.0f s, %d of the men who came are left" % [_help_name(his), "lost" if is_lost else "free of them", now - his.since, men])
		if men >= (BROKEN_MEN if _is_middle(his) else OWN_BROKEN_MEN):
			_goes_in(his, now)
			return
		# Too few to go on to the flag wait for the others: in the base, if they have saved it, for otherwise it is empty again.
		his.place = his.help.at if his.help.has("base") and not is_lost else _place(seat, _from(seat, his), his.flag.at)
		his.step = "gathers"
		his.first = INF
		his.called = INF
		return
	for i in squads.size():
		_send(seat.cmd, squads[i], his.help.at + _in_ring(i, 4.0), "CAPTURE", false)


static func _help_name(his: Dictionary) -> String:
	return his.help.name if his.help.has("base") else _name(his)


func _goes_in(his: Dictionary, now: float) -> void:
	his.step = "goes in"
	his.since = now
	his.most = 0
	his.eyes = null
	his.as_squads = false
	his.sent += int(_is_middle(his))


## How many men he wants there before they go in.
static func _wants(his: Dictionary, enemies: float, odds: float, least := WANTS_MEN) -> int:
	if not _is_middle(his):
		return clampi(ceili(enemies * OWN_ODDS), OWN_MEN, MOST_MEN)
	return clampi(ceili(enemies * odds), least, MOST_MEN)


func _go_in(seat: Dictionary, his: Dictionary, now: float) -> void:
	var squads := _alive(his)
	his.most = maxi(his.most, _at_flag(seat, his))
	his.why = "%d men go in" % _men(squads)
	if his.flag.holder == seat.team:
		_say(seat, now, "%s is %s after %.0f s, at most %d of his men were there at one time" % [_name(his), "gone" if _is_base(his) and his.flag.is_gone() else "his", now - his.since, his.most])
		his.go_in.ends()
		his.step = "stays"
		his.since = now
		return
	var known := _known_there(seat, his)
	var men := _men(squads)
	var is_on_it := _is_on_it(his)
	if men == 0 or now - his.since - his.go_in.waited >= (AS_SQUADS_S if his.as_squads else IN_S) or known > men * (ON_IT_ODDS if is_on_it and men >= BROKEN_MEN else 1.0) \
			or (men < (BROKEN_MEN if _is_middle(his) else OWN_BROKEN_MEN) and not is_on_it):
		_say(seat, now, "%s isn't his after %.0f s: %d men are left, he knows of %d there, at most %d of his were there at one time" \
			% [_name(his), now - his.since, men, ceili(known), his.most])
		_its(his).failed += 1
		_send_home(seat, his, now)
		return
	# To a flag with nobody at it whoever is first has it, so they run. To a farther one also if it is the enemy's, but only until he
	# knows of somebody there: in a staged match seven who ran on against two were six fewer in two minutes.
	if his.go_in.on and (his.as_squads or known > 0.0 or his.flag.holder >= 0 and not _is_farther(his)):
		# A pause ends what GAMBIT's rule remembers, not the attack.
		his.as_squads = true
		his.go_in.step(seat.cmd, seat.team, squads, load(GO_IN).at_base(his.flag.base) if _is_base(his) else load(GO_IN).at_flag(his.flag), ceili(known) + _more_for(load(GO_IN).dug_in(seat.cmd, seat.team, his.flag.at)), now, his.eyes)
		his.why = "%d men %s" % [men, his.go_in.word()]
		return
	for i in squads.size():
		_send(seat.cmd, squads[i], his.flag.at + _in_ring(i, 4.0), "CAPTURE", false)


## At a flag on his own side one squad is written down as its guard, in GAMBIT's own list. In a simulated match all who had taken
## one back went on to the middle flag 45 s later, and one man stayed. The middle flag has rules of its own for that.
func _leaves_guard(seat: Dictionary, his: Dictionary, now: float) -> void:
	var war: Variant = seat.cmd.war
	if _is_middle(his) or his.flag.holder != seat.team or _is_base(his):
		return
	var guard: Variant = war.picket_of(seat.team, his.flag.index)
	if guard != null and guard.alive().size() > 1 and _off(guard.centre(), his.flag.at) <= GATHERED_M:
		return
	var best: Variant = null
	for squad: Variant in _alive(his):
		if _off(squad.centre(), his.flag.at) <= GATHERED_M and squad.alive().size() > 1 and (best == null or absi(squad.alive().size() - SQUAD_MEN) < absi(best.alive().size() - SQUAD_MEN)):
			best = squad
	if best != null:
		war._pickets.get_or_add(seat.team, {})[his.flag.index] = best.get_instance_id()
		_say(seat, now, "%d men stay at %s" % [best.alive().size(), _name(his)])


func _send_home(seat: Dictionary, his: Dictionary, now: float) -> void:
	his.lookout.is_over()
	his.go_in.ends()
	his.step = "goes back"
	his.home = _home(seat, his)
	his.since = now
	_go_back(seat, his, now)


func _go_back(seat: Dictionary, his: Dictionary, now: float) -> void:
	var squads := _alive(his)
	his.why = "%d men go back" % _men(squads)
	# Whoever is called to his headquarters from here needn't go home first. The others would stay at the flag and fall.
	if _is_besieged(seat):
		for squad: Variant in squads.filter(func(one: Variant) -> bool: return seat.bases.own.siege.reaches(one.centre())):
			_free(squad)
			his.squads.erase(squad)
			squads.erase(squad)
	if now - his.since >= BACK_S or squads.all(func(squad: Variant) -> bool: return _off(squad.centre(), his.home) <= GATHERED_M):
		_let_go(his, now + AGAIN_S)
		return
	for i in squads.size():
		_send(seat.cmd, squads[i], his.home + _in_ring(i, APART_M), "MUSTER", false)


## His base nearest to where they gathered, but none by the flag. Without one, his gate.
func _home(seat: Dictionary, his: Dictionary) -> Vector3:
	var at: Vector3 = seat.cmd._gate_of(seat.team)
	for base: Variant in seat.cmd.net.fobs:
		if is_instance_valid(base) and base.team == seat.team and base.hp > 0.0 and _off(base.global_position, his.flag.at) > BASE_M \
				and _off(base.global_position, his.place) < _off(at, his.place):
			at = base.global_position
	return at


## Where the way to the place where they gather begins: his gate, but for one that is farther off his base nearest to that.
static func _from(seat: Dictionary, his: Dictionary) -> Vector3:
	var at: Vector3 = seat.cmd._gate_of(seat.team)
	if _is_farther(his):
		for base: Variant in seat.cmd.net.fobs:
			if is_instance_valid(base) and base.team == seat.team and base.hp > 0.0 and _off(base.global_position, his.flag.at) < _off(at, his.flag.at):
				at = base.global_position
	return at


func _let_go(his: Dictionary, next: float) -> void:
	his.step = "waits"
	_its(his).next = next + (0.0 if _is_middle(his) else AGAIN_S * maxi(_its(his).failed - 1, 0))
	_let_all_go(his)


func _let_all_go(his: Dictionary) -> void:
	if his.has("lookout"):
		his.lookout.is_over()
		his.go_in.ends()
	for squad: Variant in _led(his):
		_free(squad)
	his.squads = []


## A man who still has an order of his own from before would stay where that says.
static func _hold(squad: Variant) -> void:
	squad.set_meta(HELD, true)
	_without_orders(squad)


static func _free(squad: Variant) -> void:
	squad.remove_meta(HELD)
	_without_orders(squad)


static func _without_orders(squad: Variant) -> void:
	for man: Variant in squad.members:
		if is_instance_valid(man) and not man.body.dead and man.has_order():
			man.clear_order(true)


static func _alive(his: Dictionary) -> Array:
	return _led(his).filter(func(squad: Variant) -> bool: return not squad.alive().is_empty())


## Also those with all their men down: a medic may get one up again.
static func _led(his: Dictionary) -> Array:
	return his.squads.filter(func(squad: Variant) -> bool: return is_instance_valid(squad))


## With the enemy in his headquarters nobody gathers, however far off that is: fubarfor_siege.gd calls everybody there whom
## nobody leads. In the lab's first match of 27 December 2026 nine men stood 377 m from it for 24 s after eleven enemies had
## come, until a base nearer to them was attacked. New ones gathered three more times before it fell. Once enough are on their way
## (short is false), the others may gather again.
static func _is_besieged(seat: Dictionary) -> bool:
	var own: Variant = seat.get("bases", {}).get("own")
	return own != null and not own.siege.book.is_empty() and (own.siege.book.get("short", true) or own.siege.book.get("lost", INF) != INF)


## For a flag on his own side they stay together: fubarfor_home.gd takes as many of them as that base needs. Only his
## headquarters has a rule of GAMBIT's own until five enemies are in it, and that one doesn't see them.
func _base_in_danger(seat: Dictionary, his: Dictionary) -> bool:
	if not _is_middle(his):
		return seat.cmd.net.fobs.any(func(base: Variant) -> bool:
			return is_instance_valid(base) and base.team == seat.team and base.hp > 0.0 and seat.cmd.net.is_main_fob(base) \
				and _off(base.global_position, his.place) <= BASE_M and _is_short(base, _enemies_near(seat, base.global_position)))
	var bases: Array = seat.cmd.net.fobs.filter(func(base: Variant) -> bool:
		return is_instance_valid(base) and base.team == seat.team and base.hp > 0.0 \
			and _off(base.global_position, his.place) <= BASE_M and _off(base.global_position, his.flag.at) > AT_FLAG_M)
	return bases.any(func(base: Variant) -> bool: return _enemies_near(seat, base.global_position) > 0)


static func _is_short(base: Variant, enemies: int) -> bool:
	return enemies > 0 and base.defenders < enemies + SPARE_MEN


static func _enemies_near(seat: Dictionary, at: Vector3) -> int:
	return seat.cmd.intel(seat.team).filter(func(seen: Dictionary) -> bool:
		var enemy: Variant = seen.get("enemy")
		return enemy != null and is_instance_valid(enemy) and not enemy.dead and not enemy.downed and not enemy.surrendered \
			and _off(at, seen.pos) <= AT_BASE_M).size()


## New squads, those that nothing holds, and those that GAMBIT sends to this flag one by one, the nearest first. No rocket or
## missile team, for those don't go in. While the flag is nobody's and he knows of no enemy there,
## whoever is on the way to it goes on: two men are enough then, and waiting for sixteen would only lose time.
func _free_ones(seat: Dictionary, his: Dictionary, from_afar := false) -> Array:
	var cmd: Variant = seat.cmd
	var known := _known_there(seat, his)
	var is_open: bool = his.flag.holder < 0 and known < 0.5
	var out: Array = cmd._my_squads(seat.team).filter(func(squad: Variant) -> bool:
		if not is_instance_valid(squad) or squad in his.squads or squad.alive().size() < SQUAD_MEN or not squad.alive().all(_can_go):
			return false
		if load(GO_IN).is_for(squad) == load(GO_IN).Does.WAITS:
			return false
		if not _is_middle(his) and _off(squad.centre(), his.place) > OWN_COME_M and not from_afar:
			return false
		if load(GO_IN).has_a_fight(cmd, seat.team, squad, his.flag.at, known) or load(SQUAD_TABLE).is_for_the_road(cmd, seat.team, squad):
			return false
		var goes_there := _goes_to(cmd, squad, his.flag.at)
		return not (is_open and goes_there) and _is_free(cmd, seat.team, squad, goes_there))
	_leave_for_open_flags(seat, his, out)
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return _off(a.centre(), his.place) < _off(b.centre(), his.place))
	return out


## An open flag comes first: for each one that nobody is on the way to, the nearest squad stays free, and GAMBIT sends it there.
## In four of the lab's six matches of 27 December 2026 the first squads from the barracks came here instead, and the next one was
## half a minute too late: the enemy took the flag at about 6:00. Not for a flag much nearer to the enemy, nor for one where he
## knows of two: GAMBIT sends nobody there.
func _leave_for_open_flags(seat: Dictionary, his: Dictionary, free: Array) -> void:
	var cmd: Variant = seat.cmd
	for flag: Variant in cmd.net.points.points:
		if free.is_empty():
			return
		if flag.holder >= 0 or flag == his.flag or _off(cmd._gate_of(seat.team), flag.at) > _off(load(FAIR).their_gate(cmd, seat.team), flag.at) * HALF \
				or cmd._my_squads(seat.team).any(func(squad: Variant) -> bool: return is_instance_valid(squad) and not squad.alive().is_empty() and _goes_to(cmd, squad, flag.at)) \
				or _known_at(seat, flag.at) >= TOO_MANY:
			continue
		var nearest: Variant = free[0]
		for squad: Variant in free:
			if _off(squad.centre(), flag.at) < _off(nearest.centre(), flag.at):
				nearest = squad
		free.erase(nearest)
		his.left_to[flag.letter] = true


## The squad that GAMBIT buys for an open flag, an engineer and two riflemen, for 59. He buys no more of them once somebody is
## on the way to each flag, so without this the attack would be short of those.
func _order_another(seat: Dictionary, his: Dictionary, now: float) -> void:
	if his.ordered >= his.left_to.size() or now < his.orders:
		return
	his.orders = now + ORDERS_S
	var cards: Script = load(CARDS)
	if seat.cmd._order_unit(seat.team, load(FACILITY).Kind.BARRACKS, cards.unit_of(cards.SUPPORT_CARD), LEAVES):
		his.ordered += 1
		_say(seat, now, "a squad ordered for %s, in place of one that goes to an open flag" % _name(his))


static func _goes_to(cmd: Variant, squad: Variant, flag: Vector3) -> bool:
	var job: Dictionary = cmd._plan.get(squad.get_instance_id(), {})
	return job.get("task", -1) == load(COMMANDER).Task.CAPTURE and _off(job.at, flag) <= GATHERED_M


## Whoever holds a flag or goes to another one, guards something, treats the wounded, digs or fights stays with that.
static func _is_free(cmd: Variant, team: int, squad: Variant, goes_there: bool) -> bool:
	if squad.medical or squad.in_contact() or cmd.war.stuck_out(squad) or cmd.war.force.holds_section(squad):
		return false
	if not goes_there and cmd.war.is_picket(team, squad) or not _is_loose(cmd, team, squad, goes_there):
		return false
	if TAGS.any(squad.has_meta):
		return false
	var task: int = cmd._plan.get(squad.get_instance_id(), {}).get("task", -1)
	return not task in [load(COMMANDER).Task.DIG, load(COMMANDER).Task.GARRISON]


## A squad that GAMBIT has run to this flag against the clock is on none of his lists for as long. It is free all the same, if
## nothing else holds it: who is on the flag already, rides there or is to fetch a drop goes on.
static func _is_loose(cmd: Variant, team: int, squad: Variant, goes_there: bool) -> bool:
	if not cmd.war._loose([squad]).is_empty():
		return true
	if not goes_there or not _runs_there(team, squad):
		return false
	var running: Dictionary = load(POSTS).running
	var id: int = squad.get_instance_id()
	running.erase(id)
	var is_loose: bool = not cmd.war._loose([squad]).is_empty()
	running[id] = true
	return is_loose


static func _runs_there(team: int, squad: Variant) -> bool:
	return _can(SPRINT, "run_of", 2) and _can(SPRINT, "_end", 4) and load(SPRINT).run_of(team, squad.get_instance_id()) != null \
		and load(POSTS).get("running") is Dictionary and load(POSTS).running.has(squad.get_instance_id())


## On the way to where they gather, whoever has an enemy in sight fights from where he is. Not on the way in: in the lab's
## first match of 27 December 2026 fifteen men stopped so 70 to 100 m short of the flag, for two and a half minutes. Nor on
## the way back.
func _send(cmd: Variant, squad: Variant, to: Vector3, task: String, may_fight := true, but: Variant = null) -> void:
	var job: Dictionary = cmd._plan.get(squad.get_instance_id(), {})
	var kind: int = load(COMMANDER).Task[task]
	if job.get("task", -1) != kind or _off(squad.cmd_at, to) > 2.0:
		cmd._assign(squad, {"at": to, "task": kind, "score": 99.0, "ref": null})
	var men: Array = squad.alive()
	var fights: bool = may_fight and squad.in_contact() and squad.known.values().any(func(seen: Dictionary) -> bool: return _off(seen.pos, squad.centre()) <= FIGHTS_M)
	for i in men.size():
		var man: Variant = men[i]
		if man == but:
			continue
		var at := to + Vector3(MEN_APART_M * (i % 3 - 1), 0.0, MEN_APART_M * (i / 3))
		if not fights and _can_go(man) and _off(man.body.global_position, at) > THERE_M:
			if not man.has_order() or _off(man.order_at, at) > 1.0:
				man.take_order(at, null, MEN_APART_M, true, load(BRAIN).OrderKind.MOVE)
		elif man.has_order() and _off(man.order_at, at) <= 1.0:
			man.clear_order(true)


static func _can_go(man: Variant) -> bool:
	return man.body != null and man.body.on_gun == null and man.body.carrier == null and not man.suspended and not man.build_ordered


## Short of the flag on their way there, where nobody at the flag or round it can see them. If there is no such place, where
## nobody at the flag can, and without one of those, on the road.
func _place(seat: Dictionary, from: Vector3, flag: Vector3) -> Vector3:
	var map: Variant = seat.cmd.game.map
	var force: Object = seat.cmd.war.force
	var front: Object = force.frontal(seat.team)
	var road: Vector3 = load(POSTS).approach(map, from, flag, SHORT_OF_M[0])
	if _off(road, flag) > SHORT_OF_M[0] * 2.0:
		road = flag + (from - flag).normalized() * SHORT_OF_M[0]
	var way := Vector3(road.x - flag.x, 0.0, road.z - flag.z).normalized()
	var next_best := Vector3.INF
	for metres in SHORT_OF_M:
		for turn in TURNS:
			var at := flag + way.rotated(Vector3.UP, deg_to_rad(turn)) * metres
			if not map.covers(at):
				continue
			at = force._free(at)
			if not map.sight_clear(flag, at) and front.same_bank(at, road):
				if range(4).all(func(i: int) -> bool: return not map.sight_clear(flag + Vector3(ROUND_FLAG_M, 0.0, 0.0).rotated(Vector3.UP, TAU * i / 4.0), at)):
					return at
				if next_best == Vector3.INF:
					next_best = at
	return road if next_best == Vector3.INF else next_best


static func _in_ring(i: int, metres: float) -> Vector3:
	return Vector3.ZERO if i == 0 else Vector3(metres, 0.0, 0.0).rotated(Vector3.UP, TAU * (i - 1) / 6.0)


static func _has_come(squad: Variant, his: Dictionary) -> bool:
	return squad.alive().any(func(man: Variant) -> bool: return man != his.lookout.man and _off(man.body.global_position, his.place) <= GATHERED_M)


## Those who have come to where they gather. Whoever looks at the flag counts too.
static func _there(squads: Array, his: Dictionary) -> int:
	var n := 0
	for squad: Variant in squads:
		n += squad.alive().filter(func(man: Variant) -> bool: return man == his.lookout.man or _off(man.body.global_position, his.place) <= GATHERED_M).size()
	return n


static func _men(squads: Array) -> int:
	var n := 0
	for squad: Variant in squads:
		n += squad.alive().size()
	return n


## How many he knows of at a flag, or knew of in the last minutes.
static func _known_of(seat: Dictionary, his: Dictionary, flag: Variant, now: float) -> float:
	var its: Dictionary = his.book[flag.letter]
	return maxf(_known_at(seat, flag.at), its.saw if now - its.saw_at < REMEMBERS_S else 0.0)


static func _more_for(dug_in: int) -> int:
	return dug_in * (load(GO_IN).DUG_IN_COUNTS - 1)


static func _dug_in_words(dug_in: int) -> String:
	return ", %d of them dug in or behind walls" % dug_in if dug_in > 0 else ""


static func _known_there(seat: Dictionary, his: Dictionary) -> float:
	return _known_at(seat, his.flag.at)


## GAMBIT's own count for a base that he wants to take, of those he has seen lately.
static func _known_at(seat: Dictionary, at: Vector3) -> float:
	return load(OPEN_BASE).theirs(seat.cmd, seat.team, at, seat.cmd._pic(seat.team), seat.cmd._now())


func _remember(seat: Dictionary, his: Dictionary, now: float) -> void:
	for flag: Variant in his.own + [his.middle] + ([his.flag] if _is_farther(his) else []):
		if flag == null:
			continue
		var its: Dictionary = his.book[flag.letter]
		if flag.holder == seat.team:
			its.failed = 0
		var dug_in: int = load(GO_IN).dug_in(seat.cmd, seat.team, flag.at)
		var known := _known_at(seat, flag.at)
		if known >= its.saw or now - its.saw_at >= REMEMBERS_S:
			its.saw = known
			its.dug_in = dug_in
			its.saw_at = now


func _at_flag(seat: Dictionary, his: Dictionary) -> int:
	return seat.cmd.game.soldiers.filter(func(man: Variant) -> bool:
		return is_instance_valid(man) and man.team == seat.team and not man.dead and _off(man.global_position, his.flag.at) <= AT_FLAG_M).size()


static func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])
