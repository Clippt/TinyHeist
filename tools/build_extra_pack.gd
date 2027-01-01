extends SceneTree
## Packs what the Web export leaves out (its exclude_filter) into a second file.
## Run: godot --headless --path . -s tools/build_extra_pack.gd -- build/web/extra.pck


func _initialize() -> void:
	var presets := ConfigFile.new()
	presets.load("res://export_presets.cfg")
	var patterns: PackedStringArray
	for section in presets.get_sections():
		if presets.get_value(section, "name", "") == "Web":
			patterns = presets.get_value(section, "exclude_filter").split(", ")
	var pack := PCKPacker.new()
	pack.pck_start(OS.get_cmdline_user_args()[0])
	for pattern in patterns:
		if not pattern.begins_with("assets/"):
			continue
		var found := 0
		for path in _files("res://assets"):
			if not path.trim_prefix("res://").match(pattern):
				continue
			found += 1
			if not FileAccess.file_exists(path + ".import"):
				pack.add_file(path, path)
				continue
			var info := ConfigFile.new()
			info.load(path + ".import")
			var made: String = info.get_value("remap", "path")
			pack.add_file(path + ".import", path + ".import")
			pack.add_file(made, made)
		if found == 0:
			push_error("Nothing matches " + pattern)
	pack.flush()
	quit()


func _files(folder: String) -> PackedStringArray:
	var list := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		list.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		list.append_array(_files(folder.path_join(inner)))
	return list
