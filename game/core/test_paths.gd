extends RefCounted
# Automation may only use a freshly allocated, marked scratch directory supplied
# by the Python runners. A flag alone never authorizes a reset or a test write.
const PRIMARY = "user://village.save.json"
const ROOT_ENV = "RIVERKIN_TEST_ROOT"
const TOKEN_ENV = "RIVERKIN_TEST_TOKEN"
const MARKER = ".riverkin-test-root"
const FILES = ["fresh.save.json", "adapter.save.json", "crash.save.json", "capture.save.json"]
const STAGES = ["before", "garden-before", "garden-after", "crossing-before", "crossing-after", "turn-passed", "reopened", "off-turn"]

static func no_links(path: String) -> bool:
	# Check each existing component, including dangling links, before any open.
	var current = path
	while current != "" and current != "/":
		var parent = current.get_base_dir()
		if parent == current:
			break
		var directory = DirAccess.open(parent)
		if directory == null or directory.is_link(current.get_file()):
			return false
		current = parent
	return true

static func isolated(path: String) -> bool:
	var root = OS.get_environment(ROOT_ENV)
	var token = OS.get_environment(TOKEN_ENV)
	if root == "" or token.length() != 64 or not token.is_valid_hex_number(false):
		return false
	if not root.is_absolute_path() or root.begins_with("user://") or root.begins_with("res://") or root != root.simplify_path():
		return false
	# Even a mistakenly marked directory in player data can never authorize tests.
	var player_dir = ProjectSettings.globalize_path("user://").simplify_path().trim_suffix("/")
	var game_dir = ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	if root == player_dir or root.begins_with(player_dir + "/") or root == game_dir or root.begins_with(game_dir + "/"):
		return false
	if path != root.path_join(path.get_file()) or not path.get_file() in FILES:
		return false
	if not no_links(root) or not no_links(path) or not no_links(path + ".tmp"):
		return false
	var marker = root.path_join(MARKER)
	if not no_links(marker) or not FileAccess.file_exists(marker) or FileAccess.get_file_as_string(marker) != "riverkin-isolated-tests-v1\n" + token + "\n":
		return false
	var primary = ProjectSettings.globalize_path(PRIMARY).simplify_path()
	return path != primary and path != primary + ".tmp" and path + ".tmp" != primary

static func scene_args(args: PackedStringArray) -> Dictionary:
	var save = PRIMARY
	var demo = ""
	var capture = ""
	var seen: Dictionary = {}
	for arg in args:
		if arg in ["--test-save", "--demo", "--capture-dir"]:
			return {"ok": false}
		for flag in ["--test-save=", "--demo=", "--capture-dir="]:
			if arg.begins_with(flag):
				if seen.has(flag):
					return {"ok": false}
				seen[flag] = true
				match flag:
					"--test-save=":
						save = arg.trim_prefix(flag)
					"--demo=":
						demo = arg.trim_prefix(flag)
					"--capture-dir=":
						capture = arg.trim_prefix(flag)
	var automated = not seen.is_empty()
	if automated and (not seen.has("--test-save=") or not isolated(save)):
		return {"ok": false}
	if seen.has("--demo=") and not demo in STAGES:
		return {"ok": false}
	if seen.has("--capture-dir=") and (capture == "" or demo == ""):
		return {"ok": false}
	return {"ok": true, "save": save, "test_mode": automated, "demo": demo, "capture": capture}

static func runner_args(args: PackedStringArray, interruption := false) -> Dictionary:
	var save = ""
	var phase = ""
	var seen: Dictionary = {}
	for arg in args:
		if arg in ["--save", "--phase"]:
			return {"ok": false}
		for flag in ["--save=", "--phase="]:
			if arg.begins_with(flag):
				if seen.has(flag):
					return {"ok": false}
				seen[flag] = true
				if flag == "--save=":
					save = arg.trim_prefix(flag)
				else:
					phase = arg.trim_prefix(flag)
	if not isolated(save):
		return {"ok": false}
	if interruption and not phase in ["seed", "crash_partial", "crash_before_replace", "crash_after_replace", "verify_old", "verify_new"]:
		return {"ok": false}
	return {"ok": true, "save": save, "phase": phase}
