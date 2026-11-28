## text_audit.gd - dev-only check for the v2 text rule (CLAUDE.md, "Text"): every word
## the player reads comes from res://text/strings.csv through tr("KEY").
## It reports (1) tr("KEY") calls whose key is not in the table, (2) table keys that no
## script or scene mentions (dead lines, or keys built at run time: see DYNAMIC), and
## (3) text written straight into a script or scene instead of going through the table.
## It quits with the number of (1) and (3) hits; (2) is a warning only.
## Run it headless (no editor needed):
##   godot --headless --path . --script res://tools/text_audit.gd
## It replaces tools/no_text_audit.gd, which enforced the jam's no-text rule for v1.
extends SceneTree

const TABLE: String = "res://text/strings.csv"
## Key families that scripts build at run time ("HINT_" + action), so a literal search
## cannot find them. tools/sim_text.gd checks those.
const DYNAMIC: Array[String] = ["HINT_", "ACTION_"]
## Folders not shipped as game content.
const SKIP_DIRS: Array[String] = ["res://tools", "res://addons", "res://.godot", "res://worker", "res://build", "res://docs", "res://web"]


func _initialize() -> void:
	var keys: Dictionary = _read_keys()
	var files: Array[String] = []
	_collect("res://", files)
	var tr_call := RegEx.create_from_string("\\btr\\(\\s*&?\"([^\"]+)\"")
	var literal := RegEx.create_from_string("(\\.text\\s*=\\s*\"[^\"]|^text = \"[^\"]|draw_string\\([^,]+,[^,]+,\\s*\"[^\"])")
	var seen: Dictionary = {}
	var bad: int = 0
	for path: String in files:
		var body: String = FileAccess.get_file_as_string(path)
		for key: String in keys:
			if body.contains("\"%s\"" % key):
				seen[key] = true
		var lines: PackedStringArray = body.split("\n")
		for i in lines.size():
			for hit: RegExMatch in tr_call.search_all(lines[i]):
				# tr("ACTION_" + name) builds its key at run time: the literal is only a prefix.
				if DYNAMIC.has(hit.get_string(1)):
					continue
				if not keys.has(hit.get_string(1)):
					print("MISSING KEY  %s:%d  %s" % [path, i + 1, hit.get_string(1)])
					bad += 1
			if literal.search(lines[i]) != null:
				print("LITERAL TEXT %s:%d  %s" % [path, i + 1, lines[i].strip_edges()])
				bad += 1
	for key: String in keys:
		var dynamic: bool = DYNAMIC.any(func(prefix: String) -> bool: return key.begins_with(prefix))
		if not seen.has(key) and not dynamic:
			print("UNUSED KEY   %s" % key)
	print("text_audit: %d key(s) in the table, %d hit(s)" % [keys.size(), bad])
	quit(bad)


## The first column of the table, minus its header row.
func _read_keys() -> Dictionary:
	var keys: Dictionary = {}
	var file := FileAccess.open(TABLE, FileAccess.READ)
	if file == null:
		print("text_audit: cannot open %s" % TABLE)
		return keys
	file.get_csv_line()  # header: keys,en
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() >= 2 and row[0] != "":
			keys[row[0]] = true
	return keys


## Every .gd and .tscn under `dir`, skipping SKIP_DIRS.
func _collect(dir: String, out: Array[String]) -> void:
	for name: String in DirAccess.get_files_at(dir):
		if name.ends_with(".gd") or name.ends_with(".tscn"):
			out.append(dir.path_join(name))
	for name: String in DirAccess.get_directories_at(dir):
		var sub: String = dir.path_join(name)
		if not SKIP_DIRS.has(sub) and not name.begins_with("."):
			_collect(sub, out)
