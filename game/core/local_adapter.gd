extends RefCounted
const Model = preload("res://core/reducer.gd")
const Strict = preload("res://core/strict_json.gd")
var path: String
var snapshot: Dictionary = {}
var ready := false
var busy := false
# Test-only fault injection reaches the SAME production commit path.
var fault := ""

func _init(save_path: String = "user://village.save.json"):
	path = save_path

func load_save() -> Dictionary:
	if busy:
		return Model.refused("storage_unknown")
	ready = false
	if not FileAccess.file_exists(path):
		return Model.refused("missing_save")
	var file = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return Model.refused("corrupt_save")
	var bytes = file.get_buffer(file.get_length())
	file.close()
	if not _valid_utf8(bytes):
		return Model.refused("corrupt_save")
	var raw = bytes.get_string_from_utf8()
	if raw.to_utf8_buffer() != bytes:
		return Model.refused("corrupt_save")
	var parsed = Strict.new().parse(raw)
	if not parsed.ok or not parsed.value is Dictionary:
		return Model.refused("corrupt_save")
	var value = parsed.value
	if not value.has("save_version") or not Model.integer(value.save_version):
		return Model.refused("corrupt_save")
	if value.save_version != 1:
		return Model.refused("unknown_save_version")
	if not Model.validate(value):
		return Model.refused("corrupt_save")
	snapshot = value.duplicate(true)
	ready = true
	return {"result_version": 1, "status": "loaded", "snapshot": snapshot.duplicate(true)}

func new_save() -> Dictionary:
	if busy:
		return Model.refused("storage_unknown")
	var result = _commit(Model.fresh())
	if result == "":
		return {"result_version": 1, "status": "loaded", "snapshot": snapshot.duplicate(true)}
	return Model.refused(result)

func submit(caller, action) -> Dictionary:
	if not ready or busy:
		return Model.refused("storage_unknown")
	var step = Model.reduce(snapshot, caller, action)
	if not step.fresh:
		return step.result
	var error = _commit(step.snapshot)
	return step.result if error == "" else Model.refused(error)

func _commit(candidate: Dictionary) -> String:
	if not Model.validate(candidate):
		return "storage_failure"
	busy = true
	var temp = path + ".tmp"
	var file = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		busy = false
		return "storage_failure"
	var bytes = JSON.stringify(candidate).to_utf8_buffer()
	file.store_buffer(bytes.slice(0, int(bytes.size() / 2)) if fault in ["partial_write", "crash_partial"] else bytes)
	file.flush()
	var error = file.get_error()
	file.close()
	if fault in ["crash_partial", "crash_before_replace"]:
		OS.kill(OS.get_process_id())
	if error != OK or fault in ["partial_write", "before_replace", "replace_failure"]:
		busy = false
		return "storage_failure"
	# Same-directory rename replaces the complete snapshot atomically on macOS/Linux.
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path)) != OK:
		busy = false
		return "storage_failure"
	if fault == "crash_after_replace":
		OS.kill(OS.get_process_id())
	if fault == "after_replace":
		ready = false
		busy = false
		return "storage_unknown"
	snapshot = candidate.duplicate(true)
	ready = true
	busy = false
	return ""

static func _valid_utf8(bytes: PackedByteArray) -> bool:
	var i = 0
	while i < bytes.size():
		var first = bytes[i]
		var count = 0
		var code = 0
		var minimum = 0
		if first < 0x80:
			i += 1
			continue
		elif first >= 0xc2 and first <= 0xdf:
			count = 1
			code = first & 0x1f
			minimum = 0x80
		elif first >= 0xe0 and first <= 0xef:
			count = 2
			code = first & 0x0f
			minimum = 0x800
		elif first >= 0xf0 and first <= 0xf4:
			count = 3
			code = first & 0x07
			minimum = 0x10000
		else:
			return false
		if i + count >= bytes.size():
			return false
		for offset in range(1, count + 1):
			var byte = bytes[i + offset]
			if byte < 0x80 or byte > 0xbf:
				return false
			code = (code << 6) | (byte & 0x3f)
		if code < minimum or code > 0x10ffff or (code >= 0xd800 and code <= 0xdfff):
			return false
		i += count + 1
	return true
