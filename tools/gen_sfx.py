"""Генерує піксельні (8-біт) звуки і фонову мелодію в assets/sfx/*.wav.
Запуск: python3 tools/gen_sfx.py   (потрібен numpy)
Будь-який звук можна замінити своїм .wav з тією ж назвою."""
import os, wave
import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "sfx")
rng = np.random.default_rng(7)


def t_axis(dur):
    return np.arange(int(RATE * dur)) / RATE


def square(freq, dur, duty=0.5):
    """Квадратна хвиля; freq може бути масивом (для свіпів)."""
    t = t_axis(dur)
    f = np.broadcast_to(np.asarray(freq, dtype=float), t.shape)
    phase = np.cumsum(f) / RATE
    return np.where((phase % 1.0) < duty, 1.0, -1.0)


def triangle(freq, dur):
    t = t_axis(dur)
    f = np.broadcast_to(np.asarray(freq, dtype=float), t.shape)
    phase = np.cumsum(f) / RATE
    return 4 * np.abs((phase % 1.0) - 0.5) - 1


def noise(dur, step=1):
    """8-бітний шум; step > 1 — нижчий, «грубіший» шум."""
    n = int(RATE * dur)
    v = rng.uniform(-1, 1, n // step + 1)
    return np.repeat(v, step)[:n]


def sweep(f0, f1, dur, curve=1.0):
    t = np.linspace(0, 1, int(RATE * dur))
    return f0 + (f1 - f0) * t ** curve


def env(sig, attack=0.005, decay_pow=1.0):
    n = len(sig)
    e = np.linspace(1, 0, n) ** decay_pow
    a = int(RATE * attack)
    if a > 0:
        e[:a] *= np.linspace(0, 1, a)
    return sig * e


def cat(*parts):
    return np.concatenate(parts)


def silence(dur):
    return np.zeros(int(RATE * dur))


def note(freq, dur, kind="square", duty=0.5, vol=1.0, decay=1.0):
    s = square(freq, dur, duty) if kind == "square" else triangle(freq, dur)
    return env(s, 0.003, decay) * vol


def save(name, sig, vol=0.5):
    os.makedirs(OUT, exist_ok=True)
    sig = np.clip(sig * vol, -1, 1)
    data = (sig * 32767).astype(np.int16)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def mix(*sigs):
    n = max(len(s) for s in sigs)
    out = np.zeros(n)
    for s in sigs:
        out[:len(s)] += s
    return out


NOTE = {n: 440 * 2 ** ((i - 9) / 12) for i, n in enumerate(["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"])}


def hz(name):
    """'C5' -> частота"""
    return NOTE[name[:-1]] * 2 ** (int(name[-1]) - 4)


def sfx():
    # гав-гав: шумовий «вибух» + квадрат, що падає
    woof = mix(env(square(sweep(520, 220, 0.11), 0.11, 0.3), 0.004, 1.5) * 0.8,
               env(noise(0.06, 3), 0.002, 2) * 0.5)
    save("bark", cat(woof, silence(0.07), woof * 0.9), 0.55)
    save("throw", env(noise(0.2, 2) * square(sweep(200, 900, 0.2), 0.2, 0.5) * 0.6 + noise(0.2, 4) * 0.4, 0.05, 1.2), 0.35)
    # розбите скло: дзенькіт високих бліпів + шум
    glass = env(noise(0.35, 1), 0.001, 3) * 0.5
    for k in range(6):
        f = rng.uniform(2200, 4200)
        start = int(RATE * rng.uniform(0, 0.12))
        b = env(square(f, 0.12, 0.25), 0.001, 2) * 0.35
        glass[start:start + len(b)] += b[:len(glass) - start]
    save("glass", glass, 0.45)
    save("hit", env(square(sweep(320, 90, 0.13), 0.13, 0.25), 0.002, 1.2), 0.45)
    save("slime_die", cat(*[note(hz(n), 0.06, duty=0.25) for n in ["G4", "D4", "A3", "D3"]]), 0.4)
    save("coin", cat(note(hz("B5"), 0.06, duty=0.5, decay=0.3), note(hz("E6"), 0.22, duty=0.5, decay=1.5)), 0.35)
    save("hurt", mix(env(square(sweep(260, 80, 0.25), 0.25, 0.5), 0.002, 1), env(noise(0.25, 6), 0.002, 1.5) * 0.6), 0.45)
    save("cast", env(noise(0.3, 2) * 0.5 + square(sweep(300, 1400, 0.3), 0.3, 0.12) * 0.3, 0.08, 1), 0.35)
    splash = env(noise(0.35, 2), 0.004, 1.8) * 0.7
    blip = env(square(sweep(900, 300, 0.15), 0.15, 0.5), 0.002, 2) * 0.3
    splash[:len(blip)] += blip
    save("splash", splash, 0.4)
    save("bite", cat(note(hz("A5"), 0.05, duty=0.25), silence(0.03), note(hz("A5"), 0.05, duty=0.25), silence(0.03), note(hz("E6"), 0.08, duty=0.25)), 0.4)
    save("catch", cat(*[note(hz(n), 0.08, duty=0.5, decay=0.6) for n in ["C5", "E5", "G5"]], note(hz("C6"), 0.3, duty=0.5, decay=1.5)), 0.38)
    save("fail", cat(note(hz("E4"), 0.12, duty=0.5), note(hz("C4"), 0.3, duty=0.5, decay=1.5)), 0.38)
    save("pickup", cat(env(square(sweep(200, 700, 0.12), 0.12, 0.5), 0.002, 0.4), note(hz("E5"), 0.1, duty=0.25)), 0.38)
    save("putdown", env(square(sweep(600, 160, 0.16), 0.16, 0.5), 0.002, 0.8), 0.38)
    save("reel", cat(*[cat(env(noise(0.012, 1), 0.0005, 2) * 0.8, silence(0.025)) for _ in range(3)]), 0.3)
    # город
    save("dig", cat(env(noise(0.09, 4), 0.002, 1.5) * 0.9, silence(0.04), env(noise(0.07, 5), 0.002, 1.8) * 0.6), 0.45)
    save("water", env(noise(0.5, 1) * 0.5 + noise(0.5, 2) * 0.3, 0.06, 0.6), 0.25)
    save("pluck", cat(env(square(sweep(300, 900, 0.07), 0.07, 0.3), 0.002, 1), env(noise(0.05, 2), 0.002, 2) * 0.6), 0.38)
    save("spray", cat(*[env(noise(0.09, 1), 0.01, 1.2) * 0.7 for _ in range(2)]), 0.3)
    save("harvest", cat(env(square(sweep(400, 1000, 0.06), 0.06, 0.5), 0.002, 0.6), note(hz("A5"), 0.06, duty=0.25), note(hz("E6"), 0.12, duty=0.25, decay=1.5)), 0.38)
    save("plant", cat(env(noise(0.05, 3), 0.002, 2) * 0.6, note(hz("C5"), 0.06, duty=0.25), note(hz("G5"), 0.08, duty=0.25, decay=1.5)), 0.35)
    save("sleep", cat(*[note(hz(n), 0.22, kind="tri", vol=0.8, decay=0.7) for n in ["E5", "C5", "G4", "C5"]], note(hz("E5"), 0.6, kind="tri", decay=1.5)), 0.45)
    save("squeak", cat(env(square(sweep(1800, 2600, 0.07), 0.07, 0.25), 0.002, 0.5), env(square(sweep(2400, 1600, 0.06), 0.06, 0.25), 0.002, 1)), 0.3)
    boom = mix(env(noise(0.7, 6), 0.002, 1.6), env(square(sweep(120, 30, 0.5), 0.5, 0.5), 0.002, 1.2) * 0.6)
    save("boom", boom, 0.6)
    # мотор пікапа: рівно 1 секунда з цілою кількістю періодів — зациклюється без клацання
    t_ = t_axis(1.0)
    rumble = (np.where((t_ * 48) % 1.0 < 0.35, 1.0, -1.0) * 0.45 + (4 * np.abs((t_ * 96) % 1.0 - 0.5) - 1) * 0.35)
    rumble *= 0.75 + 0.25 * np.sin(2 * np.pi * 12 * t_)          # такт поршнів
    rumble += np.repeat(rng.uniform(-1, 1, int(RATE / 4) + 1), 4)[:len(t_)] * 0.12
    save("engine", rumble, 0.32)
    # кроки: по 3 варіанти, щоб не звучало як кулемет
    def smooth(x, k):
        return np.convolve(x, np.ones(k) / k, mode="same")
    for i in range(3):
        n = noise(0.13, 1)
        crunch = smooth(n, 3 + i) * 1.4                         # хрумкий сніг: глухий шум…
        for _ in range(9):                                       # …з тріском окремих сніжинок
            p0 = rng.integers(0, len(crunch) - 40)
            grain = env(noise(40 / RATE, 1), 0.0005, 2.5)[:30]
            crunch[p0:p0 + len(grain)] += grain * 0.7
        save(f"step_snow{i + 1}", env(crunch, 0.006, 1.6), 0.22)
        tap = env(noise(0.05, 1), 0.0008, 3.0) * 0.8 + env(square(170 + i * 25, 0.05, 0.5), 0.0008, 3.5) * 0.25
        save(f"step_stone{i + 1}", tap, 0.2)                     # бруківка: короткий твердий стук
    for i in range(2):
        knock = env(triangle(130 + i * 20, 0.08), 0.001, 2.5) * 0.9 + env(smooth(noise(0.08, 1), 4), 0.001, 3) * 0.4
        save(f"step_wood{i + 1}", knock, 0.25)                   # тераса: глухе дерево
    save("click", note(hz("C6"), 0.04, duty=0.25, decay=2), 0.3)
    save("talk", note(hz("G5"), 0.035, duty=0.5, decay=2), 0.22)
    save("quest", cat(*[note(hz(n), 0.1, duty=0.5, decay=0.5) for n in ["G4", "C5", "E5", "G5", "E5"]], note(hz("C6"), 0.45, duty=0.5, decay=1.2)), 0.38)


def music():
    """Спокійний чіптюн-луп: мелодія (квадрат 25%), бас (трикутник), хай-хет (шум)."""
    bpm = 104
    beat = 60 / bpm
    e = beat / 2  # восьма
    chords = ["C", "A", "F", "G"] * 2
    bass_notes = {"C": "C3", "A": "A2", "F": "F2", "G": "G2"}
    melody = [
        "E5 G5 A5 G5 E5 D5 C5 D5", "E5 . C5 . A4 C5 D5 .",
        "C5 D5 F5 E5 D5 C5 A4 C5", "D5 . B4 . G4 B4 D5 .",
        "E5 G5 C6 B5 A5 G5 E5 G5", "A5 . E5 . C5 E5 A5 G5",
        "F5 E5 D5 C5 A4 C5 F5 A5", "G5 F5 D5 B4 D5 . . .",
    ]
    lead, bass, hats = [], [], []
    for bar, ch in enumerate(chords):
        for i, n in enumerate(melody[bar].split()):
            lead.append(silence(e) if n == "." else note(hz(n), e, duty=0.25, vol=0.5, decay=0.8))
        b = hz(bass_notes[ch])
        for k in range(4):
            bass.append(note(b if k % 2 == 0 else b * 2, beat, kind="tri", vol=0.6, decay=0.4))
        for k in range(8):
            h = env(noise(0.03, 1), 0.001, 3) * (0.25 if k % 2 else 0.15)
            hats.append(cat(h, silence(e - 0.03)))
    save("music", mix(cat(*lead), cat(*bass), cat(*hats)), 0.32)


if __name__ == "__main__":
    sfx()
    music()
    print("ok:", sorted(os.listdir(OUT)))
