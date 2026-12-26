extends RefCounted
## Says in the log whether the game still gives him the numbers he was tuned on. fubarfor.gd, beside this file, calls
## look() once for each seat he takes in a new match, before anybody has changed a number. It only writes that line:
## nothing in his play goes by it, and nothing of it gets into a saved match.
##
## He is DEM with changes of his own. The rest he takes from the game at every start: the profile that a match gives its
## generals, DEM's entry laid over it, the general settings that a general may have of his own, and DEM's switches. A
## game update can change any of them, and then he plays differently without a change of ours.
##
## An update can also rename or drop what this reads. Nothing here takes for granted that it is there: what is missing
## counts as dropped, and he plays on.
##
## The values are the developer's, so the list has only a checksum of each, and the line only what the game has now.
## tools/his_numbers.py shows the old values too, and makes the list anew.

const ROSTER := "res://scripts/logistics/general_roster.gd"
const SWITCHES := "res://scripts/logistics/exp_general.gd"
const SETTINGS := "res://scripts/core/rts_settings.gd"
const COPY_OF := "experimental_dem"

## The game's version that the list is for. It is in groups by where he reads them, because the game may keep one of them
## from him as a whole: it runs its own scripts compiled.
const BUILD := "v0.1.275"
const TUNED := {
	"profile": [
		"001b0da8", "04220585", "057f1251", "05e220b7", "0c95b8cc", "0e8b8925", "11a8b8bd", "130f6d96",
		"1581871a", "196c103c", "1bb14408", "203c6acd", "2051ef6d", "260ed00b", "2861e1fe", "298a65ec",
		"2e362240", "2f47dc92", "3136d7fd", "313d8f0c", "38c53e8b", "38f5f0b6", "3c32a56a", "4300e99d",
		"431afcdc", "4a559a5b", "510237ca", "535a0d09", "5549b28f", "56c33b03", "5ac35757", "5f8d9749",
		"6251a328", "64fc23a7", "6684e2c6", "6b4eaae9", "727e44c7", "785ab7cb", "845a742e", "87eec4b8",
		"8813af24", "8da6c87b", "8f926ecb", "918cd025", "9245667c", "9c1da2c8", "9d663c3a", "9e0b28eb",
		"a0ef29ae", "a1ace1b6", "a3e87626", "a4aa7df1", "a4dbaa72", "aaef52d7", "ab224b0d", "ac0a20d7",
		"b5067a34", "b547eea9", "b7dc1ee4", "b8d245ff", "b9d061a2", "bc41941a", "bca39c3f", "be223c5e",
		"c024a9fd", "c0a5ecdf", "c19c9bdc", "c341d24b", "c67c536f", "ca489104", "cf13877e", "cfc4c4e8",
		"d009a7ac", "d5a4b31b", "d5af1de0", "d8eec13d", "dbd45c69", "dd1cab4a", "deb0edec", "e3537039",
		"e4a4f08e", "e51de218", "e588261f", "e6e34b0c", "e9e4b1ab", "eb084816", "ec152988", "f32d9ec4",
		"f42537dc", "f50db833", "f5814d99", "fc8ad1cf", "fcc932ea", "fcd61a53",
	],
	"settings": [
		"001b48ef", "015eacb2", "02bb70df", "05773a62", "072552b2", "0d223ce6", "0f709adb", "12c21f1f",
		"2158fb6f", "23faae46", "249a837f", "24f91dad", "2c36a2b8", "2d515414", "32436a48", "4773dc59",
		"4809b46e", "562e9fb1", "57bcbc1d", "5d776c4d", "5eeef593", "6261f566", "6df28cfb", "75b9f42e",
		"7aafb74d", "7e38d583", "80287dec", "8e3bb5e8", "8f406184", "96a72472", "96ff9c48", "97a40560",
		"9893f8cf", "9e0647f8", "a421867f", "a61440f3", "aed0dce7", "b17ccfdf", "b1eeccf6", "b4e8d129",
		"b7271a4a", "b891c44c", "ba2c8c92", "bc9cf146", "c04c158d", "c3a19434", "c44412ad", "d1672099",
		"d20a9f95", "d21c7c27", "d5d3d8fd", "d85267d5", "e2f6efba", "ee1e7de0", "f0925a1c", "f24d9aac",
		"fd156762",
	],
	"switches": [
		"0407b3dd", "04af3ff0", "08594c14", "08e677a3", "1cd35ef6", "20f67d50", "31acbfb9", "41bc64c1",
		"52506897", "67d491ed", "716d915f", "76b2d4ca", "798d3c13", "82ca9cc8", "838166e8", "8410fc5c",
		"882cb4e6", "93c414d1", "a194319b", "a208a14b", "a3b7be58", "a61e34a8", "a82e894c", "b61864a5",
		"be0d1774", "c9d6e189", "d488fdee", "dfaa3068", "e53c52cb", "ec1850d1", "f03872e7", "f0641910",
		"f5b32967", "feadb901",
	],
}
## In a general's profile, but the game works them out anew all the time from its general settings. Those are on the list
## themselves: one of them no general can have of his own (ALSO).
const WORKED_OUT: Array[String] = ["replan", "expand_gap", "core_men", "form_max", "wave_break", "force_size"]
const ALSO: Array[String] = ["ai_think_every"]
## With no more than one in so many of a group, he can't read it, and that says nothing of the numbers in it.
const NEARLY_NONE := 4

## The tests put their own list here.
var _list: Dictionary = TUNED


func look(him: Node, seat: Dictionary) -> void:
	# Without DEM's switches the seat stays with DEM.
	if seat.has("sheet_was"):
		_compare(him, seat, numbers(seat))


func _compare(him: Node, seat: Dictionary, has: Dictionary) -> void:
	var tuned: Array = []
	var sums := {}
	var other := ""
	for group: String in _list:
		if has[group].size() * NEARLY_NONE <= _list[group].size():
			_say(him, seat, "can't read his %s in this version of the game: not compared" % group)
			other = "other "
			continue
		tuned += _list[group]
		for what: String in has[group]:
			sums[checksum(what, has[group][what])] = "%s %s" % [what, has[group][what]]
	if tuned.is_empty():
		return
	var gone := tuned.filter(func(sum: String) -> bool: return not sums.has(sum)).size()
	var others: Array = sums.keys().filter(func(sum: String) -> bool: return not tuned.has(sum)).map(
		func(sum: String) -> String: return sums[sum])
	others.sort()
	var which := "%s%d numbers he was tuned on (%s)" % [other, tuned.size(), BUILD]
	if gone == 0 and others.is_empty():
		_say(him, seat, "the game gives him the " + which)
	elif _had_a_turn(seat):
		_say(him, seat, "taken late, DEM has had a turn and may have moved some of the %s: not compared" % which)
	else:
		_say(him, seat, "the game has changed or dropped %d of the %s. It has now: %s" % [gone, which,
			", ".join(others) if not others.is_empty() else "nothing in their place"])


static func _say(him: Node, seat: Dictionary, what: String) -> void:
	for piece: String in him._pieces("[fubarfor] %s: %s" % [him._where(seat), what]):
		print(piece)


## A general changes his numbers as he goes along, from his first turn on. The game notes a general's side here once
## he has had one.
static func _had_a_turn(seat: Dictionary) -> bool:
	var turns: Variant = seat.cmd.get("_task")
	return typeof(turns) == TYPE_DICTIONARY and turns.has(seat.team)


## What the game dealt him, by group and name, each value as the game writes it. His title is his own, and a number that
## he has changed himself is here as it was before.
static func numbers(seat: Dictionary, roster := ROSTER, settings := SETTINGS, switches := SWITCHES) -> Dictionary:
	var out := {"profile": {}, "settings": {}, "switches": {}}
	var profile: Variant = _in(seat.cmd.get("generals"), seat.team)
	if is_instance_valid(profile):
		for one: Dictionary in profile.get_property_list():
			var value: Variant = profile.get(one.name)
			if one.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and value != null and one.name != "title" \
					and not WORKED_OUT.has(one.name):
				out.profile[one.name] = str(value)
	var source: Variant = _script(settings)
	var general: Variant = source.i() if source != null and source.has_method("i") else null
	var genes: Variant = _of(roster, "GENES")
	# A gene that is no general setting is a number of the profile, and those are in already.
	for dial: Variant in (genes.keys() if typeof(genes) == TYPE_DICTIONARY else []) + ALSO:
		var value: Variant = seat.sheet_was.get(dial)
		if value == null and is_instance_valid(general):
			value = general.get(str(dial))
		if value != null:
			out.settings[str(dial)] = str(value)
	var kit: Variant = _in(_of(switches, "_kits"), COPY_OF)
	if typeof(kit) == TYPE_ARRAY:
		for switch: Variant in kit:
			out.switches["switch %s" % switch] = "on"
	return out


static func _script(path: String) -> Variant:
	return load(path) if ResourceLoader.exists(path) else null


## Asked by typeof(): `is` raises an error on an object that is gone.
static func _in(table: Variant, key: Variant) -> Variant:
	return table.get(key) if typeof(table) == TYPE_DICTIONARY else null


## A constant or a shared variable of one of the game's scripts, or null.
static func _of(path: String, what: String) -> Variant:
	var script: Variant = _script(path)
	return script.get(what) if script != null else null


static func checksum(what: String, value: String) -> String:
	return ("%s = %s" % [what, value]).md5_text().left(8)
