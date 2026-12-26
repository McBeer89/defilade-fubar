extends Node
## Starts FUBAR as a mod of the Defilade Script Extender, which calls the two functions below. Without the
## extender our own loader starts fubarfor.gd, and nothing uses this file.

## Where his files look for each other.
const HOME := "user://mods/fubar"
## The group of nodes he is in, as in fubarfor.gd.
const GROUP := &"fubar"

var _him: Node = null
var _files: Array[Script] = []


func _mod_init(api: Object) -> void:
	# If the extender was put over our own loader, that one may have started him already. This mod keeps him then,
	# so that the extender's menu can turn him off.
	_him = get_tree().get_first_node_in_group(GROUP)
	if _him == null:
		if api.mod_dir != ProjectSettings.globalize_path(HOME):
			_move_in(api.mod_dir)
		_him = load(HOME.path_join("fubarfor.gd")).new()
		add_child(_him)
	# One that our loader started may be of an older version.
	if _him.has_method(&"offer"):
		_him.offer(api)


## Turned off in the extender's menu, or about to be loaded anew.
func _mod_unload() -> void:
	if is_instance_valid(_him):
		_him.stop()
		_him.free()


## The extender also runs mods from the "mods" folder beside the game. From there, each of his files goes by the
## path it would have in HOME, so that they find each other. It keeps that path as long as it is in memory.
func _move_in(folder: String) -> void:
	for file: String in DirAccess.get_files_at(folder):
		if file.begins_with("fubarfor") and file.get_extension() == "gd":
			var script: Script = load(folder.path_join(file))
			if script != null:
				script.take_over_path(HOME.path_join(file))
				_files.append(script)
