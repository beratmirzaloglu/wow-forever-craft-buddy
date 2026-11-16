"""Soundtrack for tools/promo/short.html: a 120 BPM track synthesized from scratch (no samples),
with sound effects placed on the video's events (tab pops, the drop, clicks, skill-up dings, coins,
the bobber, typing).

    python3 tools/promo/music.py out.wav [duration]

Needs numpy. Writes 44.1 kHz stereo 16-bit WAV.
"""
import sys
import wave

import numpy as np

SR = 44100
OUT = sys.argv[1] if len(sys.argv) > 1 else "music.wav"
DUR = float(sys.argv[2]) if len(sys.argv) > 2 else 34.0
N = int(SR * DUR)
BEAT = 0.5  # 120 BPM
DROP = 3.0
END = 33.0
rng = np.random.default_rng(7)

L = np.zeros(N)
R = np.zeros(N)


def add(sig, t, gain=1.0, pan=0.0):
    i = int(t * SR)
    if i >= N or i + len(sig) <= 0:
        return
    s = sig
    if i < 0:
        s, i = s[-i:], 0
    s = s[: N - i]
    L[i:i + len(s)] += s * gain * np.sqrt(0.5 * (1 - pan)) * 1.414
    R[i:i + len(s)] += s * gain * np.sqrt(0.5 * (1 + pan)) * 1.414


def tt(d):
    return np.arange(int(d * SR)) / SR


def env(d, a=0.005, decay=0.3):
    x = tt(d)
    e = np.exp(-x / decay)
    att = np.clip(x / a, 0, 1) if a > 0 else 1
    return e * att


def bandpass(sig, lo, hi):
    f = np.fft.rfft(sig)
    fr = np.fft.rfftfreq(len(sig), 1 / SR)
    f[(fr < lo) | (fr > hi)] = 0
    return np.fft.irfft(f, len(sig))


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def tone(freq, d, harm=(1,), amps=None, detune=0.0):
    x = tt(d)
    amps = amps or [1 / (k ** 1.2) for k in harm]
    s = np.zeros_like(x)
    for k, a in zip(harm, amps):
        for dt in ((0.0,) if not detune else (-detune, detune)):
            s += a * np.sin(2 * np.pi * freq * (1 + dt) * k * x + rng.random() * 6.28)
    return s


# ---------- instruments ----------
def kick(d=0.45):
    x = tt(d)
    f = 45 + 110 * np.exp(-x / 0.035)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-x / 0.16) + 0.25 * np.sin(ph * 2) * np.exp(-x / 0.02)


def clap():
    n = rng.standard_normal(int(0.25 * SR))
    n = bandpass(n, 900, 6000)
    e = np.zeros(len(n))
    x = tt(0.25)
    for o in (0, 0.011, 0.022):
        e += np.where(x >= o, np.exp(-(x - o) / 0.012), 0)
    e += np.exp(-x / 0.09) * 0.6
    return n * e / np.max(np.abs(n)) * 0.9


def hat(d=0.06, open_=False):
    n = rng.standard_normal(int((0.3 if open_ else d) * SR))
    n = bandpass(n, 7000, 16000)
    n /= np.max(np.abs(n))
    return n * env(len(n) / SR, 0.001, 0.12 if open_ else 0.022)


def crash():
    n = rng.standard_normal(int(2.5 * SR))
    n = bandpass(n, 3000, 16000)
    n /= np.max(np.abs(n))
    return n * env(2.5, 0.002, 0.7)


def pluck(m, d=0.35, bright=6):
    f = hz(m)
    s = tone(f, d, harm=range(1, bright + 1), amps=[0.6 ** (k - 1) for k in range(1, bright + 1)])
    return s * env(d, 0.002, 0.11)


def bell(m, d=1.0):
    f = hz(m)
    x = tt(d)
    s = np.sin(2 * np.pi * f * x) + 0.5 * np.sin(2 * np.pi * f * 2.76 * x) * np.exp(-x / 0.15) + 0.3 * np.sin(2 * np.pi * f * 5.4 * x) * np.exp(-x / 0.06)
    return s * env(d, 0.001, 0.35)


def pad(ms, d):
    s = sum(tone(hz(m), d, harm=(1, 2, 3, 4), amps=[1, .35, .18, .08], detune=0.004) for m in ms)
    x = tt(d)
    a = np.clip(x / 0.25, 0, 1) * np.clip((d - x) / 0.3, 0, 1)
    return s * a / len(ms)


def bass(m, d=0.24):
    s = tone(hz(m), d, harm=(1, 2, 3, 4, 5), amps=[1, .5, .25, .12, .06])
    return np.tanh(s * 1.6) * env(d, 0.004, 0.18)


def whoosh(d=0.5, lo=400, hi=5000, rise=True):
    n = rng.standard_normal(int(d * SR))
    # sweep: blend of a low and a high band
    a, b = bandpass(n, lo, lo * 3), bandpass(n, hi / 3, hi)
    x = np.linspace(0, 1, len(n))
    k = x if rise else 1 - x
    s = a * (1 - k) + b * k
    s /= np.max(np.abs(s)) + 1e-9
    return s * np.sin(np.pi * x) ** 2


def click():
    x = tt(0.03)
    return np.sin(2 * np.pi * 2400 * x) * np.exp(-x / 0.004) + rng.standard_normal(len(x)) * np.exp(-x / 0.002) * 0.5


def key_tick():
    n = bandpass(rng.standard_normal(int(0.04 * SR)), 2000, 9000)
    n /= np.max(np.abs(n))
    return n * env(0.04, 0.0005, 0.006)


def plop():
    x = tt(0.35)
    f = 900 * np.exp(-x / 0.05) + 180
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x / 0.08)
    n = bandpass(rng.standard_normal(len(x)), 1500, 8000) * np.exp(-x / 0.12) * 0.15
    return s + n


def splash():
    n = bandpass(rng.standard_normal(int(0.8 * SR)), 600, 9000)
    n /= np.max(np.abs(n))
    return n * env(0.8, 0.005, 0.2)


def boom():
    x = tt(2.0)
    f = 30 + 60 * np.exp(-x / 0.15)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-x / 0.7)


# ---------- music ----------
# chords per bar (2 s): Am F C G, as MIDI notes; bass roots
CHORDS = [([57, 60, 64], 45), ([53, 57, 60], 41), ([48, 52, 55, 60], 48), ([55, 59, 62], 43)]

# intro (0 – 3): a tense drone, ticking hats, a riser into the drop
add(pad([45, 52, 57], DROP + 0.2), 0, 0.30)
for i in range(int(DROP / (BEAT / 2))):
    add(hat(), i * BEAT / 2, 0.10 + 0.10 * (i * BEAT / 2) / DROP, pan=0.3 if i % 2 else -0.3)
for i in range(3):
    add(kick(0.3), i * 1.0, 0.35)
add(whoosh(1.5, 300, 9000, True), DROP - 1.5, 0.35)
x = tt(1.4)
add(np.sin(2 * np.pi * np.cumsum(220 + 660 * (x / 1.4) ** 2) / SR) * (x / 1.4) ** 2 * 0.5, DROP - 1.4, 0.18)

# drop
add(boom(), DROP, 0.9)
add(crash(), DROP, 0.35)

t = DROP
bar = 0
while t < END - 1e-6:
    ms, root = CHORDS[bar % 4]
    full = t >= 5.0  # first two seconds after the drop: kick, bass, pad only
    add(pad([m + 12 for m in ms], 2.0), t, 0.22)
    for b in range(4):
        bt = t + b * BEAT
        if bt >= END:
            break
        add(kick(), bt, 0.95)
        if b % 2 == 1:
            add(clap(), bt, 0.32 if full else 0.15)
        add(hat(open_=(b == 3 and bar % 2 == 1)), bt + BEAT / 2, 0.16, pan=0.25)
        if full:
            add(hat(), bt + BEAT / 4, 0.06, pan=-0.3)
            add(hat(), bt + 3 * BEAT / 4, 0.06, pan=-0.3)
    # bass: 8ths, root and octave
    for k in range(8):
        bt = t + k * BEAT / 2
        if bt >= END:
            break
        add(bass(root + (12 if k % 4 == 3 else 0)), bt, 0.30)
    # arp: 16ths over the chord
    if full:
        arp = [ms[0] + 12, ms[1] + 12, ms[2] + 12, ms[1] + 24 if len(ms) > 3 else ms[0] + 24]
        for k in range(16):
            bt = t + k * BEAT / 4
            if bt >= END:
                break
            add(pluck(arp[k % 4] + (0 if (k // 4) % 2 == 0 else 12 if k % 4 == 3 else 0)), bt, 0.09, pan=0.4 if k % 2 else -0.4)
    t += 2.0
    bar += 1

# outro: last chord rings
add(pad([57 + 12, 60 + 12, 64 + 12, 69], 2.0), END, 0.25)
add(crash(), END, 0.25)
add(boom(), END, 0.6)
add(bell(81, 2.0), END, 0.25)

# ---------- effects on the video's events ----------
# hook: each tab pops in
for i in range(12):
    add(pluck(64 + [0, 3, 7, 10, 12, 15, 19, 22, 24, 27, 31, 34][i] % 24, 0.25, 3), 0.3 + i * 0.17, 0.38, pan=-0.4 + 0.8 * (i % 3) / 2)
# scene changes
for b in (5.3, 10.2, 14.2, 18.2, 22.7, 26.2, 29.2):
    add(whoosh(0.45, 300, 6000, True), b - 0.1, 0.22)
# guide: click, skill-ups, step done
add(click(), 7.6, 0.5)
for k in range(1, 7):
    add(bell(76 + [0, 2, 4, 7, 9, 12][k - 1], 0.6), 7.75 + k / 6 * 1.4 - 0.02, 0.16)
add(bell(88, 1.2), 9.2, 0.22)
add(bell(83, 1.2), 9.2, 0.12)
# shopping: rows resolve, click, toast
for i in range(4):
    add(pluck(72 + i * 2, 0.2, 2), 12.2 + i * 0.1, 0.18)
add(click(), 13.25, 0.5)
add(bell(84, 0.8), 13.4, 0.18)
add(bell(88, 0.8), 13.48, 0.14)
# profit: coins
for i in range(14):
    add(bell(91 + (i * 5) % 9, 0.35), 16.85 + i * 0.045 + rng.random() * 0.02, 0.07, pan=rng.uniform(-0.6, 0.6))
# gathering: glows light up
for i, m in enumerate((79, 83, 86)):
    add(bell(m, 0.9), 18.5 + 0.7 + (i + 1) * 0.35, 0.13)
    add(whoosh(0.35, 2000, 12000, True), 18.5 + 0.55 + (i + 1) * 0.35, 0.06)
# fishing: key, cast, bite, splash, catch
add(click(), 23.82, 0.45)
add(whoosh(0.5, 800, 7000, False), 23.9, 0.18)
add(plop(), 24.4, 0.4)
add(plop(), 24.85, 0.55)
add(splash(), 25.15, 0.25)
add(bell(79, 0.8), 25.35, 0.15)
add(bell(86, 1.0), 25.42, 0.15)
# directions: typing, steps, pill
for i in range(9):
    add(key_tick(), 27.25 + i * 0.6 / 9, 0.35)
for i in range(3):
    add(pluck(76 + i * 3, 0.2, 2), 27.95 + i * 0.14, 0.15)
add(bell(84, 0.6), 28.45, 0.12)
# end card: typing, final glow
for i in range(10):
    add(key_tick(), 31.5 + i * 0.7 / 10, 0.35)
add(bell(93, 1.2), 32.3, 0.12)

# ---------- master ----------
mix = np.stack([L, R], axis=1)
fade = np.clip((DUR - np.arange(N) / SR) / 0.6, 0, 1)
mix *= fade[:, None]
mix /= np.max(np.abs(mix)) + 1e-9
mix = np.tanh(mix * 1.6) / np.tanh(1.6) * 0.89
with wave.open(OUT, "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((mix * 32767).astype("<i2").tobytes())
print(OUT)
