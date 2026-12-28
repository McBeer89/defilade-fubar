extends RefCounted
## The guard of FUBAR's bases in the middle and in front of it. fubarfor_home.gd, beside this file, asks it before GAMBIT's own
## rule for the bases.
##
## GAMBIT keeps nobody in a base before 7:00, nor with fewer than 26 men, nor in one that is still being built, nor where
## anybody at all is within 46 m. Of the 48 bases FUBAR founded after 1:00 on 26 and 27 December 2026, half had nobody in them two
## minutes later. Nine fell within ten minutes, seven of those with two men or fewer. In a player's second match of 27 December,
## 12:11, one in the middle never got a guard: two men stood 36 and 44 m from it.
##
## So each such base gets a squad of three from the second it is founded, whoever else is near, the one in the middle first and
## later with a second squad. They come from those who gather for an attack or have no job, never from those on their way to a
## flag. They stay until the base is lost. Three aren't sent into more than they can meet: that is for the attack, or for all
## who are called when a base is attacked.
##
## Beside a flag that the enemy holds, one squad is the guard, and nobody comes for those who fall. In a player's match of
## 27 December 2026, 14:02, three gunners and a marksman held the middle flag 120 m from his base. The base wanted six men, so
## for each one who fell the next three left those who gathered 94 m away. Between 5:22 and 8:26 sixteen of his fell there, most
## of them on that run, 115 to 165 m from the four, and none of the enemy. The attack waited for sixteen men and never had them.
## So the others stay together, and whoever is in the base goes in with them, but for one squad. Once they have set out, a new
## guard comes for one that has fallen.
##
## The first squad sets out with his digger, the second it leaves for such a base. In a player's match of 27 December 2026, 14:01,
## it drove to the middle alone from 1:45 on. The base was founded at 3:53, its guard was called then and got there at 4:42.
## At 1:42 a squad of three had come out of the barracks beside the digger, and walked 900 m to a flag on the other side of the
## map. So if nobody who is free is about as near, one like that goes. A squad with an engineer only goes if no other is.

const GUARD := preload("res://scripts/logistics/gambit_guard.gd")
const OPEN := preload("res://scripts/logistics/gambit_open_flag.gd")
const SEAT := "res://scripts/logistics/rts_seat.gd"
const COMMANDER := "res://scripts/logistics/rts_commander.gd"
const MIDDLE := "user://mods/fubar/fubarfor_middle.gd"
const FIRST_ATTACK := "user://mods/fubar/fubarfor_first_attack.gd"
const SQUAD_TABLE := "user://mods/fubar/fubarfor_squad_table.gd"
const AHEAD := "res://scripts/logistics/gambit_digger.gd"
const SPRINT := "res://scripts/logistics/gambit_sprint.gd"
const DIGGERS := "res://scripts/logistics/rts_digger.gd"
const SOLDIER := "res://scripts/units/soldier_class.gd"

## A base counts as in front from this part of the way between the two gates on. Nearer to his own an enemy came within 80 m of
## hardly any in its first ten minutes.
const PART := 0.35
const AT_MIDDLE_M := 120.0
const MEN := 3
## In the middle three or four enemies come in the first two minutes, and four to eight after four.
const MIDDLE_MEN := 6
const MIDDLE_FROM := 24
## One squad for so many men he has, but one in any case. The first one in the middle comes whatever the others have.
const MEN_A_SQUAD := 10
const COME_M := 700.0
## With the digger they go as far as it does: GAMBIT sends it up to 900 m.
const WITH_IT_M := 900.0
const NEAR_M := 46.0
## Before he sends somebody again whom he had to call back.
const AGAIN_S := 20.0
## Beside a flag that the enemy holds: before a new guard goes there when the old one has fallen or was called back.
const FELL_S := 120.0
## As long as men gather for that flag, none goes there alone. Whoever sets out from there leaves one squad in the base.
const GATHERS: Array[String] = ["gathers", "helps"]
## So many who gather are about to go in: then none of them leaves, unless it is for the flag beside the base.
const GOES_SOON := 12
## Before that all he has are his first men, and they are for the flags.
const FROM_S := 60.0
## The number in `posts` of the squads that go with the digger, as long as no base stands there.
const NEXT := 0
## GAMBIT's digger waits 33 m from the place. The base may stand farther beside it than that: fubarfor_middle.gd puts one onto the
## square of the rich place, up to 85 m from where GAMBIT had planned his. No other can stand that near.
const SAME_M := 60.0
const ITS_M := 150.0
## GAMBIT's book has no place for a few seconds when he drops one plan and makes the next.
const GONE_S := 15.0
## They wait so far in front of the place: the digger waits behind it.
const BEFORE_M := 20.0
## Whoever is this near to the digger, and still has so far to go to his flag, may go with it instead.
const BESIDE_M := 250.0
const FAR_FLAG_M := 400.0
## A squad without an engineer may be so much farther off, and one that is free than one that is on its way to a flag.
const FIGHTS_M := 200.0
## A rifle squad has nine men, and three are enough. In a player's match of 27 December 2026, 15:28, nine were the guard of a base from
## 9:33 on. Beside a flag of the enemy's they were all those who gathered for it. So of so many three go, as a squad of their own.
const BIG := 7

## The squads of each base, by its number.
var posts := {}
## When a base may next get one.
var _next := {}
## The bases beside a flag of the enemy's whose guard has fallen or was called back.
var _alone := {}
## For each base the big squads of which three men came to it. The others of such a squad don't come after them.
var _parted := {}
## Where his digger goes, or waits, for his next base in front, and when that was last so.
var _place := Vector3.INF
var _last := -INF
## Off if an update has changed GAMBIT's book of his digger. Then a base gets its guard when it is founded.
var with_digger := true


func has(base: Object) -> bool:
	return posts.has(base.get_instance_id())


func held() -> Array:
	return posts.values().reduce(func(all: Array, ids: Array) -> Array: return all + ids, [])


func step(home: Variant, war: Variant, team: int, free: Array, now: float) -> void:
	var middle: Variant = load(MIDDLE).flag_in_the_middle(war.cmd, team) if war.net.points != null else null
	var bases := _in_front(war, team, middle)
	if with_digger:
		_looks_ahead(war, team, now)
	for base: Variant in bases:
		if posts.has(NEXT) and OPEN._d(base.global_position, _place) <= ITS_M:
			posts[base.get_instance_id()] = posts.get(base.get_instance_id(), []) + posts[NEXT]
			posts.erase(NEXT)
			_parted[base.get_instance_id()] = _parted.get(NEXT, [])
			_parted.erase(NEXT)
			_place = Vector3.INF
	for id: int in posts.keys():
		posts[id] = posts[id].filter(func(one: int) -> bool: return home._squad(one) != null)
		if posts[id].is_empty() and id != NEXT:
			# Any other base gets its next guard at once.
			if bases.any(func(base: Variant) -> bool: return base.get_instance_id() == id and is_shot_at(war, team, base.global_position)):
				_alone[id] = true
				_next[id] = maxf(_next.get(id, -INF), now + FELL_S)
		if posts[id].is_empty() or (_place == Vector3.INF if id == NEXT else not bases.any(func(base: Variant) -> bool: return base.get_instance_id() == id)):
			_lets_go(home, war, id, posts[id])
	var men: int = war.cmd._men(team)
	for base: Variant in bases:
		var is_middle := _is_beside(base, middle)
		var most: int = maxi(1, men / MEN_A_SQUAD)
		if is_middle and not posts.has(base.get_instance_id()):
			most = maxi(most, held().size() + 1)
		_guards(home, war, team, free, base, MIDDLE_MEN if men >= MIDDLE_FROM and is_middle else MEN, most, now)
	if _place != Vector3.INF:
		_guards(home, war, team, free, null, MEN, maxi(1, men / MEN_A_SQUAD), now)


## Without a base it is about the place where his digger is about to have one.
func _guards(home: Variant, war: Variant, team: int, free: Array, base: Variant, need: int, most: int, now: float) -> void:
	var id: int = NEXT if base == null else base.get_instance_id()
	var at: Vector3 = _place if base == null else base.global_position
	var there := _men_at(war, team, at)
	var theirs: int = home._known_at(war, team, at, now)
	var sqs: Array = posts.get(id, [])
	var is_under_fire := base != null and is_shot_at(war, team, at)
	# Whoever stands there by the other rules already is the first of them.
	var stands: Variant = home._squad(home.homes.get(id, {}).get("watch", 0))
	if stands != null and not stands.get_instance_id() in sqs:
		home._holds(stands)
		sqs.append(stands.get_instance_id())
	for one: int in sqs.duplicate():
		if home.inside(home._squad(one), at) == 0 and theirs > there + _strength(home, sqs):
			sqs.erase(one)
			home._is_free(war, one)
			_next[id] = now + (FELL_S if is_under_fire else AGAIN_S)
			_alone[id] = true
	if is_under_fire:
		var is_attacked: bool = home.attack.get("step", "") in GATHERS and OPEN._d(home.attack.flag.at, at) <= AT_MIDDLE_M
		need = 0 if not sqs.is_empty() or _alone.has(id) and is_attacked else MEN
	else:
		# Only beside such a flag do they wait so long.
		_alone.erase(id)
		if _next.has(id):
			_next[id] = minf(_next[id], now + AGAIN_S)
	while _strength(home, sqs) < need and held().size() < most and now >= _next.get(id, -INF):
		var squad: Variant = _next_one(home, war, team, free, at, base == null, theirs, there + _strength(home, sqs), _parted.get(id, []))
		if squad == null:
			break
		var size: int = squad.alive().size()
		var three: Variant = three_of(war, team, squad, at)
		var from: String = home._leaves_attack(squad) if is_same(three, squad) else ". The other %d go on" % (size - MEN)
		if base == null and _goes_to_flag(war, team, squad):
			from = ". They were on their way to a flag %.0f m off" % OPEN.reach(squad, war.cmd._plan[squad.get_instance_id()].at)
			if is_same(three, squad):
				_leaves_flag(war, team, squad.get_instance_id())
		if not is_same(three, squad):
			_parted.get_or_add(id, []).append(squad.get_instance_id())
		squad = three
		free.erase(squad)
		GUARD.unlist(war, team, squad)
		home._holds(squad)
		sqs.append(squad.get_instance_id())
		posts[id] = sqs
		home.words.append(("a guard goes with his digger to his next base at (%.0f, %.0f): %d men, %.0f m off, he knows of %d enemies there%s"
			if base == null else "his base at (%.0f, %.0f) gets a guard: %d men, %.0f m off, he knows of %d enemies there%s") % [
			at.x, at.z, squad.alive().size(), OPEN.reach(squad, at), theirs, from])
	if sqs.is_empty():
		posts.erase(id)
		_parted.erase(id)
		return
	posts[id] = sqs
	if base == null:
		for one: int in sqs:
			_waits_there(home, war, team, home._squad(one), at)
		return
	if home.homes.has(id):
		home.homes[id].merge({"empty": -1.0, "watch": 0}, true)
	home.posts.erase(id)
	for one: int in sqs:
		home._go_in(war, home._squad(one), base, home._is_taken(base, team))
		home._comes(war, team, home._squad(one), base, now)


## Each man runs by himself, as to a base that stands.
func _waits_there(home: Variant, war: Variant, team: int, squad: Variant, at: Vector3) -> void:
	var to: Vector3 = war.force._free(at + (war.cmd._gate_of(1 - team) - at).normalized() * BEFORE_M)
	home._guards(war.cmd, squad, to)
	home._runs(squad, to)


## Whoever GAMBIT is about to take out of the base stays in it. Otherwise the nearest whole squad comes.
func _next_one(home: Variant, war: Variant, team: int, free: Array, at: Vector3, sets_out: bool, theirs: int, ours: int, parted: Array) -> Variant:
	for squad: Variant in war.cmd._my_squads(team):
		if war.cmd._plan.get(squad.get_instance_id(), {}).get("task", -1) == load(COMMANDER).Task.get("WITHDRAW", -2) and home.inside(squad, at) > 0:
			return squad
	var able: Array = home._free_ones(war, team, free)
	for squad: Variant in home._gathering(at, theirs):
		var attack: Dictionary = home.attack
		if not squad in attack.get("squads", []) or ours == 0 and OPEN._d(attack.flag.at, at) <= AT_MIDDLE_M \
				or attack.squads.reduce(func(sum: int, one: Variant) -> int: return sum + one.alive().size(), 0) < GOES_SOON:
			able.append(squad)
	# GAMBIT's list of who is free has nobody any more by the time this part is asked, not even a squad that has just come out of the barracks.
	if sets_out:
		able.append_array(war.cmd._my_squads(team).filter(func(squad: Variant) -> bool:
			return not squad in able and war.cmd._plan.get(squad.get_instance_id(), {}).get("task", -1) == -1 and load(FIRST_ATTACK)._is_free(war.cmd, team, squad, false)))
	var is_fit := func(squad: Variant) -> bool:
		return home._is_whole(squad) and (ours == 0 or not load(SQUAD_TABLE).is_for_the_road(war.cmd, team, squad)) and not squad.get_instance_id() in parted and theirs <= ours + squad.alive().size() and not load(home.GO_IN).has_a_fight(war.cmd, team, squad, at, theirs)
	var best: Variant = _fighters_first(home, war, team, able.filter(is_fit), at, WITH_IT_M if sets_out else COME_M)
	if not sets_out:
		return best
	var walks: Variant = _fighters_first(home, war, team, war.cmd._my_squads(team).filter(func(squad: Variant) -> bool:
		return is_fit.call(squad) and _goes_to_flag(war, team, squad) and _is_beside_digger(war, team, squad) and load(FIRST_ATTACK)._is_free(war.cmd, team, squad, true)), at, WITH_IT_M)
	return best if walks == null or best != null and OPEN.reach(best, at) <= OPEN.reach(walks, at) + FIGHTS_M else walks


static func _fighters_first(home: Variant, war: Variant, team: int, able: Array, at: Vector3, far: float) -> Variant:
	var fights: Variant = home._pick(war, team, able.filter(func(squad: Variant) -> bool: return not _has_engineer(squad)), at, far)
	var digs: Variant = home._pick(war, team, able.filter(_has_engineer), at, far)
	if fights == null or digs == null:
		return digs if fights == null else fights
	return fights if OPEN.reach(fights, at) <= OPEN.reach(digs, at) + FIGHTS_M else digs


static func is_big(squad: Variant) -> bool:
	return squad.alive().size() >= BIG


## The three of a big squad who are nearest, riflemen first, as a squad of their own. The others go on with what they do. A smaller
## squad comes whole, and so does a big one if an update has changed GAMBIT's way to part one.
static func three_of(war: Variant, team: int, squad: Variant, at: Vector3) -> Variant:
	if not is_big(squad) or not war.has_method("party_of"):
		return squad
	var rifle: int = load(SOLDIER).Kind.get("RIFLEMAN", 0)
	var men: Array = squad.alive().filter(func(man: Variant) -> bool: return not is_same(man, squad.get("leader")))
	men.sort_custom(func(a: Variant, b: Variant) -> bool:
		if (a.body.cls.kind == rifle) != (b.body.cls.kind == rifle):
			return a.body.cls.kind == rifle
		return OPEN._d(a.body.global_position, at) < OPEN._d(b.body.global_position, at))
	return war.party_of(team, men.slice(0, MEN), at, "three men guard a base")


static func _has_engineer(squad: Variant) -> bool:
	return squad.alive().any(func(man: Variant) -> bool: return man.body.cls.kind == load(SOLDIER).Kind.ENGINEER)


## One that has far to go yet, and to a flag that isn't the one beside the base.
func _goes_to_flag(war: Variant, team: int, squad: Variant) -> bool:
	var job: Dictionary = war.cmd._plan.get(squad.get_instance_id(), {})
	return job.get("task", -1) == load(COMMANDER).Task.get("CAPTURE", -2) and OPEN.reach(squad, job.at) >= FAR_FLAG_M \
		and OPEN._d(job.at, _place) > AT_MIDDLE_M


## So that GAMBIT sends another one there.
static func _leaves_flag(war: Variant, team: int, id: int) -> void:
	if load(FIRST_ATTACK)._runs_there(team, instance_from_id(id)):
		load(SPRINT)._end(war, team, id, INF)
	var book: Dictionary = war._pickets.get(team, {})
	for flag: int in book.keys():
		if book[flag] == id:
			book.erase(flag)


static func _is_beside_digger(war: Variant, team: int, squad: Variant) -> bool:
	var his: int = load(AHEAD)._st.get(team, {}).get("id", 0)
	return load(DIGGERS).own_diggers(war.cmd, team).any(func(digger: Variant) -> bool:
		return digger.get_instance_id() == his and OPEN.reach(squad, digger.global_position) <= BESIDE_M)


## Their men. fubarfor_middle.gd keeps GAMBIT from founding a base beside the rich place in the middle while somebody is near enough to
## found one on it. These aren't meant: in a staged match his base stood 50 s later for them.
func with_it() -> Array:
	var out: Array = []
	for one: int in posts.get(NEXT, []):
		if is_instance_id_valid(one):
			out.append_array(instance_from_id(one).members.map(func(man: Variant) -> Variant: return man.body if is_instance_valid(man) else null))
	return out


## Where his digger is off to, if that is for a base in front.
func _looks_ahead(war: Variant, team: int, now: float) -> void:
	var place := _of_digger(war, team) if war.game._round_t >= FROM_S else Vector3.INF
	if place != Vector3.INF and _is_in_front(war, team, place):
		_place = place
		_last = now
	elif now - _last > GONE_S:
		_place = Vector3.INF


## The place that is planned, by GAMBIT or by fubarfor_middle.gd, or the one where GAMBIT will plan it. Its digger is sent to
## buildings too, and then the book still has the place of the next base.
static func _of_digger(war: Variant, team: int) -> Vector3:
	var book: Dictionary = load(AHEAD)._st.get(team, {})
	if not load(DIGGERS).own_diggers(war.cmd, team).any(func(digger: Variant) -> bool: return digger.get_instance_id() == book.get("id", 0)):
		return Vector3.INF
	var plan: Dictionary = war.cmd._stakes.get(team, {})
	var place: Vector3 = plan.at if plan.get("force", -1) in [-1, war.cmd.seat_force] and plan.has("at") else book.get("at", Vector3.INF)
	return place if place != Vector3.INF and OPEN._d(book.get("to", Vector3.INF), place) <= SAME_M else Vector3.INF


static func fits(war: Variant) -> bool:
	return ResourceLoader.exists(AHEAD) and load(AHEAD).get("_st") is Dictionary and ResourceLoader.exists(DIGGERS) and war.cmd.get("_stakes") is Dictionary \
		and war.cmd.get("seat_force") != null and war.cmd.has_method("_my_squads") \
		and war.has_method("stuck_out") and war.get("_pickets") is Dictionary and war.force.has_method("holds_section") and load(SOLDIER).get("Kind") is Dictionary and load(SOLDIER).Kind.has("ENGINEER")


## Whether the enemy holds a flag beside it. Machine guns and marksmen reach it from there.
static func is_shot_at(war: Variant, team: int, at: Vector3) -> bool:
	return war.net.get("points") != null and war.net.points.points.any(func(flag: Variant) -> bool:
		return flag.holder >= 0 and flag.holder != team and OPEN._d(flag.at, at) <= AT_MIDDLE_M)


## Whom an attack on the flag beside a base takes along from there: those who are in it, but for one squad, the smallest with
## three men in it.
func to_spare(home: Variant, base: Object) -> Array:
	var at: Vector3 = base.global_position
	var there: Array = posts.get(base.get_instance_id(), []).map(home._squad).filter(func(squad: Variant) -> bool: return squad != null and home.inside(squad, at) > 0)
	there.sort_custom(func(a: Variant, b: Variant) -> bool: return _stays_before(home.inside(a, at), home.inside(b, at)))
	return there.slice(1)


static func _stays_before(a: int, b: int) -> bool:
	return a < b if a >= MEN and b >= MEN else a > b


## It keeps the mark: from now on it is the attack's.
func joins_attack(home: Variant, base: Object, squad: Variant) -> void:
	var id: int = squad.get_instance_id()
	posts[base.get_instance_id()].erase(id)
	home.marked.erase(id)
	home.came.erase(id)
	for man: Variant in squad.members:
		if is_instance_valid(man):
			home.storms.get(base.get_instance_id(), {"men": {}}).men.erase(man.get_instance_id())


## A squad that sets out with the attack and stays in the base.
func stays_there(home: Variant, base: Object, squad: Variant) -> void:
	home._holds(squad)
	posts[base.get_instance_id()] = posts.get(base.get_instance_id(), []) + [squad.get_instance_id()]


## Whether a whole squad's men are left of its guard.
func is_guarded(home: Variant, base: Object) -> bool:
	return _strength(home, posts.get(base.get_instance_id(), []).filter(func(one: int) -> bool: return home._squad(one) != null)) >= MEN


func _lets_go(home: Variant, war: Variant, id: int, sqs: Array) -> void:
	posts.erase(id)
	_parted.erase(id)
	for one: int in sqs:
		home._is_free(war, one)


static func _strength(home: Variant, sqs: Array) -> int:
	return sqs.reduce(func(sum: int, one: int) -> int: return sum + home._squad(one).alive().size(), 0)


## A base's own number of defenders is only counted once it is built.
static func _men_at(war: Variant, team: int, at: Vector3) -> int:
	return war.cmd._my_squads(team).reduce(func(sum: int, squad: Variant) -> int:
		return sum + squad.alive().filter(func(man: Variant) -> bool: return man.body != null and OPEN._d(man.body.global_position, at) <= NEAR_M).size(), 0)


## The one beside the middle flag first, then the farthest in front.
func _in_front(war: Variant, team: int, middle: Variant) -> Array:
	var theirs: Vector3 = war.cmd._gate_of(1 - team)
	var out: Array = war.net.fobs.filter(func(base: Variant) -> bool:
		if not is_instance_valid(base) or base.team != team or base.hp <= 0.0 or base.get("post") == true or base.get("invulnerable") == true or war.net.is_main_fob(base) \
				or not load(SEAT).mine(base):
			return false
		return _is_in_front(war, team, base.global_position))
	out.sort_custom(func(a: Variant, b: Variant) -> bool:
		var first := _is_beside(a, middle)
		return first if first != _is_beside(b, middle) else OPEN._d(a.global_position, theirs) < OPEN._d(b.global_position, theirs))
	return out


static func _is_in_front(war: Variant, team: int, at: Vector3) -> bool:
	var way := OPEN._d(at, war.cmd._gate_of(team))
	return way >= PART * (way + OPEN._d(at, war.cmd._gate_of(1 - team)))


static func _is_beside(base: Variant, flag: Variant) -> bool:
	return flag != null and OPEN._d(base.global_position, flag.at) <= AT_MIDDLE_M
