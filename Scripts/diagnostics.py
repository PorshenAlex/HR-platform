#!/usr/bin/env python3
"""Read only Pulse's structured login events from one simulator. Never upload them."""
import argparse
from collections import Counter
import json
from pathlib import Path
import statistics
import subprocess


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("device", help="UDID of a booted simulator")
    parser.add_argument("--bundle", default="ru.hrplatform.pulse.native")
    parser.add_argument("--export", type=Path, help="new local JSONL file")
    args = parser.parse_args()
    root = subprocess.check_output(
        ["xcrun", "simctl", "get_app_container", args.device, args.bundle, "data"], text=True
    ).strip()
    path = Path(root) / "Library/Caches/pulse-events.jsonl"
    if not path.is_file():
        parser.error("Нет журнала. Запустите с -pulse.flags.diagnosticFile YES и выполните вход.")
    counts = Counter()
    timings = []
    events = []
    allowed = {"start", "verification", "success", "reset"} | {
        "failure." + name for name in (
            "identity", "offline", "accessDenied", "updateRequired", "configuration",
            "invalidResponse", "unavailable"
        )
    }
    for line in path.read_text().splitlines():
        try:
            event = json.loads(line)
            name, elapsed = event["event"], event["elapsedMs"]
            if name not in allowed or type(elapsed) is not int or elapsed < 0:
                continue
        except (ValueError, KeyError, TypeError):
            continue
        counts[name] += 1
        if name == "success":
            timings.append(elapsed)
        events.append({"event": name, "elapsedMs": elapsed})
    if args.export:
        with args.export.open("x") as output:
            for event in events:
                print(json.dumps(event), file=output)
    print(json.dumps({"events": counts, "medianSuccessMs": statistics.median(timings) if timings else None},
                     indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
