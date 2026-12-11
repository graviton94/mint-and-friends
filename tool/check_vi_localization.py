#!/usr/bin/env python3
"""Validate Vietnamese strings. By default, fail on any missing release key."""
from argparse import ArgumentParser
from collections import Counter
from pathlib import Path
from unicodedata import is_normalized

from check_id_localization import CORRUPT, TOKENS, load

ROOT = Path(__file__).resolve().parents[1]


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument(
        "--preview", action="store_true", help="allow missing keys only"
    )
    args = parser.parse_args()
    en = load(ROOT / "assets/i18n/en.json")
    vi = load(ROOT / "assets/i18n/vi.json")
    missing = sorted(en.keys() - vi.keys())
    issues = [f"Unknown key: {key}" for key in sorted(vi.keys() - en.keys())]
    if not args.preview:
        issues += [f"Missing key: {key}" for key in missing]
    for key in sorted(vi.keys() & en.keys()):
        text = vi[key]
        if en[key].strip() and not text.strip():
            issues.append(f"Empty value: {key}")
        if Counter(TOKENS.findall(en[key])) != Counter(TOKENS.findall(text)):
            issues.append(f"Token mismatch: {key}")
        if CORRUPT.search(text) or "\ufffd" in text:
            issues.append(f"Invalid formatting: {key}")
        if not is_normalized("NFC", text):
            issues.append(f"Not NFC: {key}")
    print(
        f"{len(vi)}/{len(en)} Vietnamese keys; "
        f"{len(missing)} missing; {len(issues)} check failures"
    )
    for issue in issues:
        print(issue)
    return int(bool(issues))


if __name__ == "__main__":
    raise SystemExit(main())
