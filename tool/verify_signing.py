"""Reject APKs that do not match the registered development certificate."""
import re
import sys
from pathlib import Path

EXPECTED = {
    "1": "63693f8ad10e2c4d2cae42cde75e1ca998b6b8a8",
    "256": "815b5551809d64e1495cf306e1c402185c8c132a9cee2340b21011e1ccfa2297",
}

def verify(output):
    digests = {}
    signer = None
    signer_count_seen = False
    for line in output.splitlines():
        if re.match(r"^\s*Number of signers\s*:", line, re.I):
            if signer_count_seen or not re.fullmatch(r"\s*Number of signers\s*:\s*1\s*", line, re.I):
                raise ValueError("APK must have exactly one signer")
            signer_count_seen = True
        match = re.match(r"^\s*(.*?)\s*certificate SHA-(1|256) digest\s*:(.*)$", line, re.I)
        if not match:
            continue
        label, algorithm, value = match.groups()
        label = label.strip().removesuffix(':').strip().casefold()
        if not re.fullmatch(r"signer #1|v[1-4] signer", label):
            raise ValueError("Unexpected APK certificate signer")
        if signer is not None and signer != label or algorithm in digests:
            raise ValueError("Ambiguous APK certificate evidence")
        signer = label
        value = value.strip()
        length = len(EXPECTED[algorithm])
        if not (re.fullmatch(rf"[0-9a-f]{{{length}}}", value, re.I) or
                re.fullmatch(rf"[0-9a-f]{{2}}(?::[0-9a-f]{{2}}){{{length // 2 - 1}}}", value, re.I)):
            raise ValueError(f"Malformed APK SHA-{algorithm} digest")
        digests[algorithm] = value.replace(":", "").lower()
    for algorithm, expected in EXPECTED.items():
        if digests.get(algorithm) != expected:
            raise ValueError(f"APK SHA-{algorithm} is missing or differs from the registered development key")

if __name__ == "__main__":
    try:
        verify(Path(sys.argv[1]).read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        sys.exit(str(error))
    print("APK signature matches registered development SHA-1 and SHA-256.")
