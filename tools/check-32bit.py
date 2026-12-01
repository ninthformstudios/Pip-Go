#!/usr/bin/env python3
"""Fails on Swift code that converts a whole-date time value to Int.

The Apple Watch SE (2nd generation) runs apps as arm64_32, where Int is 32 bits: Int(seconds since 2001 / a
frame length) overflows and traps the instant an animation plays (0.8.0 closed on every animated screen). The
simulator and Macs are 64-bit, so no test there can see it; this check reads the source instead.
Use PipGoFrameClock.index(at:interval:count:) for frame and rotation maths."""
import pathlib, re, sys
root = pathlib.Path(__file__).resolve().parent.parent
bad = re.compile(r"\b(Int|Int32|UInt)\s*\([^()\n]*(\([^()\n]*\)[^()\n]*)*timeIntervalSince(ReferenceDate|1970)")
found = []
for path in sorted(list((root / "Apps").rglob("*.swift")) + list((root / "Sources").rglob("*.swift"))):
    for n, line in enumerate(path.read_text().splitlines(), 1):
        code = line.split("//", 1)[0]
        if bad.search(code):
            found.append(f"{path.relative_to(root)}:{n}: {line.strip()}")
print("\n".join(found) if found else "PASS no Int(...) of seconds since 2001/1970 (32-bit safe)")
sys.exit(1 if found else 0)
