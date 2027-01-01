# Phone-size proof status

Target: Godot **4.8.stable.official.6b1d9928d**, real **360 × 800** portrait desktop
window. Run `python3 tools/capture_screens.py --scratch "$CLUBHOUSE_SCRATCH_DIR"`.
It launches one bounded game process at a time, calls real scene/adapter callbacks,
and captures the rendered viewport. Test saves and logs stay in a freshly marked
scratch child directory. Its nonce and root authorize only the runner's child
processes; a hand-written `--test-save` path is refused. Production save aliases
and symlinked test paths are refused before any reset.

Expected files: `before.png`, `garden-before.png`, `garden-after.png`,
`crossing-before.png`, `crossing-after.png`, `turn-passed.png`, `reopened.png`,
`off-turn.png`. The reopened capture launches a new process after the turn-passed
process exits and reloads its save. The guestbook stays closed in these images.

**Deferred evidence:** no captures have been produced or inspected by this helper.
Its sandbox blocks the required scratch directory, and the host run lock was
held during implementation. Do not mark visual acceptance complete from this
harness or from the static art. A permitted host must run the script, open every
PNG, record observations here, and verify handoff with two people. Actual-phone
and two-person visible-first acceptance remain separate pending gates.
