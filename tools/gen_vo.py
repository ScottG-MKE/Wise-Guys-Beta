import re, hashlib, os, sys, subprocess, numpy as np, soundfile as sf
from kokoro_onnx import Kokoro
SRC = "/home/user/mib/scripts"; OUT = "/home/user/mib/audio/vo"
os.makedirs(OUT, exist_ok=True)
STR = r'"((?:[^"\\]|\\.)*)"'
def un(s): return s.encode('utf-8').decode('unicode_escape').encode('latin-1').decode('utf-8') if '\\' in s else s
lines = {}  # text -> speaker
chunks = [(open(os.path.join(SRC, fn)).read(), pl) for fn, pl in [("heist.gd", "Bobby"), ("freeroam.gd", "Johnny")]]
# act1.gd: each job section is voiced by its own lead
_a1 = re.split(r'# =+ \d\.', open(os.path.join(SRC, "act1.gd")).read())
chunks += [(_a1[1], "Johnny"), (_a1[2], "Bobby"), (_a1[3], "Frankie")]
for src, player in chunks:
    cur = None
    for m in re.finditer(r'"speaker":\s*' + STR + r'|"line":\s*' + STR + r'|"say":\s*' + STR + r'|"reply":\s*' + STR + r'(?:,\s*"reply_speaker":\s*' + STR + r')?|\[\s*[\d.]+\s*,\s*' + STR + r'\s*,\s*' + STR + r'\s*\]|show_subtitle\(' + STR + r'\s*,\s*' + STR + r'\)', src):
        g = m.groups()
        if g[0] is not None: cur = un(g[0])
        elif g[1] is not None: lines[un(g[1])] = cur
        elif g[2] is not None: lines[un(g[2])] = player
        elif g[3] is not None: lines[un(g[3])] = un(g[4]) if g[4] else cur
        elif g[5] is not None: lines[un(g[6])] = un(g[5])
        elif g[7] is not None: lines[un(g[8])] = un(g[7])
    # cinematic beats: "lines": [["Speaker", "text"], ...]
    for blk in re.finditer(r'"lines":\s*\[(.*?)\]\]', src, re.S):
        for m2 in re.finditer(r'\[\s*' + STR + r'\s*,\s*' + STR + r'\s*\]', blk.group(1) + "]"):
            lines[un(m2.group(2))] = un(m2.group(1))
    # barks: Game.dialogue.bark("Name: \"line\"")
    for m3 in re.finditer(r'bark\(' + STR + r'\)', src):
        b = un(m3.group(1))
        if ': "' in b:
            spk, txt = b.split(': "', 1)
            lines[txt.rstrip('"')] = spk
import re as _re
VOWELS = "aeiouæɑɐɒɔəɛɜɪʊʌɚɝœøɘɵɤyʏ"
def ny_accent(ph, strength):
    """Push espeak IPA toward a 1960s-70s New York (Brooklyn) accent."""
    words = ph.split(" ")
    out = []
    for w in words:
        # -ing -> -in'
        w = _re.sub(r"ɪŋ(?=[^a-zɪŋ]*$)", "ɪn", w)
        # non-rhotic: r-colored schwa -> schwa, r after a vowel (not before a vowel) dropped
        w = w.replace("ɚ", "ə").replace("ɝ", "ɜː")
        w = _re.sub(r"([ɛɪʊ])ː?ɹ(?![" + VOWELS + r"ˈˌ])", r"\1ə", w)
        w = _re.sub(r"([ɑɔoaə])(ː?)ɹ(?![" + VOWELS + r"ˈˌ])", r"\1ː", w)
        # cawfee / tawk: raised, gliding THOUGHT vowel
        w = w.replace("ɔː", "ʊə").replace("ɔ", "ʊə") if strength >= 1 else w.replace("ɔː", "oə")
        # short-a tensing (NY split): man, bad, ask
        w = _re.sub(r"æ(?=[nmdbgsfθʃv])", "ɛə", w)
        # th-stopping: dese, dem, dose (and tink for the heavy hitters)
        if strength >= 1:
            w = _re.sub(r"^(ˈ|ˌ)?ð", lambda m: (m.group(1) or "") + "d", w)
        if strength >= 2:
            w = _re.sub(r"^(ˈ|ˌ)?θ", lambda m: (m.group(1) or "") + "t", w)
        # PRICE vowel backed
        w = w.replace("aɪ", "ɑɪ")
        out.append(w)
    return " ".join(out)

TEXT_SLANG = [(r"\bgoing to\b", "gonna"), (r"\bwant to\b", "wanna"), (r"\bgot to\b", "gotta"), (r"\byou\b", "ya"), (r"\bdon't know\b", "dunno"), (r"\bkind of\b", "kinda"), (r"\bout of\b", "outta"), (r"\babout\b", "about")]
def slang(t, strength):
    if strength < 1: return t
    for a, b in TEXT_SLANG:
        if b == "ya" and strength < 2: continue
        t = _re.sub(a, b, t, flags=_re.I)
    return t

# voice, speed, pitch shift (semitones), accent strength (0 light, 1 Brooklyn, 2 heavy)
CAST = {"Johnny": ("am_michael", 1.02, -0.5, 1), "Bobby": ("am_onyx", 0.93, -1.5, 1), "Frankie": ("am_puck", 1.1, 0.0, 2),
        "Walt": ("am_eric", 1.1, 0.5, 0), "Nicky": ("am_liam", 1.12, 0.0, 2), "Donna": ("af_bella", 1.0, 0.0, 1),
        "Dutch": ("am_echo", 0.95, -1.0, 1), "Rocco": ("im_nicola", 1.0, -0.5, 0), "Sy": ("am_adam", 0.95, -0.5, 1),
        "Big": ("am_fenrir", 0.88, -2.5, 2), "Sal": ("am_santa", 0.85, -2.0, 1), "Eddie": ("am_liam", 1.05, 0.5, 2),
        "Carla": ("af_nicole", 1.0, 0.0, 1), "Officer": ("am_eric", 1.0, -0.5, 1), "Truck": ("am_adam", 1.0, 0.0, 1),
        "Mickey": ("am_puck", 1.05, 0.5, 2), "Augie": ("am_fenrir", 0.95, -1.0, 2), "Paulie": ("am_echo", 1.0, 0.0, 2),
        "Lenny": ("am_adam", 1.05, 0.0, 1), "Uncle": ("am_santa", 0.85, -2.0, 1), "Mrs.": ("af_sarah", 0.95, -1.0, 2),
        "Stosh": ("am_fenrir", 0.95, -1.5, 1), "Driver": ("am_adam", 1.0, 0.0, 1)}
VOICES = {"Johnny": ("am_michael", 1.0), "Bobby": ("am_onyx", 0.92), "Frankie": ("am_puck", 1.08), "Walt": ("am_eric", 1.12),
          "Nicky": ("am_liam", 1.1), "Donna": ("af_bella", 1.0), "Dutch": ("am_echo", 0.95), "Rocco": ("im_nicola", 1.0),
          "Sy": ("bm_lewis", 0.95), "Big": ("am_fenrir", 0.88)}
k = Kokoro("/tmp/tts/kokoro-v1.0.onnx", "/tmp/tts/voices-v1.0.bin")
n = 0
for text, spk in lines.items():
    if not spk: print("NO SPEAKER", text); continue
    base = spk.split(" ")[0]
    v, spd, semi, strength = CAST.get(base, ("am_adam", 1.0, 0.0, 1))
    t = re.sub(r'\([^)]*\)', '', text)
    t = re.sub(r'^\w+:\s*', '', t).strip()
    if not re.search(r'[A-Za-z]', t): continue
    t = slang(t, strength)
    h = hashlib.md5(text.encode('utf-8')).hexdigest()
    out = os.path.join(OUT, h + ".ogg")
    if os.path.exists(out): continue
    lang = "en-gb" if v.startswith("b") else "en-us"
    ph = k.tokenizer.phonemize(t.replace("...", ", "), "en-us")
    if not v.startswith("i"):
        ph = ny_accent(ph, strength)
    samples, sr = k.create(ph, voice=v, speed=spd, is_phonemes=True)
    samples = np.concatenate([np.zeros(int(sr*0.05)), samples, np.zeros(int(sr*0.1))])
    sf.write("/tmp/vo.wav", samples, sr)
    rate = 2 ** (semi / 12.0)
    af = f"asetrate={int(sr * rate)},atempo={1.0 / rate:.4f},aresample=44100," if abs(semi) > 0.01 else ""
    af += "highpass=f=80,acompressor=threshold=-18dB:ratio=3,loudnorm=I=-16"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", "/tmp/vo.wav", "-af", af, "-ar", "44100", "-c:a", "libvorbis", "-q:a", "4", out], check=True)
    n += 1
print(len(lines), "lines,", n, "generated")
