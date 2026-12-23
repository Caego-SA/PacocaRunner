"""Gera os efeitos sonoros e a música da Paçoca Adventure por síntese.

Rodar com Python 3 e numpy (o ffmpeg é usado para gravar a música em OGG):
    python tools/audio/build_sounds.py

Saídas:
    assets/audio/sfx/*.wav        efeitos curtos (mono, 44,1 kHz)
    assets/audio/music/corrida.ogg  música rock em loop (25,6 s, 150 bpm)
    assets/audio/ambience/chuva.ogg barulho de chuva em loop (8 s), no calçadão com chuva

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
AMBIENCE_DIR = os.path.join(ROOT, "assets", "audio", "ambience")
RATE = 44100
BPM = 150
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


def distort(x, drive):
    """Saturação suave (tanh), como um amplificador de guitarra no talo."""
    return np.tanh(x * drive) / np.tanh(drive)


def power_chord(root, seconds, muted=False):
    """Guitarra distorcida tocando quinta e oitava (power chord).

    muted: abafada com a palma da mão, curtinha e mais grave (estrofe)."""
    notes = (root, root + 7, root + 12)
    tone = sum(pluck(midi_hz(n) * (1 + 0.002 * i), seconds, 0.9, 0.998) for i, n in enumerate(notes))
    tone = distort(tone * 1.4, 6.0)
    tone = lowpass(tone, 1400 if muted else 3200)
    env = envelope(len(tone), 0.002, 0.07 if muted else seconds * 0.9, 0.0 if muted else 0.55, release=0.02)
    return tone * env


def lead(freq, seconds):
    """Guitarra solo: dente de serra com vibrato, distorcida e arredondada."""
    t = timeline(seconds)
    vibrato = 1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip(t / 0.15, 0, 1)
    phase = np.cumsum(freq * vibrato) / RATE
    saw = 2 * (phase - np.floor(phase + 0.5))
    tone = lowpass(distort(saw * 1.5, 3.0), 2600)
    return tone * envelope(len(t), 0.01, seconds, 0.75, release=0.04)


def rock_bass(freq, seconds):
    t = timeline(seconds)
    phase = freq * t
    saw = 2 * (phase - np.floor(phase + 0.5))
    tone = lowpass(distort(saw + np.sin(2 * np.pi * freq * t), 1.8), 700)
    return tone * envelope(len(t), 0.004, 0.25, 0.4, release=0.02)


def kick():
    t = timeline(0.3)
    body = np.sin(sweep(170, 48, 0.3, 0.35)) * envelope(len(t), 0.001, 0.11)
    click = lowpass(noise(0.3), 4000) * envelope(len(t), 0.0005, 0.004)
    return distort(body * 1.3 + click * 0.5, 1.5)


def snare():
    t = timeline(0.25)
    tone = np.sin(sweep(240, 180, 0.25, 0.5)) * envelope(len(t), 0.001, 0.05)
    x = noise(0.25)
    rattle = (x - lowpass(x, 1500)) * envelope(len(t), 0.001, 0.08)
    return tone * 0.6 + rattle


def hihat(open_hat=False):
    seconds = 0.3 if open_hat else 0.06
    x = noise(seconds)
    x = x - lowpass(x, 7000)
    return x * envelope(len(x), 0.001, 0.12 if open_hat else 0.015)


def cymbal():
    x = noise(1.6)
    x = x - lowpass(x, 4500)
    return x * envelope(len(x), 0.002, 0.55)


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


# Desafio de ortografia: só tons, sem ruído, para não mexer no sorteio
# (semente fixa) dos outros sons e da música.
def sfx_challenge():
    # "plim-plom?" de pergunta: duas notas de marimba, a segunda mais alta
    return layer([(marimba(midi_hz(79), 0.25), 0.0), (marimba(midi_hz(84), 0.45), 0.13)])


def sfx_correct():
    # acertou: arpejo de sininhos subindo até a oitava
    notes = [76, 80, 83, 88]
    return layer([(bell(midi_hz(note), 0.4, 0.1) * (0.75 + 0.08 * i), i * 0.075) for i, note in enumerate(notes)])


def sfx_wrong():
    # errou: "bééén" descendo, de buzina de programa de auditório
    def honk(f0, f1, seconds):
        t = timeline(seconds)
        phase = sweep(f0, f1, seconds)
        tone = np.sign(np.sin(phase)) * 0.5 + np.sin(phase) * 0.5
        return lowpass(tone, 1800) * envelope(len(t), 0.01, seconds * 0.8, 0.0, 0.05)
    return layer([(honk(330, 300, 0.2), 0.0), (honk(250, 190, 0.42), 0.2)]) * 0.8


# Cenoura: só tons, sem ruído (não mexe no sorteio dos outros sons e da música).
def sfx_boost():
    # "zuuum" subindo com acorde brilhante, de turbo de desenho
    seconds = 0.7
    t = timeline(seconds)
    phase = sweep(180, 900, seconds, 0.7)
    saw = 2 * ((phase / (2 * np.pi)) % 1.0) - 1
    zoom = lowpass(saw, 2500) * envelope(len(t), 0.02, 0.5) * 0.6
    chord = layer([(bell(midi_hz(n), 0.5, 0.12) * 0.5, 0.25 + i * 0.05) for i, n in enumerate((79, 83, 86, 91))])
    return layer([(zoom, 0.0), (chord, 0.0)])


def sfx_smash():
    # pancada seca descendo, de obstáculo voando longe
    seconds = 0.35
    t = timeline(seconds)
    thud = np.sin(sweep(260, 60, seconds, 0.4)) * envelope(len(t), 0.001, 0.07)
    knock = np.sign(np.sin(sweep(700, 300, 0.08))) * envelope(int(0.08 * RATE), 0.001, 0.02) * 0.4
    return layer([(thud, 0.0), (lowpass(knock, 3000), 0.0)])


# Maçã e super giro: ruído de um gerador próprio (não mexe no sorteio dos
# outros sons e da música).
SPIN_RNG = np.random.default_rng(23)


def spin_noise(seconds):
    return SPIN_RNG.uniform(-1.0, 1.0, int(seconds * RATE))


def sfx_apple():
    # mordida crocante e um brilho girando para cima, de poder novo
    crunch = lowpass(spin_noise(0.09), 3500) * envelope(int(0.09 * RATE), 0.002, 0.03)
    crunch2 = lowpass(spin_noise(0.07), 2500) * envelope(int(0.07 * RATE), 0.002, 0.025) * 0.8
    notes = [74, 79, 83, 86, 91]
    parts = [(bell(midi_hz(n), 0.3, 0.08) * 0.6, 0.16 + i * 0.05) for i, n in enumerate(notes)]
    return layer([(crunch, 0.0), (crunch2, 0.07)] + parts)


def sfx_spin():
    # "vuvu" de cambalhota: sopro que pulsa a cada volta, subindo de tom
    seconds = 0.5
    x = spin_noise(seconds)
    swish = lowpass(x, 3000) - lowpass(x, 500)
    t = timeline(seconds)
    pulses = (0.5 + 0.5 * np.sin(2 * np.pi * 4.0 * t - np.pi / 2)) ** 2
    tone = np.sin(sweep(300, 600, seconds, 0.8)) * 0.25
    return (swish * pulses + tone) * np.sin(np.linspace(0, np.pi, len(t))) ** 0.8


def sfx_portal():
    """Portal da fase secreta: varredura que sobe girando e sininhos espaciais."""
    rng = np.random.default_rng(31)  # semente própria: não mexe nos outros sons
    t = timeline(0.9)
    phase = 2 * np.pi * np.cumsum(180 * (1400 / 180) ** (t / 0.9)) / RATE
    wobble = 0.6 + 0.4 * np.sin(2 * np.pi * 14 * t)
    rise = (np.sin(phase) + 0.4 * np.sin(phase * 1.5)) * wobble * np.sin(np.pi * t / 0.9) ** 0.7
    air = lowpass(rng.uniform(-1, 1, len(t)), 3000.0) * np.sin(np.pi * t / 0.9) ** 2
    parts = [(rise * 0.6 + air * 0.5, 0.0)]
    for i, note in enumerate((76, 83, 88, 95)):
        parts.append((bell(midi_hz(note), 0.6, 0.22) * 0.35, 0.35 + i * 0.08))
    return layer(parts)


def sfx_shield():
    # toque de metal firme e duas notas subindo: proteção guardada
    clang = sum(bell(hz, 0.45, d) * a for hz, d, a in ((620, 0.12, 0.6), (1490, 0.08, 0.35), (2230, 0.05, 0.2)))
    return layer([(clang, 0.0), (bell(midi_hz(76), 0.3, 0.1) * 0.6, 0.08), (bell(midi_hz(83), 0.45, 0.16) * 0.6, 0.17)])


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
    "challenge": sfx_challenge,
    "correct": sfx_correct,
    "wrong": sfx_wrong,
    "boost": sfx_boost,
    "smash": sfx_smash,
    "apple": sfx_apple,
    "shield": sfx_shield,
    "spin": sfx_spin,
    "portal": sfx_portal,
}


# ---------------------------------------------------------------- música
# Rock animado em mi maior: estrofe com guitarra abafada e refrão aberto.
# Cada compasso tem um acorde (fundamental MIDI da guitarra base).
VERSE = [40, 47, 49, 45, 40, 47, 49, 45]  # E B C#m A
CHORUS = [45, 47, 49, 40, 45, 47, 40, 47]  # A B C#m E | A B E B
# Solo: (batida de início, duração em batidas, nota MIDI). 4 batidas por compasso.
LEAD_VERSE = [
    (0, 0.5, 64), (0.5, 0.5, 66), (1, 1, 68), (2, 1.5, 71), (3.5, 0.5, 68),
    (4, 1, 66), (5, 1, 63), (6, 2, 66),
    (8, 0.5, 64), (8.5, 0.5, 66), (9, 1, 68), (10, 1, 71), (11, 1, 73),
    (12, 1.5, 71), (13.5, 0.5, 69), (14, 2, 68),
    (16, 0.5, 64), (16.5, 0.5, 66), (17, 1, 68), (18, 1.5, 71), (19.5, 0.5, 68),
    (20, 1, 66), (21, 1, 71), (22, 2, 75),
    (24, 1, 73), (25, 1, 71), (26, 1, 68), (27, 1, 66),
    (28, 1, 64), (29, 1, 66), (30, 2, 68),
]
LEAD_CHORUS = [
    (32, 1, 73), (33, 1, 76), (34, 2, 78),
    (36, 1, 75), (37, 1, 78), (38, 2, 80),
    (40, 0.5, 80), (40.5, 0.5, 78), (41, 1, 76), (42, 1, 73), (43, 1, 76),
    (44, 1.5, 76), (45.5, 0.5, 78), (46, 2, 76),
    (48, 1, 73), (49, 1, 76), (50, 2, 78),
    (52, 1, 75), (53, 1, 78), (54, 2, 83),
    (56, 0.5, 80), (56.5, 0.5, 78), (57, 1, 76), (58, 0.5, 78), (58.5, 0.5, 80), (59, 1, 83),
    (60, 2, 80), (62, 1, 78), (63, 1, 75),
]


def build_music():
    bars = VERSE + CHORUS
    total = len(bars) * 4 * BEAT
    guitar = np.zeros(int(round(total * RATE)))
    bass = np.zeros_like(guitar)
    drums = np.zeros_like(guitar)
    solo = np.zeros_like(guitar)
    eighth = BEAT / 2
    for bar, root in enumerate(bars):
        start = bar * 4 * BEAT
        chorus = bar >= len(VERSE)
        if chorus:
            # refrão: acorde aberto no 1 e no "e" do 2, colcheias no resto
            mix_at(guitar, power_chord(root, BEAT * 1.5), start)
            mix_at(guitar, power_chord(root, BEAT * 2.5), start + 1.5 * BEAT)
        else:
            # estrofe: colcheias abafadas, com acento no 1 e no 3
            for k in range(8):
                accent = 1.0 if k in (0, 4) else 0.75
                mix_at(guitar, power_chord(root, eighth, muted=True) * accent, start + k * eighth)
        for k in range(8):
            octave = 12 if chorus and k % 2 else 0
            mix_at(bass, rock_bass(midi_hz(root - 12 + octave), eighth * 0.9), start + k * eighth)
        # bateria: bumbo no 1 e 3 (com um extra), caixa no 2 e 4, chimbal em colcheias
        for beat in (0, 2, 2.5) if not chorus else (0, 1.5, 2, 3.5):
            mix_at(drums, kick() * 0.9, start + beat * BEAT)
        for beat in (1, 3):
            mix_at(drums, snare() * 0.75, start + beat * BEAT)
        for k in range(8):
            if chorus and k == 0:
                continue
            mix_at(drums, hihat(open_hat=chorus and k % 2 == 1) * (0.35 if k % 2 else 0.25), start + k * eighth)
        if bar % 4 == 0 and (chorus or bar == 0):
            mix_at(drums, cymbal() * 0.4, start)
        if bar == len(bars) - 1:
            # virada de caixa no fim, puxando o loop
            for k in range(4):
                mix_at(drums, snare() * (0.5 + 0.12 * k), start + 3 * BEAT + k * BEAT / 4)
    for beat, length, note in LEAD_VERSE + LEAD_CHORUS:
        mix_at(solo, lead(midi_hz(note), length * BEAT * 0.95), beat * BEAT)
    # ambiência curta no solo (eco de colcheia pontuada)
    delay = int(round(BEAT * 0.75 * RATE))
    solo = solo + 0.25 * np.roll(solo, delay)
    out = guitar * 0.32 + bass * 0.45 + drums * 0.55 + solo * 0.22
    return normalize(distort(normalize(out, 1.0) * 1.2, 1.3), 0.7)


# ---------------------------------------------------------------- espaço
# Tema da fase secreta: synthwave em lá menor, com arpejo, baixo pulsando e
# melodia de sininhos. Cada compasso: (baixo, notas do acorde).
SPACE_BPM = 132
SPACE_BARS = [
    (33, (57, 60, 64, 69)), (29, (57, 60, 65, 69)), (36, (55, 60, 64, 67)), (31, (55, 59, 62, 67)),
] * 4
# (batida de início, duração em batidas, nota MIDI), a partir do quinto compasso
SPACE_LEAD = [
    (16, 1.5, 76), (17.5, 0.5, 74), (18, 2, 72), (20, 1.5, 77), (21.5, 0.5, 76), (22, 2, 72),
    (24, 1.5, 79), (25.5, 0.5, 76), (26, 2, 74), (28, 1, 74), (29, 1, 71), (30, 2, 67),
    (48, 1, 81), (49, 1, 76), (50, 2, 84), (52, 1, 81), (53, 1, 77), (54, 2, 84),
    (56, 1, 83), (57, 1, 79), (58, 2, 76), (60, 1, 79), (61, 1, 83), (62, 2, 86),
]


def synth(freq, seconds, cutoff, detune=0.004):
    """Dois dentes de serra um pouco desafinados, com o agudo filtrado."""
    t = timeline(seconds)
    tone = np.zeros(len(t))
    for ratio in (1 - detune, 1 + detune):
        phase = freq * ratio * t
        tone += 2 * (phase - np.floor(phase + 0.5))
    return lowpass(tone * 0.5, cutoff)


def build_space_music():
    beat = 60.0 / SPACE_BPM
    total = int(round(len(SPACE_BARS) * 4 * beat * RATE))
    arp, bass, pad, drums, tune = (np.zeros(total) for _ in range(5))
    for bar, (root, chord) in enumerate(SPACE_BARS):
        start = bar * 4 * beat
        for k in range(16):
            # sobe e desce pelas notas do acorde, em semicolcheias
            note = chord[(0, 1, 2, 3, 2, 1)[k % 6]] + (12 if k % 8 >= 4 else 0)
            tone = synth(midi_hz(note), beat / 4 * 1.6, 3400)
            mix_at(arp, tone * envelope(len(tone), 0.003, 0.09), start + k * beat / 4)
        for k in range(8):
            tone = synth(midi_hz(root + (12 if k % 2 else 0)), beat / 2 * 0.9, 650)
            mix_at(bass, tone * envelope(len(tone), 0.004, 0.2, 0.35, release=0.02), start + k * beat / 2)
        for note in chord[:3]:
            tone = synth(midi_hz(note), 4 * beat, 1100, 0.007)
            mix_at(pad, tone * envelope(len(tone), 0.25, 4 * beat, 0.8, release=0.3), start)
        for k in range(4):
            mix_at(drums, kick() * 0.85, start + k * beat)
            mix_at(drums, hihat() * 0.3, start + (k + 0.5) * beat)
            if k % 2:
                mix_at(drums, snare() * 0.5, start + k * beat)
        if bar % 8 == 0:
            mix_at(drums, cymbal() * 0.3, start)
    for at, length, note in SPACE_LEAD:
        mix_at(tune, bell(midi_hz(note), length * beat + 0.4, 0.4), at * beat)
    # eco de colcheia pontuada no arpejo e na melodia
    delay = int(round(beat * 0.75 * RATE))
    arp = arp + 0.35 * np.roll(arp, delay)
    tune = tune + 0.4 * np.roll(tune, delay) + 0.16 * np.roll(tune, 2 * delay)
    out = arp * 0.3 + bass * 0.55 + pad * 0.13 + drums * 0.5 + tune * 0.3
    return normalize(np.tanh(normalize(out, 1.0) * 1.3), 0.7)


# ---------------------------------------------------------------- chuva
RAIN_SECONDS = 8.0  # duração do loop do barulho de chuva
RAIN_CROSSFADE = 1.0  # segundos misturados na emenda do loop
RAIN_DROPS_PER_SECOND = 70


def build_rain():
    """Chuva em loop: chiado grave e agudo (ruído filtrado) e pingos soltos
    batendo no chão. Os últimos segundos se misturam com o começo para o
    loop não ter emenda."""
    rng = np.random.default_rng(11)  # semente própria: não mexe nos outros sons
    total = RAIN_SECONDS + RAIN_CROSSFADE
    n = int(total * RATE)
    white = rng.uniform(-1, 1, n)
    low = lowpass(white, 900.0)
    high = white - lowpass(white, 2500.0)
    x = low * 1.6 + high * 0.35
    # o volume respira devagar, como rajadas
    t = np.arange(n) / RATE
    x *= 0.85 + 0.15 * np.sin(2 * np.pi * t / RAIN_SECONDS * 2)
    for _ in range(int(RAIN_DROPS_PER_SECOND * total)):
        size = int(RATE * rng.uniform(0.004, 0.012))
        start = rng.integers(0, n - size)
        drop = rng.uniform(-1, 1, size) * np.exp(-np.arange(size) / (size / 4)) * rng.uniform(0.3, 1.0)
        x[start:start + size] += drop
    loop = int(RAIN_SECONDS * RATE)
    fade = n - loop
    ramp = np.linspace(0.0, 1.0, fade)
    out = x[:loop].copy()
    out[:fade] = out[:fade] * ramp + x[loop:] * (1 - ramp)
    return normalize(out, 0.7)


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
    path = os.path.join(MUSIC_DIR, "espaco.ogg")
    write_ogg(path, build_space_music())
    print("música:", os.path.relpath(path, ROOT))
    path = os.path.join(AMBIENCE_DIR, "chuva.ogg")
    write_ogg(path, build_rain())
    print("ambiente:", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
