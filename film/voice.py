"""Records the film's voice into film/voice.wav with Kokoro, an open (Apache-2.0) local voice model.

The result is committed, so this is only needed to change the words:
    uv venv .venv && uv pip install kokoro-onnx soundfile numpy
    curl -LO https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/kokoro-v1.0.onnx
    curl -LO https://github.com/thewh1teagle/kokoro-onnx/releases/download/model-files-v1.0/voices-v1.0.bin
    python film/voice.py kokoro-v1.0.onnx voices-v1.0.bin film/voice.wav

To use a real voice instead, record the lines below and put each at its second.
"""
import sys

import numpy as np
import soundfile as sf
from kokoro_onnx import Kokoro

RATE = 44100

# (start in seconds, words). `>` marks what is said to the app rather than to the viewer.
LINES = [
    (0.90, "Hi, my name is Ayoob, and this is the notch."),
    (4.30, "Every new MacBook has one, and it does absolutely nothing."),
    (8.70, "Meanwhile, your coding agents live in terminal tabs."),
    (12.40, "You start one, you switch away, and twenty minutes later, you find out it's been waiting for you to press yes."),
    (19.35, "So I put them in the notch."),
    (22.60, "It's called Dev Island."),
    (25.40, "You press a shortcut, and you just say what you want."),
    (29.00, "> Why did checkout get slower this week?"),
    (31.90, "And that's it. The agent is working, and you never left your editor."),
    (36.60, "Give it another job. Give it three. They run side by side, and the notch keeps count."),
    (43.10, "When an agent needs permission, it doesn't sit in a tab, hoping. It taps you on the shoulder."),
    (50.10, "You see the exact command. You press one. Back to work."),
    (54.95, "And when it's done, the answer comes to you."),
    (58.50, "Somebody dropped an index on Tuesday. Good to know."),
    (62.60, "> Nice. Open a pull request."),
    (64.95, "You can talk back to it, like a coworker. A very fast coworker."),
    (71.00, "It runs on subscriptions you already pay for. Claude, ChatGPT, Copilot, and a few more."),
    (78.35, "It also controls Spotify, and it can stop whatever is hogging port three thousand. We've all been there."),
    (86.40, "Now, some numbers."),
    (88.20, "The whole app is two and a half megabytes. That's about one photo."),
    (92.80, "It uses eighty three megabytes of memory."),
    (95.90, "And while it waits, a tenth of one percent of your CPU."),
    (100.00, "The agents use more, of course. They're doing the work."),
    (104.30, "It's this small because it's written in Blood, a new language that compiles to tiny, native apps."),
    (110.90, "The interface, the living blood behind it, even the music you're hearing right now. All Blood."),
    (118.30, "So, that's Dev Island. It's free, and it's open source."),
    (122.30, "Your Mac will warn you the first time you open it, because I haven't paid Apple ninety nine dollars."),
    (128.80, "The fix is one command. It's in the release notes."),
    (132.55, "So download it. Give it something to do. Go get a coffee."),
    (137.30, "The notch will let you know."),
]


def resample(x, ratio):
    """Plays x `ratio` times as fast."""
    at = np.arange(0, len(x) - 1, ratio)
    return np.interp(at, np.arange(len(x)), x)


def trim(x):
    loud = np.flatnonzero(np.abs(x) > 0.012)
    return x[max(loud[0] - 200, 0) : loud[-1] + 1200]


def level(x):
    """Evens out loud and quiet words, then brings the line to one loudness."""
    env = np.sqrt(np.convolve(x * x, np.ones(4410) / 4410, "same")) + 1e-4
    x = x * (env / env.max()) ** -0.35
    x *= 0.115 / np.sqrt(np.mean(x[np.abs(x) > 0.01] ** 2))
    return np.tanh(x * 1.1) / 1.1


model = Kokoro(sys.argv[1], sys.argv[2])
clips = []
for start, words in LINES:
    aside = words.startswith("> ")
    x, sr = model.create(words.removeprefix("> "), voice="am_michael", speed=1.08 if aside else 1.0, lang="en-us")
    clips.append((start, level(trim(resample(np.asarray(x, dtype=np.float64), sr / RATE))), words))
track = np.zeros(int(RATE * (max(s + len(x) / RATE for s, x, _ in clips) + 1)))
free = 0.0
for start, x, words in clips:
    i = int(start * RATE)
    track[i : i + len(x)] += x
    end = start + len(x) / RATE
    print(f"{start:6.2f}-{end:6.2f} ({len(x) / RATE:4.2f}s){'  OVERLAPS' if start and start < free else ''}  {words}")
    free = end
sf.write(sys.argv[3], track, RATE, subtype="PCM_16")
