import argparse
import json
import shutil
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent


def prepare(destination):
    destination.mkdir(parents=True, exist_ok=False)
    inputs = json.loads((HERE / "inputs.json").read_text())
    for design, files in inputs.items():
        directory = destination / "rtl" / design
        directory.mkdir(parents=True)
        for name, relpath in files.items():
            shutil.copyfile(ROOT / relpath, directory / name)
    for name in ("configs", "eco_v3", "eco_v4"):
        shutil.copytree(HERE / name, destination / name)
    shutil.copyfile(HERE / "constraint.sdc", destination / "constraint.sdc")
    print("Prepared ORFS inputs in", destination)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Stage a fresh OpenROAD work area.")
    parser.add_argument("destination", type=Path, nargs="?", default=ROOT / "build/orfs")
    args = parser.parse_args()
    if args.destination.exists():
        parser.error("Choose a new destination to avoid overwriting an existing run.")
    prepare(args.destination)
