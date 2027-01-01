extends RefCounted
const NOTES = {
	"garden": "The garden has room for roots again. I left a little path between the beds.",
	"crossing": "The bridge is whole again. I paused halfway to watch the river shine."
}

static func fresh() -> Dictionary:
	return {"save_version": 1, "state": {"revision": 0, "active_player_id": "p1", "projects": {"garden": "available", "crossing": "available"}, "guestbook": [], "receipts": []}}

static func refused(reason: String) -> Dictionary:
	return {"result_version": 1, "status": "refused", "reason": reason}

static func keys(value, expected: Array) -> bool:
	if not value is Dictionary or value.size() != expected.size():
		return false
	for key in expected:
		if not value.has(key):
			return false
	return true

static func equal(left, right) -> bool:
	# Structural equality preserves booleans as distinct from numeric values.
	if (left is int or left is float) and (right is int or right is float):
		return left == right
	if typeof(left) != typeof(right):
		return false
	if left is Dictionary:
		if left.size() != right.size():
			return false
		for key in left:
			if not right.has(key) or not equal(left[key], right[key]):
				return false
		return true
	if left is Array:
		if left.size() != right.size():
			return false
		for i in left.size():
			if not equal(left[i], right[i]):
				return false
		return true
	return left == right

static func integer(value) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value >= 0 and value <= 9007199254740991 and value == floor(value)

static func action_valid(a) -> bool:
	if not keys(a, ["action_version", "id", "player_id", "revision", "project"]):
		return false
	if not integer(a.action_version) or a.action_version != 1 or not integer(a.revision):
		return false
	if not a.id is String or not a.player_id in ["p1", "p2"] or not a.project in NOTES:
		return false
	var regex = RegEx.new()
	regex.compile("^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$")
	return regex.search(a.id) != null and regex.search(a.id).get_end() == a.id.length()

static func reduce(snapshot: Dictionary, caller, request) -> Dictionary:
	var state = snapshot.state
	var reason = ""
	var action = request.duplicate(true) if request is Dictionary else request
	if not action_valid(action):
		reason = "malformed_action"
	elif not caller in ["p1", "p2"] or caller != action.player_id:
		reason = "unauthorized_player"
	else:
		action.action_version = int(action.action_version)
		action.revision = int(action.revision)
		for receipt in state.receipts:
			if receipt.action.id == action.id:
				if equal(receipt.action, action):
					return {"result": receipt.result.duplicate(true), "snapshot": snapshot.duplicate(true), "fresh": false}
				reason = "action_id_conflict"
				break
		if reason == "":
			if action.revision != state.revision:
				reason = "stale_revision"
			elif action.player_id != state.active_player_id:
				reason = "off_turn"
			elif state.projects[action.project] == "complete":
				reason = "project_already_complete"
	if reason != "":
		return {"result": refused(reason), "snapshot": snapshot.duplicate(true), "fresh": false}
	var next = snapshot.duplicate(true)
	var changed = next.state
	changed.revision += 1
	changed.active_player_id = "p2" if action.player_id == "p1" else "p1"
	changed.projects[action.project] = "complete"
	changed.guestbook.append({"project": action.project, "revision": changed.revision, "text": NOTES[action.project]})
	var result = {"result_version": 1, "status": "applied", "action_id": action.id, "revision": changed.revision, "project": action.project, "note": NOTES[action.project], "next_player_id": changed.active_player_id}
	changed.receipts.append({"action": action, "result": result.duplicate(true)})
	return {"result": result, "snapshot": next, "fresh": true}

static func validate(snapshot) -> bool:
	if not keys(snapshot, ["save_version", "state"]) or not integer(snapshot.save_version) or snapshot.save_version != 1:
		return false
	var state = snapshot.state
	if not keys(state, ["revision", "active_player_id", "projects", "guestbook", "receipts"]) or not integer(state.revision):
		return false
	if not state.receipts is Array or state.receipts.size() > 2:
		return false
	var replay = fresh()
	for receipt in state.receipts:
		if not keys(receipt, ["action", "result"]) or not action_valid(receipt.action):
			return false
		var step = reduce(replay, receipt.action.player_id, receipt.action)
		if not step.fresh or not equal(step.result, receipt.result):
			return false
		replay = step.snapshot
	return equal(replay, snapshot)
