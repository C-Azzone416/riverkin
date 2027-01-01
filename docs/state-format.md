# Contract version 1

This is a small deterministic contract for a future Godot
**4.8.stable.official.6b1d9928d** implementation. The Python reducer is a test-only
reference model, not the game or a production persistence implementation.

## Boundaries and numbers

The village reducer takes a valid state, a trusted caller id, and an action. It
returns a result and a candidate state without reading time, randomness, files,
art, or UI. The adapter serializes access and commits the candidate snapshot.
Only then may the scene render a successful change. No action fetches assets or
needs AI. No art bytes, asset paths, avatar coordinates, camera state, or animation
belong in actions or saves. Names and appearances are presentation constants:
`p1` is the fictional Mica, `p2` the fictional Brindle. They confer no powers.

All objects use exactly the documented keys; unknown keys are invalid. Strings
are case-sensitive. JSON object key order and whitespace have no meaning; array
order does. Reject JSON duplicate keys, non-JSON constants (`NaN`, `Infinity`),
non-finite numbers, booleans in numeric fields, fractions, and integer values
outside 0 through 9007199254740991 (2^53 - 1). A string containing digits is not
an integer. The tiny slice's valid state revision is only 0, 1, or 2.

Godot's JSON parser returns numeric values as floats. For a numeric field first
check that it is a finite numeric value (not bool), is in the safe range, and
`value == floor(value)`; only then convert to `int` and compare integer values.
Thus `1`, `1.0`, and `1e0` mean the same integer. Never truncate or round an
invalid value into validity. Compare dictionaries by keys and values, not their
serialized text; compare arrays in order. A production loader needs strict JSON
validation before accepting Godot's parsed result, including detection of
duplicate keys, malformed syntax, and fractional numeric tokens that would round
to an integer in a float (for example `1.00000000000000001`). Validate numeric
tokens before float conversion; permissive parser behavior is not authority.

## Snapshot

A save is one UTF-8 JSON object with `save_version: 1` and `state`:

```json
{
  "save_version": 1,
  "state": {
    "revision": 0,
    "active_player_id": "p1",
    "projects": {"garden": "available", "crossing": "available"},
    "guestbook": [],
    "receipts": []
  }
}
```

Each project is `available` or `complete`. Revision counts accepted world-changing
choices only. It begins at 0, increments by exactly one for a fresh accepted
choice, and never changes for exploration, load, refusal, or a duplicate. Both
projects are one-time choices, so the version-1 maximum revision is 2. `p1` holds
even revisions and `p2` odd revisions. Movement and looking use no reducer action.

Each guestbook item has exactly `project`, `revision`, and `text`, in acceptance
order. The original texts are constants:

| Project | Text |
| --- | --- |
| garden | The garden has room for roots again. I left a little path between the beds. |
| crossing | The bridge is whole again. I paused halfway to watch the river shine. |

Each receipt has exactly `action` and `result`, containing the accepted request
and its original success result. Keep every accepted receipt for this save's
lifetime, including across reload; version 1 has at most two. No refused action
is recorded. Validate a snapshot by replaying its ordered receipts from the fresh
state using each recorded action's player as the trusted caller. Every receipt
must be a fresh success (never a duplicate), its result must match, and the entire
reconstructed state must equal the stored state. This checks active player,
revision, projects, notes, action uniqueness, and history together. History must
not be pruned; a future larger game needs an explicit version/migration design.

## Local turn adapter

- `load()` returns `{result_version: 1, status: "loaded", snapshot: ...}` on a
  valid save, or `{result_version: 1, status: "refused", reason: ...}`. A failed
  load disables submission until recovery or explicit creation of a new save.
- `submit(trusted_player_id, action)` executes the ordered checks below against
  the current loaded state, atomically saves a fresh success, and returns a
  result. It never trusts a caller-supplied snapshot. Serial execution includes
  persistence; there is no concurrent submit or load during a commit.
- New-save creation is an explicit adapter operation that atomically writes the
  exact fresh snapshot, never a silent response to a failed load. It does not
  consume a turn.

`trusted_player_id` is adapter context, **not a field of the action**. In local
pass-and-play it is the currently selected avatar in the trusted device UI.
Inspection by a different avatar must not impersonate the turn holder. This is
an interface invariant and a local social boundary, not remote authentication.
A later GameKit adapter would resolve its authenticated participant to this id,
serialize authoritative updates, and preserve the same reducer behavior. No
GameKit code, signing, or accounts are part of this contract.

An action has exactly:

```json
{"action_version": 1, "id": "a-garden", "player_id": "p1", "revision": 0, "project": "garden"}
```

`id` is 1–64 ASCII characters matching `[A-Za-z0-9][A-Za-z0-9._-]{0,63}` and is
unique for each new intended choice within this save. The UI allocates it before
first submit and preserves it for retries. It need not be random; id allocation
is outside the deterministic reducer. `player_id` must be `p1` or `p2`, `project`
must be `garden` or `crossing`, and `revision` is the expected current revision,
not a time or turn duration. `action_version` must be 1. Other versions or shapes
are `malformed_action` in version 1.

### Exact check order

After a valid save is loaded, stop at the first matching rule:

| Order | Condition | Result |
| --- | --- | --- |
| 1 | Action has bad keys, types, version, id, player, project, or numeric revision | `malformed_action` |
| 2 | Trusted caller is not one of the two players, or action player differs from trusted caller | `unauthorized_player` |
| 3 | Accepted id exists and the entire normalized action equals the recorded action | Return that exact original success result, without saving or changing state |
| 4 | Accepted id exists with a different normalized action | `action_id_conflict` |
| 5 | Action revision differs from state revision | `stale_revision` |
| 6 | Action player differs from active player | `off_turn` |
| 7 | Chosen project is already complete | `project_already_complete` |
| 8 | Otherwise | Apply one project, append one note, increment revision, switch active player, append receipt; persist atomically |

Authority precedes receipt lookup. An unauthorized caller cannot retrieve a
receipt by guessing an id. A valid identical retry by its original caller gets
the original receipt even though that player is now off-turn, its revision is
old, or the other project has since finished. The receipt's revision may be older
than the current state; `load` supplies the current snapshot. Do not render that
receipt as a second new world change. A refused id is unreserved: after correcting
a refused request it may be retried with the same id. Changing an accepted
request requires a fresh id and the current revision.

A success result has exactly:

```json
{
  "result_version": 1,
  "status": "applied",
  "action_id": "a-garden",
  "revision": 1,
  "project": "garden",
  "note": "The garden has room for roots again. I left a little path between the beds.",
  "next_player_id": "p2"
}
```

A refusal has exactly `result_version: 1`, `status: "refused"`, and `reason`
(one of the documented strings). It changes no state, receipts, or save bytes.

## Load failures and atomic persistence

Load validates in order: missing primary file → `missing_save`; invalid UTF-8,
invalid strict JSON, or non-object root → `corrupt_save`; absent/invalid numeric
`save_version` → `corrupt_save`; valid but unsupported integer `save_version` →
`unknown_save_version`; otherwise invalid keys, state, or receipt history →
`corrupt_save`. Unknown versions take priority over version-1 shape validation.
No automatic migration, reset, or overwrite follows a load failure. Keep the
original bytes and show a recoverable error with an explicit new-save choice
that requires the user's intentional reset. Never use real family data.

For a fresh accepted choice, the adapter produces the complete new snapshot in
memory, validates it, writes a temp file in the same directory as the primary,
flushes the file, closes it, and atomically replaces the primary by a same-directory
rename. This proof of concept protects against app interruption. Godot FileAccess
does not expose file or directory fsync: power-loss durability is NOT guaranteed
and is deferred to a future platform persistence implementation. A temp file is never loaded as
a primary or automatically promoted. If there is no primary, return
`missing_save` even if a temp exists. If the primary is corrupt, report it even
if a temp looks valid. Preserve failed-load bytes for intentional recovery.

Before replacement, a storage error returns `storage_failure` and leaves the
old primary and published in-memory state unchanged. If replacement may already
have occurred but completion cannot be confirmed, return `storage_unknown`,
freeze submits, and require a fresh `load`. Retry the original id after load;
the persisted receipt decides whether it has already happened. Publish a success
only after successful atomic replacement. On interruption, recovery must see the complete old
or complete new valid snapshot, never a partial mixture. Platform-specific
atomic-replace app-interruption proof is an implementation gate; power-loss
durability remains deferred and is not an acceptance claim, not a claim made by
the in-memory checker. Private save files and temp files stay outside fixtures
and source control; the app should use its platform user-data directory.

## Fixture format and checker limits

`fixtures/contract-v1.json` has exactly `fixture_version: 1`, `initial_snapshot`,
`scenarios`, and `load_cases`. A scenario has a unique `name` and ordered `steps`,
starting from the fresh state. A submit step contains `op: "submit"`, `caller`,
`action`, `expected_result`, and the complete `expected_snapshot`. A reload step
contains `op: "reload"`, `expected_result`, and `expected_snapshot`; the checker
serializes and reloads the current snapshot and compares both. A load case has
`name`, `raw` (a JSON string, or null for a missing file), and `expected_result`.
Corrupt/partial JSON is encoded inside `raw`, so the fixture file itself remains
valid JSON. All expected states/results are explicit data a GDScript test can
load. No fixture execution evaluates code or imports packages.

Run `python3 tools/check_fixtures.py`. It checks every expected result and full
snapshot against the test-only reducer and validates expected snapshots by
history replay. It also repeats scenarios with integral numbers represented as
floats to model Godot parsing. It uses no disk save adapter, UI, engine, network,
parallel job, or non-stdlib dependency. Production persistence, engine agreement,
strict-parser integration, phone readability, and human handoff remain deferred
acceptance work; see [acceptance.md](acceptance.md).
