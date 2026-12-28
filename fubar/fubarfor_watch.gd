extends RefCounted
## Shows you both sides while you watch a match: where each general sends his battle groups, what the general of the first
## side believes of the enemy, a sign over every squad and vehicle, a thin line from those outside a battle group to where
## they are sent, what each of them can see and whom an enemy sees (fubarfor_fans.gd), and the match's clock.
## fubarfor.gd calls begins() when a match has its first general, and look() in every frame.
##
## All but the thin lines, the fields of view and the clock is the game's own drawing: the plans are what its skirmish lab shows, the signs are
## what you have over your units when you command. The game only makes neither of them in a match that you watch. It has no
## fog there.
## Tickets and flags it shows you by itself, in the bar at the top. Its own clock, below that bar, it leaves out: here one
## stands in that place. It says the minutes and seconds that FUBAR's lines in the log have.
##
## Only in a skirmish that began as one to watch, offline, with a bot in your seat. While you play this would be a cheat.
## The mod Foot Soldier has you down as a spectator while you are a soldier, so that alone doesn't count: whether you
## watch is settled when the match begins, and while that mod has a soldier or a camera of yours, or leads your side,
## nothing is shown.
## The key / of the number pad, Alt+I and a line in the script extender's menu switch it.

const KEY := KEY_KP_DIVIDE
## For keyboards without a number pad, together with Alt.
const SECOND := KEY_I
const SETTING := "watch_view"
const FOOT_SOLDIER := ^"/root/FootSoldierRuntime"
const CONFIG := "res://scripts/core/match_config.gd"
const NET := "res://scripts/core/net.gd"
const PLANS := "res://scripts/ui/general_plan_view.gd"
const SIGNS := "res://scripts/ui/unit_marks.gd"
## What the units see: a file of ours.
const FANS := "user://mods/fubar/fubarfor_fans.gd"
## It shows the plans by itself.
const LAB := "res://scripts/modes/skirmish_lab.gd"
## The bar with tickets and flags. `shown` says whether it is there.
const BAR := "res://scripts/ui/conquest_hud.gd"
## The game takes the picture for its maps in the first two seconds after loading, and the plans would be in it.
const WAIT_MS := 4000
## How often the thin lines are drawn anew. The plans are as well.
const LINES_MS := 500
## Whoever is this near to where he is sent is there.
const THERE_M := 8.0
const LINE_ALPHA := 0.75
const LINE_UP_M := 0.4
## The game's own clock has its place this far from the edge or from the bar, and the bar ends there.
const CLOCK_PX := 12.0
const BAR_ENDS_PX := 62.0

var on := false
## Where the game's two drawings are. The tests point them elsewhere.
var _plans_from := PLANS
var _signs_from := SIGNS
var _api: Object = null
var _was_down := false
## The first general of a match that began as one to watch, by his number, or 0. And from when on something may be shown.
var _watched := 0
var _from := 0
## The game's time then. It runs on from one match to the next.
var _started := 0.0
## What is shown: the game's two drawings, each null if an update changed it, and the lines.
var _shown: Node = null
var _plans: Node = null
var _signs: Node = null
var _lines: MeshInstance3D = null
var _fans: Node3D = null
var _clock: Label = null
var _next_lines := 0
## The plans are only drawn in a lab whose match is running.
var _lab := RunningLab.new()


class RunningLab extends RefCounted:
	var state := 3


## The script extender's menu has a line for it.
func offer(api: Object) -> void:
	if not api.has_method(&"register_setting"):
		return
	_api = api
	_on_chosen(api.register_setting(SETTING, {"type": "bool", "label": "Watch view", "description": "Num / or Alt+I", "default": false,
		"callback": _on_chosen}))


func _on_chosen(chosen: Variant) -> void:
	on = chosen is bool and chosen


## A match has its first general, and nobody has touched its settings since the game made them.
func begins(him: Node, general: Node) -> void:
	end()
	_watched = 0
	_from = Time.get_ticks_msec() + WAIT_MS
	var game: Variant = general.get_parent()
	_started = game.sim_time
	if game.cfg.spectator and not game.cfg.backdrop and _is_all_bots() and him._allowed(game):
		_watched = general.get_instance_id()


func _is_all_bots() -> bool:
	var session: Variant = load(NET).session
	var people: Variant = session.get("human_sides") if session != null else null
	return people != null and not Array(people).has(true)


## In every frame, also while the game is paused. An error in here ends the call early, and then fubarfor.gd stops calling.
func look(him: Node) -> bool:
	var down := Input.is_physical_key_pressed(KEY) or Input.is_physical_key_pressed(SECOND) and Input.is_key_pressed(KEY_ALT)
	var pressed := down and not _was_down
	_was_down = down
	var game: Variant = _game(him) if _watched != 0 else null
	if game != null and game.get_node_or_null(^"Loading") != null:
		_from = Time.get_ticks_msec() + WAIT_MS
	var watching := game != null and _is_watching(him, game)
	if watching and pressed and not _is_typing(him):
		_switch()
	if not (watching and on and Time.get_ticks_msec() >= _from):
		end()
		return true
	if not is_instance_valid(_shown):
		_begin(him, game)
	_tell_time(him, game)
	if _plans != null:
		_plans.veiled = _is_covered(game)
		_lines.visible = not _plans.veiled
		if _fans != null:
			_fans.visible = not _plans.veiled
			if _fans.visible and _fans.work(game, _plans.ink) != true:
				print("[fubarfor] an error in the fields of view: the watch view goes on without them")
				_fans.queue_free()
				_fans = null
		if Time.get_ticks_msec() >= _next_lines:
			_next_lines = Time.get_ticks_msec() + LINES_MS
			_draw_lines(_ways(game))
	return true


func end() -> void:
	if is_instance_valid(_shown):
		_shown.queue_free()
	_shown = null
	_plans = null
	_signs = null
	_lines = null
	_fans = null
	_clock = null


func _switch() -> void:
	if _api == null:
		on = not on
		return
	_api.set_setting(SETTING, not on)
	_api.notify("Watch view %s" % ("on" if on else "off"), "info", 2.0)


## The match that began as one to watch, as long as its general is there.
func _game(him: Node) -> Variant:
	for general: Variant in him._commanders:
		if is_instance_valid(general) and general.get_instance_id() == _watched and is_instance_valid(general.get("game")):
			return general.game
	return null


func _is_watching(him: Node, game: Variant) -> bool:
	if game.match_over or game.cfg.mode != load(CONFIG).Mode.RTS or game.cfg.infantry or not game.cfg.spectator:
		return false
	if not is_instance_valid(game.command) or not game.command.spectating or not is_instance_valid(game.rts_commander):
		return false
	if him._choices == null or not him._choices._offline() or _has_foot_soldier(him):
		return false
	return not (ResourceLoader.exists(LAB) and is_instance_valid(load(LAB).live))


## Whether that mod has you as a soldier, with its own camera, or leads your side.
func _has_foot_soldier(him: Node) -> bool:
	var mod := him.get_node_or_null(FOOT_SOLDIER)
	return mod != null and (mod.get("_fp") == true or mod.get("free_on") == true or mod.get("ai_on") == true or is_instance_valid(mod.get("soldier")))


func _is_typing(him: Node) -> bool:
	var focus := him.get_viewport().gui_get_focus_owner()
	return focus is LineEdit or focus is TextEdit


## Whether the menu is open, or you have hidden all that isn't the battle. The signs go by the latter themselves.
func _is_covered(game: Variant) -> bool:
	var menu: Variant = game.get("pause_menu")
	var hud: Variant = game.get("hud")
	return (is_instance_valid(menu) and menu.get("is_open") == true) or (is_instance_valid(hud) and hud.get("ui_on") == false)


# --- What is shown ---

## None of it is in the match, so a saved one has nothing of it.
func _begin(him: Node, game: Variant) -> void:
	_shown = Node.new()
	him.add_child(_shown)
	_clock = _new_clock()
	var general: Variant = game.rts_commander
	if _has(_plans_from, ["drawing", "ink"], ["lab", "game", "believer", "veiled"]):
		_plans = load(_plans_from).new()
		_plans.lab = _lab
		_plans.game = game
		_plans.believer = game.command.team if general.runs(game.command.team) else -1
		_shown.add_child(_plans)
	if _plans == null or not _plans.drawing():
		print("[fubarfor] an update changed how the game draws a general's plans: the watch view has none")
		if _plans != null:
			_plans.queue_free()
		_plans = null
	if _has(_signs_from, ["live"], ["command"]):
		_signs = load(_signs_from).new()
		_signs.command = game.command
		_shown.add_child(_signs)
	else:
		print("[fubarfor] an update changed the game's signs over units: the watch view has none")
	if _plans != null:
		_lines = _thin_lines()
		_shown.add_child(_lines)
		_next_lines = 0
		_fans = load(FANS).new()
		_shown.add_child(_fans)
		if not _fans.fits(game):
			print("[fubarfor] an update changed how the game tells what a unit sees: the watch view has no fields of view")
			_fans.queue_free()
			_fans = null
	# The plans are the first general's. On a side with several, each has his own.
	var several := range(game.cfg.teams).filter(func(side: int) -> bool: return not general.runs(side))
	print("[fubarfor] watch view: both sides' signs and orders%s" % ("" if several.is_empty()
		else ". Side %s has several generals, and their plans aren't shown" % " and ".join(several.map(func(side: int) -> String: return str(side)))))


func _has(path: String, functions: Array, fields: Array) -> bool:
	var script: Script = load(path) if ResourceLoader.exists(path) else null
	if script == null or not script.can_instantiate():
		return false
	var name_of := func(one: Dictionary) -> String: return one.name
	var has_functions := script.get_script_method_list().map(name_of)
	var has_fields := script.get_script_property_list().map(name_of)
	return functions.all(func(one: String) -> bool: return has_functions.has(one)) and fields.all(func(one: String) -> bool: return has_fields.has(one))


func _new_clock() -> Label:
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.02, 0.02, 0.03, 0.6)
	plate.set_corner_radius_all(4)
	plate.content_margin_left = 10.0
	plate.content_margin_right = 10.0
	var clock := Label.new()
	clock.add_theme_stylebox_override(&"normal", plate)
	clock.add_theme_font_size_override(&"font_size", 15)
	clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock.set_anchors_preset(Control.PRESET_CENTER_TOP)
	clock.grow_horizontal = Control.GROW_DIRECTION_BOTH
	# In the layer of the game's bar.
	var layer := CanvasLayer.new()
	layer.layer = 11
	layer.add_child(clock)
	_shown.add_child(layer)
	return clock


func _tell_time(him: Node, game: Variant) -> void:
	_clock.visible = not _is_covered(game)
	# In a match without him, his own clock is still that of his last one.
	var seconds := int(him._match_s(game) if not him._held.is_empty() and him._began != INF else game.sim_time - _started)
	_clock.text = "%d:%02d" % [seconds / 60, seconds % 60]
	var bar: Script = load(BAR) if ResourceLoader.exists(BAR) else null
	_clock.offset_top = CLOCK_PX + (BAR_ENDS_PX if bar != null and bar.get("shown") == true else 0.0)


func _thin_lines() -> MeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.vertex_color_use_as_albedo = true
	# Houses and trees don't cover it.
	paint.no_depth_test = true
	var shape := MeshInstance3D.new()
	shape.mesh = ImmediateMesh.new()
	shape.material_override = paint
	shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shape


## The plans have an arrow for each battle group. These are for all the others who are on their way: from, to, side.
func _ways(game: Variant) -> Array[Array]:
	var in_group := {}
	for groups: Array in game.rts_commander.war.force._groups.values():
		for group: Dictionary in groups:
			for one: Variant in group.secs + group.hulls:
				if is_instance_valid(one):
					in_group[one.get_instance_id()] = true
	var ways: Array[Array] = []
	for squad: Variant in game.squads:
		if is_instance_valid(squad) and squad.cmd != 0 and not in_group.has(squad.get_instance_id()) and not squad.alive().is_empty():
			ways.append([squad.centre(), squad.cmd_at, squad.team])
	for vehicle: Variant in game.vehicles:
		if is_instance_valid(vehicle) and not vehicle.dead and not in_group.has(vehicle.get_instance_id()):
			ways.append([vehicle.global_position, vehicle.order_point(), vehicle.team])
	return ways.filter(func(way: Array) -> bool: return way[1].is_finite() and way[0].distance_to(way[1]) > THERE_M)


func _draw_lines(ways: Array[Array]) -> void:
	var mesh: ImmediateMesh = _lines.mesh
	mesh.clear_surfaces()
	if ways.is_empty():
		return
	mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for way: Array in ways:
		for i: int in 2:
			mesh.surface_set_color(_plans.ink(way[2], LINE_ALPHA))
			mesh.surface_add_vertex(way[i] + Vector3.UP * LINE_UP_M)
	mesh.surface_end()
