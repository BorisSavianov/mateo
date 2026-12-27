"""Makes the app's sounds, App/Sounds/*.wav: lacquer on leather, a magnet's click, and notes on brass.

usage: make-sounds.py <output folder>

Every sound is calculated here, so all of them are the project's own work. Needs numpy. The same script always
makes the same files.
"""
import os, sys, wave
import numpy as np

RATE = 48_000
random = np.random.default_rng(20261227)


def time(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def ringing(seconds, modes):
    """Sines that die away: (frequency, loudness, seconds until a thousandth is left)."""
    t = time(seconds)
    return sum(loud * np.sin(2 * np.pi * hertz * t + random.uniform(0, 0.4)) * np.exp(-6.9 * t / fade) for hertz, loud, fade in modes)


def band(noise, low, high):
    """Only what lies between two frequencies, with soft edges."""
    spectrum, hertz = np.fft.rfft(noise), np.fft.rfftfreq(len(noise), 1 / RATE)
    keep = 1 / (1 + (low / np.maximum(hertz, 1)) ** 4) / (1 + (hertz / high) ** 4)
    return np.fft.irfft(spectrum * keep, len(noise))


def burst(seconds, low, high, fade, attack=0.0005):
    t = time(seconds)
    noise = band(random.normal(size=len(t)), low, high)
    return noise / np.abs(noise).max() * np.exp(-6.9 * t / fade) * np.minimum(t / attack, 1)


def mix(seconds, *parts):
    """Parts as (start in seconds, loudness, samples)."""
    out = np.zeros(int(RATE * seconds))
    for start, loud, samples in parts:
        first = int(RATE * start)
        samples = samples[:len(out) - first]
        out[first:first + len(samples)] += loud * samples
    return out


def knock(pitch):
    """The lacquered foot on the board: a wooden body, damped by leather."""
    modes = [(430, 1.0, 0.085), (905, 0.55, 0.055), (1490, 0.30, 0.036), (2380, 0.14, 0.022)]
    body = ringing(0.16, [(f * pitch * random.uniform(0.985, 1.015), a * random.uniform(0.85, 1.15), d) for f, a, d in modes])
    return body * np.minimum(time(0.16) / 0.0012, 1) + 0.35 * burst(0.16, 90, 700, 0.05)


def click(pitch):
    """The magnet takes hold a moment after the foot has touched."""
    metal = ringing(0.05, [(3150 * pitch, 0.6, 0.012), (4720 * pitch, 0.4, 0.008), (6900 * pitch, 0.2, 0.005)])
    return metal + 0.5 * burst(0.05, 2500, 8000, 0.006, 0.0002)


def set_down():
    pitch = random.uniform(0.94, 1.06)
    return mix(0.22, (0, 1.0, knock(pitch)), (random.uniform(0.007, 0.012), random.uniform(0.16, 0.24), click(pitch)))


def capture():
    """The taken piece gives way with a lower knock, and yours sets down."""
    pitch = random.uniform(0.95, 1.05)
    low = ringing(0.2, [(205 * pitch, 1.0, 0.10), (468 * pitch, 0.5, 0.06), (840 * pitch, 0.2, 0.035)]) * np.minimum(time(0.2) / 0.002, 1)
    return mix(0.32, (0, 0.95, low + 0.3 * burst(0.2, 60, 450, 0.07)), (random.uniform(0.052, 0.066), 0.85, set_down()))


def brass(hertz, fade, softness, seconds):
    """A small brass bar under a felt mallet. Its overtones aren't whole multiples, and the high ones die away first."""
    t = time(seconds)
    ratios = [(1, 1.0, 1.0), (1.0035, 0.35, 0.9), (2.0, 0.10, 0.5), (2.756, 0.34, 0.34), (5.404, 0.12, 0.13), (8.933, 0.04, 0.06)]
    note = sum(a * np.exp(-softness * (r - 1)) * np.sin(2 * np.pi * hertz * r * t) * np.exp(-6.9 * t / (fade * d)) for r, a, d in ratios)
    strike = burst(seconds, 150, 900, 0.03, 0.002)
    return (note + 0.05 * strike) * np.minimum(t / 0.004, 1) * np.minimum((seconds - t) / 0.05, 1)


def thud():
    """Low, but not so low that an iPhone's speaker leaves it out."""
    pitch = random.uniform(0.96, 1.04)
    body = ringing(0.22, [(172 * pitch, 1.0, 0.12), (254 * pitch, 0.6, 0.09), (431 * pitch, 0.25, 0.05)]) * np.minimum(time(0.22) / 0.004, 1)
    return body + 0.4 * burst(0.22, 80, 380, 0.08, 0.003)


def tick(pitch):
    return mix(0.06, (0, 1.0, ringing(0.06, [(1850 * pitch, 1.0, 0.016), (3400 * pitch, 0.35, 0.009)])), (0, 0.15, burst(0.06, 1500, 5000, 0.006)))


def save(name, samples, peak):
    samples = samples - samples.mean()
    samples[:24] *= np.linspace(0, 1, 24)  # starts and
    samples[-240:] *= np.linspace(1, 0, 240)  # ends at nothing, so there's no crackle
    data = np.round(samples / np.abs(samples).max() * peak * 32767).astype("<i2")
    with wave.open(os.path.join(sys.argv[1], name + ".wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(data.tobytes())


os.makedirs(sys.argv[1], exist_ok=True)
for number in range(1, 7):
    save(f"set-down-{number}", set_down(), 0.42 * random.uniform(0.92, 1))
for number in range(1, 5):
    save(f"capture-{number}", capture(), 0.52 * random.uniform(0.94, 1))
for number, cents in enumerate([0, -14, 11], 1):
    save(f"check-{number}", brass(293.66 * 2 ** (cents / 1200), 1.5, 0.35, 1.3), 0.30)
for number, cents in enumerate([0, -10], 1):
    tune = 2 ** (cents / 1200)
    save(f"game-over-{number}", mix(2.2, (0, 0.8, brass(293.66 * tune, 1.7, 0.55, 1.7)), (0.30, 1.0, brass(440 * tune, 2.0, 0.55, 1.9))), 0.32)
for number, cents in enumerate([0, 12], 1):
    save(f"solved-{number}", brass(880 * 2 ** (cents / 1200), 1.3, 0.25, 1.2), 0.26)
for number in range(1, 4):
    save(f"wrong-{number}", thud(), 0.42)
for number, pitch in enumerate([1, 0.89], 1):
    save(f"tick-{number}", tick(pitch), 0.14)
