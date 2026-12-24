"""Records the film's narration into film/voice.wav with Kokoro, an open (Apache-2.0) local voice model.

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

RATE, SECS = 44100, 43.0
DEEP = 0.875  # the narrator's pitch, and pace, against the model's own

# start (s), latest end (s), voice, speed, words
LINES = [
    (0.55, 1.95, "am_onyx", 1.10, "Your coding agents,"),
    (2.05, 4.30, "am_onyx", 1.16, "live in a tab you forgot about."),
    (5.05, 6.90, "am_onyx", 1.10, "So we put them in the notch."),
    (7.22, 8.28, "am_onyx", 1.00, "Just say it."),
    (8.35, 11.05, "af_heart", 1.02, "Find out why checkout got slower this week."),
    (11.95, 13.40, "am_onyx", 1.00, "And it's running."),
    (14.30, 15.60, "am_onyx", 1.00, "They work."),
    (16.10, 17.60, "am_onyx", 0.95, "You work."),
    (19.05, 20.40, "am_onyx", 1.00, "Commands wait,"),
    (20.75, 22.30, "am_onyx", 0.95, "for your yes."),
    (25.75, 27.00, "am_onyx", 1.00, "The answer,"),
    (27.35, 28.90, "am_onyx", 0.95, "comes to you."),
    (32.15, 34.20, "am_onyx", 1.15, "On subscriptions you already have."),
    (34.55, 36.10, "am_onyx", 1.00, "And Spotify, too."),
    (37.95, 39.30, "am_onyx", 0.90, "Dev, Island."),
    (39.75, 42.30, "am_onyx", 1.02, "Free. Open source. Written in blood."),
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
for start, end, voice, speed, words in LINES:
    deep = DEEP if voice == "am_onyx" else 1.0
    room = end - start
    for _ in range(6):
        x, sr = model.create(words, voice=voice, speed=speed, lang="en-us")
        x = trim(resample(np.asarray(x, dtype=np.float64), sr / RATE * deep))
        if len(x) / RATE <= room:
            break
        speed *= len(x) / RATE / room * 1.02
    x *= (0.5 if voice == "af_heart" else 0.8) / np.abs(x).max()
    i = int(start * RATE)
    track[i : i + len(x)] += x[: len(track) - i]
    print(f"{start:5.2f}-{start + len(x) / RATE:5.2f} (room to {end:5.2f}) speed {speed:.2f}  {words}")
sf.write(sys.argv[3], track, RATE, subtype="PCM_16")
