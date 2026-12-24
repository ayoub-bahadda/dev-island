"""Records the film's one speaker into film/voice.wav with Kokoro, an open (Apache-2.0) local voice model.

The result is committed, so this is only needed to change the words:
    uv venv .venv && uv pip install kokoro-onnx soundfile numpy
    curl -LO https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/kokoro-v1.0.onnx
    curl -LO https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/voices-v1.0.bin
    python film/voice.py kokoro-v1.0.onnx voices-v1.0.bin film/voice.wav
"""
import sys

import numpy as np
import soundfile as sf
from kokoro_onnx import Kokoro

RATE, SECS = 44100, 35.0

# start (s), latest end (s), speed, words. One person, talking to their computer.
LINES = [
    (2.00, 4.10, 1.05, "Why did checkout get slower this week?"),
    (6.40, 7.75, 1.10, "Write the release notes."),
    (9.00, 10.30, 1.10, "And bump Node, everywhere."),
    (24.20, 25.80, 1.02, "Nice. Open a pull request."),
]


def resample(x, ratio):
    """Plays x `ratio` times as fast."""
    at = np.arange(0, len(x) - 1, ratio)
    return np.interp(at, np.arange(len(x)), x)


def trim(x):
    loud = np.flatnonzero(np.abs(x) > 0.012)
    return x[max(loud[0] - 200, 0) : loud[-1] + 1200]


model = Kokoro(sys.argv[1], sys.argv[2])
track = np.zeros(int(RATE * SECS))
for start, end, speed, words in LINES:
    room = end - start
    for _ in range(6):
        x, sr = model.create(words, voice="af_heart", speed=speed, lang="en-us")
        x = trim(resample(np.asarray(x, dtype=np.float64), sr / RATE))
        if len(x) / RATE <= room:
            break
        speed *= len(x) / RATE / room * 1.02
    x *= 0.62 / np.abs(x).max()
    i = int(start * RATE)
    track[i : i + len(x)] += x[: len(track) - i]
    print(f"{start:5.2f}-{start + len(x) / RATE:5.2f} (room to {end:5.2f}) speed {speed:.2f}  {words}")
sf.write(sys.argv[3], track, RATE, subtype="PCM_16")
