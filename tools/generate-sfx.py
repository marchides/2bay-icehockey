#!/usr/bin/env python3
"""Synthesise every rink sound effect in audio/sfx/. Original sounds, no samples.

Python 3 + numpy. Each sound has a fixed seed, so a rebuild is byte-identical:
    python3 tools/generate-sfx.py            write the files
    python3 tools/generate-sfx.py --check    compare with the checked-in files
"""
import io, sys, wave, zlib
from pathlib import Path
import numpy as np

RATE = 32000
OUT = Path(__file__).resolve().parent.parent / "audio" / "sfx"
SOUNDS = {}


def sound(name, gain, tail=0.012):
    def wrap(make):
        SOUNDS[name] = (make, gain, tail)
        return make
    return wrap


def span(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def decay(t, k, attack=0.001):
    return np.minimum(t / attack, 1) * np.exp(-t * k)


def noise(rng, seconds, low, high, slope=0.0):
    """Band-limited noise shaped in the frequency domain (so it also loops)."""
    n = int(seconds * RATE)
    f = np.fft.rfftfreq(n, 1 / RATE)
    spec = np.exp(2j * np.pi * rng.random(f.size)) * rng.rayleigh(1, f.size)
    edge = lambda x, c, w: 1 / (1 + np.exp(-(x - c) / w))
    spec *= edge(f, low, low * .12 + 8) * (1 - edge(f, high, high * .10 + 8))
    if slope:
        spec *= (np.maximum(f, 40) / 1000) ** slope
    y = np.fft.irfft(spec, n)
    return y / (np.sqrt(np.mean(y ** 2)) + 1e-9) * .3


def partials(t, modes):
    return sum(a * np.sin(2 * np.pi * f * t + p) * np.exp(-t * k) for f, a, k, p in modes)


def place(into, y, at):
    i = int(at * RATE)
    n = min(len(y), len(into) - i)
    if n > 0:
        into[i:i + n] += y[:n]
    return into


def hall(y, rng, seconds=.9, wet=.18):
    """A small arena: early slaps off the glass, then a soft diffuse tail."""
    t = span(seconds)
    ir = noise(rng, seconds, 200, 3800) * np.exp(-t * 6.5)
    ir[:int(.018 * RATE)] = 0
    for at, a in ((.021, .9), (.034, .6), (.049, .5), (.071, .35)):
        ir[int(at * RATE)] += a
    n = len(y) + len(ir)
    size = 1 << int(np.ceil(np.log2(n)))
    w = np.fft.irfft(np.fft.rfft(y, size) * np.fft.rfft(ir, size), size)[:n]
    out = np.zeros(n)
    out[:len(y)] += y
    return out + w / (np.abs(w).max() + 1e-9) * np.abs(y).max() * wet


# --- Stick and puck ------------------------------------------------------
def crack(rng, seconds, body, bright, scrape):
    t = span(seconds)
    y = noise(rng, seconds, 1400, 9000, -.3) * decay(t, 210, .0004) * 2.2 * bright
    y += partials(t, [(body, .75, 46, 0), (body * 2.31, .42, 70, .5), (body * 3.87, .26, 95, 1.1), (body * 6.1, .16, 130, 2)])
    y += noise(rng, seconds, 2400, 7600) * np.clip(t / .02, 0, 1) * np.exp(-t * 24) * scrape
    return y


for i in range(3):
    @sound(f"shot_{i+1}", .72)
    def make(rng, i=i):
        return crack(rng, .24, 330 + 28 * i, .8, .42)

    @sound(f"pass_{i+1}", .46)
    def make(rng, i=i):
        return crack(rng, .15, 520 + 55 * i, .34, .26)

    @sound(f"receive_{i+1}", .36)
    def make(rng, i=i):
        t = span(.09)
        return crack(rng, .09, 690 + 70 * i, .26, .05) * np.exp(-t * 12)

for i in range(2):
    @sound(f"slap_{i+1}", .95)
    def make(rng, i=i):
        t = span(.42)
        y = np.pad(crack(rng, .34, 262 + 24 * i, 1.35, .5), (0, len(t) - int(.34 * RATE)))
        y += 1.1 * np.sin(2 * np.pi * (74 * t + 3.2 * (1 - np.exp(-t * 34)))) * decay(t, 17, .002)
        return np.tanh(y * 1.25)

for i in range(3):
    @sound(f"board_{i+1}", .62)
    def make(rng, i=i):
        # A hollow dasher board thud with the plexiglass buzzing above it.
        t = span(.46)
        f = 96 + 13 * i
        y = partials(t, [(f, 1.0, 17, 0), (f * 1.94, .75, 21, .4), (f * 3.2, .55, 25, 1.3)])
        y += noise(rng, .46, 300, 2300, -.5) * decay(t, 42) * 1.3
        y += partials(t, [(431 + 31 * i, .13, 13, 0), (706 + 22 * i, .10, 15, 1), (1130, .05, 19, 2)]) * (1 + .7 * np.sin(2 * np.pi * 37 * t))
        return y


@sound("post", .78, .05)
def make(rng):
    # Free steel pipe: strongly inharmonic partials with a slow beat.
    t = span(1.25)
    y = partials(t, [(1174, .9, 4.2, 0), (1181, .55, 4.6, 1), (2467, .62, 6.3, .4), (3948, .40, 9, 1.8), (5633, .22, 14, 2.4), (596, .30, 9, .6)])
    y += noise(rng, 1.25, 2200, 11000) * decay(t, 260, .0003) * 1.5
    return hall(y, rng, .8, .16)


@sound("net", .42)
def make(rng):
    t = span(.38)
    y = noise(rng, .38, 700, 4200, -.6) * np.clip(t / .012, 0, 1) * np.exp(-t * 13)
    return y * (1 + .55 * np.sin(2 * np.pi * 46 * t)) + .3 * np.sin(2 * np.pi * 104 * t) * decay(t, 30)


@sound("stick_break", .82)
def make(rng):
    y = np.zeros(int(.5 * RATE))
    place(y, crack(rng, .2, 740, 1.9, .2), 0)
    for at, f in ((.027, 1130), (.048, 890), (.083, 1390), (.131, 1010), (.19, 1510)):
        place(y, crack(rng, .1, f, .7, .1) * (.62 - at), at)
    return np.tanh(y)


# --- Bodies --------------------------------------------------------------
def thud(rng, seconds, f, weight, cloth):
    t = span(seconds)
    y = weight * np.sin(2 * np.pi * (f * t + f * .045 * (1 - np.exp(-t * 42)))) * decay(t, 13, .002)
    # Phone speakers drop the bass, so the blow also needs weight in the mids.
    y += weight * .55 * np.sin(2 * np.pi * f * 3.07 * t + .6) * decay(t, 21, .002)
    return y + noise(rng, seconds, 160, 1500, -.45) * decay(t, 23, .002) * cloth * 1.25


for i in range(3):
    @sound(f"hit_{i+1}", .86)
    def make(rng, i=i):
        y = thud(rng, .36, 70 + 7 * i, 1.0, 1.7)
        return np.tanh(y * 1.3)


@sound("hit_big", 1.0, .04)
def make(rng):
    y = np.zeros(int(.95 * RATE))
    place(y, thud(rng, .5, 57, 1.35, 2.1), 0)
    t = span(.85)
    # The whole pane of glass shudders in its stanchions.
    glass = partials(t, [(188, .5, 7, 0), (317, .42, 8, 1), (529, .3, 9, 2), (872, .2, 11, .4), (1430, .1, 14, 1)])
    place(y, glass * (.55 + .45 * np.sign(np.sin(2 * np.pi * 29 * t))) * .55, .012)
    place(y, noise(rng, .5, 900, 5200, -.4) * np.exp(-span(.5) * 11) * .5, .015)
    return hall(np.tanh(y * 1.3), rng, .7, .14)


for i in range(2):
    @sound(f"save_{i+1}", .82)
    def make(rng, i=i):
        # Leather pad: a dead, chesty slap.
        t = span(.3)
        y = thud(rng, .3, 128 + 21 * i, .8, 1.5)
        return np.tanh(y + noise(rng, .3, 900, 3300) * decay(t, 80) * .9)

    @sound(f"punch_{i+1}", .84)
    def make(rng, i=i):
        t = span(.24)
        y = thud(rng, .24, 104 + 16 * i, .85, 1.6) + noise(rng, .24, 1300, 4800) * decay(t, 120) * 1.2
        return np.tanh(y * 1.4)


@sound("whoosh", .34)
def make(rng):
    t = span(.26)
    return noise(rng, .26, 500, 3600, -.3) * np.sin(np.pi * np.clip(t / .26, 0, 1)) ** 2


# --- Skates --------------------------------------------------------------
for i in range(4):
    @sound(f"skate_{i+1}", .20)
    def make(rng, i=i):
        seconds = .13 + .015 * i
        t = span(seconds)
        return noise(rng, seconds, 2100 + 260 * i, 7400) * np.sin(np.pi * t / seconds) ** 1.5 * (1 + .3 * np.sin(2 * np.pi * 90 * t))

for i in range(2):
    @sound(f"stop_{i+1}", .42)
    def make(rng, i=i):
        t = span(.36)
        low = noise(rng, .36, 1200, 4200) * np.exp(-t * 9)
        high = noise(rng, .36, 4200, 11000) * np.exp(-t * 15)
        return (low + high) * np.clip(t / .025, 0, 1) * (1 + .25 * np.sin(2 * np.pi * (70 - 90 * t) * t))


# --- Officials and building ---------------------------------------------
def whistle_blast(rng, seconds):
    # Pea whistle: two close chambers, chopped by the rolling pea.
    t = span(seconds)
    rise = 1 - np.exp(-t * 55)
    trill = np.sin(2 * np.pi * 31 * t + 1.5 * np.sin(2 * np.pi * 5 * t))
    phase = 2 * np.pi * np.cumsum(2540 * (.965 + .035 * rise) + 62 * trill) / RATE
    y = np.sin(phase) + .62 * np.sin(phase * 1.094 + .7) + .16 * np.sin(phase * 2.02)
    y += noise(rng, seconds, 1900, 6400) * .8
    return y * (.74 + .26 * trill) * rise * np.clip((seconds - t) / .045, 0, 1)


@sound("whistle", .50, .05)
def make(rng):
    return hall(whistle_blast(rng, .30), rng, .8, .22)


@sound("whistle_stop", .52, .05)
def make(rng):
    y = np.zeros(int(.92 * RATE))
    place(y, whistle_blast(rng, .17), 0)
    place(y, whistle_blast(rng, .58), .23)
    return hall(y, rng, .8, .22)


@sound("horn", .95, .1)
def make(rng):
    # A home-made three-trumpet air horn in B flat, a touch out of tune.
    seconds = 2.1
    t = span(seconds)
    y = np.zeros_like(t)
    for f, a in ((116.5, .8), (174.9, .75), (233.4, 1), (294.1, .62), (349.0, .4)):
        glide = f * (1 - .07 * np.exp(-t * 16))
        phase = np.cumsum(glide * (1 + .0016 * np.sin(2 * np.pi * 5.1 * t + f))) / RATE
        y += a * sum(np.sin(2 * np.pi * k * phase) / k ** 1.05 for k in range(1, 15))
    y += noise(rng, seconds, 400, 3200) * .35
    y = np.tanh(y * .55) * np.clip(t / .045, 0, 1) * np.clip((seconds - t) / .16, 0, 1)
    return hall(y, rng, 1.2, .30)


@sound("buzzer", .62, .06)
def make(rng):
    seconds = 1.05
    t = span(seconds)
    y = sum(np.sign(np.sin(2 * np.pi * f * t)) for f in (147, 196.6, 293.2)) / 3
    kernel = np.ones(7) / 7
    y = np.convolve(y, kernel, "same") * np.clip(t / .008, 0, 1) * np.clip((seconds - t) / .05, 0, 1)
    return hall(y, rng, .9, .25)


@sound("tick", .30)
def make(rng):
    t = span(.07)
    return np.sin(2 * np.pi * 1320 * t) * decay(t, 60) + .4 * np.sin(2 * np.pi * 2640 * t) * decay(t, 90)


@sound("fever", .50, .05)
def make(rng):
    y = np.zeros(int(.8 * RATE))
    for j, f in enumerate((392, 494, 587, 784, 988)):
        t = span(.34)
        tone = (np.sin(2 * np.pi * f * t) + .5 * np.sin(4 * np.pi * f * t) + .22 * np.sin(6 * np.pi * f * t)) * decay(t, 9, .004)
        place(y, tone, .07 * j)
    return hall(y, rng, .5, .2)


# --- The crowd -----------------------------------------------------------
VOWELS = {"ah": ((730, 1), (1090, .55), (2440, .2)), "oh": ((570, 1), (840, .5), (2410, .1)), "oo": ((330, 1), (870, .35), (2240, .06)), "eh": ((530, 1), (1840, .4), (2480, .2))}


def voice(rng, t, pitch, vowel, breath=.2):
    """One spectator: a harmonic stack weighted by vowel formants."""
    wob = 1 + .012 * np.sin(2 * np.pi * rng.uniform(4, 6.5) * t + rng.uniform(0, 6)) + .02 * np.sin(2 * np.pi * rng.uniform(.4, 1.3) * t + rng.uniform(0, 6))
    phase = 2 * np.pi * np.cumsum(pitch * wob) / RATE + rng.uniform(0, 6)
    mean = float(np.mean(pitch))
    y = np.zeros_like(t)
    for k in range(1, 18):
        f = mean * k
        if f > 3600:
            break
        amp = sum(a / (1 + ((f - c) / (70 + c * .09)) ** 2) for c, a in VOWELS[vowel])
        y += amp * np.sin(k * phase)
    return y


def crowd_bed(rng, seconds):
    """Periodic murmur: every layer is built from whole cycles, so it loops."""
    n = int(seconds * RATE)
    t = np.arange(n) / RATE
    y = np.zeros(n)
    for low, high, a in ((160, 420, .9), (380, 900, 1.0), (850, 1700, .5), (1700, 3600, .2)):
        m = np.ones(n)
        for _ in range(5):
            m += .17 * np.sin(2 * np.pi * rng.integers(1, int(seconds * 3.2)) / seconds * t + rng.uniform(0, 6))
        y += noise(rng, seconds, low, high, -.25) * a * m
    # Single voices and claps wrap around the end of the loop.
    for _ in range(int(seconds * 5)):
        length = rng.uniform(.25, .8)
        s = span(length)
        base = rng.choice([rng.uniform(105, 170), rng.uniform(190, 290)])
        v = voice(rng, s, base * (1 + rng.uniform(-.12, .16) * np.sin(np.pi * s / length)), rng.choice(list(VOWELS)))
        v *= np.sin(np.pi * s / length) ** 1.2 * rng.uniform(.012, .04)
        at = (int(rng.random() * n) + np.arange(len(v))) % n
        np.add.at(y, at, v)
    for _ in range(int(seconds * 3)):
        s = span(.05)
        c = noise(rng, .05, 900, 3400) * decay(s, 95) * rng.uniform(.1, .32)
        at = (int(rng.random() * n) + np.arange(len(c))) % n
        np.add.at(y, at, c)
    return y


@sound("crowd", .55, 0)
def make(rng):
    return crowd_bed(rng, 9.0)


@sound("cheer", .92, .35)
def make(rng):
    seconds = 4.4
    t = span(seconds)
    env = np.clip(t / .22, 0, 1) ** .7 * np.exp(-np.maximum(t - 1.1, 0) * .95)
    y = noise(rng, seconds, 420, 1500, -.2) * 1.0 + noise(rng, seconds, 1300, 3900, -.4) * .75
    for _ in range(54):
        at, length = rng.uniform(0, 1.7), rng.uniform(.6, 1.9)
        s = span(length)
        base = rng.choice([rng.uniform(150, 260), rng.uniform(270, 460)])
        v = voice(rng, s, base * (1 + .22 * np.sin(np.pi * np.clip(s / length, 0, 1) ** .6)), rng.choice(["ah", "eh", "ah", "oh"]))
        place(y, v * np.sin(np.pi * s / length) ** .7 * rng.uniform(.03, .10), at)
    for _ in range(210):
        s = span(.045)
        place(y, noise(rng, .045, 1000, 4200) * decay(s, 100) * rng.uniform(.2, .6), rng.uniform(.3, 3.4))
    for _ in range(4):
        length = rng.uniform(.35, .6)
        s = span(length)
        f = rng.uniform(1700, 2300)
        w = np.sin(2 * np.pi * np.cumsum(f * (1 + .28 * np.sin(np.pi * s / length))) / RATE)
        place(y, w * np.sin(np.pi * s / length) * .13, rng.uniform(.5, 2.2))
    return hall(y * env, rng, 1.0, .2)


@sound("ooh", .66, .2)
def make(rng):
    seconds = 1.5
    t = span(seconds)
    y = noise(rng, seconds, 260, 1100, -.4) * .5
    for _ in range(46):
        base = rng.choice([rng.uniform(120, 190), rng.uniform(210, 330)])
        drop = 1 + .16 * np.exp(-((t - .3) / .24) ** 2) - .15 * np.clip((t - .45) / 1, 0, 1)
        v = voice(rng, t, base * drop, rng.choice(["oo", "oh", "oo"]))
        y += v * rng.uniform(.03, .08) * np.clip((t - rng.uniform(0, .12)) / .13, 0, 1)
    return hall(y * np.exp(-np.maximum(t - .5, 0) * 2.7), rng, .9, .2)


@sound("groan", .55, .2)
def make(rng):
    seconds = 1.7
    t = span(seconds)
    y = noise(rng, seconds, 180, 800, -.4) * .5
    for _ in range(40):
        base = rng.choice([rng.uniform(95, 150), rng.uniform(170, 250)])
        v = voice(rng, t, base * (1.1 - .32 * np.clip(t / 1.3, 0, 1)), rng.choice(["oh", "ah", "oo"]))
        y += v * rng.uniform(.03, .08) * np.clip((t - rng.uniform(0, .2)) / .16, 0, 1)
    return hall(y * np.exp(-np.maximum(t - .6, 0) * 2.4), rng, .9, .2)


# --- Menus ---------------------------------------------------------------
def blip(notes, step, k, colour=.28):
    y = np.zeros(int((step * len(notes) + .16) * RATE))
    for j, f in enumerate(notes):
        t = span(.15)
        tone = np.sin(2 * np.pi * f * t) + colour * np.sign(np.sin(2 * np.pi * f * t)) + .2 * np.sin(4 * np.pi * f * t)
        place(y, tone * decay(t, k, .002), step * j)
    return y


@sound("ui_move", .20)
def make(rng):
    return blip([740], 0, 58, .12)


@sound("ui_ok", .36)
def make(rng):
    return blip([587, 880], .055, 26)


@sound("ui_back", .30)
def make(rng):
    return blip([587, 440], .055, 30)


@sound("ui_deny", .32)
def make(rng):
    return blip([196, 185], .08, 24, .5)


def render(name):
    make, gain, tail = SOUNDS[name]
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    y = np.asarray(make(rng), float)
    if tail:
        n = min(len(y), int(tail * RATE))
        y[-n:] *= np.linspace(1, 0, n)
        # Trim the inaudible end so voices free up quickly.
        loud = np.nonzero(np.abs(y) > np.abs(y).max() * .0025)[0]
        y = y[:loud[-1] + 1]
        y -= y.mean() * np.linspace(1, 0, len(y))
        y[-min(len(y), 160):] *= np.linspace(1, 0, min(len(y), 160))
    else:
        y -= y.mean()
    y = y / np.abs(y).max() * gain * .94
    pcm = np.round(y * 32767).astype("<i2").tobytes()
    out = io.BytesIO()
    with wave.open(out, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(pcm)
    return out.getvalue()


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    stale = []
    total = 0
    for name in SOUNDS:
        data = render(name)
        path = OUT / (name + ".wav")
        total += len(data)
        if "--check" in sys.argv:
            if not path.exists() or path.read_bytes() != data:
                stale.append(name)
        else:
            path.write_bytes(data)
    print(f"{len(SOUNDS)} sounds, {total/1024:.0f} KB" + (f", out of date: {stale}" if stale else ""))
    sys.exit(bool(stale))
