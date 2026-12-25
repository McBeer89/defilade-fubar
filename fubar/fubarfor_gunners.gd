extends RefCounted
## Men at guns and in bunkers stay there when their squad goes on an attack, as a squad of their own.
## fubarfor.gd, beside this file, runs it every second of the match, inside his own turn. What it remembers is in
## seat.gunners.
##
## The game mans every empty gun with whoever is within 46 m, and never calls him back. He stays in his squad, and when
## that goes on an attack he doesn't come. In ten matches of 23 to 25 December 36 of 88 attacks had such a man, 55 in
## all. The attack counts him, and he pulls the middle of his squad back to the base, by 96 m as a median. The game and
## FUBAR go by that middle: is the squad at its line, is it at the target. Three attacks waited two minutes at their
## line for a squad that had men at guns 400 to 900 m off.
##
## So each of them gets a squad of his own, as the crews of FUBAR's bunkers do (fubarfor_works.gd). When he has left his
## gun he is free like any man left over, and fubarfor_squads.gd finds him a squad. The man beside him who changes the
## belts goes with the attack: the game lets him go when his gunner's squad has fewer than five men.

const BOTS := "res://scripts/logistics/rts_seat.gd"
const FORCE := "res://scripts/logistics/rts_force.gd"
const ESTIMATOR := "res://scripts/logistics/rts_estimator.gd"
const SQUAD := "res://scripts/ai/squad.gd"

## The game's general and its attacks leave a squad with HELD alone. ALONE says that this part put it there. A saved
## match keeps both.
const HELD := &"stage_hold"
const ALONE := &"fubar_gunner"
## A gun this near to the target of the attack is part of it.
const AT_TARGET := 100.0
## Somebody blown off his gun is back at it within seconds: the gun itself calls him from up to 28 m off.
const LEFT_S := 5.0


func run(seat: Dictionary, now: float) -> bool:
	if not seat.has("gunners"):
		seat.gunners = {"stayed": 0, "back": 0, "too_few": 0, "left": {}}
	_take_back(seat, now)
	var force: Variant = seat.cmd.war.force
	for g: Dictionary in force._groups.get(force._k(seat.team), []):
		for sq: Variant in g.secs.duplicate():
			if is_instance_valid(sq) and not sq.player:
				_leave_at_guns(seat, g, sq, now)
	return true


func line(seat: Dictionary) -> String:
	var his: Dictionary = seat.get("gunners", {})
	if his.get("stayed", 0) == 0:
		return ""
	return "men who stayed at their guns when their squad went on an attack: %d, back in the ranks since: %d, squads too small without them: %d" % [
		his.stayed, his.back, his.too_few]


## The general who takes over leads them like any squad.
func give_back(seat: Dictionary) -> void:
	for sq: Variant in _alone(seat):
		_free(sq)


func _leave_at_guns(seat: Dictionary, g: Dictionary, sq: Variant, now: float) -> void:
	var staying: Array = sq.alive().filter(func(man: Variant) -> bool:
		return _at_post(seat, man) and man.body.global_position.distance_to(g.target.at) > AT_TARGET)
	if staying.is_empty():
		return
	var force: Variant = seat.cmd.war.force
	var kinds: Script = load(FORCE)
	var men: int = sq.alive().size()
	for man: Variant in staying:
		_set_apart(seat, man)
	seat.gunners.stayed += staying.size()
	var going: int = men - staying.size()
	# The game takes no squad this small for an attack. So it goes on looking for one, and these join another.
	var too_few: bool = g.phase == kinds.Phase.FORM and going < kinds.SECTION_MIN_MEN
	if too_few:
		seat.gunners.too_few += 1
		force.drop_section(seat.team, sq, "the others man guns")
	print("[fubarfor] %d:%02d side %d: %d of %d men of a squad of F%d stay at their guns, %s" % [int(now) / 60, int(now) % 60,
		seat.team, staying.size(), men, g.id, "too few to go without them: %d" % going if too_few else "%d go" % going])


## At a gun, fetching rounds for it, or on his way to one. Or in a bunker or tower. A man whom a person sent there does
## as he was told. Whoever only brings rounds to somebody else's gun is soon back.
static func _at_post(seat: Dictionary, man: Variant) -> bool:
	if man.body == null:
		return false
	if is_instance_valid(man.body.on_gun) or is_instance_valid(man.gun_run) and not man.gun_run.manned():
		return true
	if man.order_posted:
		return false
	if is_instance_valid(man.gun_walk) and is_same(man.gun_walk.walker, man.body) and not man.gun_walk.manned():
		return true
	return is_instance_valid(man.order_house) and (seat.cmd.game.bunkers + seat.cmd.game.towers).any(
		func(work: Variant) -> bool: return is_same(work, man.order_house))


## A squad of one. The attack would count him as fallen otherwise, and after three in ten it breaks off.
func _set_apart(seat: Dictionary, man: Variant) -> void:
	var odds: Script = load(ESTIMATOR)
	var from: Variant = man.squad
	var whole: float = odds.men_equiv(odds.mix_of([from], []))
	var at: Vector3 = man.body.global_position
	_send_helper_back(man)
	var alone: Variant = seat.cmd.war.party_of(seat.team, [man], at, "a man stays at his gun")
	alone.set_meta(HELD, true)
	alone.set_meta(ALONE, true)
	alone.cmd = load(SQUAD).Cmd.HOLD
	alone.cmd_at = at
	seat.cmd.war.force.men_called_off(seat.team, from, 1, whole - odds.men_equiv(odds.mix_of([from], [])))


## Whoever was on his way to change the belts goes with the others. The game lets him go by itself, but he would keep
## its order to walk to the gun, and stand there.
func _send_helper_back(man: Variant) -> void:
	var gun: Variant = man.body.on_gun
	if not is_instance_valid(gun) or gun.loader == null or gun.loader.on or not is_instance_valid(gun.loader.brain):
		return
	var helper: Variant = gun.loader.brain
	gun.loader.release()
	helper.clear_order(true)


## Whoever has left his gun is free again. A gun picks its own man, so nobody has to send him back.
func _take_back(seat: Dictionary, now: float) -> void:
	var left := {}
	for sq: Variant in _alone(seat):
		if sq.alive().is_empty() or sq.alive().any(func(man: Variant) -> bool: return _at_post(seat, man)):
			continue
		var id: int = sq.get_instance_id()
		left[id] = seat.gunners.left.get(id, now)
		if now - left[id] >= LEFT_S:
			left.erase(id)
			seat.gunners.back += sq.alive().size()
			_free(sq)
	seat.gunners.left = left


func _alone(seat: Dictionary) -> Array:
	return seat.cmd.game.squads.filter(func(sq: Variant) -> bool: return _owns(seat, sq) and sq.has_meta(ALONE))


func _free(sq: Variant) -> void:
	sq.remove_meta(HELD)
	sq.remove_meta(ALONE)


func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team \
		and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)
