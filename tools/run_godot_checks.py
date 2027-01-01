#!/usr/bin/env python3
"""Sequential, bounded engine proof. Stdlib only; never installs anything."""
import argparse
import os
from pathlib import Path
import subprocess
import secrets
import tempfile
from contextlib import contextmanager
import sys
import time

PIN = "4.8.stable.official.6b1d9928d"


def wait_for_host():
    lock = Path("/tmp/heavy-job.lock")
    deadline = time.monotonic() + 60
    while lock.exists():
        if time.monotonic() >= deadline:
            raise RuntimeError("Host lock is held; no Godot process started. Try later.")
        time.sleep(1)


def run_engine(command, *, killed=False, refused=False, env=None):
    wait_for_host()
    print("+ " + " ".join(map(str, command)), flush=True)
    result = subprocess.run(command, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=25, env=env)
    print(result.stdout, end="", flush=True)
    if refused:
        if result.returncode != 2 or "Refused unsafe test arguments; player save untouched." not in result.stdout:
            raise RuntimeError(f"Expected test-argument refusal, got {result.returncode}")
        if any(term in result.stdout for term in ("SCRIPT ERROR:", "Parse Error:", "ERROR:")):
            raise RuntimeError("Test-argument refusal encountered an engine error")
    elif killed:
        if result.returncode != -9:
            raise RuntimeError(f"Expected injected SIGKILL, got {result.returncode}")
    elif result.returncode != 0 or any(term in result.stdout for term in (
            "SCRIPT ERROR:", "Parse Error:", "ERROR:")):
        raise RuntimeError(f"Godot failed ({result.returncode})")
    return result.stdout


@contextmanager
def isolated_test_root(scratch):
    """Only this freshly created child is authorized for destructive test writes."""
    scratch = Path(scratch).resolve()
    scratch.mkdir(parents=True, exist_ok=True)
    root = Path(tempfile.mkdtemp(prefix="riverkin-tests-", dir=scratch)).resolve()
    token = secrets.token_hex(32)
    (root / ".riverkin-test-root").write_text("riverkin-isolated-tests-v1\n" + token + "\n")
    env = dict(os.environ, RIVERKIN_TEST_ROOT=str(root), RIVERKIN_TEST_TOKEN=token)
    # Retain logs and saves in scratch for diagnosing either success or failure.
    yield root, env



def check_save_flag_safety(common, root, env):
    """Exercise all three entry points against synthetic player data on Linux.

    XDG_DATA_HOME is honored by Godot on Linux. Never seed user:// on macOS,
    where that variable does not relocate the player's user-data directory.
    """
    if not sys.platform.startswith("linux"):
        print("Player-save subprocess regressions deferred to hosted Linux; guard assertions still run.")
        return
    import json
    xdg = root / "synthetic-user-data"
    player_dir = xdg / "godot" / "app_userdata" / "Riverkin"
    player_dir.mkdir(parents=True)
    player = player_dir / "village.save.json"
    temp = player_dir / "village.save.json.tmp"
    child_env = dict(env, XDG_DATA_HOME=str(xdg))
    # Also exercise links from an otherwise correctly authorized test directory.
    linked_save = root / "fresh.save.json"
    linked_parent = root / "player-alias"
    linked_save.symlink_to(player)
    linked_parent.symlink_to(player_dir, target_is_directory=True)
    aliases = [
        "user://village.save.json", "user://village.save.json.tmp",
        "user://./village.save.json", "user://unused/../village.save.json",
        str(player), str(temp), str(player_dir) + "/./village.save.json",
        str(player_dir) + "/unused/../village.save.json", str(linked_save),
        str(linked_parent / "village.save.json"),
    ]
    fixtures = json.loads((Path(common[common.index("--path") + 1]).parent / "fixtures" / "contract-v1.json").read_text())
    variants = (json.dumps(fixtures["initial_snapshot"]).encode(),
                b'{"save_version":1,"state":', b'{"save_version":999,"state":false}')
    try:
        for contents in variants:
            player.write_bytes(contents)
            temp.write_bytes(b"player temp must also remain unchanged")
            for alias in aliases:
                commands = (
                    common + ["--quit-after", "3", "--", "--test-save=" + alias, "--demo=before"],
                    common + ["--script", "res://tests/run.gd", "--", "--save=" + alias],
                    common + ["--script", "res://tests/interruption.gd", "--", "--save=" + alias, "--phase=seed"],
                )
                for command in commands:
                    run_engine(command, refused=True, env=child_env)
                    if player.read_bytes() != contents or temp.read_bytes() != b"player temp must also remain unchanged":
                        raise RuntimeError("Rejected test flags modified synthetic player-save bytes")
        # A valid-looking leaf still needs an authentic runner marker and nonce.
        for invalid_env in (dict(child_env, RIVERKIN_TEST_TOKEN=""),
                            dict(child_env, RIVERKIN_TEST_TOKEN="f" * 64)):
            run_engine(common + ["--quit-after", "3", "--", "--test-save=" + str(root / "capture.save.json"), "--demo=before"], refused=True, env=invalid_env)
            if player.read_bytes() != variants[-1]:
                raise RuntimeError("Invalid test-root authorization changed player save")
        # The write target's temp can itself be an alias, even with a normal leaf.
        temp_alias = root / "capture.save.json.tmp"
        temp_alias.symlink_to(player)
        try:
            run_engine(common + ["--quit-after", "3", "--", "--test-save=" + str(root / "capture.save.json"), "--demo=before"], refused=True, env=child_env)
            if player.read_bytes() != variants[-1]:
                raise RuntimeError("Linked test temp changed player save")
        finally:
            temp_alias.unlink()
    finally:
        linked_save.unlink()
        linked_parent.unlink()
    print("PASS: unsafe test flags preserved valid, corrupt, and unknown-version player primary/temp bytes.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--scratch", default=os.environ.get("CLUBHOUSE_SCRATCH_DIR") or os.environ.get("RUNNER_TEMP"))
    parser.add_argument("--game", type=Path, default=Path(__file__).resolve().parents[1] / "game")
    args = parser.parse_args()
    if not args.scratch:
        parser.error("Set CLUBHOUSE_SCRATCH_DIR or pass --scratch for isolated test saves/logs")
    with isolated_test_root(Path(args.scratch) / "riverkin-checks") as (scratch, env):
        version = run_engine([args.godot, "--version"], env=env).strip()
        if version != PIN:
            raise RuntimeError(f"Expected {PIN}, got {version}")
        common = [args.godot, "--headless", "--path", str(args.game.resolve()),
                  "--log-file", str(scratch / "engine.log")]
        check_save_flag_safety(common, scratch, env)
        # No --editor / import invocation: main.gd and raw PNGs must load as-is.
        run_engine(common + ["--quit-after", "3", "--", "--test-save=" + str(scratch / "fresh.save.json")], env=env)
        run_engine(common + ["--script", "res://tests/run.gd", "--", "--save=" + str(scratch / "adapter.save.json")], env=env)
        run_engine(common + ["--script", "res://tests/layout.gd", "--", "--save=" + str(scratch / "fresh.save.json"), "--test-save=" + str(scratch / "fresh.save.json")], env=env)
        for point, expected in (("crash_partial", "verify_old"), ("crash_before_replace", "verify_old"), ("crash_after_replace", "verify_new")):
            base = common + ["--script", "res://tests/interruption.gd", "--", "--save=" + str(scratch / "crash.save.json")]
            run_engine(base + ["--phase=seed"], env=env)
            run_engine(base + ["--phase=" + point], killed=True, env=env)
            run_engine(base + ["--phase=" + expected], env=env)
        print("PASS: safe test flags, fresh startup, fixtures, adapter faults, and three abrupt process interruptions.")



if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, subprocess.TimeoutExpired) as error:
        sys.exit(str(error))
