"""Makes the app's sounds, App/Sounds/*.wav: dry wood and one ringside bell.

usage: make-sounds.py <output folder>

Every sound is calculated here, so all of them are the project's own work. It needs nothing beyond Python's own
library. The same script always makes the same files.
"""
import math, os, random, struct, sys, wave

RATE = 48_000
random.seed(20261227)


def samples(seconds):
    return int(RATE * seconds)


def ringing(seconds, modes):
    """Sines that die away: (frequency, loudness, seconds until a thousandth is left)."""
    out = [0.0] * samples(seconds)
    for hertz, loud, fade in modes:
        phase = random.uniform(0, 0.4)
        for n in range(len(out)):
            t = n / RATE
            out[n] += loud * math.sin(2 * math.pi * hertz * t + phase) * math.exp(-6.9 * t / fade)
    return out


def lowpass(signal, hertz):
    a, y, out = 1 - math.exp(-2 * math.pi * hertz / RATE), 0.0, []
    for x in signal:
        y += a * (x - y)
        out.append(y)
    return out


def band(signal, low, high):
    """Only what lies between two frequencies, with soft edges."""
    for _ in range(2):
        signal = lowpass(signal, high)
        signal = [x - y for x, y in zip(signal, lowpass(signal, low))]
    return signal


def burst(seconds, low, high, fade, attack=0.0005):
    """A short rush of noise: the slap and the grain of a strike."""
    noise = band([random.gauss(0, 1) for _ in range(samples(seconds))], low, high)
    top = max(map(abs, noise))
    return [x / top * math.exp(-6.9 * n / RATE / fade) * min(n / RATE / attack, 1) for n, x in enumerate(noise)]


def mix(seconds, *parts):
    """Parts as (start in seconds, loudness, signal)."""
    out = [0.0] * samples(seconds)
    for start, loud, signal in parts:
        first = samples(start)
        for n, x in enumerate(signal[:len(out) - first]):
            out[first + n] += loud * x
    return out


def knock(pitch):
    """A wooden man set down hard: a high, dry block with a short body under it."""
    block = ringing(0.12, [(820 * pitch, 1.0, 0.040), (1660 * pitch, 0.55, 0.026), (2710 * pitch, 0.30, 0.016)])
    body = ringing(0.12, [(208 * pitch, 0.7, 0.055)])
    return mix(0.12, (0, 1.0, block), (0, 1.0, body), (0, 0.5, burst(0.04, 1200, 6000, 0.008, 0.0002)))


def set_down():
    return mix(0.16, (0, 1.0, knock(random.uniform(0.93, 1.07))))


def capture():
    """The taken man is slapped away, then yours lands."""
    slap = burst(0.09, 700, 4200, 0.035, 0.001)
    return mix(0.24, (0, 1.0, slap), (random.uniform(0.042, 0.055), 0.9, knock(random.uniform(0.86, 0.96))))


def check():
    """A rim shot."""
    pitch = random.uniform(0.97, 1.03)
    rim = ringing(0.16, [(1750 * pitch, 1.0, 0.055), (2930 * pitch, 0.5, 0.035), (336 * pitch, 0.8, 0.075)])
    return mix(0.24, (0, 0.8, rim), (0.001, 0.75, burst(0.2, 900, 7000, 0.090)))


def bell(pitch, fade, seconds):
    """A ringside bell: partials that are not whole multiples, and a hard clapper."""
    ratios = [(1, 1.0, 1.0), (1.006, 0.6, 0.9), (2.32, 0.55, 0.6), (3.76, 0.30, 0.35), (5.12, 0.16, 0.22)]
    ring = ringing(seconds, [(830 * pitch * r, a, fade * d) for r, a, d in ratios])
    ring = [x * min((seconds - n / RATE) / 0.05, 1) for n, x in enumerate(ring)]
    return mix(seconds, (0, 1.0, ring), (0, 0.6, burst(0.02, 2000, 7000, 0.006, 0.0002)))


def game_over():
    pitch = random.uniform(0.99, 1.01)
    return mix(2.0, (0, 0.85, bell(pitch, 1.3, 1.4)), (0.27, 1.0, bell(pitch, 1.9, 1.7)))


def thud():
    """Low, but not so low that an iPhone's speaker leaves it out."""
    pitch = random.uniform(0.96, 1.04)
    body = ringing(0.2, [(172 * pitch, 1.0, 0.10), (254 * pitch, 0.6, 0.075), (431 * pitch, 0.25, 0.045)])
    body = [x * min(n / RATE / 0.004, 1) for n, x in enumerate(body)]
    return mix(0.2, (0, 1.0, body), (0, 0.35, burst(0.2, 90, 380, 0.07, 0.003)))


def tick(pitch):
    return mix(0.05, (0, 1.0, ringing(0.05, [(2300 * pitch, 1.0, 0.012), (4100 * pitch, 0.35, 0.007)])), (0, 0.2, burst(0.02, 2000, 6000, 0.004)))


def stamp():
    """A rubber stamp, twice: once for each mark of `!!` or `??`."""
    def press(pitch):
        body = ringing(0.1, [(148 * pitch, 1.0, 0.055), (392 * pitch, 0.5, 0.030)])
        return mix(0.1, (0, 1.0, body), (0, 0.8, burst(0.05, 500, 3000, 0.014, 0.0008)))
    pitch = random.uniform(0.96, 1.04)
    return mix(0.26, (0, 0.85, press(pitch)), (0.11, 1.0, press(pitch * 0.94)))


def brilliant(pitch):
    """The stamp, then the bell twice, rising. The best thing that happens here."""
    return mix(1.3, (0, 0.9, stamp()), (0.16, 0.55, bell(pitch, 0.6, 0.7)), (0.34, 0.8, bell(pitch * 1.5, 0.9, 0.9)))


def save(name, signal, peak):
    mean = sum(signal) / len(signal)
    signal = [x - mean for x in signal]
    # Starts and ends at nothing, so there's no crackle.
    for n in range(24):
        signal[n] *= n / 23
    for n in range(240):
        signal[-1 - n] *= n / 239
    top = max(map(abs, signal))
    data = b"".join(struct.pack("<h", round(x / top * peak * 32767)) for x in signal)
    with wave.open(os.path.join(sys.argv[1], name + ".wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(data)


os.makedirs(sys.argv[1], exist_ok=True)
for number in range(1, 7):
    save(f"set-down-{number}", set_down(), 0.42 * random.uniform(0.92, 1))
for number in range(1, 5):
    save(f"capture-{number}", capture(), 0.52 * random.uniform(0.94, 1))
for number in range(1, 4):
    save(f"check-{number}", check(), 0.42)
for number in range(1, 3):
    save(f"game-over-{number}", game_over(), 0.34)
for number, pitch in enumerate([1, 1.008], 1):
    save(f"solved-{number}", bell(pitch, 1.1, 1.0), 0.28)
for number in range(1, 4):
    save(f"wrong-{number}", thud(), 0.42)
for number, pitch in enumerate([1, 0.89], 1):
    save(f"tick-{number}", tick(pitch), 0.16)
for number in range(1, 3):
    save(f"stamp-{number}", stamp(), 0.48)
for number, pitch in enumerate([1, 1.006], 1):
    save(f"brilliant-{number}", brilliant(pitch), 0.44)
