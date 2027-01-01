extends SceneTree
const Adapter = preload("res://core/local_adapter.gd")
var save := ""
var phase := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save="):
			save = arg.trim_prefix("--save=")
		if arg.begins_with("--phase="):
			phase = arg.trim_prefix("--phase=")
	if save == "" or phase == "":
		quit(2)
		return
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
