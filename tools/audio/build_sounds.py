"""Gera os efeitos sonoros e a música da Paçoca Adventure por síntese.

Rodar com Python 3 e numpy (o ffmpeg é usado para gravar a música em OGG):
    python tools/audio/build_sounds.py

Saídas:
    assets/audio/sfx/*.wav        efeitos curtos (mono, 44,1 kHz)
    assets/audio/music/corrida.ogg  música em loop (32 s, 120 bpm)

Tudo é feito aqui, sem amostras de terceiros: dá para ajustar um som
mexendo nos números e rodando de novo.
"""
import os
import shutil
import subprocess
import wave

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SFX_DIR = os.path.join(ROOT, "assets", "audio", "sfx")
MUSIC_DIR = os.path.join(ROOT, "assets", "audio", "music")
RATE = 44100
BPM = 120
BEAT = 60.0 / BPM
OGG_QUALITY = "4"  # qualidade do Vorbis (0 a 10)
RNG = np.random.default_rng(7)  # semente fixa: o mesmo som a cada execução


# ---------------------------------------------------------------- utilidades
def midi_hz(note):
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def timeline(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def envelope(n, attack, decay, sustain=0.0, release=None):
    """Ataque linear e queda exponencial (decay = tempo para cair a ~37%)."""
    t = np.arange(n) / RATE
    env = np.exp(-t / max(decay, 1e-4)) * (1 - sustain) + sustain
    if attack > 0:
        env *= np.clip(t / attack, 0.0, 1.0)
    if release:
        env *= np.clip((t[-1] - t) / release, 0.0, 1.0)
    return env


def sweep(f0, f1, seconds, curve=1.0):
    """Fase de um tom que desliza de f0 a f1 (curve > 1 demora a sair de f0)."""
    t = timeline(seconds)
    k = (t / seconds) ** curve
    freq = f0 + (f1 - f0) * k
    return 2 * np.pi * np.cumsum(freq) / RATE


def lowpass(x, cutoff):
    """Passa-baixa de um polo (suaviza ruído e timbres)."""
    a = np.exp(-2 * np.pi * cutoff / RATE)
    y = np.empty_like(x)
    acc = 0.0
    for i, v in enumerate(x):
        acc = (1 - a) * v + a * acc
        y[i] = acc
    return y


def noise(seconds):
    return RNG.uniform(-1, 1, int(seconds * RATE))


def normalize(x, peak=0.89):
    m = np.max(np.abs(x))
    return x if m == 0 else x * (peak / m)


def fade_edges(x, ms=4):
    n = int(RATE * ms / 1000)
    x = x.copy()
    x[:n] *= np.linspace(0, 1, n)
    x[-n:] *= np.linspace(1, 0, n)
    return x


def write_wav(path, x):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(path, "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data.tobytes())


def mix_at(buffer, sound, start):
    """Soma um som no buffer a partir do segundo `start`, dando a volta no fim (para a música em loop)."""
    i = int(round(start * RATE)) % len(buffer)
    end = i + len(sound)
    if end <= len(buffer):
        buffer[i:end] += sound
    else:
        cut = len(buffer) - i
        buffer[i:] += sound[:cut]
        buffer[:end - len(buffer)] += sound[cut:]


def layer(parts):
    """Junta sons (som, início em segundos) num buffer do tamanho certo, sem dar a volta."""
    n = max(int(round(start * RATE)) + len(sound) for sound, start in parts)
    out = np.zeros(n)
    for sound, start in parts:
        i = int(round(start * RATE))
        out[i:i + len(sound)] += sound
    return out


# ---------------------------------------------------------------- instrumentos
def bell(freq, seconds, decay=0.12):
    """Sininho brilhante (fundamental + parcial inarmônico)."""
    t = timeline(seconds)
    tone = np.sin(2 * np.pi * freq * t) + 0.35 * np.sin(2 * np.pi * freq * 2.76 * t) * np.exp(-t / (decay * 0.4))
    return tone * envelope(len(t), 0.002, decay)


def marimba(freq, seconds):
    t = timeline(seconds)
    tone = np.sin(2 * np.pi * freq * t) + 0.25 * np.sin(2 * np.pi * freq * 4.0 * t) * np.exp(-t / 0.03)
    return tone * envelope(len(t), 0.003, 0.28)


def pluck(freq, seconds, brightness=0.5, decay=0.996):
    """Corda dedilhada (Karplus-Strong), como um cavaquinho."""
    n = int(seconds * RATE)
    period = max(2, int(round(RATE / freq)))
    burst = lowpass(RNG.uniform(-1, 1, period), 1500 + 6000 * brightness)
    out = np.zeros(n + period)
    out[:period] = burst
    pos = period
    while pos < n + period:
        block = out[pos - period:pos]
        shifted = np.concatenate(([block[-1] if pos > period else 0.0], block[:-1]))
        size = min(period, n + period - pos)
        out[pos:pos + size] = (0.5 * (block + shifted) * decay)[:size]
        pos += size
    out = out[period:period + n]
    return out * envelope(n, 0.001, seconds, release=0.02)


def soft_bass(freq, seconds):
    t = timeline(seconds)
    tone = np.sin(2 * np.pi * freq * t) + 0.3 * np.sin(4 * np.pi * freq * t)
    return tone * envelope(len(t), 0.006, 0.35, release=0.03)


def kick():
    t = timeline(0.25)
    return np.sin(sweep(150, 45, 0.25, 0.4)) * envelope(len(t), 0.001, 0.08)


def clap():
    return lowpass(noise(0.15), 3500) * envelope(int(0.15 * RATE), 0.001, 0.04)


def shaker(accent=1.0):
    x = noise(0.06)
    x = x - lowpass(x, 5000)  # só o chiado agudo
    return x * envelope(len(x), 0.004, 0.018) * accent


# ---------------------------------------------------------------- efeitos
def sfx_coin():
    # dois sininhos subindo (mi e si), como moedinha de jogo
    return layer([(bell(midi_hz(88), 0.12, 0.05), 0.0), (bell(midi_hz(95), 0.3, 0.1), 0.055)])


def sfx_jump():
    seconds = 0.24
    t = timeline(seconds)
    tone = np.sin(sweep(260, 720, seconds, 0.6)) + 0.2 * np.sin(2 * sweep(260, 720, seconds, 0.6))
    return tone * envelope(len(t), 0.005, 0.12)


def sfx_slide():
    seconds = 0.38
    x = noise(seconds)
    swish = lowpass(x, 1800) - lowpass(x, 300)
    return swish * np.sin(np.linspace(0, np.pi, len(x))) ** 1.5


def sfx_lane():
    seconds = 0.14
    x = noise(seconds)
    swish = lowpass(x, 4000) - lowpass(x, 900)
    return swish * np.sin(np.linspace(0, np.pi, len(x))) ** 2 * 0.7


def sfx_magnet():
    # arpejo brilhante subindo, com um brilho contínuo por baixo
    notes = [72, 76, 79, 84, 88]
    parts = [(bell(midi_hz(note), 0.35, 0.09) * (0.7 + 0.08 * i), i * 0.07) for i, note in enumerate(notes)]
    t = timeline(0.75)
    shimmer = np.sin(2 * np.pi * 1760 * t + 3 * np.sin(2 * np.pi * 7 * t)) * envelope(len(t), 0.05, 0.3) * 0.15
    return layer(parts + [(shimmer, 0.0)])


def sfx_magnet_end():
    return layer([(bell(midi_hz(84), 0.2, 0.06), 0.0), (bell(midi_hz(76), 0.3, 0.1), 0.09)]) * 0.8


def sfx_stumble():
    # tum surdo e um ganidinho curto
    seconds = 0.3
    t = timeline(seconds)
    thud = np.sin(sweep(180, 70, seconds, 0.5)) * envelope(len(t), 0.001, 0.05)
    yip_len = 0.14
    yip = np.sin(sweep(900, 1300, yip_len, 1.5)) * envelope(int(yip_len * RATE), 0.01, 0.05)
    return layer([(thud * 0.9, 0.0), (yip * 0.45, 0.04)])


def sfx_crash():
    # pancada + "uóóón" descendo, de desenho animado
    seconds = 0.9
    t = timeline(seconds)
    hit = lowpass(noise(seconds), 1200) * envelope(len(t), 0.001, 0.04)
    thud = np.sin(sweep(140, 50, seconds, 0.3)) * envelope(len(t), 0.001, 0.12)
    wah_len = 0.7
    phase = sweep(520, 180, wah_len, 0.8)
    vibrato = 0.6 * np.sin(2 * np.pi * 6 * timeline(wah_len))
    wah = (np.sin(phase + vibrato) + 0.3 * np.sin(2 * (phase + vibrato))) * envelope(int(wah_len * RATE), 0.02, 0.4)
    return layer([(hit * 0.6 + thud, 0.0), (wah * 0.5, 0.12)])


def sfx_record():
    # fanfarra curtinha para novo recorde
    parts = [(marimba(midi_hz(note), 0.3), i * 0.11) for i, note in enumerate([72, 76, 79])]
    parts += [(marimba(midi_hz(note), 0.8) * 0.7, 0.36) for note in (72, 76, 79, 84)]
    return layer(parts)


def sfx_tap():
    t = timeline(0.06)
    return np.sin(2 * np.pi * 1200 * t) * envelope(len(t), 0.001, 0.012)


SFX = {
    "coin": sfx_coin,
    "jump": sfx_jump,
    "slide": sfx_slide,
    "lane": sfx_lane,
    "magnet": sfx_magnet,
    "magnet_end": sfx_magnet_end,
    "stumble": sfx_stumble,
    "crash": sfx_crash,
    "record": sfx_record,
    "tap": sfx_tap,
}


# ---------------------------------------------------------------- música
# Progressão por compasso (fundamental MIDI e acorde em graus da escala)
CHORDS = {
    "C": [60, 64, 67], "Am": [57, 60, 64], "F": [53, 57, 60], "G": [55, 59, 62],
    "Em": [52, 55, 59], "Dm": [50, 53, 57], "G7": [55, 59, 62, 65],
}
PROGRESSION = ["C", "Am", "F", "G", "C", "Am", "Dm", "G7",
               "F", "G", "Em", "Am", "F", "G", "C", "C"]
# Melodia: (tempo de início em batidas, duração em batidas, nota MIDI). 4 batidas por compasso.
MELODY_A = [
    (0, 1, 76), (1, 0.5, 79), (1.5, 0.5, 76), (2, 1, 72), (3, 1, 74),
    (4, 1, 76), (5, 0.5, 72), (5.5, 0.5, 69), (6, 2, 72),
    (8, 1, 77), (9, 0.5, 76), (9.5, 0.5, 74), (10, 1, 72), (11, 1, 69),
    (12, 1.5, 71), (13.5, 0.5, 72), (14, 1, 74), (15, 1, 79),
    (16, 1, 76), (17, 0.5, 79), (17.5, 0.5, 76), (18, 1, 72), (19, 1, 74),
    (20, 1, 76), (21, 0.5, 79), (21.5, 0.5, 81), (22, 2, 79),
    (24, 1, 77), (25, 1, 74), (26, 0.5, 77), (26.5, 0.5, 79), (27, 1, 81),
    (28, 1, 79), (29, 1, 77), (30, 1, 74), (31, 1, 71),
]
MELODY_B = [
    (32, 0.5, 81), (32.5, 0.5, 79), (33, 1, 77), (34, 1, 81), (35, 1, 84),
    (36, 1, 83), (37, 0.5, 81), (37.5, 0.5, 79), (38, 2, 74),
    (40, 0.5, 79), (40.5, 0.5, 76), (41, 1, 71), (42, 1, 76), (43, 1, 79),
    (44, 1, 81), (45, 0.5, 79), (45.5, 0.5, 76), (46, 2, 72),
    (48, 0.5, 81), (48.5, 0.5, 79), (49, 1, 77), (50, 1, 81), (51, 1, 84),
    (52, 1, 83), (53, 0.5, 84), (53.5, 0.5, 86), (54, 2, 83),
    (56, 1, 84), (57, 1, 79), (58, 1, 76), (59, 1, 79),
    (60, 2, 72), (62, 1, 74), (63, 1, 79),
]


def build_music():
    bars = len(PROGRESSION)
    total = bars * 4 * BEAT
    mix = np.zeros(int(round(total * RATE)))
    drums = np.zeros_like(mix)
    for bar, name in enumerate(PROGRESSION):
        chord = CHORDS[name]
        bar_start = bar * 4 * BEAT
        # baixo: fundamental e quinta, pulando oitava
        root = chord[0] - 12
        for beat, note in ((0, root), (1.5, root + 7), (2, root + 12), (3, root + 7)):
            mix_at(mix, soft_bass(midi_hz(note), BEAT * 0.9) * 0.55, bar_start + beat * BEAT)
        # cavaquinho: batida em colcheias com acentos
        for k, accent in enumerate((1.0, 0.0, 0.6, 0.8, 0.0, 0.7, 0.6, 0.0)):
            if accent == 0.0:
                continue
            for j, note in enumerate(chord[:3]):
                mix_at(mix, pluck(midi_hz(note + 12), BEAT * 0.8, 0.4) * 0.16 * accent,
                       bar_start + k * BEAT / 2 + j * 0.008)
        # bateria leve
        for beat in (0, 2):
            mix_at(drums, kick() * 0.7, bar_start + beat * BEAT)
        for beat in (1, 3):
            mix_at(drums, clap() * 0.3, bar_start + beat * BEAT)
        for k in range(8):
            mix_at(drums, shaker(0.35 if k % 2 else 0.2), bar_start + k * BEAT / 2)
    for start, length, note in MELODY_A + MELODY_B:
        mix_at(mix, marimba(midi_hz(note), max(length * BEAT, 0.3)) * 0.42, start * BEAT)
        # eco de sininho uma oitava acima, bem baixinho
        mix_at(mix, bell(midi_hz(note + 12), 0.25, 0.06) * 0.06, start * BEAT + 0.01)
    out = mix + drums
    # eco curto (delay de colcheia pontuada) para dar ambiência
    delay = int(round(BEAT * 0.75 * RATE))
    out = out + 0.18 * np.roll(out, delay)
    return normalize(out, 0.8)


def write_ogg(path, x):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".tmp.wav"
    write_wav(tmp, x)
    ffmpeg = shutil.which("ffmpeg")
    if ffmpeg is None:
        raise SystemExit("ffmpeg não encontrado: instale para gravar a música em OGG")
    subprocess.run([ffmpeg, "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", OGG_QUALITY, path],
                   check=True)
    os.remove(tmp)


def main():
    for name, fn in SFX.items():
        path = os.path.join(SFX_DIR, name + ".wav")
        write_wav(path, fade_edges(normalize(fn())))
        print("efeito:", os.path.relpath(path, ROOT))
    path = os.path.join(MUSIC_DIR, "corrida.ogg")
    write_ogg(path, build_music())
    print("música:", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
