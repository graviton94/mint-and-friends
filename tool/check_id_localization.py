#!/usr/bin/env python3
"""Check the shipped Indonesian table without requiring Flutter or network access."""
from collections import Counter
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
TOKENS = re.compile(r"\{\w+\}|\[\[[^\[\]\r\n]+\]\]")
CORRUPT = re.compile(r"\{\\|\\\s*(?:fn|pos|an)\b|&\s*(?:lt|gt|amp)\s*;|\b7300\d{2}\b")

def load(path):
    def strict(pairs):
        out = {}
        for key, value in pairs:
            if key in out:
                raise ValueError(f"{path}: duplicate key {key}")
            if not isinstance(value, str):
                raise ValueError(f"{path}: non-string value {key}")
            out[key] = value
        return out
    return {
        k: v for k, v in json.loads(path.read_text(encoding="utf-8"),
                                  object_pairs_hook=strict).items()
        if not k.startswith("_")
    }

def main():
    en = load(ROOT / "assets/i18n/en.json")
    loc = load(ROOT / "assets/i18n/id.json")
    issues = [f"Unknown ID key: {key}" for key in sorted(loc.keys() - en.keys())]
    issues += [f"Missing ID key: {key}" for key in sorted(en.keys() - loc.keys())]
    for key in sorted(loc.keys() & en.keys()):
        if en[key].strip() and not loc[key].strip():
            issues.append(f"Empty ID value: {key}")
        if Counter(TOKENS.findall(en[key])) != Counter(TOKENS.findall(loc[key])):
            issues.append(f"Token mismatch: {key}")
        if CORRUPT.search(loc[key]):
            issues.append(f"Unexpected serialization or formatting text: {key}")
    print(f"{len(loc)}/{len(en)} Indonesian keys; {len(issues)} structural issues")
    for issue in issues:
        print(issue)
    return int(bool(issues))

if __name__ == "__main__":
    raise SystemExit(main())
