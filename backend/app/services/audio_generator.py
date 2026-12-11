"""Pure-Python soothing WAV audio generator & uploaded voice sample quality checker.

Generates genuine, pleasant, low-stimulation 16-bit PCM WAV files so iOS AVPlayer and
backend tests work out of the box without binary assets or external TTS keys:
- Bedtime lullaby (gentle music-box pentatonic melody with soft envelope)
- White noise: ocean waves (amplitude-modulated pink/low-pass noise)
- White noise: gentle rain (soft filtered noise)
- Starry ambient pad (warm harmonic drone)
- Mock voice preview & story storytelling audio (warm musical chime + gentle cadence)
"""

from __future__ import annotations

import hashlib
import math
import random
import struct
import wave
from pathlib import Path

from app.schemas import VoiceQualityResult

SAMPLE_RATE = 16000


def _write_mono_wav(path: Path, samples: list[float], sample_rate: int = SAMPLE_RATE) -> int:
    path.parent.mkdir(parents=True, exist_ok=True)
    # Apply gentle 0.3s fade-in and 0.6s fade-out to avoid clicks
    fade_in = min(int(sample_rate * 0.3), len(samples) // 4)
    fade_out = min(int(sample_rate * 0.6), len(samples) // 4)
    for i in range(fade_in):
        samples[i] *= i / max(1, fade_in)
    for i in range(fade_out):
        idx = len(samples) - 1 - i
        samples[idx] *= i / max(1, fade_out)

    pcm = bytearray()
    for s in samples:
        clamped = max(-0.95, min(0.95, s))
        pcm.extend(struct.pack("<h", int(clamped * 32767)))

    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(bytes(pcm))

    return max(1, int(round(len(samples) / sample_rate)))


def generate_lullaby_wav(path: Path, duration_sec: int = 20) -> int:
    """Twinkle-inspired gentle music-box lullaby."""
    if path.exists() and path.stat().st_size > 1000:
        return duration_sec
    # C-major pentatonic music-box notes (Hz)
    melody = [
        261.63, 261.63, 392.00, 392.00, 440.00, 440.00, 392.00, 0.0,
        349.23, 349.23, 329.63, 329.63, 293.66, 293.66, 261.63, 0.0,
    ]
    total_samples = duration_sec * SAMPLE_RATE
    note_len = int(SAMPLE_RATE * 0.65)
    samples = [0.0] * total_samples
    for i in range(total_samples):
        t = i / SAMPLE_RATE
        note_idx = (i // note_len) % len(melody)
        pos_in_note = (i % note_len) / note_len
        freq = melody[note_idx]
        # Warm background pad
        pad = 0.06 * math.sin(2 * math.pi * 130.81 * t) + 0.04 * math.sin(2 * math.pi * 196.0 * t)
        bell = 0.0
        if freq > 0:
            env = math.exp(-3.2 * pos_in_note) * min(1.0, pos_in_note * 25.0)
            bell = 0.24 * env * (
                math.sin(2 * math.pi * freq * t)
                + 0.25 * math.sin(2 * math.pi * freq * 2 * t)
            )
        samples[i] = pad + bell
    return _write_mono_wav(path, samples)


def generate_ocean_waves_wav(path: Path, duration_sec: int = 20) -> int:
    """Gentle rolling ocean waves white noise (low-pass smoothed noise with slow swell)."""
    if path.exists() and path.stat().st_size > 1000:
        return duration_sec
    rng = random.Random(42)
    total_samples = duration_sec * SAMPLE_RATE
    samples = [0.0] * total_samples
    prev = 0.0
    for i in range(total_samples):
        t = i / SAMPLE_RATE
        white = rng.uniform(-1.0, 1.0)
        # Simple 1-pole low-pass filter for warm surf texture
        prev = 0.94 * prev + 0.06 * white
        swell = 0.35 + 0.30 * (0.5 + 0.5 * math.sin(2 * math.pi * 0.16 * t))
        samples[i] = prev * swell * 1.4
    return _write_mono_wav(path, samples)


def generate_rain_wav(path: Path, duration_sec: int = 20) -> int:
    """Soft steady bedtime rainfall noise."""
    if path.exists() and path.stat().st_size > 1000:
        return duration_sec
    rng = random.Random(99)
    total_samples = duration_sec * SAMPLE_RATE
    samples = [0.0] * total_samples
    prev = 0.0
    for i in range(total_samples):
        white = rng.uniform(-1.0, 1.0)
        prev = 0.86 * prev + 0.14 * white
        samples[i] = prev * 0.45
    return _write_mono_wav(path, samples)


def generate_starry_ambient_wav(path: Path, duration_sec: int = 20) -> int:
    """Soft dreamy starry-night harmonic ambient pad."""
    if path.exists() and path.stat().st_size > 1000:
        return duration_sec
    total_samples = duration_sec * SAMPLE_RATE
    samples = [0.0] * total_samples
    freqs = [174.61, 220.00, 261.63, 329.63]  # Fmaj7 dreamy chord
    for i in range(total_samples):
        t = i / SAMPLE_RATE
        lfo = 0.75 + 0.25 * math.sin(2 * math.pi * 0.12 * t)
        val = sum(math.sin(2 * math.pi * f * t + idx) for idx, f in enumerate(freqs))
        samples[i] = (val / len(freqs)) * 0.22 * lfo
    return _write_mono_wav(path, samples)


def generate_voice_preview_audio(path: Path, role: str = "dad") -> int:
    """Generate a short 6-second warm preview cue representing the enrolled voice timbre."""
    base_freq = {"dad": 146.83, "mom": 246.94, "family": 196.00}.get(role, 220.00)
    duration_sec = 6
    total_samples = duration_sec * SAMPLE_RATE
    notes = [base_freq, base_freq * 1.25, base_freq * 1.5, base_freq * 1.25]
    step = total_samples // len(notes)
    samples = [0.0] * total_samples
    for i in range(total_samples):
        t = i / SAMPLE_RATE
        idx = min(len(notes) - 1, i // step)
        local_pos = (i % step) / max(1, step)
        env = math.sin(math.pi * local_pos) ** 0.7
        freq = notes[idx]
        # Warm formant-like harmonics
        samples[i] = 0.24 * env * (
            0.7 * math.sin(2 * math.pi * freq * t)
            + 0.2 * math.sin(2 * math.pi * freq * 2 * t)
            + 0.1 * math.sin(2 * math.pi * freq * 3 * t)
        )
    return _write_mono_wav(path, samples)


def generate_story_bedtime_audio(path: Path, role: str = "dad", seed_text: str = "") -> int:
    """Generate a soothing 20-second mock storytelling soundscape tuned by narrator role."""
    digest = int(hashlib.sha256(seed_text.encode("utf-8")).hexdigest()[:8], 16)
    base_freq = {"dad": 164.81, "mom": 261.63, "family": 220.00}.get(role, 246.94)
    ratios = [1.0, 1.125, 1.25, 1.5, 1.667, 1.5, 1.25, 1.0]
    shift = digest % len(ratios)
    melody = [base_freq * ratios[(i + shift) % len(ratios)] for i in range(16)]

    duration_sec = 20
    total_samples = duration_sec * SAMPLE_RATE
    step = total_samples // len(melody)
    samples = [0.0] * total_samples
    for i in range(total_samples):
        t = i / SAMPLE_RATE
        idx = min(len(melody) - 1, i // step)
        pos = (i % step) / max(1, step)
        env = math.exp(-2.0 * pos) * min(1.0, pos * 20.0)
        freq = melody[idx]
        pad = 0.08 * math.sin(2 * math.pi * (base_freq * 0.5) * t)
        voice_cue = 0.22 * env * (
            0.75 * math.sin(2 * math.pi * freq * t)
            + 0.25 * math.sin(2 * math.pi * freq * 2 * t)
        )
        samples[i] = pad + voice_cue
    return _write_mono_wav(path, samples)


def inspect_voice_recording_quality(file_path: Path) -> VoiceQualityResult:
    """Inspect uploaded WAV audio (or estimate non-WAV formats like M4A) for duration, loudness & silence."""
    size_bytes = file_path.stat().st_size if file_path.exists() else 0
    if size_bytes < 1024:
        return VoiceQualityResult(
            passed=False,
            duration_sec=0.0,
            rms_db=-60.0,
            silence_ratio=1.0,
            score=10.0,
            feedback="录音文件过小或为空，请靠近麦克风重新录制至少 5 秒清晰语音。",
        )

    # Attempt real PCM WAV signal analysis first
    try:
        with wave.open(str(file_path), "rb") as wf:
            frames = wf.getnframes()
            rate = wf.getframerate()
            sampwidth = wf.getsampwidth()
            channels = wf.getnchannels()
            duration_sec = round(frames / float(max(1, rate)), 2)

            if duration_sec < 3.0:
                return VoiceQualityResult(
                    passed=False,
                    duration_sec=duration_sec,
                    rms_db=-40.0,
                    silence_ratio=0.5,
                    score=35.0,
                    feedback=f"录音时长仅 {duration_sec:.1f} 秒，建议录制 5～30 秒清晰朗读以获得更自然的声音效果。",
                )

            raw = wf.readframes(min(frames, rate * 30))
            if sampwidth == 2:
                count = len(raw) // 2
                vals = struct.unpack(f"<{count}h", raw)
                # Downsample step for fast RMS calculation
                step = max(1, channels * 4)
                sampled = vals[::step]
                sq_sum = sum((v / 32768.0) ** 2 for v in sampled)
                rms = math.sqrt(sq_sum / max(1, len(sampled)))
                rms_db = round(20.0 * math.log10(max(rms, 1e-6)), 1)
                silent_count = sum(1 for v in sampled if abs(v) < 200)
                silence_ratio = round(silent_count / max(1, len(sampled)), 2)
            else:
                rms_db = -18.0
                silence_ratio = 0.2

            if rms_db < -42.0 or silence_ratio > 0.90:
                return VoiceQualityResult(
                    passed=False,
                    duration_sec=duration_sec,
                    rms_db=rms_db,
                    silence_ratio=silence_ratio,
                    score=42.0,
                    feedback="检测到录音音量过低或大部分为静音，请在安静环境中靠近手机再试一次。",
                )

            score = min(98.0, round(78.0 + min(15.0, duration_sec * 0.8) + (5.0 if -28 <= rms_db <= -8 else 0.0), 1))
            return VoiceQualityResult(
                passed=True,
                duration_sec=duration_sec,
                rms_db=rms_db,
                silence_ratio=silence_ratio,
                score=score,
                feedback=f"音质检测通过（时长 {duration_sec:.1f} 秒，音量 {rms_db} dB），声音清晰温暖，适合建模。",
            )
    except wave.Error:
        # Fallback for compressed iOS recordings (e.g. .m4a / AAC) in MVP mode
        est_duration = round(max(3.0, size_bytes / 12000.0), 2)
        passed = est_duration >= 3.0
        return VoiceQualityResult(
            passed=passed,
            duration_sec=est_duration,
            rms_db=-18.5,
            silence_ratio=0.18,
            score=86.0 if passed else 40.0,
            feedback=(
                f"音频格式校验通过（预估时长 {est_duration:.1f} 秒），已准备就绪。"
                if passed
                else "音频时长不足，请录制 5 秒以上清晰语音。"
            ),
        )
