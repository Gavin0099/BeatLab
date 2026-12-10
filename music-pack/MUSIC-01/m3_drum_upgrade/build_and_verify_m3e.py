#!/usr/bin/env python3
"""Build and verify the offline M3E listening gate; run with Python 3.9+."""
import array
import hashlib
import json
import math
import os
from pathlib import Path
import random
import shutil
import subprocess
import sys
import tempfile
import time
import wave

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[2]
STYLES = ('forest_march', 'dino_rock', 'jungle_carnival')
N = 768000
SOURCE = REPO / 'BeatLab/Audio/DrummerBackingTrack.swift'
COMMIT = '1e73067301162672a532e67ab5f5706240975325'
BLOB = '1700d4295f3af83b5cc00b4b89ff0f860bf56b5b'
FILES = ('00_base.wav', '01_xylophone.wav', '02_maracas.wav', '03_tambourine.wav', '04_ukulele.wav')

HELPER = r'''import Foundation
let out = URL(fileURLWithPath: CommandLine.arguments[1])
guard let band = DrummerBackingTrack.bandStems(sampleRate: 48000), let concert = DrummerBackingTrack.concertSamples(sampleRate: 48000) else { fatalError("baseline unavailable") }
let all = band.mix(mask: 15)
guard all.count == 768000, concert.count == all.count else { fatalError("length") }
for i in all.indices { guard all[i].isFinite, concert[i].isFinite, all[i].bitPattern == concert[i].bitPattern else { fatalError("concert mismatch") } }
for mask in 0..<16 {
 let values = band.mix(mask: UInt8(mask))
 guard values.count == 768000, values.allSatisfy({ $0.isFinite }) else { fatalError("mask invalid") }
 var data = Data(capacity: values.count * 4)
 for value in values { var bits = value.bitPattern.littleEndian; withUnsafeBytes(of: &bits) { data.append(contentsOf: $0) } }
 try data.write(to: out.appendingPathComponent("mask\(mask).f32"))
}
for rate in [Double.nan, Double.infinity, 7999, 192001, 48000.5] { guard DrummerBackingTrack.bandStems(sampleRate: rate) == nil else { fatalError("invalid rate accepted") } }
print("baseline bitwise concert agreement, finite masks, invalid rates: PASS")
'''
# Four fractional phases of a Blackman-windowed sinc, including zero padding at both boundaries.
PEAK = r'''import Foundation
let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
guard data.count % 2 == 0 else { fatalError("bad PCM") }
var x = [Double](repeating: 0, count: data.count / 2)
for i in x.indices { let u = UInt16(data[2*i]) | (UInt16(data[2*i+1]) << 8); x[i] = Double(Int16(bitPattern:u)) / 32768 }
let radius = 16
var peak = 0.0
for phase in 0..<4 {
 let frac = Double(phase) / 4
 var weights = [Double]()
 for k in (-radius+1)...radius {
  let t = Double(k) - frac
  let sinc = abs(t) < 1e-14 ? 1 : sin(.pi*t)/(.pi*t)
  let w = abs(t) >= Double(radius) ? 0 : 0.42 + 0.5*cos(.pi*t/Double(radius)) + 0.08*cos(2 * .pi*t/Double(radius))
  weights.append(sinc*w)
 }
 let norm = weights.reduce(0,+); weights = weights.map { $0/norm }
 for i in -radius..<(x.count + radius) {
  var v = 0.0
  for k in (-radius+1)...radius { let j = i+k; if j >= 0 && j < x.count { v += x[j]*weights[k+radius-1] } }
  peak = max(peak, abs(v))
 }
}
print(String(format:"%.17g",peak + 1e-12))
'''

def run(args, **kw):
    return subprocess.run([str(x) for x in args], check=True, text=True, capture_output=True, **kw)

def sha(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        for block in iter(lambda: f.read(1024 * 1024), b''): h.update(block)
    return h.hexdigest()

def db(v): return 20 * math.log10(v) if v else -999.0

def read_wav(path, frames):
    with wave.open(str(path), 'rb') as w:
        if (w.getnchannels(), w.getsampwidth(), w.getframerate(), w.getcomptype(), w.getnframes()) != (1, 2, 48000, 'NONE', frames):
            raise ValueError('invalid PCM format or frame count: ' + str(path))
        raw = w.readframes(frames)
    a = array.array('h'); a.frombytes(raw)
    if sys.byteorder != 'little': a.byteswap()
    return a

def write_wav(path, samples):
    a = array.array('h', samples)
    if sys.byteorder != 'little': a.byteswap()
    with wave.open(str(path), 'wb') as w:
        w.setparams((1, 2, 48000, len(a), 'NONE', 'not compressed')); w.writeframes(a.tobytes())

def wav_raw(path, dest):
    with wave.open(str(path), 'rb') as w: dest.write_bytes(w.readframes(w.getnframes()))

def float_mask(path):
    a = array.array('f'); a.frombytes(path.read_bytes())
    if sys.byteorder != 'little': a.byteswap()
    if len(a) != N or not all(math.isfinite(x) for x in a): raise ValueError('invalid baseline float samples')
    return a

def metrics(samples, scale):
    peak = max(abs(x) for x in samples) / scale
    rms = math.sqrt(sum(float(x)*x for x in samples) / len(samples)) / scale
    edge = abs(samples[0] - samples[-1]) / scale
    return {'sample_peak_dbfs': db(peak), 'rms_dbfs': db(rms), 'edge_difference_dbfs': db(edge)}

def verify_metrics(m):
    if m['sample_peak_dbfs'] > -0.5 + 1e-9 or m['edge_difference_dbfs'] > -60 + 1e-9: raise ValueError('mask peak or edge gate failed')

def chip():
    s = subprocess.run(['sysctl', '-n', 'machdep.cpu.brand_string'], text=True, capture_output=True)
    if s.returncode == 0 and s.stdout.strip(): return s.stdout.strip()
    s = run(['system_profiler', 'SPHardwareDataType']).stdout
    for line in s.splitlines():
        if line.strip().startswith('Chip:'): return line.split(':', 1)[1].strip()
    return 'UNKNOWN'

def normalize(samples, scale):
    """Apply a constant gain when possible; otherwise a linked lookahead envelope."""
    raw = [float(x) / scale for x in samples]
    target = 10 ** (-18 / 20)
    rms = math.sqrt(sum(x*x for x in raw) / len(raw))
    gain = target / rms
    ceiling = 10 ** (-1.7 / 20)
    if max(abs(x) for x in raw) * gain <= ceiling:
        return [round(x * gain * 32768) for x in raw], False
    def trial(g):
        env = [min(1.0, ceiling / (abs(x)*g)) if x else 1.0 for x in raw]
        # Linear gain slew with 3 ms lookahead and 35 ms release.
        rise = 1 / (0.003 * 48000)
        for i in range(len(env)-2, -1, -1): env[i] = min(env[i], env[i+1] + rise)
        release = 1 / (0.035 * 48000)
        for i in range(1, len(env)): env[i] = min(env[i], env[i-1] + release)
        out = [x*g*e for x,e in zip(raw, env)]
        return out, math.sqrt(sum(x*x for x in out) / len(out))
    low, high = gain, gain * 2
    out, measured = trial(high)
    while measured < target:
        high *= 2
        if high > gain * 128: raise ValueError('normalization infeasible')
        out, measured = trial(high)
    for _ in range(12):
        mid = (low + high) / 2
        out, measured = trial(mid)
        if measured < target: low = mid
        else: high = mid
    out, measured = trial((low + high) / 2)
    return [round(x * 32768) for x in out], True

def main():
    # Invalidate old success artifacts immediately, including on a failed rerun.
    blind = ROOT / 'blind_gate'; blind.mkdir(exist_ok=True)
    for i in range(1, 5): (blind / ('M3E_Track_%02d.wav' % i)).unlink(missing_ok=True)
    for name in ('m3e_verification_report.json', 'SEALED_ANSWER_KEY.json'):
        (blind / name).unlink(missing_ok=True)
    (ROOT / 'manifest.json').unlink(missing_ok=True)
    if run(['git', 'hash-object', SOURCE], cwd=REPO).stdout.strip() != BLOB: raise ValueError('working tree baseline source blob mismatch')
    if run(['git', 'rev-parse', COMMIT + ':BeatLab/Audio/DrummerBackingTrack.swift'], cwd=REPO).stdout.strip() != BLOB: raise ValueError('release baseline blob mismatch')
    machine = chip()
    if 'Apple M4' not in machine: raise ValueError('required Apple M4 hardware not observed: ' + machine)
    with tempfile.TemporaryDirectory(prefix='.m3e-', dir=ROOT) as temp:
        tmp = Path(temp); cache = tmp / 'module-cache'; cache.mkdir()
        (tmp / 'main.swift').write_text(HELPER)
        run(['swiftc', '-O', '-module-cache-path', cache, SOURCE, tmp/'main.swift', '-o', tmp/'baseline'])
        baseline_log = run([tmp/'baseline', tmp]).stdout.strip()
        (tmp / 'peak.swift').write_text(PEAK)
        run(['swiftc', '-O', '-module-cache-path', cache, tmp/'peak.swift', '-o', tmp/'peak'])
        # Source names are fixed contracts of this package.
        run([sys.executable, '-B', ROOT/'compose_drum_first_styles.py'])
        for style in STYLES:
            for bars in (4, 8):
                for bpm in (60, 65, 70, 75):
                    prefix = ROOT/'arrangements'/style/f'{bars}bar_{bpm}bpm'
                    data = prefix.with_suffix('.mid').read_bytes()
                    if len(data) < 14 or data[:8] != b'MThd\x00\x00\x00\x06' or data[8:10] != b'\x00\x01': raise ValueError('invalid MIDI type-1 header')
                    a = json.loads(prefix.with_suffix('.json').read_text())
                    if (a['style_id'], a['bars'], a['bpm'], a['sample_rate'], a['beats_per_bar'], a['coda']['beats']) != (style, bars, bpm, 48000, 4, 2): raise ValueError('invalid arrangement metadata')
        run(['swiftc', '-O', '-module-cache-path', cache, ROOT/'DrumFirstSynth.swift', '-o', tmp/'synth'])
        # Reject malformed inputs before any audio is written.
        fixture = json.loads((ROOT/'arrangements'/STYLES[0]/'4bar_60bpm.json').read_text())
        negatives = []
        for field, bad in [('bpm', 59), ('bars', 0), ('sample_rate', 44100), ('beats_per_bar', 3)]:
            case = dict(fixture); case[field] = bad
            (tmp/'invalid.json').write_text(json.dumps(case))
            result = subprocess.run([str(tmp/'synth'), str(tmp/'invalid.json'), str(tmp/'invalid-out')], capture_output=True)
            if result.returncode == 0 or (tmp/'invalid-out').exists(): raise ValueError('invalid arrangement accepted: ' + field)
            negatives.append(field)
        render_results = {}; candidates = []
        for style in STYLES:
            out = tmp/'renders'/style; out.mkdir(parents=True, exist_ok=True)
            start = time.monotonic()
            result = run([tmp/'synth', ROOT/'arrangements'/style/'4bar_60bpm.json', out])
            elapsed = time.monotonic() - start
            render_results[style] = {'seconds': elapsed, 'synth_stats': json.loads(result.stdout)}
            stems = [read_wav(out/f, N) for f in FILES]
            full = read_wav(out/'mix_4of4.wav', N)
            coda = read_wav(out/'coda_4of4.wav', 96000)
            for samples in stems + [full, coda]:
                if not any(samples): raise ValueError('silent stem, mix or coda')
                if max(abs(x) for x in samples) / 32768 > 10**(-0.5/20): raise ValueError('stem, mix or coda peak failure')
            max_error = max(abs(int(full[i]) - sum(int(s[i]) for s in stems)) for i in range(N))
            if max_error > 3: raise ValueError('stem sum quantization disagreement')
            masks = []
            for mask in range(16):
                vals = [int(stems[0][i]) + sum(int(stems[j+1][i]) for j in range(4) if mask & (1 << j)) for i in range(N)]
                m = metrics(vals, 32768); verify_metrics(m); masks.append(m)
            candidates.append((style, full, masks, max_error))
        baseline_masks = []
        for mask in range(16):
            a = float_mask(tmp/('mask%d.f32' % mask)); m = metrics(a, 1); verify_metrics(m); baseline_masks.append(m)
        raw_sha = sha(tmp/'mask15.f32')
        candidates.append(('baseline', float_mask(tmp/'mask15.f32'), baseline_masks, None))
        order = list(range(4)); seed = 20261211; random.Random(seed).shuffle(order)
        sealed = {'seed': seed, 'track_to_candidate': {str(i+1): candidates[idx][0] for i, idx in enumerate(order)}}
        tracks = []; limited_count = 0
        for i, idx in enumerate(order):
            _, samples, _, _ = candidates[idx]
            scale = 1 if idx == 3 else 32768
            pcm, limited = normalize(samples, scale)
            limited_count += int(limited)
            if min(pcm) < -32768 or max(pcm) > 32767: raise ValueError('normalization clips')
            path = tmp/('M3E_Track_%02d.wav' % (i+1)); write_wav(path, pcm)
            ondisk = read_wav(path, N); m = metrics(ondisk, 32768)
            wav_raw(path, tmp/'peak.pcm')
            true_peak = float(run([tmp/'peak', tmp/'peak.pcm']).stdout.strip())
            m['true_peak_dbtp'] = db(true_peak); m['sha256'] = sha(path)
            if abs(m['rms_dbfs'] + 18) > 0.05 or m['true_peak_dbtp'] > -1 or m['edge_difference_dbfs'] > -60: raise ValueError('blind track gate failed')
            tracks.append(m)
        report = {'status': 'PASS', 'hardware_chip': machine, 'frames_per_loop': N, 'sample_rate': 48000,
                  'renders': render_results, 'rejected_invalid_parameters': negatives, 'style_masks': {c[0]: c[2] for c in candidates[:3]},
                  'baseline_masks': baseline_masks, 'max_stem_sum_error_lsb': {c[0]: c[3] for c in candidates[:3]},
                  'baseline': {'release_commit': COMMIT, 'source_blob': BLOB, 'working_tree_blob_verified': True,
                               'raw_full_mask_float32_le_sha256': raw_sha, 'helper_result': baseline_log,
                               'note': 'Compiled from source; not extracted from an iOS binary.'},
                  'blind_metrics_in_track_order': tracks, 'normalization': {'target_rms_dbfs': -18, 'method': 'constant gain where sample peak permits; otherwise 3 ms lookahead / 35 ms release gain envelope at -1.7 dBFS sample ceiling', 'limited_track_count': limited_count}, 'true_peak_method': '4x Blackman-windowed sinc, radius 16, zero-padded boundaries, 1e-12 guard'}
        for style in STYLES:
            dest = ROOT/'renders'/style; dest.mkdir(parents=True, exist_ok=True)
            for filename in FILES + ('mix_4of4.wav', 'coda_4of4.wav'):
                shutil.copyfile(tmp/'renders'/style/filename, dest/filename)
        for i in range(1, 5): shutil.copyfile(tmp/('M3E_Track_%02d.wav' % i), blind/('M3E_Track_%02d.wav' % i))
        (blind/'SEALED_ANSWER_KEY.json').write_text(json.dumps(sealed, indent=2)+'\n')
        (blind/'m3e_verification_report.json').write_text(json.dumps(report, indent=2, allow_nan=False)+'\n')
        manifest = {'status':'PASS', 'sample_rate':48000, 'styles':list(STYLES), 'bars':[4,8], 'bpms':[60,65,70,75],
                    'arrangements': [f'arrangements/{style}/{bars}bar_{bpm}bpm.{ext}' for style in STYLES for bars in (4,8) for bpm in (60,65,70,75) for ext in ('mid','json')],
                    'renders': [f'renders/{style}/{filename}' for style in STYLES for filename in FILES + ('mix_4of4.wav','coda_4of4.wav')],
                    'report':'blind_gate/m3e_verification_report.json', 'blind_tracks':['blind_gate/M3E_Track_%02d.wav' % i for i in range(1,5)], 'sealed_key':'blind_gate/SEALED_ANSWER_KEY.json'}
        (ROOT/'manifest.json').write_text(json.dumps(manifest, indent=2)+'\n')
    print('M3E verification PASS; blind identity withheld.')

if __name__ == '__main__':
    try: main()
    except Exception as exc:
        print('M3E verification FAILED: ' + str(exc), file=sys.stderr)
        sys.exit(1)
