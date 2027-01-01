# Riverkin

A small local pass-and-play village: Aunt Sylvie gives us her old inn, garden,
and guestbook. Mica and Brindle are two fictional cosmetic avatars with identical
capabilities. Walk and look any time. Restore the garden OR repair the crossing;
a confirmed choice changes the village, adds one original note, and passes the
turn. The other project stays available. There are no timers, costs, decay,
failure, deadlines, or obligations.

Requires exactly **Godot 4.8.stable.official.6b1d9928d**, already installed in the
development environment. From a fresh clone, launch with one command:

```sh
godot --path <clone>/game
```

No editor import step, export templates, Python, external packages, network,
GameKit, Apple signing, or accounts are needed to play. The project checks the
exact engine build at startup. Original PNG art is read directly from `game/art/`
so it works before any editor import cache exists.

Choose **New game**, then confirm **Replace save · New game** to create the first
save. The same deliberate path resets an existing save. Select **Be Mica** or
**Be Brindle**, tap the ground or use arrow keys to walk, and use **Look** or
**Guestbook** any time. The header always names the turn holder. Inspect either
project and confirm **Uses your turn** to act. An off-turn avatar's choice is
visibly refused; walking and looking continue. After a choice, the scene and
persistent project markers change before the guestbook opens. After both choices,
exploration continues freely.

Closing without choosing keeps the turn. Saves use Godot's platform user-data
directory. A missing, corrupt, or unknown-version save never resets automatically;
failed-load bytes are preserved until the person deliberately replaces the save.
Local avatar selection is a trusted social boundary, not remote authentication.

The GDScript reducer has no screen, clock, randomness, or storage. The local
adapter serializes `load_save()` and `submit()` and commits a same-directory temp
file by write, flush, close, and atomic rename. It protects against **app
interruption**. **Power-loss durability is not guaranteed**: Godot does not expose
file/directory fsync. That stronger guarantee is deferred. Before-replacement
errors retain the old state and return `storage_failure`; uncertain replacement
returns `storage_unknown`, freezes submissions, and requires reload then same-id
retry. Receipts remain in the save for its lifetime.

Run the shared reference checker (installed Python 3, standard library only):

```sh
python3 tools/check_fixtures.py
```

Run the engine checks sequentially with isolated saves and logs in an existing,
writable scratch directory:

```sh
python3 tools/run_godot_checks.py --scratch "$CLUBHOUSE_SCRATCH_DIR"
```

Both Python runners allocate a fresh marked directory beneath scratch and pass
its root and nonce only to their child processes. Test entry points reject a bare
`--test-save` or `--save` path unless it is an allowed direct child of that verified
root, outside player data, with no symlink components. Production primary/temp
paths, normalized aliases, duplicate flags, and unverified demo paths are refused
before opening an adapter. Use these runners instead of invoking test flags by
hand. Hosted Linux regressions seed synthetic valid, corrupt, and unknown-version
player saves in isolated XDG user data and check their primary/temp bytes after
rejected flags at all three entry points. They never seed the Mac's player data.

The runner uses 25-second subprocess timeouts and waits for an existing host run
lock without removing it. It runs a first-launch smoke check, all JSON fixtures,
strict parser cases, reload/retry/error cases, and real abrupt process termination
at partial temp write, before rename, and after rename. Each recovery checks the
complete old/new snapshot and retries the same id. Only its own test processes
are terminated. Do not run another Godot instance concurrently on the same Mac.

[The hosted check](.github/workflows/godot.yml) fetches **only the official
4.8-stable Linux editor archive** from Godot's official GitHub release and verifies
its published SHA-256 before running it. It downloads **no export templates** and
installs nothing. It runs the fixture checker and headless proof from a fresh
local clone, without an editor import step.

Capture the real running game in 360 × 800 portrait desktop windows:

```sh
python3 tools/capture_screens.py --scratch "$CLUBHOUSE_SCRATCH_DIR"
```

This uses separate test saves, never the regular save. It writes eight PNGs under
[docs/screens/](docs/screens/README.md), including a second process reopening the
turn-passed save. Inspect every capture yourself. Screenshots and automated checks
do not replace two-person handoff or actual-phone acceptance; current evidence
and remaining gates are listed there.

- [Plan and shared contract](docs/plan.md)
- [Acceptance criteria](docs/acceptance.md)
- [State and strict JSON format](docs/state-format.md)
- [Shared expected fixtures](fixtures/contract-v1.json)
- [Original game art and reproduction](game/art/README.md)

Export setup, browser/phone builds, deployment, releases, GameKit, and Apple
integration remain outside this slice. Export templates require **later owner
approval**; the official [4.8-stable asset listing](https://github.com/godotengine/godot-builds/releases/expanded_assets/4.8-stable)
reports the standard `Godot_v4.8-stable_export_templates.tpz` as **1.26 GB**.
Only the listing was read: no templates or engine were downloaded on this Mac.

Framebriar, a separate private feedback toolkit, is not included. No real family
data is used. The visual references are mood only; all game art is original.
