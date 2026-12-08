#!/usr/bin/env python3
"""BeatLab MVP scope-boundary validator (advisory, static).

Policy source: AGENTS.md "BeatLab iOS MVP Policy" -- scope excludes microphone
drum detection, MIDI, accounts/cloud, social/ranking, AI Coach and notation
editor; "Do not add permissions or services for excluded features."

Checks ``checks.file_contents`` ({path: text}) across Swift sources, Info.plist,
entitlements and the Xcode project for permissions, frameworks and
capabilities that only excluded features would need.

Claim boundary: a static pattern scan. It does not prove the shipped binary's
entitlements or App Store privacy declarations.
"""

from __future__ import annotations

import re

from governance_tools.validator_interface import DomainValidator, ValidatorResult

SCANNED_SUFFIXES = (".swift", ".plist", ".entitlements", ".pbxproj")

FORBIDDEN = [
    ("microphone permission", re.compile(r"NSMicrophoneUsageDescription")),
    ("microphone permission", re.compile(r"\brequestRecordPermission\b|\brequestRecordPermission\(")),
    ("microphone recording session", re.compile(r"\.playAndRecord\b|category\s*:\s*\.record\b|\.setCategory\(\s*\.record\b")),
    ("camera/capture input", re.compile(r"\bAVCaptureDevice\b|NSCameraUsageDescription")),
    ("speech recognition", re.compile(r"import\s+Speech\b|NSSpeechRecognitionUsageDescription")),
    ("MIDI", re.compile(r"import\s+CoreMIDI\b|\bMIDIClientCreate")),
    ("cloud sync", re.compile(r"import\s+CloudKit\b|com\.apple\.developer\.icloud")),
    ("accounts / sign-in", re.compile(r"import\s+AuthenticationServices\b|com\.apple\.developer\.applesignin")),
    ("social / ranking", re.compile(r"import\s+GameKit\b|com\.apple\.developer\.game-center")),
]


def _strip_swift_comments(text: str) -> str:
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL)
    return re.sub(r"//[^\n]*", "", text)


class BeatLabScopeBoundaryValidator(DomainValidator):
    @property
    def rule_ids(self) -> list[str]:
        return ["beatlab-scope-boundary"]

    def validate(self, payload: dict) -> ValidatorResult:
        checks = payload.get("checks") or {}
        contents = checks.get("file_contents") or {}
        if not isinstance(contents, dict):
            return ValidatorResult(
                ok=False,
                rule_ids=self.rule_ids,
                violations=["BL-SCOPE-000: checks.file_contents must be a {path: text} object"],
                evidence_summary="malformed payload",
                metadata={"mode": "advisory"},
            )

        violations: list[str] = []
        scanned: list[str] = []
        for path, text in sorted(contents.items()):
            if not str(path).endswith(SCANNED_SUFFIXES) or not isinstance(text, str):
                continue
            scanned.append(path)
            body = _strip_swift_comments(text) if str(path).endswith(".swift") else text
            for feature, pattern in FORBIDDEN:
                if pattern.search(body):
                    violations.append(
                        f"BL-SCOPE-001: {feature} signal in {path}; excluded from the MVP scope "
                        "(owner decision required before adding it)"
                    )

        return ValidatorResult(
            ok=not violations,
            rule_ids=self.rule_ids,
            violations=sorted(set(violations)),
            evidence_summary=f"Scanned {len(scanned)} file(s) for {len(FORBIDDEN)} excluded-feature signals",
            metadata={"mode": "advisory", "scanned_files": scanned},
        )
