extends RefCounted
## Machine gun posts at FUBAR's new bases and at the flags he holds in front. fubarfor.gd, beside this file, runs it
## every second of the match, inside his own turn. What it remembers is in seat.guns.
##
## The game orders a base's gun posts only when the whole trench round it is dug, up to 36 sections,
## and at the front it hardly ever is. In one match his front base stood for 17 minutes with one
## section dug, and never got a gun.
##
## So this orders two of the three posts the game wants there as soon as the base stands, while the
## men who built it are still around. They go in the game's own books for the base: it orders only
## the third later on, and calls these off as well if nobody works there for two minutes.
##
## At a flag the game's generals never order any. Most flags that changed hands in the recorded matches
## fell to men on foot, 12 of 18, and that's what a gun post is good against. So he puts two at the
## middle flag and at each other one in front. That is one whose nearest place of the enemy's has no other flag of
## his side nearer to it, or one that has been attacked: in a match eleven men took a flag that lay behind another.
## The one where most enemies have come goes first, and only one post is on order at a time.
## The men who guard the flag dig it, never a digger of his: those flags lie in front. The game puts a man on every gun of his side that has one within 46 m
## who isn't his squad's leader.
##
## They are paid from what is spare: a squad his manpower allows, a base and all he saves for come first, and
## so does his second base. The game keeps no book of these, so an order nobody takes up is his own to call off.

const SETTINGS := "res://scripts/core/rts_settings.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const GENERAL := "res://scripts/logistics/exp_general.gd"
const ROSTER := "res://scripts/logistics/general_roster.gd"
const DIGGERS := "res://scripts/logistics/rts_digger.gd"

## Where each post may go: radians to one side of the way to the enemy, the best first.
const ANGLES := [0.6, 0.45, 0.75, 0.3, 0.9]
## No order while he knows of an enemy this close to the posts. The game itself takes one within
## 90 m for near enough to stop a squad.
const NEAR := 90.0
## How long he waits after a look that got him no post, and how many refusals he takes.
const AGAIN_S := 10.0
const TRIES := 3
## The bases that stand this early are the ones he starts with.
const START_S := 5.0

## How far from the flag a post goes. The game allows none within 9.6 m of a flag, plus half a
## cell, which makes it 12.2 m at worst. A guard digs only what is within REACH of his own place, and the
## first one's is at the flag, if he doesn't take cover. The middle of the cell may be some 2 m further off, so
## a place within REACH comes before all others. Men man a post within 46 m.
const FLAG_M := 12.5
const REACH := 13.0
## Radians to one side of the way to the enemy, the best first.
const FLAG_ANGLES: Array[float] = [0.6, 0.9, 0.3, 1.2]
const FLAG_POSTS := 2
## So many of his men must be this near the flag, and no enemy he knows of within the other distance.
const FLAG_MEN := 4
const FLAG_MEN_M := 35.0
const FLAG_QUIET := 100.0
## Posts of his side this near the flag count as the flag's.
const FLAG_NEAR := 20.0
## So long without anybody digging, and the order is called off, also when the post is half done: no other is
## ordered before. In a match the men who had begun one may well be dead.
const CALL_OFF_S := 180.0
## Later than any time of the game's clock, in milliseconds.
const NEVER := 1 << 60
## What the game puts aside for a tank lies in a pot of its own, so what is beside that may be spent. While it
## saves for anything else, the posts wait.
const IN_A_POT := "a tank"
const BANK := "ai_bank_floor"
## A squad of the biggest kind, in men and supply.
const SQUAD_MEN := 8.0
const SQUAD := 270.0

## The men he knows of within this many metres of a flag of his threaten it, if he saw them this lately.
const RING := 130.0
const FRESH_S := 15.0
## Nearer ones no longer show where they came from.
const CLOSE := 30.0
## They came from one side if their directions add up to this share of their number.
const ONE_SIDE := 0.5
## So many of them, each counted once a second, are an attack: ten men for a minute. Losing the flag counts as one
## too, because often nobody was left to see them.
const ATTACK := 600.0


func run(seat: Dictionary, now: float) -> bool:
	var ground: Variant = seat.cmd.game.trench
	if ground == null:
		return true
	var first: bool = not seat.has("guns")
	if first:
		seat.guns = {"bases": {}, "ordered": 0, "built": 0, "dropped": 0, "flags": {}, "next": 0.0, "why": "", "spent": 0.0}
	# Nor are those in a saved match new. And his base on rich ground lies behind his front.
	var old: bool = first or seat.cmd.economy.match_t(seat.team) <= START_S
	for base: Variant in seat.cmd.net.fobs:
		# An outpost is a base to the game as well, marked as a post.
		if not _owns(seat, base) or not base.built or base.hp <= 0.0 or base.get("post") == true:
			continue
		var id: int = base.get_instance_id()
		if not seat.guns.bases.has(id):
			var rear: bool = seat.get("economy", {}).get("rear", {}).get("base") == id
			seat.guns.bases[id] = {"sides": [] if old or rear else [1.0, -1.0], "tries": TRIES, "next": now, "cells": []}
		var his: Dictionary = seat.guns.bases[id]
		if now < his.next or (his.sides.is_empty() and his.cells.is_empty()):
			continue
		his.next = now + AGAIN_S
		var plan: Dictionary = seat.cmd.engineer._position(seat.team, base, seat.cmd._forward_bearing(seat.team))
		_follow_up(seat, his, plan)
		if not his.sides.is_empty():
			_order(seat, base, his, plan, now)
	_at_flags(seat, now)
	return true


func line(seat: Dictionary) -> String:
	var guns: Dictionary = seat.get("guns", {})
	var said := []
	if guns.get("ordered", 0) > 0:
		said.append("gun posts at new bases: %d ordered, %d built, %d called off" % [guns.ordered, guns.built, guns.dropped])
	var at_flags := []
	var sums := [0, 0, 0]
	for his: Dictionary in guns.get("flags", {}).values():
		if his.ordered > 0:
			at_flags.append("%s %s" % [his.letter, his.was])
			sums = [sums[0] + his.ordered, sums[1] + his.posts.size(), sums[2] + his.dropped]
	if not at_flags.is_empty():
		said.append("gun posts at his flags: %d ordered, %d built, %d called off, %.0f spent, now %s" % (sums
			+ [guns.spent, "; ".join(at_flags)]))
	if guns.get("why", "") != "":
		said.append("no gun post at a flag now: " + guns.why)
	return ", ".join(said)


## One post to each side of the way to the enemy, between the two trenches the game digs there.
func _order(seat: Dictionary, base: Variant, his: Dictionary, plan: Dictionary, now: float) -> void:
	var cmd: Variant = seat.cmd
	var works: Variant = cmd.engineer
	var ground: Variant = cmd.game.trench
	var settings: Variant = cmd.effective(seat.team)
	var price: float = load(SETTINGS).cost(works._tool_of_job(ground.JOB_HMG))
	var ahead: Vector3 = plan.out * (works.FIRE_R + works.BELT_R) * 0.5
	if cmd.threat_at(cmd.intel(seat.team), base.global_position + ahead, NEAR) > 0.0:
		return
	var ordered := 0
	var refused := false
	for side: float in his.sides.duplicate():
		if plan.guns >= settings.nests:
			his.sides.clear()
			break
		if cmd.net.balance(seat.team) < price + settings.reserve:
			break
		var cell: Variant = _spot(works, ground, base, ahead, side)
		if cell == null or not cmd.net.spend(seat.team, price):
			refused = true
			continue
		if not ground.plan_job(cell, ground.JOB_HMG, seat.team):
			cmd.net.credit(seat.team, price)
			refused = true
			continue
		cmd.war.took(seat.team, "works", price)
		works._count(seat.team, "nest", 1)
		plan.jobs[cell] = true
		plan.guns += 1
		his.cells.append(cell)
		his.sides.erase(side)
		ordered += 1
	seat.guns.ordered += ordered
	if refused:
		his.tries -= 1
		if his.tries <= 0:
			his.sides.clear()
	if ordered > 0 or (refused and his.tries <= 0):
		print("[fubarfor] %d:%02d side %d: %d gun posts ordered at his new base at (%.0f, %.0f)%s" % [int(now) / 60,
			int(now) % 60, seat.team, ordered, base.global_position.x, base.global_position.z,
			", the game refused the rest" if refused else ""])


func _spot(works: Variant, ground: Variant, base: Variant, ahead: Vector3, side: float) -> Variant:
	for angle: float in ANGLES:
		var cell: Variant = ground.cell_of(base.global_position + ahead.rotated(Vector3.UP, side * angle))
		if works._can_job(cell, ground.JOB_HMG) and works._keep_clear(base, null, ground.centre_of(cell)):
			return cell
	return null


## An order that is gone was built or called off. The game doesn't take a post it called off out of
## its count for the base, and would then order one fewer in its own time. It also starts a base's
## book afresh when the enemy turns out to be elsewhere, and forgets what is still on order.
func _follow_up(seat: Dictionary, his: Dictionary, plan: Dictionary) -> void:
	var ground: Variant = seat.cmd.game.trench
	for cell: Variant in his.cells.duplicate():
		if ground.works.has(cell):
			if not plan.jobs.has(cell):
				plan.jobs[cell] = true
				plan.guns += 1
			continue
		his.cells.erase(cell)
		var at: Vector3 = ground.centre_of(cell)
		if not _posts_near(seat, at, ground.CELL).is_empty():
			seat.guns.built += 1
		else:
			seat.guns.dropped += 1
			plan.guns = maxi(plan.guns - 1, 0)


func _posts_near(seat: Dictionary, at: Vector3, r: float) -> Array:
	return seat.cmd.game.nests.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.team == seat.team \
		and _off(n.global_position, at) <= r)


static func _off(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- The flags in front ---

func _at_flags(seat: Dictionary, now: float) -> void:
	var points: Variant = seat.cmd.net.points
	if points == null:
		return
	var guns: Dictionary = seat.guns
	var ordered := false
	for flag: Variant in points.points:
		if not guns.flags.has(flag.index):
			guns.flags[flag.index] = {"letter": flag.letter, "cells": {}, "dug": {}, "posts": [], "crewed": 0, "ordered": 0, "dropped": 0,
				"tries": TRIES, "held": false, "was": "", "front": false, "enemies": 0.0, "seen": 0, "from": Vector3.ZERO}
		var his: Dictionary = guns.flags[flag.index]
		_watch(seat, his, flag)
		_flag_orders(seat, his, now)
		_note_posts(seat, his, flag, now)
		ordered = ordered or not his.cells.is_empty()
	var front := _in_front(seat)
	for index: int in guns.flags:
		# fubarfor_relief.gd leaves such a flag its squad.
		guns.flags[index].front = front.any(func(flag: Variant) -> bool: return flag.index == index)
	if ordered:
		guns.why = ""
	elif now >= guns.next:
		guns.next = now + AGAIN_S
		_next_at_flags(seat, front, now)
	_keep_diggers_off(seat)


## A digger with nothing else to do takes any job within 420 m. Each keeps a list of those that it can't get to, and
## until when it doesn't try them again. The posts go on that list.
func _keep_diggers_off(seat: Dictionary) -> void:
	for digger: Variant in load(DIGGERS).own_diggers(seat.cmd, seat.team):
		if is_instance_valid(digger) and digger.digger != null:
			for his: Dictionary in seat.guns.flags.values():
				for cell: Variant in his.cells:
					digger.digger._refused[cell] = NEVER


## One post at the first of the flags that needs one and can have it now.
func _next_at_flags(seat: Dictionary, front: Array, now: float) -> void:
	var guns: Dictionary = seat.guns
	var open: Array = front.filter(func(flag: Variant) -> bool:
		var his: Dictionary = guns.flags[flag.index]
		return his.tries > 0 and his.posts.size() < FLAG_POSTS and _posts_near(seat, flag.at, FLAG_NEAR).size() < FLAG_POSTS)
	guns.why = "" if open.is_empty() else _must_wait(seat, _price(seat.cmd))
	if guns.why != "":
		return
	for flag: Variant in open:
		var why := _flag_waits(seat, flag)
		if why == "":
			_order_at_flag(seat, guns.flags[flag.index], flag, now)
			return
		if guns.why == "":
			guns.why = "%s at %s" % [why, flag.letter]


## His side's flags that lie in front, and the middle one: the one where most enemies have come first, then the
## middle one, then the nearest to the enemy.
func _in_front(seat: Dictionary) -> Array:
	var cmd: Variant = seat.cmd
	var enemies: Array = _known_bases(seat).values() + [cmd._enemy_ground(seat.team)]
	var held := []
	for flag: Variant in cmd.net.points.points:
		if flag.holder == seat.team:
			held.append(flag)
		elif flag.holder >= 0:
			enemies.append(flag.at)
	var rank := {}
	for flag: Variant in held:
		var nearest: Vector3 = enemies[0]
		for at: Vector3 in enemies:
			if _off(at, flag.at) < _off(nearest, flag.at):
				nearest = at
		var off := _off(nearest, flag.at)
		var middle: bool = load(GENERAL)._is_middle(cmd.war, seat.team, flag)
		var came: float = seat.guns.flags[flag.index].enemies
		if middle or came >= ATTACK or held.all(func(other: Variant) -> bool: return _off(nearest, other.at) >= off):
			rank[flag] = [-came, 0 if middle else 1, off]
	var out := rank.keys()
	out.sort_custom(func(a: Variant, b: Variant) -> bool: return rank[a] < rank[b])
	return out


## How many enemies have come near this flag while it was his side's, each counted once a second, and from where.
func _watch(seat: Dictionary, his: Dictionary, flag: Variant) -> void:
	if flag.holder != seat.team:
		return
	for man: Dictionary in seat.cmd._pic(seat.team).contact_list():
		var off := _off(man.pos, flag.at)
		if man.age <= FRESH_S and off <= RING:
			his.enemies += 1.0
			if off > CLOSE:
				his.seen += 1
				his.from += Vector3(man.pos.x - flag.at.x, 0.0, man.pos.z - flag.at.z).normalized()


func _note_posts(seat: Dictionary, his: Dictionary, flag: Variant, now: float) -> void:
	if his.held and flag.holder != seat.team:
		his.enemies += ATTACK
		if his.ordered > 0:
			_say(seat, now, "flag %s is lost. His gun posts there a second before: %s" % [his.letter, his.was])
	his.held = flag.holder == seat.team
	if his.ordered == 0:
		return
	var stand: Array = his.posts.filter(func(at: Vector3) -> bool: return not _posts_near(seat, at, 1.0).is_empty())
	var manned: int = stand.filter(func(at: Vector3) -> bool: return _posts_near(seat, at, 1.0)[0].manned()).size()
	if manned > his.crewed:
		his.crewed = manned
		_say(seat, now, "a gun post at flag %s is manned, %d of %d" % [his.letter, manned, stand.size()])
	his.was = "%d standing, %d manned, %d men there" % [stand.size(), manned, _men_near(seat, flag.at)]


## Why he pays for nothing of this price at any flag now, or "". fubarfor_works.gd asks as well.
static func _must_wait(seat: Dictionary, price: float) -> String:
	var cmd: Variant = seat.cmd
	var team: int = seat.team
	if not _second_base(seat):
		return "his second base comes first"
	var saved: String = cmd.economy.saving.get(team, "")
	if saved != "" and saved != IN_A_POT:
		return "saving for " + saved
	# BANK holds what he saves for a helicopter or a missile team (fubarfor_air.gd). What he saves for his first
	# vehicle is in there and in the game's pot for it as well.
	var bank: float = load(ROSTER)._sheet[seat.key].get(BANK, seat.floor)
	var pot: float = cmd.economy.shape.held(team)
	var kept: float = maxf(cmd.effective(team).reserve, bank) + pot + cmd.economy._jar.get(team, {}).get("v", 0.0)
	if not seat.get("air", {}).get("had_vehicle", true):
		kept -= clampf(bank - seat.floor, 0.0, pot)
	if cmd.staking_party(team):
		kept += cmd.net.fob_price(team)
	if cmd.net.men(team) >= SQUAD_MEN:
		kept += SQUAD
	return "" if cmd.net.balance(team) >= price + kept else "money"


## Why he orders none at this flag now, or "".
func _flag_waits(seat: Dictionary, flag: Variant) -> String:
	if _men_near(seat, flag.at) < FLAG_MEN:
		return "fewer than %d men" % FLAG_MEN
	return "enemies" if seat.cmd.threat_at(seat.cmd.intel(seat.team), flag.at, FLAG_QUIET) > 0.0 else ""


## Whether two bases beyond those he started with are founded or on their way. An outpost and the base
## on rich ground don't count.
static func _second_base(seat: Dictionary) -> bool:
	var economy: Dictionary = seat.get("economy", {})
	var start: Array = economy.get("start", [])
	var rear: int = economy.get("rear", {}).get("base", 0)
	var count: int = 1 if seat.cmd.staking_party(seat.team) else 0
	for base: Variant in seat.cmd.net.fobs:
		if _owns(seat, base) and base.get("post") != true and base.get_instance_id() != rear \
				and not start.has(base.get_instance_id()):
			count += 1
	return count >= 2


## One post, to the side of the way to the enemy where none is yet.
func _order_at_flag(seat: Dictionary, his: Dictionary, flag: Variant, now: float) -> void:
	var cmd: Variant = seat.cmd
	var ground: Variant = cmd.game.trench
	var price := _price(cmd)
	var ahead := _to_enemy(seat, his, flag.at)
	var others := _posts_near(seat, flag.at, FLAG_NEAR)
	var side := -1.0 if not others.is_empty() and ahead.cross(others[0].global_position - flag.at).y > 0.0 else 1.0
	var cell: Variant = _flag_spot(cmd.engineer, ground, flag.at, ahead, side)
	if cell != null and cmd.net.spend(seat.team, price):
		if ground.plan_job(cell, ground.JOB_HMG, seat.team, {"yaw": atan2(ahead.x, ahead.z)}):
			cmd.war.took(seat.team, "works", price)
			his.cells[cell] = now
			his.dug[cell] = now
			his.ordered += 1
			seat.guns.spent += price
			var at: Vector3 = ground.centre_of(cell)
			_say(seat, now, "a gun post ordered at flag %s, %.0f m from it at (%.0f, %.0f). Enemies there so far: %.0f man-minutes" % [
				his.letter, _off(at, flag.at), at.x, at.z, his.enemies / 60.0])
			return
		cmd.net.credit(seat.team, price)
	_one_less(seat, his, now, "the game refused a gun post at flag " + his.letter)


func _flag_spot(works: Variant, ground: Variant, from: Vector3, ahead: Vector3, side: float) -> Variant:
	var farther: Variant = null
	for angle: float in FLAG_ANGLES:
		var cell: Variant = ground.cell_of(from + ahead.rotated(Vector3.UP, side * angle) * FLAG_M)
		if not works._can_job(cell, ground.JOB_HMG):
			continue
		if _off(ground.centre_of(cell), from) <= REACH:
			return cell
		if farther == null:
			farther = cell
	return farther


## The enemy's bases he knows of, by their number: seen by his men, told to every general at the start, or found by
## his helicopter.
static func _known_bases(seat: Dictionary) -> Dictionary:
	var picture: Variant = seat.cmd._pic(seat.team)
	var out := {}
	for list: Dictionary in [picture.rule_bases, picture.bases, seat.get("strikes", {}).get("found", {})]:
		for id: int in list:
			var base: Variant = instance_from_id(id)
			if base != null and base.team != seat.team and base.hp > 0.0:
				out[id] = base.global_position
	return out


## To where the enemies came from here. If that isn't known, towards the nearest enemy base he knows of, or else
## their headquarters.
static func _to_enemy(seat: Dictionary, his: Dictionary, from: Vector3) -> Vector3:
	if his.seen > 0 and his.from.length() >= ONE_SIDE * his.seen:
		return his.from.normalized()
	var to: Vector3 = seat.cmd._enemy_ground(seat.team)
	var nearest := INF
	for at: Vector3 in _known_bases(seat).values():
		if _off(at, from) < nearest:
			nearest = _off(at, from)
			to = at
	return Vector3(to.x - from.x, 0.0, to.z - from.z).normalized()


## What became of his orders there.
func _flag_orders(seat: Dictionary, his: Dictionary, now: float) -> void:
	var ground: Variant = seat.cmd.game.trench
	for cell: Variant in his.cells.keys():
		var job: Dictionary = ground.works.get(cell, {})
		if job.is_empty():
			var at: Vector3 = ground.centre_of(cell)
			var took := now - float(his.cells[cell])
			his.cells.erase(cell)
			if _posts_near(seat, at, ground.CELL).is_empty():
				_one_less(seat, his, now, "the order for a gun post at flag %s is gone" % his.letter)
				his.dropped += 1
			else:
				his.posts.append(_posts_near(seat, at, ground.CELL)[0].global_position)
				_say(seat, now, "a gun post at flag %s stands, %d s after the order" % [his.letter, took])
		elif not job.get("crew", []).is_empty():
			his.dug[cell] = now
		elif now - his.dug[cell] >= CALL_OFF_S and ground.unplan(cell):
			his.cells.erase(cell)
			his.dropped += 1
			var done: float = job.get("done", 0.0)
			var back := _price(seat.cmd) * (1.0 - done)
			seat.cmd.net.credit(seat.team, back)
			seat.guns.spent -= back
			_one_less(seat, his, now, "nobody dug the gun post at flag %s for %d s, called off with %.0f%% of it dug" % [
				his.letter, CALL_OFF_S, 100.0 * done])


func _one_less(seat: Dictionary, his: Dictionary, now: float, what: String) -> void:
	his.tries -= 1
	seat.guns.next = now + AGAIN_S
	_say(seat, now, what + (", and he tries no more" if his.tries <= 0 else ""))


func _say(seat: Dictionary, now: float, what: String) -> void:
	print("[fubarfor] %d:%02d side %d: %s" % [int(now) / 60, int(now) % 60, seat.team, what])


func _price(cmd: Variant) -> float:
	return load(SETTINGS).cost(cmd.engineer._tool_of_job(cmd.game.trench.JOB_HMG))


static func _men_near(seat: Dictionary, at: Vector3) -> int:
	var count := 0
	for sq: Variant in seat.cmd._my_squads(seat.team):
		if is_instance_valid(sq):
			count += sq.alive().filter(func(man: Variant) -> bool:
				return is_instance_valid(man.body) and _off(man.body.global_position, at) <= FLAG_MEN_M).size()
	return count


static func _owns(seat: Dictionary, o: Variant) -> bool:
	return is_instance_valid(o) and o.team == seat.team \
		and (seat.force < 0 or load(BOTS).seat_of(o) == seat.force)
