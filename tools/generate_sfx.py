#!/usr/bin/env python3
"""Génère les bruitages et la musique de combat (WAV 16 bits) sans dépendance externe.

Usage : python3 tools/generate_sfx.py   (écrit dans assets/audio/)
"""
import math
import os
import random
import struct
import wave

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = random.Random(7)


def save(name, samples, sr=SR):
    os.makedirs(OUT, exist_ok=True)
    peak = max(1e-6, max(abs(s) for s in samples))
    gain = 0.9 / peak
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * gain)) * 32767)) for s in samples))


def n(sec):
    return int(sec * SR)


def env(i, total, attack=0.005, decay_pow=2.0):
    t = i / SR
    a = min(1.0, t / attack) if attack > 0 else 1.0
    return a * (1.0 - i / total) ** decay_pow


def lowpass(x, k):
    """Filtre passe-bas d'ordre 1 (k entre 0 et 1, petit = plus sourd)."""
    y, out = 0.0, []
    for s in x:
        y += k * (s - y)
        out.append(y)
    return out


def noise(total):
    return [rng.uniform(-1, 1) for _ in range(total)]


def sweep_tone(total, f0, f1, shape=math.sin):
    ph, out = 0.0, []
    for i in range(total):
        f = f0 + (f1 - f0) * i / total
        ph += 2 * math.pi * f / SR
        out.append(shape(ph))
    return out


def mix(*tracks):
    size = max(len(t) for t in tracks)
    return [sum(t[i] for t in tracks if i < len(t)) for i in range(size)]


def punch(heavy=False):
    total = n(0.32 if heavy else 0.18)
    body = sweep_tone(total, 180 if heavy else 260, 45, math.sin)
    nz = lowpass(noise(total), 0.35 if heavy else 0.6)
    out = []
    for i in range(total):
        e_body = env(i, total, 0.001, 3.0)
        e_nz = env(i, total, 0.0005, 8.0)
        out.append(body[i] * e_body * (1.2 if heavy else 0.8) + nz[i] * e_nz * 1.1)
    if heavy:  # craquement d'impact
        crack = lowpass(noise(n(0.06)), 0.9)
        out = mix(out, [c * (1 - i / len(crack)) ** 2 * 0.8 for i, c in enumerate(crack)])
    return out


def whoosh(sec=0.22, bright=0.25):
    total = n(sec)
    nz = noise(total)
    out, y = [], 0.0
    for i in range(total):
        k = bright * math.sin(math.pi * i / total) + 0.02
        y += k * (nz[i] - y)
        out.append(y * math.sin(math.pi * i / total) ** 1.5)
    return out


def guard():
    total = n(0.25)
    tone = mix(sweep_tone(total, 1400, 1300), [0.6 * s for s in sweep_tone(total, 2100, 1950)])
    nz = lowpass(noise(total), 0.7)
    return [(tone[i] * 0.6 + nz[i] * 0.4 * (1 - i / total) ** 6) * env(i, total, 0.001, 4) for i in range(total)]


def kunai():
    total = n(0.2)
    zing = sweep_tone(total, 2600, 900, lambda p: math.sin(p) + 0.3 * math.sin(3 * p))
    w = whoosh(0.2, 0.5)
    return [zing[i] * env(i, total, 0.002, 3) * 0.5 + w[i] for i in range(total)]


def explosion(sec=0.9):
    total = n(sec)
    nz = noise(total)
    out, y, y2 = [], 0.0, 0.0
    for i in range(total):
        k = 0.25 * (1 - i / total) + 0.02
        y += k * (nz[i] - y)
        y2 += 0.05 * (y - y2)
        out.append((y * 0.6 + y2 * 3.0) * env(i, total, 0.003, 1.6))
    boom = sweep_tone(total, 90, 30)
    return [out[i] + boom[i] * env(i, total, 0.002, 2.5) * 0.9 for i in range(total)]


def energy_shot():
    total = n(0.45)
    tone = sweep_tone(total, 300, 900, lambda p: math.sin(p) + 0.5 * math.sin(2.01 * p))
    w = whoosh(0.45, 0.35)
    return [tone[i] * env(i, total, 0.02, 1.5) * 0.4 + w[i] * 0.9 for i in range(total)]


def charge_loop(sec=1.0):
    total = n(sec)
    out, ph = [], 0.0
    nz = lowpass(noise(total), 0.15)
    for i in range(total):
        t = i / SR
        f = 110 + 8 * math.sin(2 * math.pi * 6 * t)
        ph += 2 * math.pi * f / SR
        hum = math.sin(ph) + 0.4 * math.sin(2 * ph) + 0.25 * math.sin(3.01 * ph)
        crackle = nz[i] * (1.0 + 0.6 * math.sin(2 * math.pi * 3 * t))
        out.append(hum * 0.5 + crackle * 1.5)
    fade = n(0.02)  # boucle sans clic
    for i in range(fade):
        out[i] *= i / fade
        out[-1 - i] *= i / fade
    return out


def transform():
    total = n(1.4)
    rise = sweep_tone(total, 80, 700, lambda p: math.sin(p) + 0.3 * math.sin(2 * p))
    nz = lowpass(noise(total), 0.3)
    out = [rise[i] * (i / total) ** 1.5 * 0.6 + nz[i] * (i / total) * 0.8 for i in range(total)]
    return out + explosion(0.8)


def poof():
    total = n(0.3)
    nz = lowpass(noise(total), 0.4)
    pop = sweep_tone(total, 500, 120)
    return [nz[i] * env(i, total, 0.004, 2.5) + pop[i] * env(i, total, 0.001, 6) * 0.5 for i in range(total)]


def jump():
    total = n(0.15)
    return [s * env(i, total, 0.002, 2) * 0.3 for i, s in enumerate(sweep_tone(total, 300, 600))] and whoosh(0.15, 0.3)


def land():
    total = n(0.12)
    nz = lowpass(noise(total), 0.2)
    return [nz[i] * env(i, total, 0.001, 4) for i in range(total)]


def ui(f=880, sec=0.06):
    total = n(sec)
    return [math.sin(2 * math.pi * f * i / SR) * env(i, total, 0.001, 2) for i in range(total)]


def ui_select():
    return ui(660, 0.07) + ui(990, 0.12)


def gong():
    total = n(2.2)
    partials = [(98, 1.0), (196.5, 0.5), (263, 0.4), (391, 0.25), (523, 0.15)]
    out = []
    for i in range(total):
        t = i / SR
        s = sum(a * math.sin(2 * math.pi * f * t) * math.exp(-t * (1.2 + f / 400)) for f, a in partials)
        out.append(s * min(1, t / 0.004))
    hit = lowpass(noise(n(0.05)), 0.5)
    return mix(out, [h * (1 - i / len(hit)) for i, h in enumerate(hit)])


def ko():
    return mix(punch(True), [0.0] * n(0.05) + explosion(1.2), [0.0] * n(0.1) + gong())


def cutin():
    total = n(0.5)
    sh = sweep_tone(total, 200, 2400, lambda p: 1.0 if math.sin(p) > 0 else -1.0)
    return mix([s * env(i, total, 0.005, 1.5) * 0.25 for i, s in enumerate(sh)], whoosh(0.5, 0.6))


# ---------- Musique : boucle de combat (gamme in-sen, taiko, basse, koto) ----------

def music(bars=16, bpm=132):
    beat = 60.0 / bpm
    total = n(bars * 4 * beat)
    out = [0.0] * total

    def add(start, samples, gain):
        s0 = n(start)
        for i, v in enumerate(samples):
            if s0 + i < total:
                out[s0 + i] += v * gain

    def taiko(big):
        t_len = n(0.45 if big else 0.2)
        body = sweep_tone(t_len, 110 if big else 190, 50 if big else 120)
        nz = lowpass(noise(t_len), 0.3)
        return [(body[i] + nz[i] * 0.4) * env(i, t_len, 0.001, 3) for i in range(t_len)]

    def pluck(freq, sec):
        """Corde pincée Karplus-Strong (koto)."""
        period = max(2, int(SR / freq))
        buf = [rng.uniform(-1, 1) for _ in range(period)]
        res = []
        for i in range(n(sec)):
            v = buf[i % period]
            nxt = buf[(i + 1) % period]
            buf[i % period] = 0.996 * 0.5 * (v + nxt)
            res.append(v)
        return res

    def bass(freq, sec):
        b_len = n(sec)
        return [(math.sin(2 * math.pi * freq * i / SR) + 0.3 * math.sin(4 * math.pi * freq * i / SR))
                * env(i, b_len, 0.005, 1.2) for i in range(b_len)]

    big_drum, small_drum = taiko(True), taiko(False)
    root = 146.83  # ré
    insen = [0, 1, 5, 7, 10, 12, 13, 17, 19]  # demi-tons
    melody_a = [4, 3, 2, 1, 2, -1, 3, 2, 1, 0, 1, 2, -1, 4, 5, 4]
    melody_b = [6, 5, 4, 3, 4, 5, 6, 8, 7, 6, 5, 4, 3, -1, 2, 1]
    bass_line = [0, 0, -2, -5]  # ré, ré, do, la (demi-tons)
    for bar in range(bars):
        t0 = bar * 4 * beat
        for b in range(4):  # taiko
            add(t0 + b * beat, big_drum if b in (0, 2) else small_drum, 0.55)
            if bar % 2 == 1 and b == 3:
                add(t0 + (b + 0.5) * beat, small_drum, 0.4)
            add(t0 + (b + 0.5) * beat, small_drum, 0.18)
        semi = bass_line[(bar // 2) % 4]
        for b in range(4):
            add(t0 + b * beat, bass(root / 2 * 2 ** (semi / 12), beat * 0.9), 0.35)
        if bar >= 4:  # mélodie après l'intro
            mel = melody_a if (bar // 4) % 2 == 0 else melody_b
            for k in range(4):
                idx = mel[(bar % 4) * 4 + k]
                if idx >= 0:
                    f = root * 2 ** (insen[idx] / 12)
                    add(t0 + k * beat, pluck(f * 2, beat * 1.2), 0.5)
    return out


SFX = {
    "hit_light": lambda: punch(False),
    "hit_heavy": lambda: punch(True),
    "guard": guard,
    "swing": lambda: whoosh(0.18, 0.3),
    "swing_heavy": lambda: whoosh(0.3, 0.2),
    "dash": lambda: whoosh(0.25, 0.45),
    "jump": jump,
    "land": land,
    "kunai": kunai,
    "energy_shot": energy_shot,
    "explosion": explosion,
    "charge": charge_loop,
    "transform": transform,
    "poof": poof,
    "ko": ko,
    "gong": gong,
    "cutin": cutin,
    "ui_move": ui,
    "ui_select": ui_select,
}

if __name__ == "__main__":
    for name, fn in SFX.items():
        save(name, fn())
        print("ok", name)
    save("music_battle", music())
    print("ok music_battle")
