#!/usr/bin/env python3
"""Generate offline educational chart drafts; never edit the lesson catalog."""
import json
from pathlib import Path

OUT = Path(__file__).resolve().parent

def write(name, data):
    (OUT / name).write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

def pattern(s):
    return {"stepsPerBeat": 2, "steps": list(s)}

def chart(style, title, bars, accents, teaching):
    return {"schemaVersion": 1, "id": style, "title": title, "bpm": 60,
            "meter": "4/4", "bars": 8, "sampleRate": 48000,
            "patterns": [pattern(s) for s in bars],
            "preview": {"bars": 4, "patterns": [pattern(s) for s in bars[:4]]},
            "sections": [{"name": name, "bars": [i * 2 + 1, i * 2 + 2],
                          "joinThreshold": 0.75} for i, name in enumerate(
                              ["Invitation", "First friend", "More friends", "Full band"])],
            "handErgonomics": {"alternating": True, "guidance": "Alternate hands on successive hits; keep wrists relaxed."},
            "accentSteps": accents, "teachingGoal": teaching,
            "notation": "Each pattern is one 4/4 bar; . is a rest. Accent indices are zero-based within each bar.",
            "integrationNote": "Draft only: BeatLab currently accepts one repeating bar and uses '-' for rests; adapt explicitly before integration."}

def main():
    write("chart_forest_carnival.json", chart("forest_carnival", "Forest Carnival",
        ["R.L.R.L.", "R.L.RL.R", "L.R.L.R.", "L.R.LR.L", "R.L.R.L.", "R.LR.L.R", "L.R.L.R.", "L.RL.R.L"],
        [[0], [0], [0], [0], [0], [0], [0], [0]],
        "Hear a steady call, then answer with a playful pair of eighth notes."))
    write("chart_tropical_adventure.json", chart("tropical_adventure", "Tropical Adventure",
        ["L.R.LR..", "L.R.L.R.", "L.R.LR..", "L.R.L.R.", "L.R.LR..", "L.R.L.R.", "L.R.LR..", "L.R.L.R."],
        [[0, 4]] * 8, "Leave space for sunny rests and bounce gently on the marked beats."))
    write("chart_light_rock.json", chart("light_rock", "Light Rock",
        ["RLR.LR.L", "RLR.LRLR", "LRL.RL.R", "LRL.RLRL", "RLR.LR.L", "RLR.LRLR", "LRL.RL.R", "LRL.RLRL"],
        [[2, 6] if i % 2 else [2, 5] for i in range(8)],
        "Keep eighth notes moving, feel the offbeat, and finish with a small fill."))
    specs = [
        ("Quarter Steady Pulse", "Tap one even beat at a time.", "beginner", "R.L.R.L.", "Alternate on each quarter note."),
        ("Breath & Rests", "Let the silent beats breathe.", "beginner", "R...L...", "Alternate hands with time to reset."),
        ("Eighth-Note Groove", "Count 1-and-2-and with even taps.", "developing", "RLRLRLRL", "Alternate relaxed hands on every hit."),
        ("Strong-Beat Accents", "Play beats 1 and 3 a little stronger, without speeding up.", "developing", "R.L.R.L.", "Alternate hands; accents are gentle."),
        ("Gentle Syncopation", "Notice a tap between beats and return to the pulse.", "exploring", "R.LR.L.R", "Alternate hands through the offbeat."),
    ]
    levels = []
    for i, (title, goal, tier, bar, hands) in enumerate(specs, 1):
        levels.append({"level": i, "title": title, "teachingGoal": goal, "difficultyTier": tier,
                       "demoPattern": pattern(bar), "handErgonomics": {"alternating": True, "guidance": hands},
                       "accentSteps": [0, 4] if i == 4 else []})
    write("educational_progression_5levels.json", {"schemaVersion": 1, "bpm": 60, "meter": "4/4",
          "sampleRate": 48000, "notation": ". is a rest; accent indices are zero-based.", "levels": levels})
    print("Generated 3 eight-bar charts and 5 one-bar progression drafts.")

if __name__ == "__main__":
    main()
