#!/usr/bin/env python3
"""Compose deterministic, original drum-first practice loops using only stdlib."""
import json
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parent / 'arrangements'
TPB = 480
STYLES = {
    'forest_march': ('森林進行曲', 'C major', 101, [48, 53, 55, 48], [[60, 64, 67], [60, 65, 69], [62, 67, 71], [60, 64, 67]], [72, 76, 79, 76, 74, 72, 67, 72]),
    'dino_rock': ('恐龍搖滾', 'G major', 211, [43, 48, 45, 50], [[55, 62, 67], [60, 67, 72], [57, 64, 69], [62, 69, 74]], [67, 70, 71, 74, 71, 67, 69, 74]),
    'jungle_carnival': ('叢林嘉年華', 'F major', 307, [41, 46, 48, 41], [[57, 60, 65], [58, 62, 65], [55, 60, 64], [57, 60, 65]], [65, 69, 72, 74, 72, 69, 67, 65]),
}
DRUM_NOTES = {'kick': 36, 'snare': 38, 'rim': 37, 'closed_hat': 42, 'open_hat': 46, 'maracas': 70, 'tambourine': 54}
TRACKS = [('Drum Groove', 9, None), ('Bass', 0, 32), ('Xylophone', 1, 13), ('Maracas', 9, None), ('Tambourine', 9, None), ('Ukulele', 2, 24)]


def event(instrument, beat, duration, note, velocity, articulation='normal'):
    role = 'base' if instrument in ('kick', 'snare', 'rim', 'closed_hat', 'open_hat', 'bass') else instrument
    return dict(role=role, instrument=instrument, beat=round(beat, 4), duration_beats=duration,
                midi_note=note, velocity=velocity, articulation=articulation)


def compose(style, bars, bpm):
    title, key, seed, roots, chords, hook = STYLES[style]
    events = []
    def add(inst, beat, dur, note, vel, art='normal'):
        events.append(event(inst, beat, dur, note, vel, art))
    for bar in range(bars):
        start = bar * 4
        phase = bar % 4
        root, chord = roots[phase], chords[phase]
        # Sparse drums leave space between the anchors for the player's own hits.
        if style == 'forest_march':
            kicks = [0, 2] if phase != 3 else [0, 2, 3.5]
            snares = [1, 3]
            hats = [0, 1, 2, 3]
        elif style == 'dino_rock':
            kicks = [0, 2.5] if phase != 3 else [0, 2, 2.5]
            snares = [1, 3]
            hats = [x / 2 for x in range(8)]
        else:
            kicks = [0, 1.5, 2.75] if phase != 3 else [0, 1.5, 3]
            snares = [1, 3]
            hats = [0, 1, 2, 3]
        for i, x in enumerate(kicks):
            add('kick', start+x, .18, 36, 100 if x == 0 else 86, 'accent' if x == 0 else 'normal')
            add('bass', start+x, .4 if x < 3.5 else .25, root if i != 1 else root+7, 88 if i == 0 else 75)
        for x in snares:
            inst = 'snare' if style == 'dino_rock' or (style == 'forest_march' and (x == 3 or phase == 3)) else 'rim'
            add(inst, start+x, .14, DRUM_NOTES[inst], 100 if style == 'dino_rock' else 76, 'accent')
        for x in hats:
            add('closed_hat', start+x, .1, 42, 50 if x % 1 else 64)
        if phase == 3:
            add('open_hat', start+3.5, .18, 46, 55)
        # Two short melodic gestures per two-bar phrase; bar four answers/turns around.
        if phase % 2 == 0:
            melody = [(0.5, hook[(phase*2) % 8]), (1, hook[(phase*2+1) % 8]), (1.5, hook[(phase*2+2) % 8])]
        elif phase == 1:
            melody = [(2, hook[4]), (2.5, hook[5]), (3, hook[6])]
        else:
            melody = ([(2, hook[5]), (2.75, hook[6]), (3.5, hook[0])] if style == 'forest_march' else
                      [(2, hook[5]), (2.5, hook[6]), (3.25, hook[0])] if style == 'dino_rock' else
                      [(1.75, hook[5]), (2.5, hook[6]), (3.25, hook[0])])
        if bar >= 4 and phase == 0:
            melody = [(x, n + 12 if i == 2 else n) for i, (x, n) in enumerate(melody)]
        if style == 'jungle_carnival':
            melody = [(min(x + .25, 3.75), n) for x, n in melody]
        for x, n in melody:
            add('xylophone', start+x, .22, n, 84 if x < 2 else 77, 'accent' if x == .5 else 'normal')
        if style == 'forest_march':
            percs = [('maracas', .5), ('maracas', 2.5), ('tambourine', 3.5)]
            strums = [(0, 'strum_down'), (2, 'strum_down')]
        elif style == 'dino_rock':
            percs = [('tambourine', 1), ('tambourine', 3), ('maracas', 2.5)]
            strums = [(0, 'strum_down'), (1.5, 'strum_up'), (2.5, 'strum_down')]
        else:
            percs = [('maracas', .5), ('maracas', 1.75), ('maracas', 2.5), ('tambourine', 1.25), ('tambourine', 3.25 if phase % 2 else 3.5)]
            strums = [(.75, 'strum_up'), (2, 'strum_down'), (3.25, 'strum_up')]
        for inst, x in percs:
            add(inst, start+x, .12, DRUM_NOTES[inst], 59 if inst == 'maracas' else 68)
        for x, art in strums:
            pitches = chord if art == 'strum_down' else list(reversed(chord))
            for string, pitch in enumerate(pitches):
                add('ukulele', start+x+string/80, .45, pitch, 68-string*3, art)
    events.sort(key=lambda e: (e['beat'], e['instrument'], e['midi_note']))
    # Separate two-beat ending; the MIDI file remains a strictly bounded loop.
    coda = [event('kick', 0, .18, 36, 100, 'accent'), event('bass', 0, 1.5, roots[0]+12, 88),
            event('xylophone', .5, 1.25, hook[0], 92, 'accent'), event('tambourine', 0, .2, 54, 72), event('maracas', .5, .12, 70, 60)]
    for i, pitch in enumerate(chords[0]):
        coda.append(event('ukulele', i/80, 1.5, pitch, 75-i*3, 'strum_down'))
    return dict(style_id=style, title_zh=title, key=key, seed=seed+bars*1000+bpm, bpm=bpm, bars=bars,
                sample_rate=48000, beats_per_bar=4, events=events, coda=dict(beats=2, events=coda))


def vlq(value):
    data = [value & 127]
    value >>= 7
    while value:
        data.append((value & 127) | 128)
        value >>= 7
    return bytes(reversed(data))


def chunk(data):
    return b'MTrk' + struct.pack('>I', len(data)) + data


def midi(arr):
    end = arr['bars'] * 4 * TPB
    tempo = round(60000000 / arr['bpm'])
    conductor = b'\x00\xff\x03\x09Conductor' + b'\x00\xff\x51\x03' + tempo.to_bytes(3, 'big') + b'\x00\xff\x58\x04\x04\x02\x18\x08' + vlq(end) + b'\xff\x2f\x00'
    chunks = [chunk(conductor)]
    for name, channel, program in TRACKS:
        name_bytes = name.encode('ascii')
        out = b'\x00\xff\x03' + vlq(len(name_bytes)) + name_bytes
        if program is not None:
            out += bytes([0, 0xc0 | channel, program])
        actions = []
        for e in arr['events']:
            inst = e['instrument']
            assigned = ('Drum Groove' if inst in ('kick', 'snare', 'rim', 'closed_hat', 'open_hat') else inst.capitalize())
            if assigned != name:
                continue
            on = round(e['beat'] * TPB)
            off = min(end, round((e['beat'] + e['duration_beats']) * TPB))
            actions.extend([(on, 1, bytes([0x90 | channel, e['midi_note'], e['velocity']])),
                            (off, 0, bytes([0x80 | channel, e['midi_note'], 0]))])
        previous = 0
        for tick, _, message in sorted(actions, key=lambda x: (x[0], x[1], x[2])):
            out += vlq(tick-previous) + message
            previous = tick
        out += vlq(end-previous) + b'\xff\x2f\x00'
        chunks.append(chunk(out))
    return b'MThd' + struct.pack('>IHHH', 6, 1, len(chunks), TPB) + b''.join(chunks)


def main():
    for style in STYLES:
        folder = ROOT / style
        folder.mkdir(parents=True, exist_ok=True)
        for bars in (4, 8):
            for bpm in (60, 65, 70, 75):
                arr = compose(style, bars, bpm)
                stem = folder / ('%dbar_%dbpm' % (bars, bpm))
                stem.with_suffix('.json').write_text(json.dumps(arr, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
                stem.with_suffix('.mid').write_bytes(midi(arr))


if __name__ == '__main__':
    main()
