extends SceneTree
const Model = preload("res://core/reducer.gd")
const Adapter = preload("res://core/local_adapter.gd")
const Strict = preload("res://core/strict_json.gd")
var failures := 0
var checks := 0
var save_path := ""

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + label)

func write_raw(raw) -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	if raw != null:
		var file = FileAccess.open(save_path, FileAccess.WRITE)
		file.store_string(raw)
		file.close()

func action(project := "garden", player := "p1", revision := 0, id := "a-garden") -> Dictionary:
	return {"action_version": 1, "id": id, "player_id": player, "revision": revision, "project": project}

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--save="):
			save_path = arg.trim_prefix("--save=")
	if save_path == "":
		printerr("Tests require --save=<isolated test path>")
		quit(2)
		return
	var fixtures = JSON.parse_string(FileAccess.get_file_as_string("res://../fixtures/contract-v1.json"))
	check(fixtures is Dictionary, "fixtures loaded directly")
	if not fixtures is Dictionary:
		quit(1)
		return
	check(Model.equal(Model.fresh(), fixtures.initial_snapshot), "initial snapshot")
	for scenario in fixtures.scenarios:
		var snapshot = Model.fresh()
		var adapter = Adapter.new(save_path)
		adapter.new_save()
		for step in scenario.steps:
			var result
			if step.op == "submit":
				var reduced = Model.reduce(snapshot, step.caller, step.action)
				check(Model.equal(reduced.result, step.expected_result), scenario.name + " reducer result")
				check(Model.equal(reduced.snapshot, step.expected_snapshot), scenario.name + " reducer snapshot")
				snapshot = reduced.snapshot
				result = adapter.submit(step.caller, step.action)
			else:
				adapter = Adapter.new(save_path)
				result = adapter.load_save()
			check(Model.equal(result, step.expected_result), scenario.name + " adapter result")
			check(Model.equal(adapter.snapshot, step.expected_snapshot), scenario.name + " adapter snapshot")
			check(Model.validate(adapter.snapshot), scenario.name + " history replay")
	for case in fixtures.load_cases:
		write_raw(case.raw)
		var adapter = Adapter.new(save_path)
		check(Model.equal(adapter.load_save(), case.expected_result), case.name)
		if case.expected_result.status == "refused":
			check(adapter.submit("p1", action()).status == "refused", case.name + " frozen")
			check(not FileAccess.file_exists(save_path) if case.raw == null else FileAccess.get_file_as_string(save_path) == case.raw, case.name + " original preserved")
	# Invalid UTF-8 must fail without replacing original bytes.
	var file = FileAccess.open(save_path, FileAccess.WRITE)
	file.store_buffer(PackedByteArray([0xff, 0xfe, 0x7b]))
	file.close()
	check(Adapter.new(save_path).load_save() == Model.refused("corrupt_save"), "invalid UTF-8")
	for raw in ['{"a":1,"\\u0061":2}', '{"a":{"b":1,"b":2}}', '{"a":1.00000000000000001}', '{"a":9007199254740991.1}', '{"a":01}', '{"a":1,}', '{"a":"\\uD800"}']:
		check(not Strict.new().parse(raw).ok, "strict syntax " + raw)
	for raw in ['{"a":1.0}', '{"a":1e0}', '{"a":9007199254740991}', '{"a":10e-1}']:
		check(Strict.new().parse(raw).ok, "exact decimal " + raw)
	var adapter = Adapter.new(save_path)
	check(adapter.new_save().status == "loaded", "explicit reset")
	var initial = adapter.snapshot.duplicate(true)
	var initial_bytes = FileAccess.get_file_as_bytes(save_path)
	for point in ["partial_write", "before_replace", "replace_failure"]:
		adapter.fault = point
		check(adapter.submit("p1", action()) == Model.refused("storage_failure"), point + " refusal")
		check(adapter.snapshot == initial, point + " unpublished")
		check(FileAccess.get_file_as_bytes(save_path) == initial_bytes, point + " primary unchanged")
		check(Adapter.new(save_path).load_save().snapshot == initial, point + " reopen old")
	adapter.fault = "after_replace"
	check(adapter.submit("p1", action()) == Model.refused("storage_unknown"), "uncertain outcome")
	check(adapter.snapshot == initial, "uncertain unpublished")
	check(adapter.submit("p1", action()) == Model.refused("storage_unknown"), "uncertain freezes")
	adapter.fault = ""
	check(adapter.load_save().snapshot.state.revision == 1, "uncertain reload new")
	var receipt = adapter.snapshot.state.receipts[0].result
	check(adapter.submit("p1", action()) == receipt, "uncertain retry returns receipt")
	check(adapter.submit("p2", action("crossing", "p2", 1, "b-crossing")).status == "applied", "other project")
	adapter = Adapter.new(save_path)
	adapter.load_save()
	check(adapter.submit("p1", action()) == receipt and adapter.snapshot.state.revision == 2, "old receipt after reload and later choice")
	# A leftover temp never becomes authoritative, whether primary is missing or corrupt.
	var temp = FileAccess.open(save_path + ".tmp", FileAccess.WRITE)
	temp.store_string(JSON.stringify(Model.fresh()))
	temp.close()
	write_raw(null)
	check(Adapter.new(save_path).load_save() == Model.refused("missing_save"), "temp is not a save")
	write_raw("broken")
	check(Adapter.new(save_path).load_save() == Model.refused("corrupt_save"), "temp cannot mask corruption")
	# Real open failure (parent is absent) uses the production writer too.
	var inaccessible = Adapter.new(save_path + ".missing/child")
	check(inaccessible.new_save() == Model.refused("storage_failure"), "real open failure")
	print("Godot checks: %d assertions, %d failures; 18 scenarios / 49 steps / 29 load cases." % [checks, failures])
	quit(0 if failures == 0 else 1)
