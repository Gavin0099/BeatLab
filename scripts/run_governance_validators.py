#!/usr/bin/env python3
"""Run BeatLab's contract-declared domain validators against tracked source.

Usage (from the repo root, with PyYAML available):
    python3 scripts/run_governance_validators.py [--format json]

Feeds every git-tracked .swift / .plist / .entitlements / .pbxproj file (outside
the governance submodule and test targets) to each validator declared in
contract.yaml. Exit code 1 if any validator reports a violation.

Claim boundary: static, advisory evidence only. Not CI or hook enforcement and
not proof of timing precision, device behavior or release readiness.
"""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
FRAMEWORK = REPO / "ai-governance-framework"
SUFFIXES = (".swift", ".plist", ".entitlements", ".pbxproj")
EXCLUDED_PREFIXES = ("ai-governance-framework/", "BeatLabTests/", "BeatLabUITests/", "Tests/")

sys.path.insert(0, str(FRAMEWORK))

from governance_tools.domain_validator_loader import discover_domain_validators  # noqa: E402


def tracked_sources() -> dict[str, str]:
    listed = subprocess.run(
        ["git", "-C", str(REPO), "ls-files", "-z"],
        check=True, stdout=subprocess.PIPE,
    ).stdout.decode("utf-8").split("\0")
    contents: dict[str, str] = {}
    for rel in listed:
        if not rel.endswith(SUFFIXES) or rel.startswith(EXCLUDED_PREFIXES):
            continue
        path = REPO / rel
        if path.is_file():
            contents[rel] = path.read_text(encoding="utf-8", errors="replace")
    return contents


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--format", choices=["human", "json"], default="human")
    args = parser.parse_args()

    payload = {"checks": {"file_contents": tracked_sources()}}
    validators = discover_domain_validators(REPO / "contract.yaml")
    results = []
    for entry in validators:
        if not entry["ok"]:
            results.append({"name": entry["name"], "ok": False, "violations": entry["errors"]})
            continue
        result = entry["validator"].validate(payload).to_dict()
        result["name"] = entry["name"]
        result.pop("metadata", None)
        results.append(result)

    overall = bool(validators) and all(item["ok"] for item in results)
    if args.format == "json":
        print(json.dumps({"ok": overall, "files": len(payload["checks"]["file_contents"]), "results": results}, indent=2))
    else:
        print(f"[beatlab_validators] ok={overall} files={len(payload['checks']['file_contents'])}")
        for item in results:
            print(f"- {item['name']}: ok={item['ok']} {item.get('evidence_summary', '')}")
            for line in item.get("violations", []):
                print(f"    violation: {line}")
            for line in item.get("warnings", []):
                print(f"    warning: {line}")
        print("claim_boundary=static advisory scan; not CI/hook enforcement or timing/device evidence")
    return 0 if overall else 1


if __name__ == "__main__":
    raise SystemExit(main())
