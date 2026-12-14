#!/usr/bin/env python3
"""Genera la música (capas en bucle) y los efectos de sonido del juego. Obra propia, sin muestras de terceros.
Uso: python3 tools/make_audio.py  ->  assets/audio/*.wav  (16 bits, mono, 22050 Hz)"""
import os
import subprocess, wave
import numpy as np

SR = 22050
BPM = 92
BEAT = 60.0 / BPM
BAR = 4 * BEAT
BARS = 8
LOOP = BARS * BAR
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(42)

def write(name, x, peak=0.9):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    pcm = (x * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(pcm.tobytes())

def hz(note):  # nota MIDI -> Hz
    return 440.0 * 2 ** ((note - 69) / 12.0)

def env(n, a=0.01, d=0.2, s=0.0, r=0.05, hold=None):
    t = np.arange(n) / SR
    e = np.where(t < a, t / max(a, 1e-6), 1.0)
    e = np.where(t >= a, s + (1 - s) * np.exp(-(t - a) / max(d, 1e-6)), e)
    tail = n / SR - r
    e = np.where(t > tail, e * np.clip((n / SR - t) / max(r, 1e-6), 0, 1), e)
    return e

def osc(f, n, kind="sin", phase=0.0):
    t = np.arange(n) / SR
    ph = 2 * np.pi * f * t + phase
    if kind == "sin":
        return np.sin(ph)
    if kind == "tri":
        return 2 / np.pi * np.arcsin(np.sin(ph))
    if kind == "saw":
        return 2 * ((f * t) % 1.0) - 1
    if kind == "sq":
        return np.sign(np.sin(ph))
    return np.sin(ph)

def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.zeros_like(x)
    p = 0.0
    for i in range(len(x)):
        p = (1 - a) * x[i] + a * p
        y[i] = p
    return y

def place(buf, x, start):
    """Suma x en buf desde start; lo que se sale por el final vuelve al principio (bucle sin cortes)."""
    n = len(buf)
    for i in range(0, len(x), 1 << 30):
        pass
    idx = (start + np.arange(len(x))) % n
    np.add.at(buf, idx, x)

# --- progresión: Am - F - C - G (cada una 2 compases)
CH = [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62]]
ROOT = [45, 41, 36, 43]

def stem_pad():
    buf = np.zeros(int(LOOP * SR))
    for c in range(4):
        start = int(c * 2 * BAR * SR)
        n = int(2 * BAR * SR)
        chord = np.zeros(n)
        for note in CH[c]:
            for det in (-0.4, 0.4):
                chord += osc(hz(note) * (1 + det * 0.004), n, "saw") * 0.12
            chord += osc(hz(note - 12), n, "sin") * 0.2
        chord = lowpass(chord, 900)
        e = env(n, a=0.9, d=100, s=1.0, r=1.2)
        place(buf, chord * e, start)
    return buf

def stem_arp():
    buf = np.zeros(int(LOOP * SR))
    pattern = [0, 1, 2, 1, 2, 1, 0, 2]
    for bar in range(BARS):
        c = bar // 2
        notes = [n + 12 for n in CH[c]] + [CH[c][0] + 24]
        for i in range(8):
            note = notes[pattern[i] % len(notes)] if i % 4 != 3 else notes[3]
            n = int(0.5 * BEAT * 1.6 * SR)
            f = hz(note)
            x = (osc(f, n, "tri") * 0.7 + osc(f * 2, n, "sin") * 0.3) * env(n, a=0.004, d=0.12, r=0.03)
            place(buf, x * 0.5, int((bar * BAR + i * BEAT / 2) * SR))
    return buf

def stem_pulse():
    buf = np.zeros(int(LOOP * SR))
    for bar in range(BARS):
        c = bar // 2
        for beat in range(4):
            # bombo
            n = int(0.25 * SR)
            t = np.arange(n) / SR
            kick = np.sin(2 * np.pi * (55 + 90 * np.exp(-t * 30)) * t) * np.exp(-t * 11)
            if beat in (0, 2):
                place(buf, kick * 0.9, int((bar * BAR + beat * BEAT) * SR))
            # bajo en contratiempo
            for off in (0.5,):
                nb = int(0.38 * BEAT * SR * 1.5)
                f = hz(ROOT[c] + (12 if beat == 3 else 0))
                x = lowpass(osc(f, nb, "saw") * 0.5 + osc(f, nb, "sin") * 0.5, 500) * env(nb, a=0.005, d=0.15, r=0.04)
                place(buf, x * 0.7, int((bar * BAR + (beat + off) * BEAT) * SR))
    return buf

def stem_shimmer():
    buf = np.zeros(int(LOOP * SR))
    scale = [69, 72, 76, 79, 81, 84]
    r = np.random.default_rng(7)
    for bar in range(BARS):
        for i in range(2):
            note = scale[r.integers(0, len(scale))]
            f = hz(note)
            n = int(1.4 * SR)
            x = (osc(f, n, "sin") + 0.4 * osc(f * 2.01, n, "sin") + 0.2 * osc(f * 3.02, n, "sin")) * env(n, a=0.003, d=0.45, r=0.2)
            place(buf, x * 0.4, int((bar * BAR + i * 2 * BEAT + BEAT * 0.5) * SR))
    return buf

def fade_loop(x):
    return x

def sfx_tone(freqs, dur, kind="sin", a=0.005, d=0.1, r=0.03, gap=0.0, vol=1.0):
    parts = []
    for f in freqs:
        n = int(dur * SR)
        parts.append(osc(f, n, kind) * env(n, a=a, d=d, r=r) * vol)
        if gap:
            parts.append(np.zeros(int(gap * SR)))
    return np.concatenate(parts)

def noise_burst(dur, cutoff=3000, decay=0.12, vol=1.0):
    n = int(dur * SR)
    x = rng.standard_normal(n)
    x = lowpass(x, cutoff)
    return x * env(n, a=0.002, d=decay, r=0.02) * vol

def main():
    for name, fn in [("musica_base", stem_pad), ("musica_ritmo", stem_pulse), ("musica_arpa", stem_arp), ("musica_brillo", stem_shimmer)]:
        write(name, fn(), 0.8)
        # la música va en OGG Vorbis (10 veces más pequeña en el APK)
        wav = os.path.join(OUT, name + ".wav")
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", os.path.join(OUT, name + ".ogg")], check=True)
        os.remove(wav)
    write("sfx_clic", sfx_tone([880], 0.05, "sq", d=0.03) * 0.5)
    write("sfx_colocar", np.concatenate([sfx_tone([330], 0.05, "tri", d=0.05), sfx_tone([495], 0.09, "tri", d=0.08)]))
    write("sfx_cinta", sfx_tone([440, 523, 659], 0.04, "tri", d=0.04, gap=0.0) * 0.6)
    write("sfx_demoler", noise_burst(0.22, 1800, 0.08))
    write("sfx_error", sfx_tone([180, 150], 0.12, "sq", d=0.1) * 0.6)
    write("sfx_deshacer", sfx_tone([523, 392], 0.07, "tri", d=0.06))
    write("sfx_entrega", sfx_tone([1318, 1760], 0.05, "sin", d=0.05) * 0.5)
    write("sfx_recoger", sfx_tone([660], 0.06, "sin", d=0.05) * 0.5)
    write("sfx_objetivo", sfx_tone([523, 659, 784, 1046], 0.11, "tri", d=0.1, r=0.04))
    write("sfx_fase", np.concatenate([sfx_tone([392, 523, 659, 784], 0.13, "saw", d=0.12, r=0.05) * 0.5,
                                       sfx_tone([1046], 0.7, "sin", d=0.4, r=0.3)]))
    write("sfx_alerta", sfx_tone([740, 587, 740, 587], 0.1, "sq", d=0.08) * 0.4)
    write("sfx_victoria", np.concatenate([sfx_tone([523, 659, 784, 1046, 1318, 1568], 0.16, "tri", d=0.15, r=0.06),
                                           sfx_tone([2093], 1.0, "sin", d=0.6, r=0.4)]))
    print("audio generado en", os.path.abspath(OUT))

if __name__ == "__main__":
    main()
