#!/usr/bin/env python3
"""Stdlib-only fixture consistency checker. Test-only model; this is not the game."""

import copy
from decimal import Decimal
import json
import math
from pathlib import Path
import re
import sys

SAFE_INTEGER = 9007199254740991
PLAYERS = ("p1", "p2")
NOTES = {
    "garden": "The garden has room for roots again. I left a little path between the beds.",
    "crossing": "The bridge is whole again. I paused halfway to watch the river shine.",
}
ACTION_KEYS = {"action_version", "id", "player_id", "revision", "project"}
STATE_KEYS = {"revision", "active_player_id", "projects", "guestbook", "receipts"}
ID_PATTERN = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,63}", re.ASCII)


def keys(value, expected):
    return isinstance(value, dict) and set(value) == set(expected)


def integer(value):
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return False
    if isinstance(value, float) and (not math.isfinite(value) or value != math.floor(value)):
        return False
    return 0 <= value <= SAFE_INTEGER


def normalized(value):
    """Model integer-valued Godot JSON numbers without coercing bools/strings."""
    if isinstance(value, dict):
        return {key: normalized(item) for key, item in value.items()}
    if isinstance(value, list):
        return [normalized(item) for item in value]
    if isinstance(value, float) and integer(value):
        return int(value)
    return value


def equal(left, right):
    # Canonicalization preserves the distinction between true and 1 in Python.
    options = {"sort_keys": True, "ensure_ascii": True, "allow_nan": False}
    return json.dumps(normalized(left), **options) == json.dumps(normalized(right), **options)


def refusal(reason):
    return {"result_version": 1, "status": "refused", "reason": reason}


def fresh():
    return {
        "save_version": 1,
        "state": {
            "revision": 0,
            "active_player_id": "p1",
            "projects": {"garden": "available", "crossing": "available"},
            "guestbook": [],
            "receipts": [],
        },
    }


def valid_action(action):
    return (
        keys(action, ACTION_KEYS)
        and integer(action["action_version"]) and action["action_version"] == 1
        and isinstance(action["id"], str) and ID_PATTERN.fullmatch(action["id"]) is not None
        and action["player_id"] in PLAYERS
        and integer(action["revision"])
        and isinstance(action["project"], str) and action["project"] in NOTES
    )


def submit(snapshot, caller, action):
    """Pure reducer on a valid snapshot; no persistence or caller authentication."""
    state = snapshot["state"]
    if not valid_action(action):
        return snapshot, refusal("malformed_action")
    if caller not in PLAYERS or action["player_id"] != caller:
        return snapshot, refusal("unauthorized_player")
    for receipt in state["receipts"]:
        if receipt["action"]["id"] == action["id"]:
            if equal(action, receipt["action"]):
                return snapshot, copy.deepcopy(receipt["result"])
            return snapshot, refusal("action_id_conflict")
    if action["revision"] != state["revision"]:
        return snapshot, refusal("stale_revision")
    if action["player_id"] != state["active_player_id"]:
        return snapshot, refusal("off_turn")
    if state["projects"][action["project"]] == "complete":
        return snapshot, refusal("project_already_complete")
    candidate = normalized(copy.deepcopy(snapshot))
    next_state = candidate["state"]
    project = action["project"]
    next_state["revision"] += 1
    next_state["active_player_id"] = "p2" if caller == "p1" else "p1"
    next_state["projects"][project] = "complete"
    next_state["guestbook"].append({
        "project": project, "revision": next_state["revision"], "text": NOTES[project],
    })
    result = {
        "result_version": 1, "status": "applied", "action_id": action["id"],
        "revision": next_state["revision"], "project": project,
        "note": NOTES[project], "next_player_id": next_state["active_player_id"],
    }
    next_state["receipts"].append({"action": normalized(copy.deepcopy(action)), "result": result})
    return candidate, copy.deepcopy(result)


def valid_snapshot(snapshot):
    if not keys(snapshot, {"save_version", "state"}):
        return False
    if not integer(snapshot["save_version"]) or snapshot["save_version"] != 1:
        return False
    state = snapshot["state"]
    if not keys(state, STATE_KEYS):
        return False
    if not integer(state["revision"]) or state["revision"] > 2:
        return False
    receipts = state["receipts"]
    if not isinstance(receipts, list) or len(receipts) > 2:
        return False
    rebuilt = fresh()
    for receipt in receipts:
        if not keys(receipt, {"action", "result"}) or not valid_action(receipt["action"]):
            return False
        before = rebuilt["state"]["revision"]
        rebuilt, result = submit(rebuilt, receipt["action"]["player_id"], receipt["action"])
        if rebuilt["state"]["revision"] != before + 1 or not equal(result, receipt["result"]):
            return False
    return equal(rebuilt, snapshot)


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            raise ValueError("duplicate JSON key")
        result[key] = value
    return result


def invalid_constant(value):
    raise ValueError("non-JSON constant: " + value)


def finite_float(value):
    parsed = float(value)
    if not math.isfinite(parsed):
        raise ValueError("non-finite JSON number")
    exact = Decimal(value)
    if parsed.is_integer() and exact != exact.to_integral_value():
        raise ValueError("fractional JSON token would round to an integer")
    return parsed


def parse(raw):
    return json.loads(raw, object_pairs_hook=unique_object,
                      parse_constant=invalid_constant, parse_float=finite_float)


def load(raw):
    """In-memory load model; null represents no primary file."""
    if raw is None:
        return refusal("missing_save")
    try:
        snapshot = parse(raw)
    except (ValueError, UnicodeError, TypeError):
        return refusal("corrupt_save")
    if not isinstance(snapshot, dict):
        return refusal("corrupt_save")
    version = snapshot.get("save_version")
    if not integer(version):
        return refusal("corrupt_save")
    if version != 1:
        return refusal("unknown_save_version")
    if not valid_snapshot(snapshot):
        return refusal("corrupt_save")
    return {"result_version": 1, "status": "loaded", "snapshot": normalized(snapshot)}


def godot_numbers(value):
    if isinstance(value, dict):
        return {key: godot_numbers(item) for key, item in value.items()}
    if isinstance(value, list):
        return [godot_numbers(item) for item in value]
    if type(value) is int:
        return float(value)
    return value


def check(condition, context):
    if not condition:
        raise ValueError(context)


def check_scenarios(fixture):
    steps = 0
    names = set()
    for scenario in fixture["scenarios"]:
        check(keys(scenario, {"name", "steps"}), "invalid scenario keys")
        name = scenario["name"]
        check(isinstance(name, str) and name and name not in names, "invalid/duplicate scenario name")
        names.add(name)
        check(isinstance(scenario["steps"], list) and scenario["steps"], name + ": no steps")
        snapshot = copy.deepcopy(fixture["initial_snapshot"])
        for index, step in enumerate(scenario["steps"], 1):
            context = f"{name} step {index}"
            check(isinstance(step, dict), context + ": invalid step")
            common = {"op", "expected_result", "expected_snapshot"}
            before = copy.deepcopy(snapshot)
            if step.get("op") == "submit":
                check(keys(step, common | {"caller", "action"}), context + ": invalid submit keys")
                snapshot, result = submit(snapshot, step["caller"], step["action"])
            elif step.get("op") == "reload":
                check(keys(step, common), context + ": invalid reload keys")
                result = load(json.dumps(snapshot, allow_nan=False))
                check(result["status"] == "loaded", context + ": reload failed")
                snapshot = result["snapshot"]
            else:
                raise ValueError(context + ": unknown operation")
            check(equal(result, step["expected_result"]), context + ": result differs")
            check(equal(snapshot, step["expected_snapshot"]), context + ": snapshot differs")
            check(valid_snapshot(step["expected_snapshot"]), context + ": invalid expected snapshot")
            check(valid_snapshot(snapshot), context + ": invalid actual snapshot")
            if result["status"] == "refused":
                check(equal(snapshot, before), context + ": refusal changed state")
            steps += 1
    return steps


def main():
    path = Path(__file__).resolve().parent.parent / "fixtures" / "contract-v1.json"
    fixture = parse(path.read_text(encoding="utf-8"))
    check(keys(fixture, {"fixture_version", "initial_snapshot", "scenarios", "load_cases"}),
          "invalid fixture keys")
    check(integer(fixture["fixture_version"]) and fixture["fixture_version"] == 1,
          "unsupported fixture version")
    check(equal(fixture["initial_snapshot"], fresh()), "incorrect initial snapshot")
    check(isinstance(fixture["scenarios"], list) and fixture["scenarios"], "no scenarios")
    check(isinstance(fixture["load_cases"], list) and fixture["load_cases"], "no load cases")
    steps = check_scenarios(fixture)
    check(check_scenarios(godot_numbers(fixture)) == steps, "Godot numeric replay differs")
    names = set()
    for case in fixture["load_cases"]:
        check(keys(case, {"name", "raw", "expected_result"}), "invalid load case keys")
        name = case["name"]
        check(isinstance(name, str) and name and name not in names, "invalid/duplicate load case name")
        names.add(name)
        check(case["raw"] is None or isinstance(case["raw"], str), name + ": invalid raw bytes")
        check(equal(load(case["raw"]), case["expected_result"]), name + ": load result differs")
    print(f"PASS: {len(fixture['scenarios'])} scenarios, {steps} steps, "
          f"{len(fixture['load_cases'])} load cases; native and Godot-style numeric replay.")
    print("Test-only reference model; no game, engine, UI, or disk persistence tested.")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, TypeError, OSError, OverflowError) as error:
        print(f"FAIL: {error}", file=sys.stderr)
        sys.exit(1)
