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
## The log says how much each one sees past houses and walls, and what the best other place would have had. The game rates
## that for its own guard posts, but not for guns. With `least_view` above 0 none goes where the view is less.
##
## A squad his manpower allows and a base come before them, and so does his second base. What he saves for a
## helicopter, a missile team, vehicles and buildings doesn't: two posts cost 68, a helicopter 1,459. In ten matches the
## bank held a post beside his reserve in 196 of the 216 minutes in which he said that he had no money for one or was saving.
## The game keeps no book of these, so an order nobody takes up is his own to call off.
##
## Six of 34 posts at flags in his matches seem to have run out of ammunition, some for ten minutes. Near a base, a troop
## carrier or an ammunition truck a gun is filled by itself, and none of the six had been near one. Mostly he had no such truck,
## though he could have paid for it: it comes last in what the game buys. So he asks the game for one as soon as a gun of his at
## a flag is on its last belt where no supply reaches it. The game parks its first truck behind the most remote gun or flag
## that has men, and keeps to it. In simulated matches that was never the gun that had asked, so he tells it which one.
##
## The log also says what his guns hit, and at bases apart for those on a trench's edge and those that stand free. Nothing he
## does depends on that: whether a gun post holds anything off can't be told from the recordings, which don't say who shot whom.

const SETTINGS := "res://scripts/core/rts_settings.gd"
const BOTS := "res://scripts/logistics/rts_seat.gd"
const GENERAL := "res://scripts/logistics/exp_general.gd"
const ROSTER := "res://scripts/logistics/general_roster.gd"
const DIGGERS := "res://scripts/logistics/rts_digger.gd"
## Rates the view from a place.
const POST_MIND := "res://scripts/logistics/rts_post_mind.gd"
const COVER := "res://scripts/ai/cover_point.gd"
const TOOLS := "res://scripts/ui/command.gd"
## Knows what supply reaches a place.
const AURA := "res://scripts/logistics/ammo_aura.gd"

## Where each post may go: radians to one side of the way to the enemy, the best first.
const ANGLES := [0.6, 0.45, 0.75, 0.3, 0.9]
## No order while he knows of an enemy this close to the posts. The game itself takes one within
## 90 m for near enough to stop a squad.
const NEAR := 90.0
## How long he waits after a look that got him no post, and how many refusals he takes.
const AGAIN_S := 10.0
const TRIES := 3
## A place needs this share of the view it would have without houses. At 0 he refuses none, until real matches have shown
## where the line belongs. The game looks 45, 80 and 115 m out in seven directions, up to 52 degrees to each side, and a gun
## turns 58. The three in the middle as far as 45 m, or one of them all the way, are 17%. Only the tests change it.
static var least_view := 0.0
## The bases that stand this early are the ones he starts with.
const START_S := 5.0

## How far from the flag a post goes. The game allows none within 9.6 m of a flag, plus half a
## cell, which makes it 12.2 m at worst. A guard digs only what is within REACH of his own place, and the
## first one's is at the flag, if he doesn't take cover. The middle of the cell may be some 2 m further off, so
## a place within REACH comes before all others, and for a flag's first post that also goes for the other side of the
## way to the enemy: it is as good. One side alone has such a place at three flags in four on open ground, both at 19 in
## 20. In his matches 30 of 41 posts at 12 and 13 m were finished, and 4 of 9 at 14 m. Men man a post within 46 m.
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
## The one thing he saves for that comes before a post at a flag.
const NEXT_BASE := "the next base"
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

## A post this near a base of his is the base's.
const BASE_M := 60.0
## After so long without a turn of his, in milliseconds, he counts no more shots: the seat isn't his any more.
const DEAF_MS := 30000
## So long after he has lost his last ammunition truck he orders no other for a gun. Of 16 lost in his matches 11 were on the
## road, 9 of those within two and a half minutes of being built. After four minutes enemies were still there at 10 places
## of 14, after five at 6 of 13. The game itself takes two losses within five minutes for too many.
const LOST_S := 300.0
## So long his truck keeps to one gun before he sends it to another. In that time it drives some 600 m.
const STAY_S := 120.0
## The two kinds of gun at a base, for the log.
const EDGE := "on a trench's edge"
const FREE := "standing free"
const FELL := "its man fell"
## The game tells who fired, from where, to where, and whom it hit.
const SHOT_SAYS := 4


## The match whose tall blocks are in the log already.
var _told := 0
## What is counted for the men at his guns, by the man's number. The same records are in seat.guns.fire, by the post's.
var _heard := {}
## 1 once it is known that the game's shots are as he expects them, -1 if they aren't.
var _shots := 0
var _ran_ms := 0
## Whether a shot reached him on another thread, and the match in which the log said so.
var _elsewhere := false
var _told_elsewhere := 0
## The match in which the log said how the game sets its guns.
var _told_gun := 0


func run(seat: Dictionary, now: float) -> bool:
	if _told != seat.cmd.game.get_instance_id():
		_told = seat.cmd.game.get_instance_id()
		_tell_blocks(seat.cmd.game, now)
	var ground: Variant = seat.cmd.game.trench
	if ground == null:
		return true
	var first: bool = not seat.has("guns")
	if first:
		seat.guns = {"bases": {}, "ordered": 0, "built": 0, "dropped": 0, "flags": {}, "next": 0.0, "why": "", "spent": 0.0,
			"fire": {}, "sums": {}, "counted": now, "truck": false, "truck_lost": -INF, "truck_next": 0.0, "truck_why": "", "trucks": 0,
			"truck_at": Vector3.INF, "truck_sent": -INF, "sent": 0, "kinds": {}}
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
	_count_fire(seat, now)
	_truck(seat, now)
	return true


func give_back(seat: Dictionary) -> void:
	for his: Dictionary in seat.get("guns", {}).get("fire", {}).values():
		_listen_no_more(his)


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
	for where: String in guns.get("sums", {}):
		var sum: Dictionary = guns.sums[where]
		if sum.s > 0.0 or sum.rounds > 0:
			said.append("his guns at %s: %.0f man-minutes, %d rounds, %d hits, %d men down" % [where, sum.s / 60.0, sum.rounds, sum.hits, sum.down])
			if sum.empty > 0.0:
				var there: Array = guns.fire.values().filter(func(his: Dictionary) -> bool: return his.where == where)
				said[-1] += ", %d of %d empty now, %.0f gun-minutes empty so far" % [
					there.filter(func(his: Dictionary) -> bool: return his.empty).size(), there.size(), sum.empty / 60.0]
				if where == "flags":
					said[-1] += ", %.0f of them where supply reaches" % (sum.empty_supplied / 60.0)
			if where == "flags" and sum.s > 0.0:
				var manned: Array = guns.fire.values().filter(func(his: Dictionary) -> bool: return his.where == where and his.man != null)
				said.append("supply reaches %d of %d manned guns at flags now, %.0f of the man-minutes so far" % [
					manned.filter(func(his: Dictionary) -> bool: return his.supplied).size(), manned.size(), sum.supplied / 60.0])
	for kind: String in guns.get("kinds", {}):
		var book: Dictionary = guns.kinds[kind]
		said.append("guns at his bases %s: %d with a man so far, %.1f man-minutes, %d rounds, %d hits, %d men down, %d of those by one gun, %d of its own men fell" % [
			kind, book.guns.size(), book.s / 60.0, book.rounds, book.hits, book.down, book.guns.values().max(), book.fell])
	if guns.get("sent", 0) > 0 or guns.get("truck_why", "") != "":
		said.append("ammunition trucks for them: %d ordered, %d times sent to a gun%s" % [guns.trucks, guns.sent,
			"" if guns.truck_why == "" else ", none the last time: " + guns.truck_why])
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
	var blind := false
	var said := PackedStringArray()
	for side: float in his.sides.duplicate():
		if plan.guns >= settings.nests:
			his.sides.clear()
			break
		if cmd.net.balance(seat.team) < price + settings.reserve:
			break
		var places := _places(seat, base, ahead, side)
		var place := _first(places)
		blind = blind or (place.is_empty() and not places.is_empty())
		var cell: Variant = place.get("cell")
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
		said.append("at (%.0f, %.0f), %s" % [place.at.x, place.at.z, _seen(place, places)])
	seat.guns.ordered += ordered
	if refused:
		his.tries -= 1
		if his.tries <= 0:
			his.sides.clear()
	if ordered > 0 or (refused and his.tries <= 0):
		print("[fubarfor] %d:%02d side %d: %d gun posts ordered at his new base at (%.0f, %.0f)%s%s" % [int(now) / 60,
			int(now) % 60, seat.team, ordered, base.global_position.x, base.global_position.z,
			"" if said.is_empty() else ": " + "; ".join(said),
			"" if not refused else ", no place with a view for the rest" if blind else ", the game refused the rest"])


## Where the game allows a post on that side, the best angle first: {"cell", "at", "view"} each.
func _places(seat: Dictionary, base: Variant, ahead: Vector3, side: float) -> Array:
	var works: Variant = seat.cmd.engineer
	var ground: Variant = seat.cmd.game.trench
	var out := []
	for angle: float in ANGLES:
		var cell: Variant = ground.cell_of(base.global_position + ahead.rotated(Vector3.UP, side * angle))
		var at: Vector3 = ground.centre_of(cell)
		if works._can_job(cell, ground.JOB_HMG) and works._keep_clear(base, null, at):
			out.append({"cell": cell, "at": at, "view": _view(seat, at, ahead)})
	return out


## The first of them that sees enough, or {}.
func _first(places: Array) -> Dictionary:
	for place: Dictionary in places:
		if place.view >= least_view:
			return place
	return {}


## For the log.
func _seen(place: Dictionary, places: Array) -> String:
	var others: Array = places.filter(func(other: Dictionary) -> bool: return other.cell != place.cell).map(
		func(other: Dictionary) -> float: return other.view)
	return "view %.0f%%, %s" % [100.0 * place.view,
		"no other place" if others.is_empty() else "the best other place %.0f%%" % (100.0 * others.max())]


## How much a gun sees from there toward `ahead`: 1 with nothing in the way, 0 behind a wall. Only houses and walls count, no
## hills. On a map that can't say, everything is in view.
static func _view(seat: Dictionary, from: Vector3, ahead: Vector3) -> float:
	var map: Variant = seat.cmd.game.get("map")
	if map == null:
		return 1.0
	var rates: Script = load(POST_MIND)
	var whole: float = rates.view(Open.new(), from, ahead)
	return rates.view(map, from, ahead) / whole if whole > 0.0 else 1.0


## For the log, once a match: how many places the roof of each tall block has, and each floor below it. The low ones are
## behind a parapet or a sill, and the game fills those first. Nobody goes there yet.
func _tell_blocks(game: Variant, now: float) -> void:
	var arena: Variant = game.get("arena")
	var blocks: Variant = null if arena == null else arena.get("blocks")
	if blocks == null:
		return
	for block: Variant in blocks:
		if not is_instance_valid(block):
			continue
		var all := {}
		var low := {}
		for slot: Variant in block.slots:
			var storey: int = block.layout.storey_of_y(slot.position.y)
			all[storey] = all.get(storey, 0) + 1
			if slot.kind == load(COVER).Kind.LOW:
				low[storey] = low.get(storey, 0) + 1
		var said := PackedStringArray()
		for storey: int in range(block.storeys, -1, -1):
			said.append("%s %d (%d low)" % ["roof" if storey == block.storeys else "floor %d" % storey, all.get(storey, 0), low.get(storey, 0)])
		print("[fubarfor] %d:%02d a tall block at (%.0f, %.0f), places: %s" % [int(now) / 60, int(now) % 60,
			block.building.centre.x, block.building.centre.z, ", ".join(said)])


## A map with nothing on it.
class Open:
	func sight_clear(_from: Vector3, _to: Vector3) -> bool:
		return true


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


# --- What his guns hit ---
# For the log only: nothing of his reads it, and a saved match holds none of it.

## Whom his gunners hit, from the moment one mans a gun until he leaves it or falls.
func _count_fire(seat: Dictionary, now: float) -> void:
	var fire: Dictionary = seat.guns.fire
	_ran_ms = Time.get_ticks_msec()
	if _elsewhere and _told_elsewhere != seat.cmd.game.get_instance_id():
		_told_elsewhere = seat.cmd.game.get_instance_id()
		_say(seat, now, "some shots are told on another thread than his turn's, so what his guns hit is counted short")
	_elsewhere = false
	for post: Variant in seat.cmd.game.nests:
		if is_instance_valid(post) and post.team == seat.team and not fire.has(post.get_instance_id()):
			var place := _place_of(seat, post)
			if not place.is_empty():
				fire[post.get_instance_id()] = {"post": post, "where": place[0], "name": place[1], "at": post.global_position, "man": null,
					"id": 0, "since": now, "rounds": 0, "hits": 0, "down": 0, "empty": false, "was_empty": false, "low": false,
					"supplied": false, "kind": "", "books": [], "sum": seat.guns.sums.get_or_add(place[0],
						{"s": 0.0, "rounds": 0, "hits": 0, "down": 0, "empty": 0.0, "supplied": 0.0, "empty_supplied": 0.0})}
				if _told_gun != seat.cmd.game.get_instance_id():
					_told_gun = seat.cmd.game.get_instance_id()
					_say(seat, now, _set_by_game(post))
	for id: int in fire.keys():
		var his: Dictionary = fire[id]
		var stands: bool = is_instance_valid(his.post) and his.post.team == seat.team
		var man: Variant = his.post.gunner if stands and his.post.manned() else null
		var passed: float = now - seat.guns.counted
		if his.id != 0:
			his.sum.s += passed
			his.sum.supplied += passed if his.supplied else 0.0
		for book: Dictionary in his.books:
			book.s += passed
		if his.empty:
			his.sum.empty += passed
			his.sum.empty_supplied += passed if his.supplied else 0.0
		his.empty = stands and _empty(his.post, man)
		his.low = man != null and (his.empty or _last_belt(his.post, man))
		# A base, an ammunition truck or a troop carrier near it fills a gun by itself.
		his.supplied = his.where == "flags" and load(AURA).near(seat.cmd.game, seat.team, his.at)
		if his.empty and not his.was_empty:
			his.was_empty = true
			_say(seat, now, "the gun at %s, at (%.0f, %.0f), is out of ammunition for the first time" % [his.name, his.at.x, his.at.z])
		if (0 if man == null else man.get_instance_id()) != his.id:
			_listen_no_more(his)
			var why := _why_left(his.man, stands)
			for book: Dictionary in his.books:
				book.fell += int(why == FELL)
			if his.rounds > 0:
				_say(seat, now, "the gun post at %s, at (%.0f, %.0f): %d rounds, %d hits, %d men down in %.0f s, then %s" % [
					his.name + ("" if his.kind == "" else ", " + his.kind), his.at.x, his.at.z, his.rounds, his.hits, his.down,
					now - his.since, why])
			his.merge({"man": man, "id": 0, "since": now, "rounds": 0, "hits": 0, "down": 0}, true)
			if man != null and _knows_shots(man):
				his.id = man.get_instance_id()
				_heard[his.id] = his
				man.fired.connect(_shot)
		if not stands:
			fire.erase(id)
	_open_books(seat.guns)
	seat.guns.counted = now


## In which books each gun at a base is counted until the next look: all of its kind, and once more while a gun of the other
## kind at that base has a man too, because only then have both the same enemies before them. The game itself puts a gun on
## the edge when somebody digs a trench where it stands, so its kind is asked for each time.
static func _open_books(guns: Dictionary) -> void:
	var at_base: Array = guns.fire.values().filter(func(his: Dictionary) -> bool:
		return his.where == "bases" and his.id != 0 and his.post.get("lip") is bool)
	var both := {}
	for his: Dictionary in guns.fire.values():
		his.books = []
	for his: Dictionary in at_base:
		his.kind = EDGE if his.post.lip else FREE
		both.get_or_add(his.name, {})[his.kind] = true
	for his: Dictionary in at_base:
		for kind: String in [his.kind] + ([his.kind + " while the other kind there has a man too"] if both[his.name].size() > 1 else []):
			var book: Dictionary = guns.get_or_add("kinds", {}).get_or_add(kind, {"s": 0.0, "rounds": 0, "hits": 0, "down": 0, "fell": 0, "guns": {}})
			book.guns.get_or_add(his.post.get_instance_id(), 0)
			his.books.append(book)


## Not a round left, in the gun or beside it. The game keeps them with the man while one sits there. By names it no longer has,
## no gun is empty: _set_by_game shows a "?" for them.
static func _empty(post: Variant, man: Variant) -> bool:
	var left := [post.get("belt"), post.get("belts")] if man == null else [man.get("ammo"), man.get("spare_mags")]
	return left.all(func(n: Variant) -> bool: return n is int and n <= 0)


## No belt left beside the gun. One for which the game has none anyway is never on its last.
static func _last_belt(post: Variant, man: Variant) -> bool:
	var belts: Variant = man.get("spare_mags")
	return belts is int and belts <= 0 and post.has_method("_spare_cap") and post._spare_cap() > 0


## An ammunition truck for a gun of his at a flag that runs out of ammunition: the one he has, or a new one. The money comes
## out of what he saves for vehicles, as for the posts themselves. All that the game asks before it sells one stays as it is,
## and the truck is his for good, also when that gun is lost before it comes. The game parks none within 70 m of a base.
func _truck(seat: Dictionary, now: float) -> void:
	var guns: Dictionary = seat.guns
	var cmd: Variant = seat.cmd
	var has: bool = cmd.net.ammo_trucks(seat.team).any(func(v: Variant) -> bool: return _owns(seat, v) and not v.player) \
		or cmd.net.fobs.any(func(base: Variant) -> bool: return _owns(seat, base) and base.training_ammo_truck())
	if guns.truck and not has:
		guns.truck_lost = now
	guns.truck = has
	var short: Array = guns.fire.values().filter(func(his: Dictionary) -> bool:
		return his.where == "flags" and his.low and not his.supplied and cmd._base_distance(seat.team, his.at) > cmd.FORT_FAR)
	if short.is_empty():
		return
	if has:
		# The game picks another place as soon as a gun has no man, so ask it where the truck is wanted now.
		var wanted: Variant = cmd._fort.get(seat.team, {}).get("at")
		if short.any(func(his: Dictionary) -> bool: return his.at == wanted):
			return
		if short.any(func(his: Dictionary) -> bool: return his.at == guns.truck_at):
			_name_place(seat, guns.truck_at)
		elif now - guns.truck_sent >= STAY_S:
			_say(seat, now, "his ammunition truck goes to the gun at %s, at (%.0f, %.0f), which has %d rounds and no belt left" % [short[0].name,
				short[0].at.x, short[0].at.z, short[0].man.ammo])
			_send_truck(seat, short[0].at, now)
		return
	if now < guns.truck_next:
		return
	guns.truck_next = now + AGAIN_S
	var price: float = load(SETTINGS).cost(load(TOOLS).Tool.AMMO_TRUCK)
	var why := "the last one was lost a short while ago" if now - guns.truck_lost < LOST_S else _must_wait(seat, price, false)
	if why == "":
		if cmd._order_ammo_truck(seat.team):
			guns.trucks += 1
			guns.truck = true
			_send_truck(seat, short[0].at, now)
		else:
			why = "the game sells him none"
	# The same reason again is no news: his man gets off an empty gun and on again every few seconds.
	if why == "" or why != guns.truck_why:
		_say(seat, now, "the gun at %s, at (%.0f, %.0f), has %d rounds and no belt left, and no supply reaches it: %s" % [short[0].name,
			short[0].at.x, short[0].at.z, short[0].man.ammo, "an ammunition truck ordered for %.0f" % price if why == "" else "no truck, " + why])
	guns.truck_why = why


func _send_truck(seat: Dictionary, at: Vector3, now: float) -> void:
	_name_place(seat, at)
	seat.guns.truck_at = at
	seat.guns.truck_sent = now
	seat.guns.sent += 1


## The game remembers for which place it has parked its first truck, and keeps to it while a man is at that gun or out
## for ammunition. After that it strikes this out and picks the farthest place again. A saved match has the entry, so it is
## just what the game itself writes there.
func _name_place(seat: Dictionary, at: Vector3) -> void:
	seat.cmd._fort[seat.team] = {"at": at, "seen": seat.cmd._now()}


## What the game has set for its gun posts, as this one has it. The script that sets part of it isn't among those we can
## read, so each name is asked for, and "?" stands for one the game doesn't have.
static func _set_by_game(post: Variant) -> String:
	var arms: Variant = _constants(post.get("script")).get("HEAVY_GUN")
	var bursts := _constants(arms)
	return "a gun post as the game sets it: reach %s m, damage %s, %s s between rounds, belts of %s and %s more, bursts of %s with a rest of %s s, used: %s. In this one %s rounds and %s belts" % (
		_asked(post.get("_cls"), ["sight_range", "damage", "fire_interval", "mag_size", "mags"])
		+ [bursts.get("BURST", "?"), bursts.get("BREAK", "?")] + _asked(arms, ["rate_on"]) + _asked(post, ["belt", "belts"]))


## get() gives null for a name that isn't there, and no error.
static func _asked(thing: Variant, names: Array) -> Array:
	return names.map(func(wanted: String) -> String:
		var value: Variant = thing.get(wanted) if thing is Object else null
		return "?" if value == null else str(value))


static func _constants(script: Variant) -> Dictionary:
	return script.get_script_constant_map() if script is Script else {}


func _listen_no_more(his: Dictionary) -> void:
	_heard.erase(his.id)
	if is_instance_valid(his.man) and his.man.fired.is_connected(_shot):
		his.man.fired.disconnect(_shot)


## The game calls this for each round of a man at one of his guns, once the one it hit has taken the damage. Someone who was
## down before doesn't count: his time down has run since, or this hit has cost him some of it.
## The game moves its soldiers on several threads and seems to tell of their shots on the main one. Should one come from
## another, nothing of his may be touched: his turn may be walking through the same books, and that can end the program.
func _shot(who: Variant = null, _from: Variant = null, _to: Variant = null, hit: Variant = null) -> void:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		_elsewhere = true
		return
	if not is_instance_valid(who) or not _heard.has(who.get_instance_id()):
		return
	var his: Dictionary = _heard[who.get_instance_id()]
	if Time.get_ticks_msec() - _ran_ms > DEAF_MS:
		_listen_no_more(his)
		return
	if not is_instance_valid(his.post) or his.post.gunner != who:
		return
	var hurt: bool = is_instance_valid(hit) and "downed_t" in hit and hit.team != who.team and (not hit.downed or hit.downed_t == 0.0)
	for book: Dictionary in [his, his.sum] + his.books:
		book.rounds += 1
		book.hits += int(hurt)
		book.down += int(hurt and hit.downed)
	for book: Dictionary in his.books:
		book.guns[his.post.get_instance_id()] += int(hurt and hit.downed)


## A handler that takes fewer values than the game sends would be a script error at every shot.
func _knows_shots(man: Variant) -> bool:
	if _shots == 0:
		_shots = -1
		for one: Dictionary in man.get_signal_list():
			if one.name == "fired" and one.args.size() <= SHOT_SAYS:
				_shots = 1
		if _shots < 0:
			print("[fubarfor] the game tells of its shots in another way now, so what his guns hit isn't counted")
	return _shots > 0


static func _why_left(man: Variant, stands: bool) -> String:
	if not stands:
		return "the post was gone"
	return "its man left" if is_instance_valid(man) and not man.dead and not man.downed else FELL


## ["flags" or "bases", its name for the log] of one of his posts, or [] if it isn't his.
func _place_of(seat: Dictionary, post: Variant) -> Array:
	for his: Dictionary in seat.guns.flags.values():
		if his.posts.any(func(at: Vector3) -> bool: return _off(at, post.global_position) <= 1.0):
			return ["flags", "flag " + his.letter]
	for base: Variant in seat.cmd.net.fobs:
		if _owns(seat, base) and _off(base.global_position, post.global_position) <= BASE_M:
			return ["bases", "his base at (%.0f, %.0f)" % [base.global_position.x, base.global_position.z]]
	return []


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
	guns.why = "" if open.is_empty() else _must_wait(seat, _price(seat.cmd), false)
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


## Why he pays for nothing of this price at any flag now, or "". fubarfor_works.gd asks as well, and its bunkers wait for all
## that he saves for. His gun posts there don't: they ask without the savings.
static func _must_wait(seat: Dictionary, price: float, savings := true) -> String:
	var cmd: Variant = seat.cmd
	var team: int = seat.team
	if not _second_base(seat):
		return "his second base comes first"
	var saved: String = cmd.economy.saving.get(team, "")
	if saved == NEXT_BASE or (savings and saved != "" and saved != IN_A_POT):
		return "saving for " + saved
	var kept: float = maxf(cmd.effective(team).reserve, seat.floor)
	if savings:
		# BANK holds what he saves for a helicopter or a missile team (fubarfor_air.gd). What he saves for his first
		# vehicle is in there and in the game's pot for it as well.
		var bank: float = load(ROSTER)._sheet[seat.key].get(BANK, seat.floor)
		var pot: float = cmd.economy.shape.held(team)
		kept = maxf(kept, bank) + pot + cmd.economy._jar.get(team, {}).get("v", 0.0)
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
	var sides := [1.0, -1.0]
	if not others.is_empty():
		sides = [-1.0 if ahead.cross(others[0].global_position - flag.at).y > 0.0 else 1.0]
	var places := _flag_places(seat, flag.at, ahead, sides)
	var place := _first(places)
	var cell: Variant = place.get("cell")
	if cell != null and cmd.net.spend(seat.team, price):
		if ground.plan_job(cell, ground.JOB_HMG, seat.team, {"yaw": atan2(ahead.x, ahead.z)}):
			cmd.war.took(seat.team, "works", price)
			his.cells[cell] = now
			his.dug[cell] = now
			his.ordered += 1
			seat.guns.spent += price
			_say(seat, now, "a gun post ordered at flag %s, %.0f m from it at (%.0f, %.0f), %s. Enemies there so far: %.0f man-minutes" % [
				his.letter, _off(place.at, flag.at), place.at.x, place.at.z, _seen(place, places), his.enemies / 60.0])
			return
		cmd.net.credit(seat.team, price)
	_one_less(seat, his, now, "the game refused a gun post at flag " + his.letter if cell != null or places.is_empty()
		else "no place with a view for a gun post at flag %s (%d without one)" % [his.letter, places.size()])


## Where the game allows one: {"cell", "at", "view"} each. First those his men at the flag dig, of these the first side's,
## and there the best angle.
func _flag_places(seat: Dictionary, from: Vector3, ahead: Vector3, sides: Array) -> Array:
	var ground: Variant = seat.cmd.game.trench
	var out := []
	var farther := []
	for side: float in sides:
		for angle: float in FLAG_ANGLES:
			var cell: Variant = ground.cell_of(from + ahead.rotated(Vector3.UP, side * angle) * FLAG_M)
			if seat.cmd.engineer._can_job(cell, ground.JOB_HMG):
				var at: Vector3 = ground.centre_of(cell)
				(out if _off(at, from) <= REACH else farther).append({"cell": cell, "at": at, "view": _view(seat, at, ahead)})
	return out + farther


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
