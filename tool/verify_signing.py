"""Reject APKs that do not match the registered development certificate."""
import re
import sys
from pathlib import Path

EXPECTED = {
    "1": "63693f8ad10e2c4d2cae42cde75e1ca998b6b8a8",
    "256": "815b5551809d64e1495cf306e1c402185c8c132a9cee2340b21011e1ccfa2297",
}

def verify(output):
    for algorithm, expected in EXPECTED.items():
        values = re.findall(
            rf"certificate SHA-{algorithm} digest:\s*([0-9a-f:]+)\s*$",
            output, re.I | re.M,
        )
        normalized = {v.replace(":", "").lower() for v in values}
        if normalized != {expected}:
            raise ValueError(f"APK SHA-{algorithm} is missing or differs from the registered development key")

if __name__ == "__main__":
    try:
        verify(Path(sys.argv[1]).read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        sys.exit(str(error))
    print("APK signature matches registered development SHA-1 and SHA-256.")
