#!/usr/bin/env python3
"""Print a compact build-log digest as a GitHub annotation.

Only used by CI: it lets a failing build explain itself even when the raw
logs are not reachable from the caller.
"""
import re
import sys


def main() -> int:
    path = sys.argv[1] if len(sys.argv) > 1 else "build.log"
    try:
        with open(path, errors="ignore") as handle:
            raw = handle.read()
    except OSError:
        raw = "no build log"

    lines = [re.sub(r"\x1b\[[0-9;]*m", "", line).rstrip() for line in raw.splitlines()]
    errors = [
        line
        for line in lines
        if re.search(r"error:|undefined symbol|symbol\(s\) not found|fatal|not found for", line)
    ]
    warnings = [line for line in lines if "warning:" in line]
    digest = errors[:30] + ["--- warnings ---"] + warnings[:12] + ["--- tail ---"] + lines[-18:]
    message = "\n".join(digest).replace("%", "%25").replace("\r", "").replace("\n", "%0A")
    print("::error title=Rollie build::" + message)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
