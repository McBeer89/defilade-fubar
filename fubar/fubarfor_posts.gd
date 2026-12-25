extends RefCounted
## FUBAR's squads with nothing to do stand at his flags. fubarfor.gd, beside this file, runs it every
## second of the match, inside his own turn. What it remembers is in seat.posts. There it also leaves
## place(): at the end of each of the game's rounds, fubarfor_army_goes.gd calls that with the squads
## that nothing else needs.
##
## The game puts them into a trench of his nearest to the enemy, or in front of his nearest base. That has
## nothing to do with flags. In one match 35 of his 94 men stood about like that while two men lost a flag
## to eleven.
##
## In 18 recorded matches, bots lost 13 of 15 flags attacked by more men than stood there, and 1 of 22
## attacked by as many or fewer. Of the attacks, 22 of 29 went to the flag nearest to one of the enemy's
## own places, and so did 10 of the 12 that took one. So that flag gets the most men.
##
## A squad with a post keeps it, so that nobody marches back and forth. It is as free as before for the
## game's attacks and for his alarm (fubarfor_alarm.gd): both take it from here like any other.
##
## But not while a flag in front needs it. In every round of the game's all squads are free again, and attacks,
## base parties, digging jobs and the reserve choose long before place() is asked. Of 295 squads sent
## to a flag in seven recorded matches, 29 were there within five minutes. And flags with few men fall: with an
## enemy within 250 m, one with a single man was lost within five minutes in 33% of all looks, one with five to
## seven in 12%. So keep(), which fubarfor_army_goes.gd calls before his attacks choose, takes the squads
## that such a flag needs out of the game's list, and place() puts them back. The same goes for squads whose men
## hunt a tank or carrier (fubarfor_hunt.gd): 9 of 22 hunts in recorded matches ended because another job had called
## the men back.
##
## keep() comes too late for what the game hands out before his attacks: operations, guards of flags, parties for new
## bases, and digging. In four simulated matches 24 of 53 squads that a flag was keeping went that way, nine of them to
## dig, some after five minutes at the flag. So every squad that is taken while its flag keeps it gets a line in the log.
##
## First of all, each flag in front where nobody has a rocket gets one of his rocket teams, beside the men who
## stand there. One troop carrier killed seven men on a flag, none of whom had a rocket. He buys his rocket men in
## teams of three, and hardly any larger squad has one: 3 of 26 in two saved matches.

const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const GOES := "res://scripts/logistics/rts_army_goes.gd"
const OPS := "res://scripts/logistics/rts_ops.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"
## The part beside this one that also sends men to flags.
const RELIEF := "user://mods/fubar/fubarfor_relief.gd"

## The men he wants at the flag nearest to the enemy, and at each other one. In the recordings 9 of 14
## flags fell to 15 men or fewer, and only 3 to 6 or fewer. 23 of 37 attacks had 6 or fewer.
const FIRST_MEN := 15
const OTHER_MEN := 6
## A flag in front keeps its squads, the nearest first, until it has this many men who stay.
const KEPT_MEN := 6
## One that is on its way there has to come NEARER_M nearer in STILL_S, or it is free again.
const NEARER_M := 10.0
const STILL_S := 60.0
## A flag this near to a finished base of the enemy's that he knows of keeps its squads as well. The game lets five special
## forces land that near to one, and in one match two men lost a flag to them. (The game's rebels have none. He makes no
## difference.)
const DROP_R := 400.0
## Men of his side this near to a flag or base count, whoever leads them, in metres.
const THERE := 60.0
## The fewest fighting men a squad needs to be sent, and the fewest missing men to send one for.
const LEAST := 3
## The game sells a rocket man with two others.
const TEAM := 3
## Another flag has to be this much nearer to the enemy before it is the first one instead.
const NEARER := 50.0
## His front base comes before the flags: the squads this near to it stay until it has BASE_MEN. In the
## recordings, bases with fewer fell in 9 of 16 fights, and others in 2 of 12.
const BASE_R := 100.0
const BASE_MEN := 6
## They stand this far from the flag, the first squad on the enemy's side and the others to its left and
## right in turn, by this angle. At the flags that fell nearly all of his men were within 15 m of it.
const OUT := 25.0
const TURN := 1.2
const PLACES: Array[int] = [0, 1, -1, 2, -2]
## No two squads closer than this, and how far a trench may be from the place for a squad.
const APART := 12.0
const TRENCH := 15.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("posts"):
		seat.posts = {"squads": {}, "first": -1, "sent": 0, "came": 0, "rockets": 0, "left": 0, "place": place,
			"keep": keep, "kept": []}
	seat.posts.now = now
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("posts", {})
	if his.get("sent", 0) == 0:
		return ""
	var men := {}
	for id: int in his.squads:
		var sq: Variant = instance_from_id(id)
		if is_instance_valid(sq):
			var name: String = _flag(seat, his.squads[id].flag).letter
			men[name] = men.get(name, 0) + sq.alive().size()
	var said := PackedStringArray()
	for name: String in men:
		said.append("%s %d" % [name, men[name]])
	return "men with nothing else to do at his flags: %s (squads sent: %d, arrived: %d, rocket teams: %d, kept there now: %d, left to the game: %d)" % [
		", ".join(said) if not men.is_empty() else "none", his.sent, his.came, his.rockets,
		his.squads.values().filter(func(post: Dictionary) -> bool: return post.kept).size(), his.left]


## Takes the squads that a flag in front or a hunt needs out of `free`, for this round.
func keep(seat: Dictionary, free: Array) -> void:
	var his: Dictionary = seat.posts
	his.kept = []
	for hunt: Dictionary in seat.get("hunts", {}).get("on", []):
		for man: Variant in hunt.men:
			if is_instance_valid(man) and free.has(man.squad):
				his.kept.append(man.squad)
				free.erase(man.squad)
	var posted := {}
	for sq: Variant in free:
		var post: Dictionary = his.squads.get(sq.get_instance_id(), {})
		if not post.is_empty():
			post.kept = false
			if _flag(seat, post.flag).holder == seat.team and _keeps_its_men(seat, post.flag):
				posted.get_or_add(post.flag, []).append(sq)
	for index: int in posted:
		var at: Vector3 = _flag(seat, index).at
		var men := _there(seat, at, free).size()
		# The game never takes its own guard of a flag for anything else, so he counts from afar too.
		var guard: Variant = seat.cmd.war.picket_of(seat.team, index)
		if guard != null and _off(guard.centre(), at) > THERE:
			men += _men(guard)
		posted[index].sort_custom(func(a: Variant, b: Variant) -> bool:
			return _off(a.centre(), at) < _off(b.centre(), at))
		for sq: Variant in posted[index]:
			var post: Dictionary = his.squads[sq.get_instance_id()]
			if men < KEPT_MEN and _gets_there(post, _off(sq.centre(), at), his.now):
				men += _men(sq)
				post.kept = true
				his.kept.append(sq)
				free.erase(sq)


## Whether a flag keeps the squads that have their place there: one in front, or one the enemy can drop men on.
func _keeps_its_men(seat: Dictionary, index: int) -> bool:
	var at: Vector3 = _flag(seat, index).at
	return _in_front(seat, index) or seat.cmd._pic(seat.team).bases.keys().any(func(id: int) -> bool:
		var base: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
		return base != null and base.team != seat.team and base.built and base.hp > 0.0 \
			and _off(base.global_position, at) <= DROP_R)


## Whether the squad stands at its flag or still comes nearer.
func _gets_there(post: Dictionary, off: float, now: float) -> bool:
	if off <= post.get("off", INF) - NEARER_M:
		post.merge({"off": off, "since": now}, true)
	return off <= THERE or now - post.since < STILL_S


## Gives posts to those of the squads that are to stand at a flag, and takes them out of `free`. The
## game places the rest as ever.
func place(seat: Dictionary, free: Array) -> void:
	var his: Dictionary = seat.posts
	free.append_array(his.kept.filter(func(sq: Variant) -> bool:
		return is_instance_valid(sq) and not sq.alive().is_empty()))
	his.kept = []
	_say_who_is_taken(seat, free)
	var flags := _held(seat)
	var posts := {}
	for sq: Variant in free:
		var post: Dictionary = his.squads.get(sq.get_instance_id(), {})
		# What is left of a squad goes to be refilled, but not in the middle of a fight.
		if not post.is_empty() and flags.any(func(one: Dictionary) -> bool: return one.flag.index == post.flag) \
				and (sq.in_contact() or _men(sq) >= LEAST):
			posts[sq] = post
	var others := free.filter(func(sq: Variant) -> bool: return not posts.has(sq) and _may_go(sq))
	_leave_the_base_its_men(seat, others, free)
	var missing := {}
	var rockets := {}
	for one: Dictionary in flags:
		var there := _there(seat, one.flag.at, free)
		missing[one.flag.index] = (FIRST_MEN if one.flag.index == his.first else OTHER_MEN) - there.size()
		rockets[one.flag.index] = there.filter(func(s: Variant) -> bool: return s.cls.kind == load(SOLDIER).Kind.ROCKET).size()
	for sq: Variant in posts:
		missing[posts[sq].flag] -= _men(sq)
		rockets[posts[sq].flag] += int(load(RELIEF)._has_rocket(sq))
	for one: Dictionary in flags:
		if _in_front(seat, one.flag.index) and rockets[one.flag.index] == 0:
			_send_a_rocket(seat, one, posts, others, missing, rockets)
	for one: Dictionary in flags:
		var index: int = one.flag.index
		while missing[index] >= LEAST:
			var sq: Variant = _nearest(others, one.flag.at, _in_front(seat, index))
			if sq == null and index == his.first:
				sq = _nearest(posts.keys().filter(func(q: Variant) -> bool:
					return posts[q].flag != index and not q.in_contact() and missing[posts[q].flag] + _men(q) <= 0), one.flag.at)
			if sq == null:
				break
			others.erase(sq)
			if posts.has(sq):
				missing[posts[sq].flag] += _men(sq)
				posts.erase(sq)
			missing[index] -= _men(sq)
			his.sent += 1
			print("[fubarfor] %s side %d: a squad of %d with nothing to do goes to flag %s, %.0f m off" % [
				_clock(his.now), seat.team, _men(sq), one.flag.letter, _off(sq.centre(), one.flag.at)])
			posts[sq] = {"flag": index, "at": _spot(seat, one, posts.values()), "kept": _keeps_its_men(seat, index), "sent": his.now}
	his.squads = {}
	for sq: Variant in posts:
		his.squads[sq.get_instance_id()] = posts[sq]
		if not posts[sq].has("came") and _off(sq.centre(), _flag(seat, posts[sq].flag).at) <= THERE:
			posts[sq].came = true
			his.came += 1
		seat.cmd._assign(sq, {"at": posts[sq].at, "task": load(COMMANDER).Task.SCREEN, "score": 0.0, "ref": null})
		free.erase(sq)
	his.left = free.size()


## A squad that its flag was keeping a round ago, and that something else has now.
func _say_who_is_taken(seat: Dictionary, free: Array) -> void:
	for id: int in seat.posts.squads:
		var post: Dictionary = seat.posts.squads[id]
		var sq: Variant = instance_from_id(id) if is_instance_id_valid(id) else null
		var flag: Variant = _flag(seat, post.flag)
		if post.kept and flag.holder == seat.team and sq != null and not sq.alive().is_empty() and not free.has(sq):
			print("[fubarfor] %s side %d: flag %s was keeping a squad of %d, but it is taken: %s. That is %.0f s after it was sent, %.0f m from the flag" % [
				_clock(seat.posts.now), seat.team, flag.letter, _men(sq), _job(seat, sq), seat.posts.now - post.sent,
				_off(sq.centre(), flag.at)])


func _job(seat: Dictionary, sq: Variant) -> String:
	var cmd: Variant = seat.cmd
	for ops: Array in cmd.ops._ops.values():
		for op: Dictionary in ops:
			if op.get("squads", []).has(sq):
				# Not only the game's guards for supply roads are of that kind, but also what his other parts send men on.
				return "operation %s%s" % [load(OPS).Kind.find_key(op.kind),
					" (%s)" % op.get("note", "") if op.kind == load(OPS).Kind.ROAD_GUARD else ""]
	if cmd.war.is_picket(seat.team, sq):
		return "guard of a flag"
	if cmd.war.force.holds_section(sq):
		return "an attack"
	return str(load(COMMANDER).Task.find_key(cmd._plan.get(sq.get_instance_id(), {}).get("task", -1)))


## One of those without a post, or else one whose own flag isn't in front or has another rocket.
func _send_a_rocket(seat: Dictionary, one: Dictionary, posts: Dictionary, others: Array, missing: Dictionary,
		rockets: Dictionary) -> void:
	var teams := func(squads: Array) -> Array:
		return squads.filter(func(sq: Variant) -> bool:
			return sq.alive().size() == TEAM and load(RELIEF)._has_rocket(sq))
	var team: Variant = _nearest(teams.call(others), one.flag.at)
	if team == null:
		team = _nearest(teams.call(posts.keys()).filter(func(sq: Variant) -> bool:
			return not sq.in_contact() and (rockets[posts[sq].flag] > 1 or not _in_front(seat, posts[sq].flag))), one.flag.at)
	if team == null:
		return
	others.erase(team)
	if posts.has(team):
		missing[posts[team].flag] += TEAM
		rockets[posts[team].flag] -= 1
	missing[one.flag.index] -= TEAM
	seat.posts.sent += 1
	seat.posts.rockets += 1
	print("[fubarfor] %s side %d: a rocket team with nothing to do goes to flag %s, %.0f m off, where nobody has a rocket" % [
		_clock(seat.posts.now), seat.team, one.flag.letter, _off(team.centre(), one.flag.at)])
	posts[team] = {"flag": one.flag.index, "at": _spot(seat, one, posts.values()), "kept": true,
		"sent": seat.posts.now}


## The flags of his side, the one nearest to the enemy first: {"flag", "enemy", "off"} each, with the place
## of the enemy's that is nearest to it. Those are his flags, the bases FUBAR knows of, and where he
## comes in.
func _held(seat: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cmd: Variant = seat.cmd
	if cmd.net.points == null:
		return out
	var enemies: Array[Vector3] = [cmd._gate_of(cmd._enemy_of(seat.team))]
	for flag: Variant in cmd.net.points.points:
		if flag.holder >= 0 and flag.holder != seat.team:
			enemies.append(flag.at)
	for base: Dictionary in cmd._pic(seat.team).bases.values():
		if base.team != seat.team:
			enemies.append(base.at)
	for flag: Variant in cmd.net.points.points:
		if flag.holder == seat.team:
			var enemy := enemies[0]
			for at: Vector3 in enemies:
				if _off(at, flag.at) < _off(enemy, flag.at):
					enemy = at
			out.append({"flag": flag, "enemy": enemy, "off": _off(enemy, flag.at)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.off < b.off)
	for one: Dictionary in out:
		if one.flag.index == seat.posts.first and one.off - out[0].off < NEARER:
			out.erase(one)
			out.push_front(one)
			break
	seat.posts.first = out[0].flag.index if not out.is_empty() else -1
	return out


func _may_go(sq: Variant) -> bool:
	return not sq.player and not sq.in_contact() and not sq.has_meta(&"hq_guard") and _men(sq) >= LEAST


func _leave_the_base_its_men(seat: Dictionary, squads: Array, free: Array) -> void:
	var base: Variant = seat.cmd.war._front_base(seat.team)
	if base == null:
		return
	var at: Vector3 = base.global_position
	var missing := BASE_MEN - _there(seat, at, free).size()
	while missing > 0:
		var sq: Variant = _nearest(squads, at)
		if sq == null or _off(sq.centre(), at) > BASE_R:
			return
		squads.erase(sq)
		missing -= _men(sq)


## The fighting men of his side who stay there. So none who have nothing to do, and none of an attack that
## gathers there or an operation.
func _there(seat: Dictionary, at: Vector3, free: Array) -> Array:
	var cmd: Variant = seat.cmd
	var others := {}
	for sq: Variant in free + cmd.game.squads.filter(func(q: Variant) -> bool:
			return is_instance_valid(q) and (cmd.war.force.holds_section(q) or cmd.ops.holds_squad(q))):
		for man: Variant in sq.alive():
			others[man.body] = true
	return cmd.game.soldiers.filter(func(s: Variant) -> bool:
		return is_instance_valid(s) and s.team == seat.team and not s.dead and not others.has(s) \
			and _fights(s) and _off(s.global_position, at) <= THERE)


## A place for a squad that no other has: in one of his trenches, or behind cover, if there is any.
func _spot(seat: Dictionary, one: Dictionary, posts: Array) -> Vector3:
	var cmd: Variant = seat.cmd
	var taken := posts.map(func(post: Dictionary) -> Vector3: return post.at)
	var to: Vector3 = one.enemy - one.flag.at
	to = Vector3(to.x, 0, to.z).normalized()
	for turn: int in PLACES:
		var out := to.rotated(Vector3.UP, turn * TURN)
		var at: Vector3 = one.flag.at + out * OUT
		var best := TRENCH
		var spot: Vector3 = load(GOES)._covered(cmd.game.get("cover"), seat.team, at, out, taken)
		for cell: Vector3 in cmd.engineer.held_points(seat.team) if cmd.engineer != null else []:
			if _off(cell, at) < best:
				best = _off(cell, at)
				spot = cell
		if not taken.any(func(other: Vector3) -> bool: return _off(other, spot) < APART):
			return spot
	return one.flag.at


## With `rockets`, a squad with a rocket man goes before one without that is a little nearer.
func _nearest(squads: Array, at: Vector3, rockets := false) -> Variant:
	var relief: Script = load(RELIEF)
	var best: Variant = null
	var way := INF
	for sq: Variant in squads:
		var off: float = _off(sq.centre(), at) + (relief.ROCKET_M if rockets and not relief._has_rocket(sq) else 0.0)
		if off < way:
			way = off
			best = sq
	return best


func _men(sq: Variant) -> int:
	return sq.alive().filter(func(man: Variant) -> bool: return man.body != null and _fights(man.body)).size()


## Whether this squad has its place at a flag in front. Other parts of his that look for men with nothing to do
## leave it there.
static func is_in_front(seat: Dictionary, sq: Variant) -> bool:
	return _in_front(seat, seat.get("posts", {}).get("squads", {}).get(sq.get_instance_id(), {}).get("flag", -1))


## fubarfor_guns.gd says which flags are.
static func _in_front(seat: Dictionary, index: int) -> bool:
	return seat.get("guns", {}).get("flags", {}).get(index, {}).get("front", false)


func _flag(seat: Dictionary, index: int) -> Variant:
	return seat.cmd.net.points.points[index]


# --- Small things ---

func _clock(now: float) -> String:
	return "%d:%02d" % [int(now) / 60, int(now) % 60]


func _fights(soldier: Variant) -> bool:
	var kinds: Dictionary = load(SOLDIER).Kind
	return soldier.cls != null and not soldier.downed and soldier.cls.kind not in [kinds.MEDEVAC,
		kinds.PORTER, kinds.MORTAR, kinds.MORTAR_AMMO, kinds.DRONE, kinds.ENGINEER, kinds.CREW, kinds.MANPADS]


## On the map, without the height.
func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
