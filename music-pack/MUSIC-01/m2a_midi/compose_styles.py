#!/usr/bin/env python3
"""Deterministic original MUSIC-01 arrangements; Python 3 standard library only."""
import hashlib
import json
import math
import struct
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent
CONTRACT = ROOT.parent / 'contract.json'
ROLES = ['base', 'triceratops_xylophone', 'pterodactyl_maracas',
         'ankylosaurus_tambourine', 'brachiosaurus_ukulele']
# Eight individual phrases: offsets are in beats, notes are concert MIDI pitches.
STYLES = {
 'forest_carnival': dict(title='原創森林嘉年華', seed=101, tonic=60,
  chords=[[60,64,67],[57,60,64],[53,57,60],[55,59,62],
          [52,55,59],[57,60,64],[53,57,60],[55,59,62,65]],
  melody=[[(0,72),(.5,76),(1,79),(2,76),(2.5,74),(3,72)],
          [(0,72),(.5,76),(1,81),(2,79),(2.5,76),(3,74)],
          [(0,77),(.5,77),(1,76),(1.5,72),(2.5,74),(3,76)],
          [(0,79),(.5,74),(1,71),(2,74),(2.5,76),(3,79)],
          [(0,76),(.75,79),(1.5,83),(2.5,79),(3,76)],
          [(0,81),(.5,79),(1,76),(2,72),(2.5,76),(3,81)],
          [(0,77),(.5,76),(1,72),(2,74),(2.5,76),(3,77)],
          [(0,79),(.5,77),(1,74),(2,71),(2.5,74),(3,79)] ]),
 'tropical_adventure': dict(title='原創熱帶探險', seed=202, tonic=67,
  chords=[[55,59,62],[52,55,59],[48,52,55],[50,54,57],
          [55,59,62],[48,52,55],[45,48,52],[50,54,57,60]],
  melody=[[(.5,79),(1.25,83),(2,86),(2.75,83),(3.5,81)],
          [(.5,79),(1.25,83),(2,88),(2.75,86),(3.5,83)],
          [(.5,84),(1.25,79),(2,76),(2.75,79),(3.5,81)],
          [(.5,78),(1.25,81),(2,86),(2.75,81),(3.5,78)],
          [(.5,86),(1.25,83),(2,79),(2.75,83),(3.5,86)],
          [(.5,84),(1.25,88),(2,84),(2.75,79),(3.5,76)],
          [(.5,81),(1.25,84),(2,88),(2.75,84),(3.5,81)],
          [(.5,78),(1.25,81),(2,84),(2.75,86),(3.5,78)]]),
 'light_rock': dict(title='原創輕搖滾', seed=303, tonic=60,
  chords=[[60,64,67],[55,59,62],[57,60,64],[53,57,60],
          [60,64,67],[55,59,62],[53,57,60],[55,59,62]],
  melody=[[(0,76),(.5,76),(1.5,79),(2,72),(3,74),(3.5,76)],
          [(0,74),(.5,74),(1.5,79),(2,71),(3,74),(3.5,79)],
          [(0,76),(.5,76),(1.5,81),(2,72),(3,76),(3.5,79)],
          [(0,77),(.5,76),(1,72),(1.5,74),(2,76),(2.5,77),(3,79),(3.5,81)],
          [(0,76),(.5,76),(1.5,79),(2,84),(3,79),(3.5,76)],
          [(0,74),(.5,74),(1.5,79),(2,83),(3,79),(3.5,74)],
          [(0,77),(.5,77),(1.5,81),(2,84),(3,81),(3.5,77)],
          [(0,79),(.5,77),(1,74),(1.5,71),(2,74),(2.5,77),(3,79),(3.5,71)]]),
}


def add(out, role, beat, duration, note, velocity, articulation='normal'):
    out.append(dict(role=role, beat=float(beat), duration_beats=float(duration),
                    midi_note=int(note), velocity=round(velocity, 3), articulation=articulation))


def compose(style, spec):
    ev, coda = [], []
    for bar, chord in enumerate(spec['chords']):
        start = bar * 4
        dynamic = [0, .035, -.025, .045, .02, -.015, .03, .07][bar]
        for pos, note in spec['melody'][bar]:
            add(ev, ROLES[1], start+pos, .34 if style != 'tropical_adventure' else .42,
                note, .72+dynamic+(0.05 if pos == 0 else 0))
        root = chord[0] - 24 if chord[0] >= 48 else chord[0] - 12
        # Bass uses sparse roots, fifths, and selective connecting tones.
        bass_patterns = {
          'forest_carnival': [(0,root),(1.5,root+7),(2.5,root+12),(3.5,root+7)],
          'tropical_adventure': [(0,root),(1.5,root+7),(2.5,root),(3.5,root+7)],
          'light_rock': [(0,root),(1.5,root+7),(2,root+12),(3.5,root+7)]}
        for pos,note in bass_patterns[style]:
            add(ev, ROLES[0], start+pos, .37, note, .58+dynamic)
        if style == 'forest_carnival':
            shakes = [0.5,1.5,2.5,3.5] + ([3.75] if bar in (1,3,5,7) else [])
            tamb = [(1,64),(3,64)] + ([(3.75,62)] if bar in (1,3,7) else [])
            strums = [(0,'strum_down'),(1.5,'strum_up'),(2,'strum_down'),(3.5,'strum_up')]
        elif style == 'tropical_adventure':
            shakes = [.25,.5,1.25,1.5,2.25,2.5,3.25,3.5]
            tamb = [(.5,62),(1.5,64),(2.5,62),(3.5,64)]
            strums = [(.5,'strum_up'),(1,'strum_down'),(1.5,'strum_up'),(2.5,'strum_up'),(3,'strum_down'),(3.5,'strum_up')]
        else:
            shakes = [x/2 for x in range(8)]
            tamb = [(1,64),(3,64)] + ([(3.5,62),(3.75,64)] if bar in (3,7) else [])
            strums = [(0,'strum_down'),(.5,'strum_up'),(1.5,'strum_up'),(2,'strum_down'),(2.5,'strum_up'),(3.5,'strum_up')]
        for i,pos in enumerate(shakes):
            add(ev, ROLES[2], start+pos, .11, 60 if i%2 == 0 else 62, .38+dynamic+(i%2)*.06)
        for pos,note in tamb:
            add(ev, ROLES[3], start+pos, .15, note, (.65 if note == 64 else .42)+dynamic,
                'accent' if note == 64 else 'normal')
        for pos,art in strums:
            # Simultaneous chord tones let the renderer apply its own strum model.
            for note in chord[:3]:
                add(ev, ROLES[4], start+pos, .36, note, (.48 if art == 'strum_down' else .37)+dynamic, art)
    tonic = spec['tonic']
    # Dominant pickup in bar eight resolves here; tonic sustains exactly to coda end.
    for role,note,vel in [(ROLES[0],tonic-24,.65),(ROLES[1],tonic+12,.82),
                          (ROLES[2],60,.48),(ROLES[3],64,.68)]:
        add(coda, role, 0, 2 if role in ROLES[:2] else .25, note, vel, 'accent')
    for note in [tonic, tonic+4, tonic+7]:
        add(coda, ROLES[4], 0, 2, note, .62, 'strum_down')
    return dict(style_id=style, title_zh=spec['title'], seed=spec['seed'], bpm=60,
                bars=8, beats_per_bar=4, events=ev, coda_events=coda)


def vlq(value):
    assert value >= 0
    data = [value & 127]
    value >>= 7
    while value:
        data.insert(0, (value & 127) | 128)
        value >>= 7
    return bytes(data)


def midi(arr, bpm):
    tracks = []
    programs = [32, 13, 115, 112, 24]  # GM acoustic bass, xylophone, woodblock, bell, nylon guitar
    for channel, role in enumerate(ROLES):
        name = role.encode('ascii')
        entries = [(0, 0, b'\xff\x03'+vlq(len(name))+name),
                   (0, 1, bytes([0xc0+channel, programs[channel]]))]
        if channel == 0:
            us = round(60000000/bpm)
            entries.append((0, 0, b'\xff\x51\x03'+us.to_bytes(3,'big')))
            entries.append((0, 0, b'\xff\x58\x04\x04\x02\x18\x08'))
        for offset, key in [(0, 'events'),(32, 'coda_events')]:
            for event in arr[key]:
                if event['role'] != role:
                    continue
                on = round((event['beat']+offset)*480)
                off = round((event['beat']+offset+event['duration_beats'])*480)
                note = event['midi_note']
                velocity = max(1, min(127, round(event['velocity']*127)))
                entries.extend([(on, 3, bytes([0x90+channel,note,velocity])),
                                (off, 2, bytes([0x80+channel,note,0]))])
        entries.sort(key=lambda x: (x[0], x[1]))
        body, last = bytearray(), 0
        for tick, _, payload in entries:
            body += vlq(tick-last)+payload
            last = tick
        body += vlq(34*480-last)+b'\xff\x2f\x00'
        tracks.append(b'MTrk'+struct.pack('>I',len(body))+body)
    return b'MThd'+struct.pack('>IHHH',6,1,5,480)+b''.join(tracks)


def validate_arrangement(arr, contract):
    assert set(arr) == set(contract['arrangement_json_schema']['fields'])
    assert arr['style_id'] in STYLES and isinstance(arr['seed'],int)
    assert isinstance(arr['title_zh'],str) and (arr['bpm'],arr['bars'],arr['beats_per_bar']) == (60,8,4)
    fields = set(contract['arrangement_json_schema']['fields']['events'][0])
    for key,limit in [('events',32),('coda_events',2)]:
        assert {e['role'] for e in arr[key]} == set(ROLES)
        for e in arr[key]:
            assert set(e)==fields and e['role'] in ROLES
            assert all(isinstance(e[k],(int,float)) and not isinstance(e[k],bool) and math.isfinite(e[k]) for k in ('beat','duration_beats','velocity'))
            assert 0 <= e['beat'] < limit and 0 < e['duration_beats'] <= limit-e['beat']
            assert isinstance(e['midi_note'],int) and not isinstance(e['midi_note'],bool) and 24 <= e['midi_note'] <= 108
            assert 0 < e['velocity'] <= 1 and e['articulation'] in ('normal','accent','strum_down','strum_up','roll')


def validate_midi(data):
    assert data[:4] == b'MThd' and struct.unpack('>IHHH',data[4:14]) == (6,1,5,480)
    pos = 14
    for _ in ROLES:
        assert data[pos:pos+4] == b'MTrk'
        length = struct.unpack('>I',data[pos+4:pos+8])[0]
        pos += 8
        assert length >= 4 and pos+length <= len(data) and data[pos+length-3:pos+length] == b'\xff\x2f\x00'
        pos += length
    assert pos == len(data)


def main():
    contract = json.loads(CONTRACT.read_text(encoding='utf-8'))
    assert [r['id'] for r in contract['roles']] == ROLES
    manifest = {'contract_version':contract['contract_version'], 'generator': {'file': 'compose_styles.py', 'sha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest()}, 'styles':{}}
    for style,spec in STYLES.items():
        directory = ROOT/style
        directory.mkdir(parents=True,exist_ok=True)
        arr = compose(style,spec)
        validate_arrangement(arr,contract)
        paths = [directory/'arrangement.json']
        paths[0].write_text(json.dumps(arr,ensure_ascii=False,indent=2,allow_nan=False)+'\n',encoding='utf-8')
        for bpm in (60,80,96,112):
            path = directory/f'{style}_{bpm}bpm.mid'
            path.write_bytes(midi(arr,bpm))
            validate_midi(path.read_bytes())
            paths.append(path)
        # Validate the serialized document, not only the in-memory object.
        validate_arrangement(json.loads(paths[0].read_text(encoding='utf-8')),contract)
        counts = {role:sum(e['role']==role for e in arr['events']) for role in ROLES}
        coda_counts = {role:sum(e['role']==role for e in arr['coda_events']) for role in ROLES}
        manifest['styles'][style] = {'seed':spec['seed'], 'event_counts':counts, 'coda_event_counts':coda_counts,
            'files':{str(p.relative_to(ROOT)):hashlib.sha256(p.read_bytes()).hexdigest() for p in paths}}
        print(f'{style}: events={sum(counts.values())}, coda={sum(coda_counts.values())}, roles={counts}; 4 MIDI files validated')
    (ROOT/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print('Validated 3 arrangements and 12 MIDI files; manifest SHA-256 checksums written.')

if __name__ == '__main__':
    main()
