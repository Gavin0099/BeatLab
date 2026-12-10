#!/usr/bin/env python3
"""Independently validate draft charts against the 60 BPM, 48 kHz grid."""
import hashlib
import json
import sys
from fractions import Fraction
from pathlib import Path

ROOT = Path(__file__).resolve().parent
FILES = ("chart_forest_carnival.json", "chart_tropical_adventure.json", "chart_light_rock.json", "educational_progression_5levels.json")

def require(condition, message):
    if not condition:
        raise ValueError(message)

def verify_patterns(patterns, bpm, alternating, accents=None):
    require(isinstance(patterns, list) and patterns, "missing patterns")
    times, frames, hands, counts = [], [], [], []
    for bar, pattern in enumerate(patterns):
        spb = pattern["stepsPerBeat"]
        steps = pattern["steps"]
        require(type(spb) is int and spb in (1, 2, 4), "invalid stepsPerBeat")
        require(isinstance(steps, list) and len(steps) == 4 * spb, "invalid bar length")
        require(all(s in ("R", "L", ".") for s in steps), "invalid symbol")
        hits = [i for i, s in enumerate(steps) if s != "."]
        require(hits, "empty bar")
        counts.append(len(hits))
        if accents is not None:
            require(isinstance(accents[bar], list) and len(set(accents[bar])) == len(accents[bar]), "invalid accents")
            require(all(type(i) is int and i in hits for i in accents[bar]), "accent must mark a target")
        for i in hits:
            t = Fraction(60, bpm) * (4 * bar + Fraction(i, spb))
            frame = t * 48000
            require(frame.denominator == 1, "onset is between sample frames")
            require((t * 4).denominator == 1, "onset is off the 60 BPM MIDI sixteenth grid")
            times.append(t)
            frames.append(int(frame))
            hands.append(steps[i])
    require(len(frames) == len(set(frames)), "duplicate targets")
    gaps = [b - a for a, b in zip(times, times[1:])]
    require(all(g >= Fraction(1, 4) for g in gaps), "IOI below 250 ms or out of order")
    if alternating:
        require(all(a != b for a, b in zip(hands, hands[1:])), "hands do not alternate")
        require(abs(hands.count("R") - hands.count("L")) <= 1, "unbalanced hands")
    return {"targets": len(times), "R": hands.count("R"), "L": hands.count("L"),
            "minimum_ioi_ms": float(min(gaps) * 1000) if gaps else None,
            "max_grid_drift_ms": 0.0, "bar_target_counts": counts,
            "onsets": [{"seconds": float(t), "frame": f} for t, f in zip(times, frames)]}

def verify_chart(data):
    require(data["schemaVersion"] == 1 and data["bpm"] == 60 and data["meter"] == "4/4" and data["sampleRate"] == 48000, "invalid time grid")
    if "levels" in data:
        levels = data["levels"]
        require(len(levels) == 5 and [x["level"] for x in levels] == list(range(1, 6)), "expected five ordered levels")
        result = []
        for level in levels:
            require(all(level[k] for k in ("title", "teachingGoal", "difficultyTier")), "missing pedagogy")
            require(level["handErgonomics"]["guidance"], "missing ergonomics")
            result.append(verify_patterns([level["demoPattern"]], 60, level["handErgonomics"]["alternating"], [level["accentSteps"]]))
        return {"levels": result}
    require(data["bars"] == 8 and len(data["patterns"]) == 8, "expected eight bars")
    require(len(data["accentSteps"]) == 8, "missing accent bars")
    main = verify_patterns(data["patterns"], 60, data["handErgonomics"]["alternating"], data["accentSteps"])
    preview = data["preview"]
    require(preview["bars"] == 4 and preview["patterns"] == data["patterns"][:4], "preview must match first four bars")
    preview_result = verify_patterns(preview["patterns"], 60, data["handErgonomics"]["alternating"], data["accentSteps"][:4])
    sections = data["sections"]
    require(len(sections) == 4, "expected four join sections")
    covered = []
    for section in sections:
        start, end = section["bars"]
        require(type(start) is int and type(end) is int and 1 <= start <= end <= 8, "invalid section range")
        require(section["joinThreshold"] == 0.75, "invalid join threshold")
        covered.extend(range(start, end + 1))
        require(all(main["bar_target_counts"][i - 1] >= 4 for i in range(start, end + 1)), "join bar has fewer than four targets")
    require(covered == list(range(1, 9)), "join sections must cover bars once in order")
    return {"full": main, "preview": preview_result}

def main():
    results, manifest = {}, {}
    for name in FILES:
        try:
            raw = (ROOT / name).read_bytes()
            manifest[name] = hashlib.sha256(raw).hexdigest()
            results[name] = {"status": "PASS", "details": verify_chart(json.loads(raw))}
        except (OSError, ValueError, TypeError, KeyError, IndexError, ZeroDivisionError) as exc:
            results[name] = {"status": "FAIL", "error": str(exc)}
    passed = sum(r["status"] == "PASS" for r in results.values())
    report = {"status": "PASS" if passed == len(FILES) else "FAIL", "passed": passed, "total": len(FILES),
              "grid": "60 BPM, 4/4, 48 kHz; times are relative to bar 1, beat 1 (no count-in)", "charts": results}
    (ROOT / "verification_report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    (ROOT / "manifest.json").write_text(json.dumps({"algorithm": "SHA-256", "charts": manifest}, indent=2) + "\n", encoding="utf-8")
    print(f"{report['status']}: {passed}/{len(FILES)} chart files; grid drift 0.000 ms, minimum IOI >= 250 ms, no duplicate targets (for passing files).")
    for name, result in results.items():
        print(f"  {name}: {result['status']}" + (f" — {result['error']}" if 'error' in result else ""))
    return 0 if passed == len(FILES) else 1

if __name__ == "__main__":
    sys.exit(main())
