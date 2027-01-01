#!/usr/bin/env python3
"""Capture real 360x800 Godot windows sequentially using isolated test saves."""
import argparse
import os
from pathlib import Path
import sys
from run_godot_checks import PIN, run_engine, isolated_test_root


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--scratch", default=os.environ.get("CLUBHOUSE_SCRATCH_DIR"))
    args = parser.parse_args()
    if not args.scratch:
        parser.error("Set CLUBHOUSE_SCRATCH_DIR or pass --scratch")
    root = Path(__file__).resolve().parents[1]
    output = root / "docs" / "screens"
    output.mkdir(exist_ok=True)
    with isolated_test_root(Path(args.scratch) / "riverkin-screens") as (scratch, env):
        if run_engine([args.godot, "--version"], env=env).strip() != PIN:
            raise RuntimeError("Wrong engine version")
        stages = ("before", "garden-before", "garden-after", "crossing-before",
                  "crossing-after", "turn-passed", "reopened", "off-turn")
        for stage in stages:
            # turn-passed creates the save; reopened is a second process loading it.
            command = [args.godot, "--path", str(root / "game"), "--resolution", "360x800",
                       "--log-file", str(scratch / (stage + ".log")), "--",
                       "--test-save=" + str(scratch / "capture.save.json"),
                       "--capture-dir=" + str(output), "--demo=" + stage]
            run_engine(command, env=env)
            image = output / (stage + ".png")
            if not image.is_file():
                raise RuntimeError("Missing real-game capture: " + stage)
    print("Captured 8 real windows. Open and inspect EVERY PNG; human phone acceptance is separate.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError) as error:
        sys.exit(str(error))
