#!/usr/bin/env python3
"""BeatLab timing-authority validator (advisory, static).

Policy source: AGENTS.md "BeatLab iOS MVP Policy" -- "No UI Timer for sound
scheduling" and PLAN D04/D11 (the audio engine owns timing; the UI never
decides when sound plays).

Checks the Swift sources named in ``checks.file_contents`` ({path: text}).
In timing-authority paths (audio engine, core scheduling), a UI/run-loop timer
API is a violation. Elsewhere it is only a warning: UI animation timers are
allowed, but must not drive sound.

Claim boundary: a static pattern scan. It does not prove scheduling precision,
audio/UI clock alignment, or real-device timing (G1/G2 remain NOT RUN).
"""

from __future__ import annotations

import re

from governance_tools.validator_interface import DomainValidator, ValidatorResult

# Paths whose code is the timing authority for sound.
TIMING_AUTHORITY_PREFIXES = ("BeatLab/Audio/", "Sources/BeatLabCore/")

# UI / run-loop timer APIs that must not schedule sound.
UI_TIMER_PATTERNS = {
    "Timer.scheduledTimer": re.compile(r"\bTimer\s*\.\s*scheduledTimer\b"),
    "Timer.publish": re.compile(r"\bTimer\s*\.\s*publish\b"),
    "Timer(...)": re.compile(r"(?<![\w.])Timer\s*\("),
    "CADisplayLink": re.compile(r"\bCADisplayLink\b"),
    "TimelineView": re.compile(r"\bTimelineView\b"),
}


def _strip_comments(text: str) -> str:
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL)
    return re.sub(r"//[^\n]*", "", text)


class BeatLabTimingAuthorityValidator(DomainValidator):
    @property
    def rule_ids(self) -> list[str]:
        return ["beatlab-timing-authority"]

    def validate(self, payload: dict) -> ValidatorResult:
        checks = payload.get("checks") or {}
        contents = checks.get("file_contents") or {}
        violations: list[str] = []
        warnings: list[str] = []
        scanned: list[str] = []

        if not isinstance(contents, dict):
            return ValidatorResult(
                ok=False,
                rule_ids=self.rule_ids,
                violations=["BL-TIME-000: checks.file_contents must be a {path: text} object"],
                evidence_summary="malformed payload",
                metadata={"mode": "advisory"},
            )

        for path, text in sorted(contents.items()):
            if not str(path).endswith(".swift") or not isinstance(text, str):
                continue
            scanned.append(path)
            code = _strip_comments(text)
            authority = str(path).startswith(TIMING_AUTHORITY_PREFIXES)
            for label, pattern in UI_TIMER_PATTERNS.items():
                if not pattern.search(code):
                    continue
                if authority:
                    violations.append(
                        f"BL-TIME-001: {label} in timing-authority path {path}; "
                        "sound must be scheduled by the audio engine clock, not a UI timer"
                    )
                else:
                    warnings.append(
                        f"BL-TIME-002: {label} in {path}; allowed for presentation only, "
                        "must not trigger or schedule sound"
                    )

        return ValidatorResult(
            ok=not violations,
            rule_ids=self.rule_ids,
            violations=violations,
            warnings=warnings,
            evidence_summary=(
                f"Scanned {len(scanned)} Swift file(s) for {len(UI_TIMER_PATTERNS)} UI timer patterns"
            ),
            metadata={"mode": "advisory", "scanned_files": scanned},
        )
