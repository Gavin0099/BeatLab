# Real drummer groove analysis — design proposal, MUSIC-01M3D

This specification defines six original arrangements for audition. Its timing, velocity, and frequency values are design inputs for later rendering and iPhone speaker checks. The current catalog maps Dino Adventure to the identifier `forest_adventure`. Its per-lesson table is empty and falls back to Forest March. Swing Jazz is a proposed accompaniment style.

## Drum-First Mix Pocket & Frequency Separation Table

Use these bands to set the mix priorities in mono on an iPhone speaker.

| Role | Frequency pocket | First adjustment and placement |
|---|---|---|
| Player L/R Tom | 128–196 Hz body, 2–5 kHz stick snap | Keep the stick attack foremost. Reduce competing gain and clear sustained 150–300 Hz energy around the tom body. |
| Kick | 55–110 Hz, 160–240 Hz speaker punch | Place on the anchor. Shorten its tail and reduce gain when it overlaps the tom. |
| Snare | 200 Hz body, 1.8–4 kHz snap | Drive beats 2 and 4. Lower its transient at player-hit coincidences and trim the body if muddy. |
| Hi-hat | 6–10 kHz | Use short, quiet ticks and omit hits that crowd the player's snap. |
| Bass/chord | 220–550 Hz | Use brief notes between hits. Reduce gain or cut low mids when the tom body is masked. |
| Triceratops Xylophone | 523–1568 Hz | Place call-and-response in gaps outside player-hit peaks. Shorten its decay before raising gain. |
| Pterodactyl Maracas | 3–7 kHz | Use isolated low-gain ticks between player attacks. Shorten tails to avoid continuous wash. |
| Ankylosaurus Tambourine | 2.8–6.2 kHz | Use sparse, short backbeat accents on beats 2 and 4. Lower or omit the accent when it competes with the player snap. |
| Brachiosaurus Ukulele | 260–900 Hz | Place brief offbeat chords in gaps. Shorten envelope and reduce low mids if tom body loses clarity. |

The player tom takes priority over the kick and snare anchors, then the xylophone response, the chord bed, and auxiliary percussion. First remove or move an accessory onset that conflicts with a known target, starting with a guard interval from 60 ms before to 100 ms after the target. Shorten any residual tails and lower competing gain before applying EQ. Leave an audible quarter-note anchor where it helps the child count. In dense lessons, remove fills and accessory attacks and retain quiet kick and backbeat cues only where the pads still read clearly. Use longer openings between hits for brief calls and responses.

Start the tom at 2–5 ms attack and 100–180 ms decay. Use 2–5 ms and 80–140 ms for kick, 1–3 ms and 60–100 ms for snare, and 1–3 ms and 20–50 ms for the hat, maracas, and tambourine. For bass or chords start at 5–15 ms and 100–200 ms, xylophone at 2–5 ms and 100–180 ms, and ukulele at 3–8 ms and 80–140 ms.

Check summed in-game peak ≤0.19 linear for all 16 base-plus-companion masks. Check the separately exported blind mixes at −18 dBFS RMS ±0.3 dB and ≤−1 dBTP. Audition the base alone and the full mix in mono at the same low iPhone speaker volume. Include both pads, the densest exercise, the final turnaround, and a chart rest. Both pads and the main beat should remain identifiable throughout, with no clipping, pumping, or continuous noise.

## Exact four-bar accompaniment sketches

Each cell lists one beat of backing events. `K` is kick, `S` is backbeat snare, `H` is closed hat, and `G` is a snare ghost. The following number is the MIDI velocity from 1–127. Unlisted instrument onsets are 0, meaning silence. Play unsuffixed events on the beat, `@&` at half a beat before applying any Swing Jazz timing, and `@a` at three quarters of a beat. Events at the same slot sound together. Bar 4 adds a short pickup to the next phrase. Apply the mix priorities above when adapting any sketch to a lesson.

### Forest March

Even quarter-note anchors and restrained hat variations create a clear marching pulse.

| Bar | Beat 1 | Beat 2 | Beat 3 | Beat 4 |
|---|---|---|---|---|
| 1 | K90 H50 | S78 H44 | K84 H50 | S80 H44 |
| 2 | K90 H49 | S78 H43 | K84 H50 | S80 H42 |
| 3 | K92 H51 | S80 H44 | K86 H48 | S80 H43 |
| 4 | K90 H48 | S78 H42 | K84 H45 | S78 H40 G32@a |

### Dino Rock

Strong kick and backbeat with occasional kick pickup give the pulse a rock drive.

| Bar | Beat 1 | Beat 2 | Beat 3 | Beat 4 |
|---|---|---|---|---|
| 1 | K105 H58 | S96 H48 | K96 H56 K62@& | S98 H48 |
| 2 | K104 H56 | S96 H48 | K98 H56 | S98 H48 |
| 3 | K106 H58 | S98 H48 | K98 H56 K60@& | S100 H48 |
| 4 | K104 H54 | S96 H46 | K96 H52 | S98 H42 G42@& G48@a |

### Jungle Carnival

Light offbeat hats and sparse ghosts add a playful syncopated answer.

| Bar | Beat 1 | Beat 2 | Beat 3 | Beat 4 |
|---|---|---|---|---|
| 1 | K92 H48 H38@& | S82 H46 | K84 H48 H38@& | S84 H44 |
| 2 | K90 H46 | S82 H44 H36@& | K86 H48 | S84 H44 |
| 3 | K94 H48 H38@& | S84 H44 | K86 H48 H38@& | S84 H44 |
| 4 | K92 H46 | S82 H42 | K84 H44 G32@& | S84 H40 G38@a |

### Funk Groove

A kick pickup and quiet snare ghosts create a syncopated pocket with space.

| Bar | Beat 1 | Beat 2 | Beat 3 | Beat 4 |
|---|---|---|---|---|
| 1 | K96 H50 H36@& | S88 H42 G32@a | K84 H48 K60@& | S90 H42 |
| 2 | K94 H48 | S88 H42 G30@a | K86 H46 K60@& | S90 H42 H34@& |
| 3 | K96 H50 H36@& | S90 H42 | K86 H48 K62@& | S92 H42 G32@a |
| 4 | K94 H46 | S88 H40 | K84 H44 G32@& | S90 H38 G38@& G42@a |

### Swing Jazz

Quiet backbeats and long-short eighth hats suggest a light swing accompaniment.

| Bar | Beat 1 | Beat 2 | Beat 3 | Beat 4 |
|---|---|---|---|---|
| 1 | K76 H42 H32@& | S72 H38 | K68 H42 H32@& | S74 H38 |
| 2 | K76 H42 | S72 H38 H32@& | K68 H42 | S74 H38 |
| 3 | K78 H42 H32@& | S74 H38 | K70 H42 H32@& | S76 H38 |
| 4 | K76 H40 | S72 H36 | K68 H40 G26@& | S74 H34 G30@& |

### Dino Adventure

A firm backbeat and restrained pickup build toward the fourth-bar answer.

| Bar | Beat 1 | Beat 2 | Beat 3 | Beat 4 |
|---|---|---|---|---|
| 1 | K98 H52 | S88 H44 | K90 H50 | S90 H44 |
| 2 | K98 H52 | S88 H44 | K92 H50 K58@& | S90 H44 |
| 3 | K100 H54 | S90 H46 | K92 H50 | S92 H44 |
| 4 | K98 H50 | S88 H42 | K90 H48 G34@& | S90 H40 G40@& G46@a |

## Feel, clock and phrase contract

**Humanization applies strictly to offline accompaniment events.** In straight styles a selected event can lead or lag its grid point by 4–12 ms. Give anchored beats a zero offset and derive each shifted event independently. For Swing Jazz, place the second eighth at 54–62% of the quarter-note duration after the beat onset. Apply that ratio once to `@&` events and leave their separate millisecond offset at zero. Preserve event order and phrase boundaries. Check the absolute offset and intended sign for every shifted straight event and the within-beat fraction for each swung offbeat.

**Every player `TimingTarget` must remain on the deterministic BLDSP beat grid.** `RhythmPattern.targets` computes each target time from the audible BLDSP epoch plus `(4 + globalStep / stepsPerBeat) × 60 / BPM`. The 4 accounts for the count-in, and rests emit no target. `PracticeStore` supplies those targets to `TimingSession` for judgment. The backing event offsets, swing ratios, and fills must never change targets, count-in, transport, match windows, or scoring. The current chart schema repeats a single bar and accepts a triplet grid. Any future scored swing curriculum must define its own deterministic quantized player grid under DRUM-07I. [Lesson target generation](../../../Sources/BeatLabCore/RhythmLesson.swift), [practice session wiring](../../../BeatLab/App/PracticeStore.swift), [audio timeline ADR](../../../docs/adr/0002-audio-and-practice-timeline.md)

The current live backing in this checkout is fixed at 16 seconds at 60 BPM. The proposed alignment rule applies to the main phrase, excluding count-in and coda. In 4/4 at 60 BPM and 48 kHz, four bars span 16.000 s or 768,000 frames. Eight bars span 32.000 s or 1,536,000 frames. Author a complete loopable four-bar A and distinct four-bar B/cadence (or two complete A variants), so either four-bar playback or the eight-bar contract is musically complete. Derive boundary frame n as round(epoch_frame + n × 60 × sample_rate / BPM), where epoch_frame is the BLDSP beat epoch and n is the global beat index, including the four count-in beats when present. Do not add separately rounded durations. At 60 BPM the four-bar boundary is beat 16 and frame 768,000 and the eight-bar boundary is beat 32 and frame 1,536,000 relative to the main phrase. For four bars output A only and check its A→A repeat seam. For eight bars output A then B or the authored second A variant and check the A→B seam and intended next-loop seam. Author a distinct final cadence when playback ends and a turnaround when it repeats. Emit whole phrases only and put the separate coda after the last phrase. Never add scored bars. For other tempos calculate the entire phrase on that grid and never crop an eight-bar render mid-phrase or reuse a 60 BPM grid at another tempo.

Use the five contract roles. Put kick, snare, hi-hat, and the bass/chord bed in `base` and keep `triceratops_xylophone`, `pterodactyl_maracas`, `ankylosaurus_tambourine`, and `brachiosaurus_ukulele` on their own stems. Check matching frame counts across all stems and listen for clicks, duplicated downbeats, and cropped tails at each join. Store the 2.000 s / 96,000-frame coda separately at 48 kHz. [MUSIC-01 audio contract](../contract.json)

For an A/B audition, render A quantized and B with accompaniment timing applied. Keep the voices, note list, velocities, duration, and mix processing fixed. Loudness-match the exports and listen at the same low speaker volume. Retain B only if children can still count the beat and distinguish both toms. Compare complete musical phrases at the same tempo.

Gillick and colleagues describe performed grooves using timing and velocity variation around a quantized score. BeatLab can use those two expressive controls in the backing while preserving a steady player grid. The values here were authored for this design. [Gillick et al., Learning to Groove with Inverse Sequence Transformations](https://proceedings.mlr.press/v97/gillick19a.html)
