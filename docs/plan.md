# Smallest runnable slice

Target Godot **4.8.stable.official.6b1d9928d** exactly. The engine is already
installed; this contract requires no engine run. Install or download nothing.
Export templates and export setup are later work requiring owner approval.

One compact scene contains the old inn, river, garden, and a footbridge crossing,
with a mountain backdrop. Aunt Sylvie's gift explains the inn and guestbook in
one short introduction. There are two preset, fictional avatars, Mica and
Brindle, differing only in name and appearance. Neither has roles, classes,
stats, inventory advantages, or personal progress locks.

Either person can walk, look, and inspect both projects at any time, including
while the other avatar holds the turn. The screen names the turn holder and
labels each project confirmation **Uses your turn**. The holder may restore the
garden OR repair the crossing. Confirmation makes one world change, writes one
original guestbook note, and passes the turn automatically. There is no separate
turn-consuming pass command. The player can close the app without acting and
resume the same turn later. Each avatar's movement is view state, not a turn
submission. Local pass-and-play trusts the person using the device; it does not
claim remote identity authentication.

A restored garden has a large new planted area with readable color and shape;
a repaired crossing has a visibly continuous deck. At phone size the arriving
player sees the changed scene and a persistent project-change marker before
opening the guestbook. A note is never the only signal. The unchosen project
remains available, so the next player may choose it later. After both projects,
free exploration continues without a new obligation. There are no timers,
failure, decay, deadlines, costs, or pressure to return.

# Ordered implementation

1. Read this contract and acceptance criteria. Run `python3 tools/check_fixtures.py`.
   Preserve the version-1 fixtures as shared expected behavior; the reference
   Python model is test-only.
2. Implement a screen-free deterministic reducer in GDScript. Load the fixture
   JSON with the integral-number rule in the state format. Compare every
   fixture result and state, including receipt history and refusal ordering.
3. Implement the local adapter's `load` and `submit` boundary, caller selection,
   serial submission, and atomic snapshot persistence. Prove reload, retry,
   invalid-save handling, and interrupted-write behavior before scene wiring.
   The adapter can later be replaced behind the same boundary for GameKit;
   there is no GameKit code, signing, Apple account, or network play in this slice.
4. Build the single scene and two cosmetic avatars using original art. Keep art,
   avatar coordinates, cameras, animation, and UI out of turn snapshots. Movement
   and looking call neither `submit` nor turn mutation code.
5. Wire the labeled confirmation, visible project transitions, automatic handoff,
   and guestbook. Return to the scene before offering the note. On reload render
   project flags first; do not replay a completion animation as another action.
6. Run the shared fixtures against Godot's reducer and adapter; then exercise
   phone-size, pass-and-play, and close/reopen acceptance with two people.
   Record exact engine build, viewport/device, command, and observed results.
   Browser/phone exports, templates, deployment, and Apple integration remain
   deferred until separately approved.

# Completion evidence

The contract is ready when the stdlib checker passes and an independent review
finds no contradictions. A playable slice additionally requires the Godot fixture
runner, production atomic-save fault checks, and the visual/human acceptance
checks. Passing the Python checker alone never marks those later gates complete.

No app, engine test, phone test, save fault-injection test, export, deployment,
release, or GameKit integration is delivered by this contract. Art guidance is
maintained separately under `docs/art/`; this contract does not supply its assets.
