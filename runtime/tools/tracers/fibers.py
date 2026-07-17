import os
import sys
import importlib.util
from pathlib import Path
import json


def load_module_from_path(module_path: str, module_name: str = "dynamic_module"):
    path = Path(module_path).expanduser().resolve()
    if not path.is_file():
        raise FileNotFoundError(f"File not found: {path}")

    spec = importlib.util.spec_from_file_location(module_name, str(path))
    if spec is None or spec.loader is None:
        raise ImportError(f"Could not create import spec for: {path}")

    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)  # executes the file
    return module


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(f"Usage: {sys.argv[0]} /path/to/other_file.py")
        sys.exit(2)

    module_file = sys.argv[1]
    mod = load_module_from_path(module_file)

    by_id = {}
    threads = []
    spans = []

    for event in mod.usdts:
        id = event["id"]
        worker = event["worker"]
        threads.append(worker)

        if not id in by_id:
            by_id[id] = []

        by_id[id].append(event)

    print(json.dumps(by_id, indent=2))
