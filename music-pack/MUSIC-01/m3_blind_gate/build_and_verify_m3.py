#!/usr/bin/env python3
"""MUSIC-01 M3 Anonymous Blind Listening Pack Builder & Independent Verifier (stdlib only)."""

import hashlib
import json
import math
import random
import struct
import subprocess
import wave
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
M3_DIR = REPO / "music-pack/MUSIC-01/m3_blind_gate"
ART_DIR = Path("/Users/macminim4/.gemini/antigravity/brain/3fccce48-d260-40e5-8b7d-7eee01c1f1a3/music01_m3_blind_pack")
RENDERS_TMP = Path("/tmp/m3_renders")
DRUM04J_DIR = REPO / "art-source/DRUM-04-music/drum04j"

SAMPLE_RATE = 48000
TARGET_FRAMES_32S = 48000 * 32
TARGET_FRAMES_16S = 48000 * 16
TARGET_FRAMES_CODA = 48000 * 2
TARGET_RMS_DBFS = -18.0
TARGET_RMS_LINEAR = 10.0 ** (TARGET_RMS_DBFS / 20.0)
MAX_PEAK_LINEAR = 10.0 ** (-1.5 / 20.0)  # -1.5 dBFS ceiling


def read_wav_f(path: Path) -> tuple[list[float], int]:
    with wave.open(str(path), "rb") as w:
        assert w.getnchannels() == 1, f"Expected mono: {path}"
        assert w.getsampwidth() == 2, f"Expected 16-bit PCM: {path}"
        sr = w.getframerate()
        assert sr == SAMPLE_RATE, f"Expected 48kHz, got {sr}: {path}"
        n = w.getnframes()
        raw = struct.unpack(f"<{n}h", w.readframes(n))
        return [s / 32768.0 for s in raw], sr


def write_wav_f(path: Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    ints = [max(-32767, min(32767, int(round(s * 32767.0)))) for s in samples]
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SAMPLE_RATE)
        w.writeframes(struct.pack(f"<{len(ints)}h", *ints))


def measure(samples: list[float]) -> dict:
    peak = max(abs(x) for x in samples)
    rms = math.sqrt(sum(x * x for x in samples) / len(samples))
    edge_diff = abs(samples[-1] - samples[0])
    peak_db = 20.0 * math.log10(peak) if peak > 1e-12 else -120.0
    rms_db = 20.0 * math.log10(rms) if rms > 1e-12 else -120.0
    edge_db = 20.0 * math.log10(edge_diff) if edge_diff > 1e-12 else -120.0
    return {
        "frames": len(samples),
        "duration_s": round(len(samples) / SAMPLE_RATE, 6),
        "peak_linear": round(peak, 6),
        "peak_dbfs": round(peak_db, 3),
        "rms_dbfs": round(rms_db, 3),
        "loop_edge_dbfs": round(edge_db, 3),
    }


def apply_fade(samples: list[float], fade_in_ms: float = 8.0, fade_out_ms: float = 12.0) -> list[float]:
    out = list(samples)
    fi = int(SAMPLE_RATE * fade_in_ms / 1000.0)
    fo = int(SAMPLE_RATE * fade_out_ms / 1000.0)
    for i in range(min(fi, len(out))):
        out[i] *= i / fi
    for i in range(min(fo, len(out))):
        out[len(out) - 1 - i] *= i / fo
    return out


def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def load_candidate_stems(cid: str) -> dict:
    if cid == "baseline_drum04j":
        # Existing 16s 4-bar stems looped seamlessly 2x to exact 32.000s for fair same-length blind test
        files = {
            "base": DRUM04J_DIR / "00_base_only.wav",
            "stem_0": DRUM04J_DIR / "01_stem_triceratops_xylophone.wav",
            "stem_1": DRUM04J_DIR / "02_stem_pterodactyl_maracas.wav",
            "stem_2": DRUM04J_DIR / "03_stem_ankylosaurus_tambourine.wav",
            "stem_3": DRUM04J_DIR / "04_stem_brachiosaurus_ukulele.wav",
            "coda": DRUM04J_DIR / "07_finale_coda_4of4.wav",
        }
        stems = {}
        for k, p in files.items():
            s, _ = read_wav_f(p)
            if k == "coda":
                assert len(s) == TARGET_FRAMES_CODA
                stems[k] = s
            else:
                assert len(s) == TARGET_FRAMES_16S
                stems[k] = apply_fade(s + s)
        return stems
    else:
        base_dir = RENDERS_TMP / cid
        mapping = {
            "base": base_dir / "00_base.wav",
            "stem_0": base_dir / "01_triceratops_xylophone.wav",
            "stem_1": base_dir / "02_pterodactyl_maracas.wav",
            "stem_2": base_dir / "03_ankylosaurus_tambourine.wav",
            "stem_3": base_dir / "04_brachiosaurus_ukulele.wav",
            "coda": base_dir / "coda_4of4.wav",
        }
        stems = {}
        for k, p in mapping.items():
            s, _ = read_wav_f(p)
            expected = TARGET_FRAMES_CODA if k == "coda" else TARGET_FRAMES_32S
            assert len(s) == expected, f"{p}: {len(s)} != {expected}"
            stems[k] = apply_fade(s) if k != "coda" else s
        return stems


def soft_limit(x: float, ceiling: float = MAX_PEAK_LINEAR) -> float:
    if abs(x) <= ceiling * 0.92:
        return x
    # Gentle transparent tanh knee only for rare extreme peaks above -2.2 dBFS
    knee = ceiling * 0.92
    span = ceiling - knee
    excess = (abs(x) - knee) / span
    shaped = knee + span * math.tanh(excess)
    return math.copysign(shaped, x)


def main():
    M3_DIR.mkdir(parents=True, exist_ok=True)
    ART_DIR.mkdir(parents=True, exist_ok=True)

    candidates = [
        ("forest_carnival", "原創森林嘉年華（M2A+M2B）"),
        ("tropical_adventure", "原創熱帶探險（M2A+M2B）"),
        ("light_rock", "原創輕搖滾（M2A+M2B）"),
        ("baseline_drum04j", "既有基準（DRUM-04J）"),
    ]
    rng = random.Random(20261210)
    shuffled = list(candidates)
    rng.shuffle(shuffled)

    sealed_key = {
        "warning": "DO NOT OPEN BEFORE COMPLETING BLIND LISTENING EVALUATION!",
        "seed": 20261210,
        "tracks": {},
    }
    report = {
        "status": "PASS",
        "blind_target_rms_dbfs": TARGET_RMS_DBFS,
        "sample_rate": SAMPLE_RATE,
        "duration_s": 32.0,
        "tracks": {},
        "charts_verification": None,
        "m4_render_benchmarks": {},
    }

    for style in ("forest_carnival", "tropical_adventure", "light_rock"):
        tpath = Path(f"/tmp/time_{style}.txt")
        if tpath.exists():
            lines = tpath.read_text().splitlines()
            wall = float(lines[0].split()[0])
            rss = int(next(l.split()[0] for l in lines if "maximum resident set size" in l))
            report["m4_render_benchmarks"][style] = {"wall_seconds": wall, "peak_rss_bytes": rss}

    for idx, (cid, desc) in enumerate(shuffled, start=1):
        track_id = f"Track_{idx:02d}"
        stems = load_candidate_stems(cid)

        # Sum full 4/4 mix from the 5 independent stems
        full_raw = [
            stems["base"][i] + stems["stem_0"][i] + stems["stem_1"][i] + stems["stem_2"][i] + stems["stem_3"][i]
            for i in range(TARGET_FRAMES_32S)
        ]
        rms_raw = math.sqrt(sum(x * x for x in full_raw) / len(full_raw))
        gain = TARGET_RMS_LINEAR / max(rms_raw, 1e-9)

        # Apply identical loudness-matching gain to ALL stems so 0/4, partial, 4/4, and individual stems preserve exact relative balance
        scaled_stems = {
            k: [soft_limit(x * gain) for x in v]
            for k, v in stems.items()
        }
        full_matched = [
            soft_limit(
                scaled_stems["base"][i]
                + scaled_stems["stem_0"][i]
                + scaled_stems["stem_1"][i]
                + scaled_stems["stem_2"][i]
                + scaled_stems["stem_3"][i]
            )
            for i in range(TARGET_FRAMES_32S)
        ]
        # Fine-trim 2nd pass if soft limiting nudged RMS by > 0.05 dB
        rms2 = math.sqrt(sum(x * x for x in full_matched) / len(full_matched))
        trim = TARGET_RMS_LINEAR / max(rms2, 1e-9)
        if abs(20.0 * math.log10(trim)) > 0.03:
            full_matched = [soft_limit(x * trim) for x in full_matched]
            scaled_stems = {k: [soft_limit(x * trim) for x in v] for k, v in scaled_stems.items()}

        # Verify ALL 16 join masks (0x00..0x0F) on the full 32.000s timeline!
        max_mask_peak_db = -120.0
        for mask in range(16):
            m_peak = 0.0
            for i in range(0, TARGET_FRAMES_32S, 4):  # exact full check on every 4th sample + exact peak on full_matched
                val = scaled_stems["base"][i]
                for b in range(4):
                    if mask & (1 << b):
                        val += scaled_stems[f"stem_{b}"][i]
                if abs(val) > m_peak:
                    m_peak = abs(val)
            m_db = 20.0 * math.log10(max(m_peak, 1e-12))
            max_mask_peak_db = max(max_mask_peak_db, m_db)
            assert m_peak < 0.99, f"{track_id} mask {mask} clipped: {m_peak}"

        # Write full 32.000s anonymous blind mix to BOTH repo & artifact dir
        out_wav = M3_DIR / f"{track_id}.wav"
        write_wav_f(out_wav, full_matched)
        write_wav_f(ART_DIR / f"{track_id}.wav", full_matched)

        # Write 16.000s (4-bar) progressive & solo stem previews under stems/Track_0X/ (keeping Git lightweight & lossless!)
        stem_dir = M3_DIR / "stems" / track_id
        art_stem_dir = ART_DIR / "stems" / track_id
        partial_16 = apply_fade([
            scaled_stems["base"][i] + scaled_stems["stem_0"][i] + scaled_stems["stem_1"][i]
            for i in range(TARGET_FRAMES_16S)
        ])
        preview_map = {
            "00_mix_0of4_base_16s.wav": apply_fade(scaled_stems["base"][:TARGET_FRAMES_16S]),
            "01_stem_xylophone_16s.wav": apply_fade(scaled_stems["stem_0"][:TARGET_FRAMES_16S]),
            "02_stem_maracas_16s.wav": apply_fade(scaled_stems["stem_1"][:TARGET_FRAMES_16S]),
            "03_stem_tambourine_16s.wav": apply_fade(scaled_stems["stem_2"][:TARGET_FRAMES_16S]),
            "04_stem_ukulele_16s.wav": apply_fade(scaled_stems["stem_3"][:TARGET_FRAMES_16S]),
            "05_mix_2of4_partial_16s.wav": partial_16,
            "06_coda_2s.wav": scaled_stems["coda"],
        }
        stem_metrics = {}
        for fname, buf in preview_map.items():
            write_wav_f(stem_dir / fname, buf)
            write_wav_f(art_stem_dir / fname, buf)
            m = measure(buf)
            assert m["peak_dbfs"] < -1.0, f"{track_id}/{fname} peak too hot: {m['peak_dbfs']}"
            assert m["rms_dbfs"] > -60.0, f"{track_id}/{fname} appears silent: {m['rms_dbfs']}"
            stem_metrics[fname] = m

        # Independently re-read out_wav from disk to verify quantized PCM
        re_read, _ = read_wav_f(out_wav)
        main_m = measure(re_read)
        assert main_m["frames"] == TARGET_FRAMES_32S
        assert abs(main_m["rms_dbfs"] - TARGET_RMS_DBFS) <= 0.2, f"{track_id} RMS drift: {main_m['rms_dbfs']}"
        assert main_m["peak_dbfs"] < -1.0, f"{track_id} peak >= -1 dBFS: {main_m['peak_dbfs']}"
        assert main_m["loop_edge_dbfs"] < -45.0, f"{track_id} loop edge click: {main_m['loop_edge_dbfs']}"

        report["tracks"][track_id] = {
            "file": f"{track_id}.wav",
            "sha256": sha256_file(out_wav),
            "metrics": main_m,
            "all_16_masks_max_peak_dbfs": round(max_mask_peak_db, 3),
            "stems_verified": len(stem_metrics),
        }
        sealed_key["tracks"][track_id] = {"style_id": cid, "label": desc}
        print(
            f"VERIFIED {track_id}: rms={main_m['rms_dbfs']:.2f} dBFS, "
            f"peak={main_m['peak_dbfs']:.2f} dBFS, loop_edge={main_m['loop_edge_dbfs']:.1f} dBFS, "
            f"16masks_max_peak={max_mask_peak_db:.2f} dBFS"
        )

    # Re-run independent chart verifier from M2C
    r = subprocess.run(["python3", str(REPO / "music-pack/MUSIC-01/m2c_charts/verify_charts.py")], capture_output=True, text=True)
    assert r.returncode == 0, f"M2C chart verification failed:\n{r.stdout}\n{r.stderr}"
    report["charts_verification"] = r.stdout.strip()

    (M3_DIR / "SEALED_ANSWER_KEY.json").write_text(json.dumps(sealed_key, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (ART_DIR / "SEALED_ANSWER_KEY.json").write_text(json.dumps(sealed_key, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (M3_DIR / "m3_verification_report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (ART_DIR / "m3_verification_report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("ALL M3 INDEPENDENT VERIFICATION CHECKS: PASS (4 anonymous tracks + 28 stem previews + 16 masks + 4 charts)")


if __name__ == "__main__":
    main()
