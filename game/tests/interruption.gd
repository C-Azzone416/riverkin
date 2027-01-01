extends SceneTree
const Adapter = preload("res://core/local_adapter.gd")
const TestPaths = preload("res://core/test_paths.gd")
var save := ""
var phase := ""

func _initialize() -> void:
	var options = TestPaths.runner_args(OS.get_cmdline_user_args(), true)
	if not options.ok:
		printerr("Refused unsafe test arguments; player save untouched.")
		quit(2)
		return
	save = options.save
	phase = options.phase
	var adapter = Adapter.new(save)
	var action = {"action_version": 1, "id": "crash-garden", "player_id": "p1", "revision": 0, "project": "garden"}
	if phase == "seed":
		quit(0 if adapter.new_save().status == "loaded" else 1)
	elif phase.begins_with("crash_"):
		if adapter.load_save().status != "loaded":
			quit(1)
			return
		adapter.fault = phase
		adapter.submit("p1", action)
		quit(3) # The intended abrupt process termination must have happened.
	else:
		var loaded = adapter.load_save()
		var revision = 1 if phase == "verify_new" else 0
		if loaded.status != "loaded" or loaded.snapshot.state.revision != revision:
			quit(1)
			return
		var result = adapter.submit("p1", action)
		var ok = result.status == "applied" and adapter.snapshot.state.revision == 1
		print("Interruption %s: complete snapshot revision %d; same-id retry revision 1" % [phase, revision])
		quit(0 if ok else 1)
