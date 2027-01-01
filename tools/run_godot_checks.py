#!/usr/bin/env python3
"""Sequential, bounded engine proof. Stdlib only; never installs anything."""
import argparse
import os
from pathlib import Path
import subprocess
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


def run_engine(command, *, killed=False):
    wait_for_host()
    print("+ " + " ".join(map(str, command)), flush=True)
    result = subprocess.run(command, text=True, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, timeout=25)
    print(result.stdout, end="", flush=True)
    if killed:
        if result.returncode != -9:
            raise RuntimeError(f"Expected injected SIGKILL, got {result.returncode}")
    elif result.returncode != 0 or any(term in result.stdout for term in (
            "SCRIPT ERROR:", "Parse Error:", "ERROR:")):
        raise RuntimeError(f"Godot failed ({result.returncode})")
    return result.stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--scratch", default=os.environ.get("CLUBHOUSE_SCRATCH_DIR") or os.environ.get("RUNNER_TEMP"))
    parser.add_argument("--game", type=Path, default=Path(__file__).resolve().parents[1] / "game")
    args = parser.parse_args()
    if not args.scratch:
        parser.error("Set CLUBHOUSE_SCRATCH_DIR or pass --scratch for isolated test saves/logs")
    scratch = Path(args.scratch) / "riverkin-checks"
    scratch.mkdir(parents=True, exist_ok=True)
    version = run_engine([args.godot, "--version"]).strip()
    if version != PIN:
        raise RuntimeError(f"Expected {PIN}, got {version}")
    common = [args.godot, "--headless", "--path", str(args.game.resolve()),
              "--log-file", str(scratch / "engine.log")]
    # No --editor / import invocation: main.gd and raw PNGs must load as-is.
    run_engine(common + ["--quit-after", "3", "--", "--test-save=" + str(scratch / "fresh.save.json")])
    run_engine(common + ["--script", "res://tests/run.gd", "--", "--save=" + str(scratch / "adapter.save.json")])
    for point, expected in (("crash_partial", "verify_old"), ("crash_before_replace", "verify_old"), ("crash_after_replace", "verify_new")):
        base = common + ["--script", "res://tests/interruption.gd", "--", "--save=" + str(scratch / "crash.save.json")]
        run_engine(base + ["--phase=seed"])
        run_engine(base + ["--phase=" + point], killed=True)
        run_engine(base + ["--phase=" + expected])
    print("PASS: fresh startup, fixtures, adapter faults, and three abrupt process interruptions.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, subprocess.TimeoutExpired) as error:
        sys.exit(str(error))
