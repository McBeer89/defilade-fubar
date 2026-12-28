extends "res://scripts/logistics/rts_army_goes.gd"
## The game's attack of the whole army, switched on for FUBAR alone. fubarfor_army.gd, beside this
## file, puts it where the game looks for its own, and says what it does.
##
## Where the game's would do him harm, his differs, and each function here says how. If one of them
## fails, the game gets the answer it had before, or goes by its usual checks.

const ROSTER := "res://scripts/logistics/general_roster.gd"
const FORCE := "res://scripts/logistics/rts_force.gd"
const OPS := "res://scripts/logistics/rts_ops.gd"
const ODDS := "res://scripts/logistics/rts_estimator.gd"
const SETTINGS := "res://scripts/core/rts_settings.gd"
const MASS := "user://mods/fubar/fubarfor_mass.gd"
## How the notes of the counter-attacks end that fubarfor_alarm.gd starts.
const ALARM := ", before it is hit"

## His id, as in fubarfor.gd.
const ID := "experimental_fubarfor"

## The army goes when this many men can. It's FREE_MEN in fubarfor_attacks.gd too: from there on he
## reckons with enemies he can't see, and without that his odds are too good to be true.
const LEAST := 15
## With fewer than this it goes as one body. Groups of five take nothing.
const SPLIT := 25
## One that wants this many men doesn't turn round while it gathers, and none of the army's does. It's the game's
## own limit for a main attack.
const MAIN := 16
## If it hasn't set off by then, the game's usual check decides how it ends.
const LONGEST_S := 190.0
## At worse odds than this the game doesn't turn an attack that gathers on anybody.
const TURNS_AT := 0.8
## An attack is near its target from here on, as in fubarfor_ways.gd.
const NEAR := 250.0
## fubarfor_mass.gd says every second who waits. If it hasn't for this long, it has failed, and nobody
## would let them go.
const SILENT_S := 5.0

## His seats, by the number the game keeps their attacks under.
var seats := {}
## The squads that can join an attack in this round of the game's.
var _free_squads: Array = []


static func on_for(cmd, team: int) -> bool:
	return is_instance_valid(cmd) and cmd.brain != null \
		and load(ROSTER).seated(team).get("id", "") == ID and cmd.runs(team)


## The game sizes the army's attack by all men that aren't at a flag, porters and missile teams
## included. He goes by the squads that can come. First of all, fubarfor_posts.gd takes those out that his flags in
## front need: from here to the end of the round, the game chooses among the others for everything.
func step(force, team: int, p, groups: Array, free: Array, forming: Dictionary) -> Dictionary:
	if force == null or not on_for(force.cmd, team):
		return {}
	var seat: Dictionary = seats.get(force._k(team), {})
	var keep: Variant = seat.get("posts", {}).get("keep")
	if keep is Callable and keep.is_valid():
		keep.call(seat, free)
	var to: Vector3 = forming.get("assembly", Vector3.INF)
	_free_squads = free.filter(func(sq: Variant) -> bool: return _can_come(force, p, sq, to))
	_army(force, team).can_come = _count_men(_free_squads + forming.get("secs", []))
	_count_answers(force, team, forming)
	# The mark from flush(), also one that a saved match brings along.
	for g: Dictionary in groups:
		g.erase("close")
	var opened: Dictionary = super(force, team, p, groups, free, forming)
	if opened.is_empty() and forming.is_empty() and _army(force, team).can_come >= LEAST and _is_a_look_in_the_way(force, groups):
		opened = force._choose(team, p, groups)
		if not opened.is_empty():
			_army(force, team).beside += 1
			force._event(team, "F%d forms although a look holds a place: %d men could come" % [
				opened.id, _army(force, team).can_come])
	return opened


## The game lets a side have two attacks out at a time, and counts a look at the enemy as one. In the match of 24
## December, 15:20, nine men at a base and a look of nine held both places for four and a half minutes, while up to 34
## men could have come. So with enough men for the army, only two that are no looks keep him from planning another.
func _is_a_look_in_the_way(force, groups: Array) -> bool:
	var kinds: Script = load(FORCE)
	var looks: int = groups.filter(func(g: Dictionary) -> bool:
		return g.phase != kinds.Phase.FORM and g.plan == kinds.Plan.PROBE).size()
	return force._out(groups) >= force._max_out() and force._out(groups) - looks < force._max_out()


## When a base of his was hit or a raider is on his road, the game picks a squad or two against it. Then it
## sends the attack that is gathering in their place, all of it, and afterwards that attack is over. In eight
## matches 42 of his 152 large ones ended like that, with up to 72 men, and in 23 of them ten to one or better.
##
## The game's last attack, "everything goes", has a mark against that. With it an attack turns round only while a
## base is being taken, or when the enemies in front of one have a third of its strength. Otherwise the squad or two
## go. So his large ones have the mark too, from the end of one round of the game's to the start of the next. In
## between the game looks at it for this alone, and step() takes it off again: one that is on its way would go by
## the rules of that last attack.
##
## The first mark would also bring that last attack on, and then the game breaks off all his others. So there is none
## unless it is off in his turns, as fubarfor_army.gd has it.
func flush(force, team: int, keep: Array) -> void:
	super(force, team, keep)
	if force == null or not on_for(force.cmd, team) or load(SETTINGS).i().ai_close > 0.0:
		return
	for g: Dictionary in keep:
		if g.phase == load(FORCE).Phase.FORM and (g.men_want >= MAIN or g.get("push", "") != ""):
			g.close = true


## Whom the game has just sent in its place, a moment ago in this same round, and who wanted it so. Only those that
## would have turned round without the mark from flush() count.
func _count_answers(force, team: int, forming: Dictionary) -> void:
	if not forming.get("close", false):
		return
	var kinds: Dictionary = load(OPS).Kind
	var ops: Variant = force.cmd.ops
	for op: Dictionary in ops._ops.get(ops._k(team), []):
		# His alarm starts its own without asking an attack.
		if op.kind in [kinds.COUNTER, kinds.HUNT] and ops._now() - op.started < 0.1 and not op.note.ends_with(ALARM):
			var mix: Dictionary = load(ODDS).mix_of(forming.secs, forming.hulls)
			var closer: Variant = force.cmd.brain.closer
			var may: bool = closer == null or closer.home_pressed(team, mix)
			var no := _games_no(force, team, forming, op.at, mix)
			_army(force, team).stayed += int(not may and no == "")
			force._event(team, "F%d goes on gathering, %d of %d men so far. FUBAR's rule: %s. The game: %s. In its place: %s" % [
				forming.id, force._men(forming), forming.men_want, "may turn" if may else "stays",
				"may turn" if no == "" else no, op.note])


## Why the game itself wouldn't turn this attack on the enemies there, or nothing if it would.
func _games_no(force, team: int, g: Dictionary, at: Vector3, mix: Dictionary) -> String:
	var odds := _reckon(force.cmd.brain, team, at, mix, 0.25)
	var against := {
		"too few men": load(ODDS).men_equiv(mix) < 2 * load(FORCE).SECTION_MIN_MEN,
		"half gathered, and too far away": not force._answer_home(team, g, at),
		"odds of %.2f" % odds: odds < TURNS_AT,
	}
	var said: Variant = against.find_key(true)
	return said if said != null else ""


## The game's own checks for a squad that is to join. An enemy far off is none of them here: the
## army's attack asks for the mark that lets a squad pass him.
func _can_come(force, p, sq: Variant, to: Vector3) -> bool:
	return is_instance_valid(sq) and sq.alive().size() >= load(FORCE).SECTION_MIN_MEN \
		and sq.ammo_state() >= p.attack_ammo and not force.war.stuck_out(sq) \
		and not force.war._held_by_contact(sq, sq.centre() if to == Vector3.INF else to)


## The game would make every attack the army's, three men on their way to an empty flag included.
func _coord_ok(force, team: int, g: Dictionary) -> bool:
	return super(force, team, g) and _is_worth_it(force, team, g.target, g.secs, g.hulls)


## The game also counts men who can't come, so it would take everybody who can. Some of his stay
## behind, for his alarm (fubarfor_alarm.gd).
func _make_push(force, team: int, g: Dictionary, how: String) -> void:
	if not _is_worth_it(force, team, g.target, g.secs, g.hulls):
		return
	super(force, team, g, how)
	_grow(force, team, g)
	force._event(team, "F%d: %d of the %d men who can come are to go" % [g.id, g.men_want, _army(force, team).can_come])


## The game asks for this many while the army gathers too. It counts five men to a squad and leaves
## it at that, but many of his have three or four. So more join for as long as men are missing.
func _grow(force, team: int, g: Dictionary) -> int:
	g.men_want = _most(force, team)
	g.want.sec = g.secs.size() + ceili((g.men_want - force._men(g)) / float(load(FORCE).SECTION_MEN))
	return g.men_want


## The game would pick a target whatever his odds there.
func pick(brain, team: int, rows: Array) -> Dictionary:
	var force: Variant = brain.cmd.war.force
	return super(brain, team, rows.filter(func(row: Dictionary) -> bool:
		return _is_worth_it(force, team, row.c.target, [], [])))


## The game would set off as soon as enough men are there, or after two and a half minutes with
## those that are. He also wants the odds. An attack that has lost its squads would block the next
## one for three minutes, so the game's usual check decides about it at once.
##
## Any attack on a flag where he has just called one off gets more men first. One that can't gather in time goes
## all the same (_goes_as_it_is).
func gate(force, team: int, g: Dictionary, gathered: float, waited: float, needs: bool) -> int:
	# In a match you watch, one brain can have both sides, and the game asks here about the other's attacks too.
	if not on_for(force.cmd, team):
		return -1
	if g.plan != load(FORCE).Plan.PROBE and not g.has("answer") and _too_few(force, team, g.target, g.secs, g.hulls):
		var short: int = _left_alone(force, team, g.target).need - load(MASS).worth(g.secs, g.hulls)
		g.men_want = maxi(g.men_want, force._men(g) + short)
		g.want.sec = maxi(g.want.sec, g.secs.size() + ceili(short / float(load(FORCE).SECTION_MEN)))
		g.gate = "it is short of %d men to go there again" % short
		return 0
	var says := -1
	if waited < LONGEST_S and force._men(g) >= load(FORCE).SECTION_MEN:
		says = super(force, team, g, gathered, waited, needs)
	if says == 1 and _odds(force.cmd.brain, team, g.target, g.secs, g.hulls) < 1.0:
		g.gate = "the army waits for better odds"
		return 0
	return 1 if says == -1 and _goes_as_it_is(force, team, g, gathered, waited, needs) else says


## The game calls off a raid that hasn't gathered in time: with his numbers that is 72 seconds. To the game,
## every attack where it knows of hardly anybody is a raid. In two matches on 22 December that ended eleven of
## his, among them two of some 60 men, with nobody at the meeting place yet.
##
## So if nothing else is missing, they set off from where they are. Where he reckons with anybody, seen or not,
## they go as an assault: that has a line to form up on, and fubarfor_mass.gd gathers them there. A squad by
## itself has nobody to wait for.
func _goes_as_it_is(force, team: int, g: Dictionary, gathered: float, waited: float, needs: bool) -> bool:
	var kinds: Script = load(FORCE)
	var brain: Variant = force.cmd.brain
	var alone: bool = needs and g.secs.size() == 1 and g.hulls.is_empty()
	var is_late: bool = g.get("t0", 0.0) + waited > g.get("due", INF)
	if g.plan == kinds.Plan.PROBE or not (alone or is_late) \
			or brain.gate(team, g, gathered).go or not brain.gate(team, g, 1.0).go:
		return false
	var theirs: Dictionary = brain.defence(team, g.target.at, 70.0, brain._prior_share(g.target))
	if not alone and g.plan == kinds.Plan.RAID and load(ODDS).men_equiv(theirs.mix) >= kinds.WEAK_THREAT:
		g.plan = kinds.Plan.ASSAULT
	g.gate = "one squad, it waits for nobody" if alone else "%d%% gathered in %d s, they go from where they are" % [
		roundi(gathered * 100.0), roundi(waited)]
	_army(force, team).as_it_is += 1
	return true


## The game would never turn back before a stronger enemy, once the army is on its way. He does,
## as in any attack. But one in several groups is judged as a whole. An assault on a flag has its own rules
## for that, in fubarfor_assault.gd.
func presses(cmd, team: int, g: Dictionary) -> bool:
	var force: Variant = cmd.war.force
	var assaults: Dictionary = seats.get(force._k(team), {}).get("assaults", {})
	if force._sim() - assaults.get("at", -INF) <= SILENT_S \
			and assaults.on.values().any(func(a: Dictionary) -> bool: return a.groups.has(g.id)):
		return true
	if g.get("op", 0) == 0 or not super(cmd, team, g):
		return false
	var squads := []
	var hulls := []
	for other: Dictionary in force._groups.get(force._k(team), []):
		if other.get("op", 0) == g.op:
			squads += other.secs
			hulls += other.hulls
	var reckons: Script = load(ODDS)
	var theirs: Dictionary = cmd.brain.intel.near(team, force._centre(g), 80.0)
	return reckons.ratio(reckons.mix_of(squads, hulls), theirs.mix, theirs.fort) >= load(SETTINGS).i().ai_abort_ratio


## Hit where it gathers, an attack turns on whoever did it. That one isn't counted.
func launching(force, team: int, p, g: Dictionary) -> void:
	if g.get("push", "") == "main" and not g.has("answer"):
		_army(force, team).went.append(force._men(g))
	super(force, team, p, g)


## For the game, a squad that meets an enemy has got where it was to go. The attack then goes in from
## wherever it is, straight at a target far off, and a helicopter flies ahead to it. One attack did
## that ten times on its way to the same flag. His goes on to its line, for as long as the game gives it
## for the walk, and its squads fight whoever stops them. A look still ends with the first enemy who does.
##
## Before a held flag fubarfor_mass.gd decides when they go in. The game hears of a group only then, so
## its wait for the other groups doesn't start before.
func holds(force, team: int, g: Dictionary, now: float, on_line: bool) -> bool:
	var mass: Dictionary = seats.get(force._k(team), {}).get("mass", {})
	if mass.get("waits", {}).has(g.id) and now - mass.at <= SILENT_S:
		return true
	if mass.get("goes", {}).get(g.id, {}).get("now", false):
		return super(force, team, g, now, true)
	var goes_on: bool = on_for(force.cmd, team) and now <= g.move_due and _is_far(g) \
		and (g.plan != load(FORCE).Plan.PROBE or not super._found(force, g))
	if goes_on:
		_army(force, team).went_on[g.id] = true
	return super(force, team, g, now, on_line and not goes_on) or goes_on


## Once one group of an attack in several is found, the game has the others go in as well. Not here when
## that was somebody on its way.
func _found(force, g: Dictionary) -> bool:
	return super(force, g) and not _is_far(g)


## Whether none of its squads is near the target. Those who ride or fly in go their own way.
func _is_far(g: Dictionary) -> bool:
	if g.plan == load(FORCE).Plan.AIRBORNE or g.has("answer") or g.has("mounted") or g.has("rush"):
		return false
	var squads: Array = g.secs.filter(func(sq: Variant) -> bool: return is_instance_valid(sq) and not sq.alive().is_empty())
	var at := Vector2(g.target.at.x, g.target.at.z)
	return not squads.is_empty() and squads.all(func(sq: Variant) -> bool:
		return at.distance_to(Vector2(sq.centre().x, sq.centre().z)) >= NEAR)


func _coordinate(force, team: int, p, g: Dictionary) -> void:
	if force._men(g) >= SPLIT:
		_army(force, team).in_groups += 1
		super(force, team, p, g)


## The game would send no feint while the army isn't attacking. He goes on as he did.
func feint(cmd, team: int) -> Dictionary:
	var to: Dictionary = super(cmd, team)
	return {} if to.get("at", Vector3.INF) == Vector3.INF else to


## The game asks this for the squads that have nothing to do. The part of his that has places for them
## leaves a function in seat.posts.place, which takes those it places out of these. For the rest he
## doesn't need the game's new places: they stand where they always did.
func screen_posts(cmd, team: int, free: Array) -> bool:
	if on_for(cmd, team):
		var seat: Dictionary = seats.get(cmd.war.force._k(team), {})
		var place: Variant = seat.get("posts", {}).get("place")
		if place is Callable and place.is_valid():
			place.call(seat, free)
	return false


## Whether the army should go there: with the men it would take, there are enough of them and the
## odds are good. While he isn't behind, the game asks for better odds by itself.
func _is_worth_it(force, team: int, target: Dictionary, squads: Array, hulls: Array) -> bool:
	var going := _who_goes(force, team, squads)
	if _too_few(force, team, target, going, hulls):
		return false
	var reckoned: int = seats.get(force._k(team), {}).get("attacks", {}).get("men", 0)
	return mini(_count_men(going), reckoned) >= LEAST \
		and _odds(force.cmd.brain, team, target, going, hulls) >= 1.0


## Whether he called off an attack there just now, and these aren't clearly more than it was.
func _too_few(force, team: int, target: Dictionary, squads: Array, hulls: Array) -> bool:
	var left := _left_alone(force, team, target)
	return not left.is_empty() and load(MASS).worth(squads, hulls) < left.need


## What fubarfor_mass.gd says of a flag where he called an attack off, for as long as it holds.
func _left_alone(force, team: int, target: Dictionary) -> Dictionary:
	var left: Dictionary = seats.get(force._k(team), {}).get("mass", {}).get("left", {}).get(target.get("id", 0), {})
	return {} if left.is_empty() or force._sim() >= left.until else left


## These squads and as many of the free ones as it takes. The game may pick others of the free.
func _who_goes(force, team: int, squads: Array) -> Array:
	var most := _most(force, team)
	var going := squads.duplicate()
	for sq: Variant in _free_squads:
		if _count_men(going) < most:
			going.append(sq)
	return going


## The most men it takes: the game's share of those that can come, less a squad.
func _most(force, team: int) -> int:
	var men: int = _army(force, team).can_come - load(FORCE).SECTION_MEN
	return maxi(roundi(men * dials(team).share), LEAST)


## His odds there as a share of those he wants. fubarfor_onward.gd asks for them too.
static func _odds(brain, team: int, target: Dictionary, squads: Array, hulls: Array) -> float:
	var wanted: float = brain.threshold(team, load(FORCE).Plan.ASSAULT, target.at)
	return _reckon(brain, team, target.at, load(ODDS).mix_of(squads, hulls), brain._prior_share(target)) / wanted


## The odds of these men and vehicles against whom the game reckons with within 70 m of a place. The last number is how much
## it adds for enemies nobody has seen.
static func _reckon(brain, team: int, at: Vector3, going: Dictionary, unseen: float) -> float:
	var there: Dictionary = brain.defence(team, at, 70.0, unseen)
	return load(ODDS).ratio(going, there.mix, there.fort, there.unc)


func _count_men(squads: Array) -> int:
	return squads.reduce(func(men: int, sq: Variant) -> int:
		return men + (sq.alive().size() if is_instance_valid(sq) else 0), 0)


func _army(force, team: int) -> Dictionary:
	return seats.get(force._k(team), {}).get("army", {"went": [], "in_groups": 0, "can_come": 0, "went_on": {}, "as_it_is": 0, "stayed": 0, "beside": 0})
