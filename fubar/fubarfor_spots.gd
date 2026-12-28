extends RefCounted
## Shows you where a base would earn the most: circles on the ground, each with what one truck would bring there in a
## minute. For your own side in a skirmish you play offline, and for no general. fubarfor.gd calls look() in every frame.
##
## The numbers and the places that are free come from the same two functions of the game that its base tool asks, so
## the tool says the same in the middle of a circle. Num *, Alt+J and a line in the script extender's menu switch them.

## Neither the game nor Foot Soldier 0.29.7 has anything on it, nor on Num / beside it, nor on Alt with J or I. The mod has
## J alone for dragging a man, on foot, and I alone for its loadout, in its online modes. Foot Soldier has Num 0 to 5, and Insert
## for its menu. Unlike Num 6 to 9 it stays the same key without Num Lock.
const KEY := KEY_KP_MULTIPLY
## For keyboards without a number pad, together with Alt.
const SECOND := KEY_J
const SETTING := "base_spots"
const FOOT_SOLDIER := ^"/root/FootSoldierRuntime"
const CONFIG := "res://scripts/core/match_config.gd"
## A match by these rules has other numbers, and the base tool shows none.
const FRONT_LORRY := "res://scripts/logistics/front_lorry_supply.gd"
## A base can go into some houses. The base tool goes to the middle of such a house, wherever on it you point.
const HOUSES := "res://scripts/logistics/fob_house.gd"
const NET_CALLS: Array[String] = ["rate_at", "placement_error", "own_spacing", "at_base_cap", "ground_y", "campaign_rules"]

const MOST := 4
## How far apart the places are that it asks about: on the whole map, and out to NEAR_M from the middle of a town, where
## the ground is worth more the nearer it is.
const GRID_M := 40.0
const NEAR_M := 60.0
const NEAR_GRID_M := 10.0
## A place that is this many times nearer to an enemy's gate than to yours is no place for you. The town in the middle is.
const ENEMYS := 1.2
## So long this may take in one frame.
const LOOK_MS := 1.0
## Every town that your side takes or loses changes the numbers, and something can be built on a circle. So one of them
## is asked about again this often, each in its turn.
const AGAIN_MS := 250
## The game takes the picture for its maps in the first two seconds after loading, and the circles would be in it.
## Before that, not all that stands in the way may be there either.
const WAIT_MS := 4000

## A base is 18 m wide. The disc is for the view of the whole map, from where the line is one pixel wide.
const RADIUS_M := 20.0
const WIDTH_M := 1.2
const COLOR := Color(1.0, 0.8, 0.42)
const LINE_ALPHA := 0.9
const DISC_ALPHA := 0.25
const LABEL_UP_M := 8.0
## The letters are drawn this large with a rim of so much, and then shown this tall.
const LETTERS := 40
const RIM := 15
const LABEL_TALL := 0.0352

var on := false
var _api: Object = null
var _was_down := false
## The match, by its number, and from when on there may be circles in it.
var _match := 0
var _from := 0
## What the circles were worked out for: the match's supply net, by its number, the side, and its bases.
var _for := []
## Places still to be asked about. Then all of them with what they earn, the best last: [supply a minute, place].
var _left: Array[Vector3] = []
var _rated := []
var _found := []
var _done := false
var _circles: Node3D = null
var _labels: Array[Label3D] = []
var _next_look := 0
var _turn := 0
## That there is no place has been said, and there were no circles since.
var _said := false


## The script extender's menu has a line for it.
func offer(api: Object) -> void:
	if not api.has_method(&"register_setting"):
		return
	_api = api
	_on_chosen(api.register_setting(SETTING, {"type": "bool", "label": "Base spots", "description": "Num * or Alt+J", "default": false,
		"callback": _on_chosen}))


func _on_chosen(chosen: Variant) -> void:
	on = chosen is bool and chosen


## In every frame, also while the game is paused. An error in here ends the call early, and then fubarfor.gd stops calling.
func look(him: Node) -> bool:
	var down := Input.is_physical_key_pressed(KEY) or Input.is_physical_key_pressed(SECOND) and Input.is_key_pressed(KEY_ALT)
	var pressed := down and not _was_down
	_was_down = down
	var first: Variant = him._commanders[0] if not him._commanders.is_empty() else null
	var game: Variant = first.get("game") if is_instance_valid(first) else null
	if is_instance_valid(game) and (game.get_instance_id() != _match or game.get_node_or_null(^"Loading") != null):
		_match = game.get_instance_id()
		_from = Time.get_ticks_msec() + WAIT_MS
	var yours := (on or pressed) and _is_yours(him, game)
	if yours and pressed and not _typing(him):
		_switch()
	var shows := yours and on and Time.get_ticks_msec() >= _from
	if shows:
		_work(him, game, game.command.team)
	if is_instance_valid(_circles):
		_circles.visible = shows
	return true


func _work(him: Node, game: Variant, side: int) -> void:
	var now := [game.supply.get_instance_id(), side, _bases(game.supply, side)]
	if now != _for:
		# Those of another match go at once, the others when the new ones are there.
		if now.slice(0, 2) != _for.slice(0, 2):
			end()
			_said = false
		_for = now
		_begin(game, side)
	if not _done and _search(game, side, LOOK_MS):
		_draw(him, game.supply, side)
	elif _done and not _labels.is_empty() and Time.get_ticks_msec() >= _next_look:
		_next_look = Time.get_ticks_msec() + AGAIN_MS
		_turn = (_turn + 1) % _labels.size()
		_write(_turn, game.supply, side)
		if _taken(game.supply, side, _found[_turn]):
			_for[2] = null


func end() -> void:
	if is_instance_valid(_circles):
		_circles.queue_free()
	_circles = null
	_labels.clear()


func _switch() -> void:
	if _api == null:
		on = not on
		return
	_api.set_setting(SETTING, not on)
	_api.notify("Base spots %s" % ("on" if on else "off"), "info", 2.0)


## Whether you play this match from above: a skirmish, offline and in this window.
func _is_yours(him: Node, game: Variant) -> bool:
	if not is_instance_valid(game) or game.match_over or game.cfg.mode != load(CONFIG).Mode.RTS or game.cfg.infantry:
		return false
	if not is_instance_valid(game.command) or game.command.spectating or game.supply == null or game.arena == null:
		return false
	return him._choices != null and him._choices._offline() and not _in_first_person(him)


func _in_first_person(him: Node) -> bool:
	var mod := him.get_node_or_null(FOOT_SOLDIER)
	return mod != null and mod.get("_fp") == true


func _typing(him: Node) -> bool:
	var focus := him.get_viewport().gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit


## Each base of the side, and whether it stands: with a new one, or one less, the best places are others.
func _bases(net: Variant, side: int) -> Array:
	return net.fobs.filter(func(base: Variant) -> bool: return is_instance_valid(base) and base.team == side and base.hp > 0.0).map(
		func(base: Object) -> Array: return [base.get_instance_id(), base.built])


func _begin(game: Variant, side: int) -> void:
	_left.clear()
	_rated.clear()
	_found.clear()
	var net: Variant = game.supply
	_done = not NET_CALLS.all(func(call: String) -> bool: return net.has_method(call))
	if _done:
		print("[fubarfor] an update changed what the base tool asks: no base spots")
	_done = _done or net.campaign_rules() or load(FRONT_LORRY).applies(net)
	if _done:
		end()
	if _done or net.at_base_cap(side):
		return
	_add(Vector3.ZERO, game.arena.half, GRID_M)
	for flag: Vector3 in game.arena.flags:
		_add(flag, NEAR_M, NEAR_GRID_M)


## A square of places around this one.
func _add(middle: Vector3, out_to: float, step: float) -> void:
	var n := int(out_to / step)
	for x: int in range(-n, n + 1):
		for z: int in range(-n, n + 1):
			_left.append(Vector3(middle.x + x * step, 0.0, middle.z + z * step))


## Goes on for so many ms, and says whether it has them all. What a place earns is quickly asked. Whether it is free
## goes through every house, so that is asked from the best place on, until there are enough.
func _search(game: Variant, side: int, ms: float) -> bool:
	var net: Variant = game.supply
	var stop := Time.get_ticks_usec() + int(ms * 1000.0)
	while not _left.is_empty():
		var at: Vector3 = _left.pop_back()
		_rated.append([net.rate_at(at, side, true).per_min, at])
		if _left.is_empty():
			_rated.sort()
		if Time.get_ticks_usec() >= stop:
			return false
	var apart: float = net.own_spacing()
	while not _rated.is_empty() and _found.size() < MOST:
		var at := _middle(game, _rated.pop_back()[1])
		if _found.all(func(other: Vector3) -> bool: return other.distance_to(at) >= apart) and not _enemys(net, side, at) \
				and net.placement_error(at, side, true) == "":
			_found.append(at)
		if Time.get_ticks_usec() >= stop:
			return false
	_done = true
	return true


## Where the base tool would put a base that you lay here.
func _middle(game: Variant, at: Vector3) -> Vector3:
	var house: Variant = load(HOUSES).site_of(game, at)
	if house == null:
		return at
	var middle: Vector2 = house.rect.get_center()
	return Vector3(middle.x, 0.0, middle.y)


func _enemys(net: Variant, side: int, at: Vector3) -> bool:
	var mine: Vector3 = net.gates[side]
	return range(net.gates.size()).any(func(other: int) -> bool: return other != side and net.gates[other] != Vector3.INF \
		and net.gates[other].distance_to(at) * ENEMYS < mine.distance_to(at))


## They hang below FUBAR and not below the match, so that a saved game has none of them.
func _draw(him: Node, net: Variant, side: int) -> void:
	end()
	_circles = Node3D.new()
	him.add_child(_circles)
	for at: Vector3 in _found:
		var on_ground := Vector3(at.x, net.ground_y(at), at.z)
		_circles.add_child(_ring(on_ground))
		_labels.append(_label(on_ground))
		_circles.add_child(_labels.back())
		_write(_labels.size() - 1, net, side)
	if _found.is_empty() and _api != null and not _said:
		_api.notify("Base limit reached" if net.at_base_cap(side) else "No base spots", "info", 2.0)
	_said = _found.is_empty()


## Whether something is in the way there now. A base that the enemy has founded isn't told: you may not know of it. The
## next search knows it, as the base tool does.
func _taken(net: Variant, side: int, at: Vector3) -> bool:
	var why: String = net.placement_error(at, side, true)
	return why != "" and not why.contains("ENEMY")


## The base tool has this number as "A MINUTE A LORRY".
func _write(i: int, net: Variant, side: int) -> void:
	_labels[i].text = "+%d A MINUTE" % roundi(net.rate_at(_found[i], side, true).per_min)


func _ring(at: Vector3) -> MeshInstance3D:
	var line := TorusMesh.new()
	line.inner_radius = RADIUS_M - WIDTH_M
	line.outer_radius = RADIUS_M
	line.ring_segments = 4
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS_M - WIDTH_M
	disc.bottom_radius = RADIUS_M - WIDTH_M
	disc.height = 0.02
	var ring := _painted(line, LINE_ALPHA)
	ring.position = at
	ring.add_child(_painted(disc, DISC_ALPHA))
	return ring


func _painted(mesh: Mesh, alpha: float) -> MeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(COLOR, alpha)
	# Houses and trees don't cover it.
	paint.no_depth_test = true
	var shape := MeshInstance3D.new()
	shape.mesh = mesh
	shape.material_override = paint
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shape


## Over the circle, as tall on the screen from everywhere, and nothing covers it.
func _label(at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.position = Vector3(at.x, at.y + LABEL_UP_M, at.z)
	label.modulate = COLOR
	label.font_size = LETTERS
	label.outline_size = RIM
	label.pixel_size = LABEL_TALL / LETTERS
	label.fixed_size = true
	label.no_depth_test = true
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return label
