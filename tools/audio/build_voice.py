"""Grava a dica falada: uma fala para cada palavra do desafio de ortografia.

A voz é a "pf_dora" do Kokoro 82M (português do Brasil, licença Apache 2.0). A
pronúncia não fica por conta do sintetizador: cada palavra tem aqui a divisão em
sílabas, com a tônica em maiúsculas, e os fonemas (IPA), com "ˈ" antes da vogal
tônica. A voz fala a palavra dentro de uma frase (solta ela sai cortada ou com
chiado) e o script recorta só a palavra. Entre algumas tomadas, fica a que o
Whisper entende melhor e em que a tônica já é a vogal mais forte; o que faltar é
ajustado no volume das sílabas.

Rodar com Python 3 e ffmpeg:
    pip install numpy onnxruntime sherpa-onnx
    python tools/audio/build_voice.py PASTA_KOKORO PASTA_WHISPER            # todas
    python tools/audio/build_voice.py PASTA_KOKORO PASTA_WHISPER caju azul  # só estas

As pastas são kokoro-multi-lang-v1_0.tar.bz2 (versão "tts-models") e
sherpa-onnx-whisper-small.tar.bz2 (versão "asr-models"), descompactadas, de
https://github.com/k2-fsa/sherpa-onnx/releases.

Saída: assets/audio/words/<palavra sem acento>.ogg (o nome é o de
WordBank.audio_name()). Palavra nova no WordBank precisa entrar em WORDS aqui.
"""
import difflib
import multiprocessing
import os
import re
import subprocess
import sys
import unicodedata

import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "audio", "words")
OGG_QUALITY = "4"
WORKERS = 4
RATE = 24000
VOICE_INDEX = 42  # pf_dora
VOICE_SHAPE = (510, 1, 256)
# tomadas: (antes da palavra, depois, velocidade)
TAKES = [
    ("sˈĩ... ", "... mˈũjtʊ bˈẽ.", 0.85),
    ("a palˈavɾɐ ˈɛ... ", "... mˈũjtʊ bˈẽ.", 0.85),
    ("aɡˈɔɾɐ... ", "... ˈisʊ.", 0.85),
    ("a palˈavɾɐ ˈɛ: ", "... mˈũjtʊ bˈẽ.", 0.85),
    ("aɡˈɔɾɐ... ", "... ˈisʊ.", 0.75),
    ("", "... mˈũjtʊ bˈẽ.", 0.85),
]
# Palavra muito curta sozinha confunde o Whisper: aí ele ouve de novo depois desta.
LEAD_WORD = ("palavra", "palˈavɾɐ")
LEAD_GAP = 0.15  # segundos
GOOD_PENALTY = 3.0  # tomada bem entendida e com até isto de ajuste encerra a busca
UNCLEAR_COST = 60.0  # peso de não ser entendida, contra os dB de ajuste
# O som sai um pouco antes do que as durações do modelo indicam (em amostras).
ONSET_SHIFT = 1900
START_SEARCH = (6600, 1200)  # onde procurar o silêncio antes da palavra
END_SEARCH = 2400  # e depois dela
STRESS_MARGIN_DB = 3.0  # a tônica fica pelo menos isto acima das outras vogais
WEAK_LIMIT_DB = 13.0  # e nenhuma vogal some: no máximo isto abaixo da tônica
MAX_GAIN_DB = 8.0
RMS_TARGET = 0.25  # volume igual em todas as palavras, para passar por cima da música
PEAK_LIMIT = 0.95
FADE_IN = 240
FADE_OUT = 480
VOWELS = "aeiouɐɛɔɪʊ"
STRESS = "ˈ"
NASAL = "\u0303"

# palavra: (sílabas com a tônica em maiúsculas, fonemas)
WORDS = {
    # s, ss, ç, z
    "mesa": ("ME-sa", "mˈezɐ"),
    "rosa": ("RO-sa", "xˈɔzɐ"),
    "camisa": ("ca-MI-sa", "kɐmˈizɐ"),
    "pesado": ("pe-SA-do", "pezˈadʊ"),
    "cansado": ("can-SA-do", "kɐ̃nsˈadʊ"),
    "bolsa": ("BOL-sa", "bˈowsɐ"),
    "deserto": ("de-SER-to", "dezˈɛɾtʊ"),
    "casamento": ("ca-sa-MEN-to", "kazɐmˈẽntʊ"),
    "triste": ("TRIS-te", "tɾˈistʃɪ"),
    "vestido": ("ves-TI-do", "vestʃˈidʊ"),
    "presente": ("pre-SEN-te", "pɾezˈẽntʃɪ"),
    "pássaro": ("PÁS-sa-ro", "pˈasɐɾʊ"),
    "pessoa": ("pes-SO-a", "pesˈoɐ"),
    "osso": ("OS-so", "ˈosʊ"),
    "girassol": ("gi-ras-SOL", "ʒiɾasˈɔʊ"),
    "passar": ("pas-SAR", "pasˈaɾ"),
    "maçã": ("ma-ÇÃ", "masˈɐ̃"),
    "coração": ("co-ra-ÇÃO", "koɾasˈɐ̃ʊ̃"),
    "açúcar": ("a-ÇÚ-car", "asˈukaɾ"),
    "paçoca": ("pa-ÇO-ca", "pasˈɔkɐ"),
    "cabeça": ("ca-BE-ça", "kabˈesɐ"),
    "dança": ("DAN-ça", "dˈɐ̃nsɐ"),
    "moço": ("MO-ço", "mˈosʊ"),
    "pedaço": ("pe-DA-ço", "pedˈasʊ"),
    "caçula": ("ca-ÇU-la", "kasˈulɐ"),
    "beleza": ("be-LE-za", "belˈezɐ"),
    "azul": ("a-ZUL", "azˈuw"),
    "prazer": ("pra-ZER", "pɾazˈeɾ"),
    "vizinho": ("vi-ZI-nho", "vizˈiɲʊ"),
    "razão": ("ra-ZÃO", "xazˈɐ̃ʊ̃"),
    "azeite": ("a-ZEI-te", "azˈeɪtʃɪ"),
    "doze": ("DO-ze", "dˈozɪ"),
    # j, g
    "girafa": ("gi-RA-fa", "ʒiɾˈafɐ"),
    "gente": ("GEN-te", "ʒˈẽntʃɪ"),
    "bege": ("BE-ge", "bˈɛʒɪ"),
    "geladeira": ("ge-la-DEI-ra", "ʒeladˈeɪɾɐ"),
    "mágico": ("MÁ-gi-co", "mˈaʒikʊ"),
    "tangerina": ("tan-ge-RI-na", "tɐ̃nʒeɾˈinɐ"),
    "geleia": ("ge-LEI-a", "ʒelˈɛɪɐ"),
    "tigela": ("ti-GE-la", "tʃiʒˈɛlɐ"),
    "janela": ("ja-NE-la", "ʒɐnˈɛlɐ"),
    "loja": ("LO-ja", "lˈɔʒɐ"),
    "caju": ("ca-JU", "kaʒˈu"),
    "jacaré": ("ja-ca-RÉ", "ʒakaɾˈɛ"),
    "anjo": ("AN-jo", "ˈɐ̃nʒʊ"),
    "joelho": ("jo-E-lho", "ʒoˈeʎʊ"),
    "hoje": ("HO-je", "ˈoʒɪ"),
    "jiboia": ("ji-BOI-a", "ʒibˈɔɪɐ"),
    "sujeira": ("su-JEI-ra", "suʒˈeɪɾɐ"),
    # r, rr
    "barata": ("ba-RA-ta", "baɾˈatɐ"),
    "amarelo": ("a-ma-RE-lo", "amaɾˈɛlʊ"),
    "marido": ("ma-RI-do", "maɾˈidʊ"),
    "caramelo": ("ca-ra-ME-lo", "kaɾɐmˈɛlʊ"),
    "garoto": ("ga-RO-to", "ɡaɾˈotʊ"),
    "caramujo": ("ca-ra-MU-jo", "kaɾɐmˈuʒʊ"),
    "barulho": ("ba-RU-lho", "baɾˈuʎʊ"),
    "carroça": ("car-RO-ça", "kaxˈɔsɐ"),
    "garrafa": ("gar-RA-fa", "ɡaxˈafɐ"),
    "barriga": ("bar-RI-ga", "baxˈiɡɐ"),
    "corrida": ("cor-RI-da", "koxˈidɐ"),
    "sorriso": ("sor-RI-so", "soxˈizʊ"),
    "burro": ("BUR-ro", "bˈuhʊ"),
    "arroz": ("ar-ROZ", "axˈos"),
    "terra": ("TER-ra", "tˈɛxɐ"),
    # x, ch
    "xícara": ("XÍ-ca-ra", "ʃˈikɐɾɐ"),
    "abacaxi": ("a-ba-ca-XI", "abakaʃˈi"),
    "peixe": ("PEI-xe", "pˈeɪʃɪ"),
    "caixa": ("CAI-xa", "kˈaɪʃɐ"),
    "bruxa": ("BRU-xa", "bɾˈuʃɐ"),
    "ameixa": ("a-MEI-xa", "ɐmˈeɪʃɐ"),
    "enxame": ("en-XA-me", "ẽnʃˈɐ̃mɪ"),
    "lixo": ("LI-xo", "lˈiʃʊ"),
    "mexerica": ("me-xe-RI-ca", "meʃeɾˈikɐ"),
    "puxar": ("pu-XAR", "puʃˈaɾ"),
    "chuva": ("CHU-va", "ʃˈuvɐ"),
    "chocolate": ("cho-co-LA-te", "ʃokolˈatʃɪ"),
    "chave": ("CHA-ve", "ʃˈavɪ"),
    "chinelo": ("chi-NE-lo", "ʃinˈɛlʊ"),
    "flecha": ("FLE-cha", "flˈɛʃɐ"),
    "bolacha": ("bo-LA-cha", "bolˈaʃɐ"),
    "mochila": ("mo-CHI-la", "moʃˈilɐ"),
    "chapéu": ("cha-PÉU", "ʃapˈɛʊ"),
    "cachorro": ("ca-CHOR-ro", "kaʃˈoxʊ"),
    "cachoeira": ("ca-cho-EI-ra", "kaʃoˈeɪɾɐ"),
}

_model = None
_styles = None
_tokens = {}
_listener = None
_lead = None


def audio_name(word):
    """O mesmo nome de WordBank.audio_name(): minúsculas, sem acento nem cedilha."""
    plain = unicodedata.normalize("NFD", word.lower())
    return "".join(c for c in plain if not unicodedata.combining(c))


def nuclei(phonemes):
    """Vogais que são centro de sílaba: [(primeiro índice, último índice, tônica)].

    A semivogal do ditongo (ɪ, ʊ, w depois de vogal) fica junto da vogal, e o
    sinal de tônica conta como parte dela.
    """
    found = []
    stressed_at = -1
    for i, phoneme in enumerate(phonemes):
        if phoneme == STRESS:
            stressed_at = i
        elif phoneme == NASAL and found:
            found[-1][1] = i
        elif phoneme in VOWELS or phoneme == "w":
            glide = phoneme in "ɪʊw" and found and found[-1][1] == i - 1
            if glide:
                found[-1][1] = i
            else:
                stressed = stressed_at == i - 1 and stressed_at >= 0
                found.append([stressed_at if stressed else i, i, stressed])
    return found


def check_table():
    """A tônica das sílabas e a dos fonemas precisam ser a mesma."""
    for word, (syllables, ipa) in WORDS.items():
        parts = syllables.split("-")
        assert "".join(parts).lower() == word, word
        found = nuclei(list(unicodedata.normalize("NFD", ipa)))
        assert len(found) == len(parts), f"{word}: {len(found)} vogais, {len(parts)} sílabas"
        assert [n[2] for n in found] == [p.isupper() for p in parts], f"{word}: tônica trocada"


def level_db(chunk, rate):
    """Força de uma vogal: energia somada (mais forte ou mais longa = maior)."""
    return 10.0 * np.log10(float(np.sum(chunk ** 2)) / rate + 1e-9)


def measure(samples, rate, spans):
    """Quanto cada vogal fica abaixo da tônica, em dB (a tônica dá 0)."""
    levels = [level_db(samples[a:b], rate) for a, b, _ in spans]
    main = next(level for level, span in zip(levels, spans) if span[2])
    return [main - level for level in levels]


def penalty(drops, spans):
    """0 = a tônica já é a mais forte e nenhuma vogal some."""
    total = 0.0
    for drop, span in zip(drops, spans):
        if not span[2]:
            total += max(0.0, STRESS_MARGIN_DB - drop) + max(0.0, drop - WEAK_LIMIT_DB)
    return total


def balance(samples, drops, spans):
    """Abaixa as vogais que passam da tônica e levanta as que somem, em rampa suave."""
    points = []
    gains = []
    for drop, (a, b, stressed) in zip(drops, spans):
        gain = 0.0
        if not stressed:
            gain = min(0.0, drop - STRESS_MARGIN_DB) + max(0.0, drop - WEAK_LIMIT_DB)
        gain = float(np.clip(gain, -MAX_GAIN_DB, MAX_GAIN_DB))
        points += [a, b]
        gains += [gain, gain]
    curve = np.interp(np.arange(len(samples)), points, gains)
    return samples * 10.0 ** (curve / 20.0)


def finish(samples):
    active = samples[np.abs(samples) > 0.02]
    samples = samples * RMS_TARGET / np.sqrt(np.mean(active ** 2))
    # limitador suave: segura só os picos
    return PEAK_LIMIT * np.tanh(samples / PEAK_LIMIT)


def load_models(kokoro_dir, whisper_dir):
    global _model, _styles, _listener, _lead
    import onnxruntime
    import sherpa_onnx
    options = onnxruntime.SessionOptions()
    options.intra_op_num_threads = 1
    _model = onnxruntime.InferenceSession(os.path.join(kokoro_dir, "model.onnx"), options)
    voices = np.fromfile(os.path.join(kokoro_dir, "voices.bin"), "<f4")
    _styles = voices.reshape(-1, *VOICE_SHAPE)[VOICE_INDEX]
    with open(os.path.join(kokoro_dir, "tokens.txt"), encoding="utf-8") as lines:
        for line in lines:
            symbol, number = line.rstrip("\n").rsplit(" ", 1)
            _tokens[symbol] = int(number)
    prefix = os.path.join(whisper_dir, "small-")
    _listener = sherpa_onnx.OfflineRecognizer.from_whisper(
        encoder=prefix + "encoder.int8.onnx", decoder=prefix + "decoder.int8.onnx",
        tokens=prefix + "tokens.txt", language="pt", num_threads=1)
    _lead = finish(take(LEAD_WORD[1], *TAKES[0])[0])


def symbols(ipa):
    """Fonemas como o Kokoro espera: til separado e "tʃ" num sinal só."""
    return list(unicodedata.normalize("NFD", ipa).replace("tʃ", "ʧ"))


def take(ipa, before, after, speed):
    """Uma tomada já recortada: (som, vogais em amostras)."""
    word = symbols(ipa)
    lead = symbols(before)
    ids = [_tokens[s] for s in lead + word + symbols(after)]
    audio, frames = _model.run(None, {
        "tokens": np.array([[0, *ids, 0]], dtype=np.int64),
        "style": _styles[len(ids)],
        "speed": np.array([speed], dtype=np.float32)})
    audio = audio.ravel().astype(np.float64)
    frames = frames.ravel()
    edges = np.concatenate([[0], np.cumsum(frames)]) * (len(audio) / frames.sum())
    if not before:  # folga para procurar o começo
        audio = np.concatenate([np.zeros(START_SEARCH[0]), audio])
        edges += START_SEARCH[0]
    first = 1 + len(lead)
    edges = edges[first: first + len(word) + 1].astype(int)
    # corta nos pontos mais silenciosos em volta da palavra
    level = np.convolve(audio ** 2, np.ones(480), "same")
    a = max(0, edges[0] - START_SEARCH[0])
    a += int(np.argmin(level[a: edges[0] - START_SEARCH[1]]))
    b = edges[-1] - ONSET_SHIFT
    b += int(np.argmin(level[b: edges[-1] + END_SEARCH]))
    cut = audio[a:b].copy()
    cut[:FADE_IN] *= np.linspace(0.0, 1.0, FADE_IN)
    cut[-FADE_OUT:] *= np.linspace(1.0, 0.0, FADE_OUT)
    moved = np.clip(edges - ONSET_SHIFT - a, 0, len(cut))
    return cut, [(int(moved[i]), int(moved[j + 1]), stressed) for i, j, stressed in nuclei(word)]


def sound_key(text):
    """Escrita simplificada pelo som, para "tijela" valer o mesmo que "tigela"."""
    text = re.sub(r"[^\wç]", "", text.lower().replace("ç", "ss"))
    text = audio_name(text)
    for pattern, by in [("ch", "x"), ("c(?=[ei])", "ss"), ("g(?=[ei])", "j"),
                        ("(?<=[aeiou])s(?=[aeiou])", "z"), ("ss", "s"), ("rr", "r"),
                        ("[zs]$", "s"), ("l$", "u"), ("o$", "u"), ("e$", "i")]:
        text = re.sub(pattern, by, text)
    return text


def hear(samples):
    quiet = np.zeros(RATE // 2)
    stream = _listener.create_stream()
    stream.accept_waveform(RATE, np.concatenate([quiet, samples, quiet]).astype(np.float32))
    _listener.decode_stream(stream)
    return stream.result.text.strip()


def clarity(word, samples):
    """De 0 a 1, quanto o Whisper entende da palavra, e o que ele ouviu."""
    def closeness(expected, heard):
        return difflib.SequenceMatcher(None, sound_key(expected), sound_key(heard)).ratio()
    heard = hear(samples)
    alone = closeness(word, heard)
    if alone == 1.0:
        return alone, heard
    heard_after = hear(np.concatenate([_lead, np.zeros(int(LEAD_GAP * RATE)), samples]))
    after = closeness(LEAD_WORD[0] + word, heard_after)
    return max((alone, heard), (after, heard_after))


def record(word):
    best = None
    for before, after, speed in TAKES:
        samples, spans = take(WORDS[word][1], before, after, speed)
        drops = measure(samples, RATE, spans)
        samples = finish(balance(samples, drops, spans))
        clear, heard = clarity(word, samples)
        fix = penalty(drops, spans)
        cost = fix + UNCLEAR_COST * (1.0 - clear)
        if best is None or cost < best[0]:
            best = (cost, samples, spans, drops, clear, heard)
        if clear == 1.0 and fix <= GOOD_PENALTY:
            break
    _, samples, spans, drops, clear, heard = best
    path = os.path.join(OUT_DIR, audio_name(word) + ".ogg")
    pcm = (samples * 32767).astype("<i2").tobytes()
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1",
         "-i", "-", "-c:a", "libvorbis", "-q:a", OGG_QUALITY, path], input=pcm, check=True)

    def margin(values):
        return min(v for v, span in zip(values, spans) if not span[2])
    return word, margin(drops), margin(measure(samples, RATE, spans)), clear, heard


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    check_table()
    words = sys.argv[3:] or list(WORDS)
    os.makedirs(OUT_DIR, exist_ok=True)
    with multiprocessing.Pool(WORKERS, load_models, sys.argv[1:3]) as pool:
        for word, before, after, clear, heard in pool.imap(record, words):
            print(f"{WORDS[word][0]:16} tônica {before:+5.1f} dB -> {after:+5.1f} dB   "
                  f"clareza {clear:.2f} (ouvido: {heard})", flush=True)


if __name__ == "__main__":
    main()
