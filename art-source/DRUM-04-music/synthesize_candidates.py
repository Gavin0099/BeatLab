#!/usr/bin/env python3
"""Deterministic procedural score and 48 kHz mono PCM renderer; no samples."""
import math
import wave
import struct
import json
import pathlib
import hashlib

ROOT = pathlib.Path(__file__).resolve().parent
RATE = 48000
N = RATE * 16
TAU = 2 * math.pi
# MIDI pitches, one event per beat; melody rests use None.
MELODY = [[72, 76, 79, 76], [69, 72, 76, 72],
          [69, 72, 77, 76], [74, 71, 67, 72]]
CHORDS = [[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62, 65]]
BASS = [36, 33, 29, 31]


def freq(midi):
    return 440 * 2 ** ((midi - 69) / 12)


def note(dst, start, duration, pitch, gain, voice):
    f = freq(pitch)
    count = min(int(duration * RATE), N - int(start * RATE))
    offset = int(start * RATE)
    for j in range(count):
        t = j / RATE
        attack = min(1.0, t / (0.035 if voice == 'pad' else 0.012))
        release = min(1.0, (count - 1 - j) / (RATE * (0.12 if voice == 'pad' else 0.04)))
        if voice == 'wood':
            x = math.sin(TAU*f*t)*math.exp(-3*t) + 0.22*math.sin(TAU*3*f*t)*math.exp(-8*t) + 0.13*math.sin(TAU*4*f*t)*math.exp(-12*t)
        elif voice == 'bell':
            x = math.sin(TAU*f*t)*math.exp(-2.4*t) + 0.28*math.sin(TAU*3*f*t)*math.exp(-5*t)
        elif voice == 'bass':
            x = (math.sin(TAU*f*t) + 0.18*math.sin(TAU*2*f*t)*math.exp(-5*t))*math.exp(-2.5*t)
        else:
            x = (math.sin(TAU*f*t) + 0.12*math.sin(TAU*2*f*t))*0.8
        dst[offset+j] += gain * attack * release * x


def pulse(dst, start, gain, seed):
    # Deterministic integer noise with a soft, short brushed envelope.
    state = seed
    offset = int(start * RATE)
    for j in range(min(int(.045*RATE), N-offset)):
        state = (1664525*state + 1013904223) & 0xffffffff
        noise = (state / 2147483648.0) - 1
        t = j/RATE
        dst[offset+j] += gain * noise * min(1, t/.003) * math.exp(-t*110)


def render(style):
    tracks = [[0.0]*N for _ in range(4)]
    melody, bass, chords, groove = tracks
    for bar in range(4):
        for beat in range(4):
            p = MELODY[bar][beat]
            if style == 'c':
                p = CHORDS[bar][beat % len(CHORDS[bar])] + 24
            note(melody, 4*bar+beat, .88, p, .095 if style == 'a' else .085, 'wood' if style == 'a' else 'bell')
            if style == 'b' or beat in (0, 2):
                note(bass, 4*bar+beat, .85, BASS[bar] + (7 if style == 'b' and beat % 2 else 0), .065, 'bass')
            if style == 'a' and bar == 3 and beat == 3:
                note(bass, 15, .8, BASS[bar]+7, .045, 'bass')
        for pitch in CHORDS[bar][:3]:
            note(chords, 4*bar, 3.95, pitch+12, .018 if style != 'c' else .025, 'pad')
        if style != 'c':
            for eighth in range(8):
                pulse(groove, 4*bar+eighth*.5, (.018 if style == 'a' else .026)*(1 if eighth % 2 == 0 else .6), 1000+bar*8+eighth)
    return tracks


def pcm(samples):
    # Taper both ends and the 4 s demo boundary; it makes the intro byte-identical.
    result = []
    taper = 240
    for i, value in enumerate(samples):
        edge = min(1.0, i/taper, (len(samples)-1-i)/taper)
        if len(samples) == N and i < 4*RATE:
            edge = min(edge, (4*RATE-1-i)/taper)
        result.append(int(round(value * max(0, edge) * 32767)))
    # Exact integer zero DC without changing boundary samples or exceeding peak.
    delta = sum(result)
    direction = -1 if delta > 0 else 1
    remaining = abs(delta)
    i = taper
    while remaining:
        if result[i] != 0 and (result[i] > 0) == (delta > 0):
            result[i] += direction
            remaining -= 1
        i += 1
        if i >= len(result)-taper:
            i = taper
    return result


def write(name, values):
    path = ROOT / name
    data = struct.pack('<%dh' % len(values), *values)
    with wave.open(str(path), 'wb') as wav:
        wav.setparams((1, 2, RATE, len(values), 'NONE', 'not compressed'))
        wav.writeframes(data)
    peak = max(abs(v) for v in values)/32768
    rms = math.sqrt(sum(v*v for v in values)/len(values))/32768
    assert peak < 10**(-1/20) and peak <= .19 and sum(values) == 0
    assert values[0] == values[-1] == 0
    return {'path': name, 'sample_rate_hz': RATE, 'channels': 1, 'bits_per_sample': 16,
            'duration_seconds': len(values)/RATE, 'frames': len(values),
            'peak': peak, 'rms': rms, 'dc_offset': sum(values)/len(values)/32768,
            'loop_boundary_amplitude': [values[0]/32768, values[-1]/32768],
            'sha256': hashlib.sha256(path.read_bytes()).hexdigest()}


def main():
    records = []
    for style, name in [('a', 'candidate_a_forest_xylophone.wav'), ('b', 'candidate_b_dino_parade.wav'), ('c', 'candidate_c_starlight_concert.wav')]:
        tracks = render(style)
        # Common gain ensures all outputs fit the in-app bed without normalization.
        mix = [sum(row)*.65 for row in zip(*tracks)]
        values = pcm(mix)
        records.append(write(name, values))
        if style == 'a':
            for label, track in zip(('melody', 'bass', 'chords', 'groove'), tracks):
                records.append(write('stems/candidate_a_'+label+'.wav', pcm([x*.65 for x in track])))
            # Correct DC independently by balancing the first bar in the full mix too.
            intro = values[:4*RATE]
            # Ensure exact demo zero DC while preserving identical samples in full track.
            d = sum(intro)
            direction = -1 if d > 0 else 1
            i = 240
            while d:
                if intro[i] != 0 and (intro[i] > 0) == (d > 0):
                    intro[i] += direction
                    values[i] += direction
                    d += direction
                i += 1
                if i >= 4*RATE-240:
                    i = 240
            # Balance full track in later bars only.
            d = sum(values)
            direction = -1 if d > 0 else 1
            i = 4*RATE+240
            while d:
                if values[i] != 0 and (values[i] > 0) == (d > 0):
                    values[i] += direction
                    d += direction
                i += 1
                if i >= N-240:
                    i = 4*RATE+240
            records[0] = write(name, values)
            records.append(write('candidate_a_demo_1bar.wav', intro))
    manifest = {'generator': 'art-source/DRUM-04-music/synthesize_candidates.py',
                'provenance': 'Original procedural mathematical synthesis; no third-party samples or AI music APIs.',
                'files': records}
    (ROOT/'PROVENANCE.json').write_text(json.dumps(manifest, indent=2, ensure_ascii=False)+'\n', encoding='utf-8')
    for record in records:
        print(record['path'], record['frames'], 'peak', record['peak'], 'rms', record['rms'], record['sha256'])


if __name__ == '__main__':
    main()
